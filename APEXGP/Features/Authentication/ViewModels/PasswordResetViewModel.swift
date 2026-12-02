import SwiftUI

/// Form state and validation for password recovery.
@Observable
final class PasswordResetViewModel {
    var email: String
    var newPassword = ""
    var confirmPassword = ""

    var showPassword = false
    var showConfirmPassword = false

    var emailError: String?
    var passwordError: String?
    var confirmPasswordError: String?
    var formError: String?

    var isWorking = false
    var didReset = false

    init(initialEmail: String) {
        self.email = initialEmail
    }

    func reset(using session: SessionStore) async {
        guard !isWorking else { return }

        clearErrors()
        guard validate() else { return }

        isWorking = true
        await Task.yield()
        try? await Task.sleep(for: .milliseconds(150))
        defer { isWorking = false }

        do {
            try session.resetPassword(email: email, newPassword: newPassword)
            newPassword = ""
            confirmPassword = ""
            withAnimation(.easeOut(duration: 0.25)) {
                didReset = true
            }
        } catch {
            formError = message(for: error)
        }
    }

    func clearErrors() {
        emailError = nil
        passwordError = nil
        confirmPasswordError = nil
        formError = nil
    }

    @discardableResult
    private func validate() -> Bool {
        var isValid = true

        if email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            emailError = "Enter your email address."
            isValid = false
        } else if !AuthenticationValidation.isValidEmail(email) {
            emailError = AuthenticationError.invalidEmail.errorDescription
            isValid = false
        }

        if newPassword.isEmpty {
            passwordError = "Choose a new password."
            isValid = false
        } else if !AuthenticationValidation.meetsPasswordRequirements(newPassword) {
            passwordError = AuthenticationError.weakPassword.errorDescription
            isValid = false
        }

        if confirmPassword.isEmpty {
            confirmPasswordError = "Confirm your new password."
            isValid = false
        } else if confirmPassword != newPassword {
            confirmPasswordError = AuthenticationError.passwordMismatch.errorDescription
            isValid = false
        }

        return isValid
    }

    private func message(for error: Error) -> String {
        if let authError = error as? AuthenticationError,
           let description = authError.errorDescription {
            return description
        }
        return error.localizedDescription
    }
}
