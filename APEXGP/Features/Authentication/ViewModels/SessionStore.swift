import SwiftUI

/// Owns the authenticated session and decides which top-level flow is visible.
///
/// The app launches into:
/// - `authentication` when there is no stored session,
/// - `onboarding` when a stored user has not finished favourite-driver setup,
/// - `application` when onboarding is complete.
@Observable
final class SessionStore {
    enum Route: Equatable {
        case authentication
        case onboarding
        case application
    }

    private(set) var route: Route
    private(set) var currentUser: AppUser?

    private let service: AuthenticationService

    init(service: AuthenticationService = LocalAuthenticationService()) {
        self.service = service

        let restored = service.restoreSession()
        self.currentUser = restored

        if let restored {
            self.route = restored.hasCompletedOnboarding ? .application : .onboarding
            Self.mirrorProfile(restored)
        } else {
            self.route = .authentication
        }
    }

    var isAuthenticated: Bool { currentUser != nil }

    // MARK: - Authentication

    func signIn(email: String, password: String) throws {
        let user = try service.signIn(email: email, password: password)
        accept(user)
    }

    func signUp(fullName: String, email: String, password: String) throws {
        let user = try service.signUp(fullName: fullName, email: email, password: password)
        accept(user)
    }

    func signIn(with provider: SocialProvider) throws {
        let user = try service.signIn(with: provider)
        accept(user)
    }

    func resetPassword(email: String, newPassword: String) throws {
        try service.resetPassword(email: email, newPassword: newPassword)
    }

    func signOut() {
        service.signOut()
        currentUser = nil
        route = .authentication
    }

    /// The onboarding back button returns to the authentication screen.
    func backToAuthentication() {
        signOut()
    }

    // MARK: - Onboarding

    func completeOnboarding(favouriteDriverID: String?) throws {
        guard let user = currentUser else {
            throw AuthenticationError.notAuthenticated
        }

        let updated = try service.completeOnboarding(
            for: user.id,
            favouriteDriverID: favouriteDriverID
        )
        accept(updated)
    }

    // MARK: - Private

    private func accept(_ user: AppUser) {
        currentUser = user
        Self.mirrorProfile(user)
        route = user.hasCompletedOnboarding ? .application : .onboarding
    }

    /// Keeps the existing Home screen data in sync without redesigning it.
    private static func mirrorProfile(_ user: AppUser) {
        let defaults = UserDefaults.standard
        defaults.set(user.firstName, forKey: "userName")

        if let driverID = user.favouriteDriverID, !driverID.isEmpty {
            defaults.set(driverID, forKey: "favouriteDriverIDs")
        } else {
            defaults.removeObject(forKey: "favouriteDriverIDs")
        }
    }
}
