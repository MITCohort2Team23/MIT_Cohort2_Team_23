import Foundation
import CryptoKit

// MARK: - Provider

enum SocialProvider: String, CaseIterable, Identifiable {
    case apple = "Apple"
    case google = "Google"

    var id: String { rawValue }
}

// MARK: - Errors

enum AuthenticationError: LocalizedError, Equatable {
    case invalidName
    case invalidEmail
    case weakPassword
    case passwordMismatch
    case accountExists
    case accountNotFound
    case invalidCredentials
    case notAuthenticated
    case socialNotConfigured(String)
    case storageFailure

    var errorDescription: String? {
        switch self {
        case .invalidName:
            return "Enter your full name."
        case .invalidEmail:
            return "Enter a valid email address."
        case .weakPassword:
            return "Use at least 8 characters with a letter and a number."
        case .passwordMismatch:
            return "Passwords do not match."
        case .accountExists:
            return "An account already exists for this email. Sign in instead."
        case .accountNotFound:
            return "No account was found for this email."
        case .invalidCredentials:
            return "That email and password combination doesn't match."
        case .notAuthenticated:
            return "Your session has expired. Sign in again."
        case .socialNotConfigured(let provider):
            return "\(provider) Sign In isn't configured for this build. Enable the provider and connect an authentication backend."
        case .storageFailure:
            return "Your account couldn't be saved. Please try again."
        }
    }
}

// MARK: - Service contract

/// Swap `LocalAuthenticationService` for a Firebase/Supabase-backed implementation
/// without changing the views or `SessionStore`.
protocol AuthenticationService: AnyObject {
    var currentUser: AppUser? { get }

    func restoreSession() -> AppUser?
    func signIn(email: String, password: String) throws -> AppUser
    func signUp(fullName: String, email: String, password: String) throws -> AppUser
    func signIn(with provider: SocialProvider) throws -> AppUser
    func completeOnboarding(for userID: UUID, favouriteDriverID: String?) throws -> AppUser
    func resetPassword(email: String, newPassword: String) throws
    func signOut()
}

// MARK: - Local implementation

/// Local, offline authentication used because this project has no auth backend.
///
/// Passwords are never stored in plain text: each account keeps a random salt and
/// an iterated SHA-256 digest. This still is **not** production authentication —
/// it only prevents plaintext credential storage on-device. Replace this class
/// with Firebase Auth or Supabase Auth before shipping.
final class LocalAuthenticationService: AuthenticationService {
    private(set) var currentUser: AppUser?

    private let defaults: UserDefaults
    private let accountsKey = "apex.auth.accounts.v1"
    private let sessionKey = "apex.auth.session.v1"
    private static let hashRounds = 12_000

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    // MARK: Session

    func restoreSession() -> AppUser? {
        guard let rawID = defaults.string(forKey: sessionKey),
              let id = UUID(uuidString: rawID),
              let account = loadAccounts().first(where: { $0.user.id == id })
        else {
            defaults.removeObject(forKey: sessionKey)
            currentUser = nil
            return nil
        }

        currentUser = account.user
        return account.user
    }

    func signOut() {
        currentUser = nil
        defaults.removeObject(forKey: sessionKey)
    }

    // MARK: Sign in / sign up

    func signIn(email: String, password: String) throws -> AppUser {
        let email = normalized(email)
        guard AuthenticationValidation.isValidEmail(email) else {
            throw AuthenticationError.invalidEmail
        }
        guard !password.isEmpty else {
            throw AuthenticationError.invalidCredentials
        }

        let accounts = loadAccounts()
        guard let index = accounts.firstIndex(where: { $0.user.email == email }) else {
            throw AuthenticationError.invalidCredentials
        }

        let account = accounts[index]
        let candidate = hash(password: password, salt: account.salt)
        guard candidate == account.passwordHash else {
            throw AuthenticationError.invalidCredentials
        }

        currentUser = account.user
        defaults.set(account.user.id.uuidString, forKey: sessionKey)
        return account.user
    }

