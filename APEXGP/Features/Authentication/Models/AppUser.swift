import Foundation

/// The authenticated account. Kept deliberately small so it maps cleanly onto
/// a Firebase Auth user or a Supabase `profiles` row when a backend is connected.
struct AppUser: Codable, Identifiable, Equatable {
    let id: UUID
    var fullName: String
    var email: String
    var favouriteDriverID: String?
    var hasCompletedOnboarding: Bool

    /// First name used by the existing Home greeting so its layout is unchanged.
    var firstName: String {
        fullName
            .split(separator: " ", omittingEmptySubsequences: true)
            .first
            .map(String.init) ?? fullName
    }
}

// MARK: - Shared validation

/// Validation lives outside the views so the same rules are used by the sign-in,
/// sign-up and forgot-password forms.
enum AuthenticationValidation {
    private static let emailPattern = #"^[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#

    static func isValidEmail(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.range(of: emailPattern, options: .regularExpression) != nil
    }

    static func meetsPasswordRequirements(_ value: String) -> Bool {
        value.count >= 8
            && value.rangeOfCharacter(from: .letters) != nil
            && value.rangeOfCharacter(from: .decimalDigits) != nil
    }
}
