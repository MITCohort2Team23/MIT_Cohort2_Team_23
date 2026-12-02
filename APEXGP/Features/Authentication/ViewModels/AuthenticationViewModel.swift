import SwiftUI

/// Form state and validation for the combined Sign In / Sign Up screen.
@Observable
final class AuthenticationViewModel {
    enum Mode: String, CaseIterable, Identifiable {
        case signIn = "SIGN IN"
        case signUp = "SIGN UP"

        var id: String { rawValue }
    }

    var mode: Mode = .signIn

    var fullName = ""
    var email = ""
    var password = ""
    var confirmPassword = ""

    var showPassword = false
    var showConfirmPassword = false

    var nameError: String?
    var emailError: String?
    var passwordError: String?
    var confirmPasswordError: String?
    var formError: String?
    var infoMessage: String?

    var isSubmitting = false
    var showForgotPassword = false

    // MARK: - Mode

    func select(_ newMode: Mode) {
        guard !isSubmitting, newMode != mode else { return }
        mode = newMode
        clearErrors()
        infoMessage = nil
        password = ""
        confirmPassword = ""
        showPassword = false
        showConfirmPassword = false
    }

    func clearErrors() {
        nameError = nil
        emailError = nil
        passwordError = nil
        confirmPasswordError = nil
        formError = nil
    }

    // MARK: - Submission

    func submit(using session: SessionStore) async {
        guard !isSubmitting else { return }

        clearErrors()
        infoMessage = nil
        guard validate() else { return }

        isSubmitting = true
        await Task.yield()
        try? await Task.sleep(for: .milliseconds(150))
        defer { isSubmitting = false }

        do {
            switch mode {
            case .signIn:
                try session.signIn(email: email, password: password)
            case .signUp:
                try session.signUp(fullName: fullName, email: email, password: password)
            }
            password = ""
            confirmPassword = ""
        } catch {
            formError = message(for: error)
        }
    }

    func continueWith(_ provider: SocialProvider, using session: SessionStore) async {
        guard !isSubmitting else { return }

        clearErrors()
        infoMessage = nil
        isSubmitting = true
        await Task.yield()
        try? await Task.sleep(for: .milliseconds(150))
        defer { isSubmitting = false }

        do {
            try session.signIn(with: provider)
        } catch {
            formError = message(for: error)
        }
    }

    // MARK: - Validation

    @discardableResult
    private func validate() -> Bool {
        var isValid = true

        if mode == .signUp {
            if fullName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                nameError = AuthenticationError.invalidName.errorDescription
                isValid = false
            }
        }

        if email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            emailError = "Enter your email address."
            isValid = false
        } else if !AuthenticationValidation.isValidEmail(email) {
            emailError = AuthenticationError.invalidEmail.errorDescription
            isValid = false
        }

        if password.isEmpty {
            passwordError = "Enter your password."
            isValid = false
        } else if mode == .signUp && !AuthenticationValidation.meetsPasswordRequirements(password) {
            passwordError = AuthenticationError.weakPassword.errorDescription
            isValid = false
        }

        if mode == .signUp {
            if confirmPassword.isEmpty {
                confirmPasswordError = "Confirm your password."
                isValid = false
            } else if confirmPassword != password {
                confirmPasswordError = AuthenticationError.passwordMismatch.errorDescription
                isValid = false
            }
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