    func signUp(fullName: String, email: String, password: String) throws -> AppUser {
        let name = fullName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw AuthenticationError.invalidName }

        let email = normalized(email)
        guard AuthenticationValidation.isValidEmail(email) else {
            throw AuthenticationError.invalidEmail
        }
        guard AuthenticationValidation.meetsPasswordRequirements(password) else {
            throw AuthenticationError.weakPassword
        }

        var accounts = loadAccounts()
        guard !accounts.contains(where: { $0.user.email == email }) else {
            throw AuthenticationError.accountExists
        }

        let salt = makeSalt()
        let user = AppUser(
            id: UUID(),
            fullName: name,
            email: email,
            favouriteDriverID: nil,
            hasCompletedOnboarding: false
        )
        let account = StoredAccount(
            user: user,
            salt: salt,
            passwordHash: hash(password: password, salt: salt)
        )

        accounts.append(account)
        try save(accounts)

        currentUser = user
        defaults.set(user.id.uuidString, forKey: sessionKey)
        return user
    }

    /// Provider sign-in needs a real backend and native credentials.
    /// The UI calls this so the integration point already exists.
    func signIn(with provider: SocialProvider) throws -> AppUser {
        throw AuthenticationError.socialNotConfigured(provider.rawValue)
    }

    // MARK: Onboarding

    func completeOnboarding(for userID: UUID, favouriteDriverID: String?) throws -> AppUser {
        var accounts = loadAccounts()
        guard let index = accounts.firstIndex(where: { $0.user.id == userID }) else {
            throw AuthenticationError.notAuthenticated
        }

        accounts[index].user.favouriteDriverID = favouriteDriverID
        accounts[index].user.hasCompletedOnboarding = true
        try save(accounts)

        let user = accounts[index].user
        currentUser = user
        return user
    }

    // MARK: Password reset

    /// Local demo reset. A real backend must email a verified, expiring reset link.
    func resetPassword(email: String, newPassword: String) throws {
        let email = normalized(email)
        guard AuthenticationValidation.isValidEmail(email) else {
            throw AuthenticationError.invalidEmail
        }
        guard AuthenticationValidation.meetsPasswordRequirements(newPassword) else {
            throw AuthenticationError.weakPassword
        }

        var accounts = loadAccounts()
        guard let index = accounts.firstIndex(where: { $0.user.email == email }) else {
            throw AuthenticationError.accountNotFound
        }

        let salt = makeSalt()
        accounts[index].salt = salt
        accounts[index].passwordHash = hash(password: newPassword, salt: salt)
        try save(accounts)
    }

    // MARK: Persistence

    private func loadAccounts() -> [StoredAccount] {
        guard let data = defaults.data(forKey: accountsKey) else { return [] }
        return (try? JSONDecoder().decode([StoredAccount].self, from: data)) ?? []
    }

    private func save(_ accounts: [StoredAccount]) throws {
        do {
            let data = try JSONEncoder().encode(accounts)
            defaults.set(data, forKey: accountsKey)
        } catch {
            throw AuthenticationError.storageFailure
        }
    }

    // MARK: Crypto helpers

    private func normalized(_ email: String) -> String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private func makeSalt() -> Data {
        var bytes = [UInt8](repeating: 0, count: 32)
        for index in bytes.indices {
            bytes[index] = UInt8.random(in: 0...255)
        }
        return Data(bytes)
    }

    /// Salted, iterated SHA-256. Replace with the backend's password hashing.
    private func hash(password: String, salt: Data) -> Data {
        var material = salt
        material.append(Data(password.utf8))

        var digest = Data(SHA256.hash(data: material))
        for _ in 0..<Self.hashRounds {
            var round = digest
            round.append(salt)
            digest = Data(SHA256.hash(data: round))
        }
        return digest
    }
}

// MARK: - Stored record

private struct StoredAccount: Codable {
    var user: AppUser
    var salt: Data
    var passwordHash: Data
}
