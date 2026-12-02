import SwiftUI

/// Password recovery. The local build updates the stored account directly;
/// a production backend should send an expiring, verified reset email instead.
struct ForgotPasswordView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(SessionStore.self) private var session

    let onReset: (String) -> Void

    @State private var viewModel: PasswordResetViewModel

    init(initialEmail: String, onReset: @escaping (String) -> Void) {
        self.onReset = onReset
        _viewModel = State(initialValue: PasswordResetViewModel(initialEmail: initialEmail))
    }

    var body: some View {
        ZStack {
            AuthScreenBackground()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    headerBar

                    if viewModel.didReset {
                        successContent
                    } else {
                        formContent
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
                .padding(.bottom, 30)
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    // MARK: - Header

    private var headerBar: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 5) {
                Eyebrow(text: "ACCOUNT RECOVERY")
                Text("RESET ACCESS")
                    .font(.system(size: 26, weight: .black))
                    .foregroundStyle(F1.fadeWhite)
            }

            Spacer()

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(F1.surfaceHi, in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.12), lineWidth: 1))
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Close")
        }
    }

    // MARK: - Form

    private var formContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Enter your account email and choose a new password.")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(F1.muted)
                .fixedSize(horizontal: false, vertical: true)

            AuthTextField(
                title: "Email address",
                icon: "envelope.fill",
                placeholder: "you@example.com",
                text: $viewModel.email,
                contentType: UITextContentType.emailAddress,
                keyboard: UIKeyboardType.emailAddress,
                error: viewModel.emailError
            )

            AuthTextField(
                title: "New password",
                icon: "lock.fill",
                placeholder: "At least 8 characters",
                text: $viewModel.newPassword,
                isSecure: true,
                isRevealed: $viewModel.showPassword,
                contentType: UITextContentType.newPassword,
                error: viewModel.passwordError
            )

            AuthTextField(
                title: "Confirm new password",
                icon: "lock.rotation",
                placeholder: "Repeat your new password",
                text: $viewModel.confirmPassword,
                isSecure: true,
                isRevealed: $viewModel.showConfirmPassword,
                contentType: UITextContentType.newPassword,
                submitLabel: .go,
                error: viewModel.confirmPasswordError,
                onSubmit: reset
            )

            HStack(spacing: 5) {
                Image(systemName: "info.circle")
                    .font(.system(size: 10, weight: .semibold))
                Text("At least 8 characters, with a letter and a number.")
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(F1.muted)

            if let formError = viewModel.formError {
                AuthErrorBanner(message: formError)
                    .transition(.opacity)
            }

            AuthPrimaryButton(
                title: "UPDATE PASSWORD",
                icon: "checkmark",
                isLoading: viewModel.isWorking,
                isEnabled: !viewModel.isWorking,
                action: reset
            )

            Text("Demo mode: accounts are stored locally in this build. Connect Firebase or Supabase to send a verified reset link by email.")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(F1.muted.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)
        }
    }

    // MARK: - Success

    private var successContent: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .fill(F1.green.opacity(0.12))
                    .frame(width: 74, height: 74)
                Circle()
                    .stroke(F1.green.opacity(0.4), lineWidth: 1)
                    .frame(width: 74, height: 74)
                Image(systemName: "checkmark")
                    .font(.system(size: 28, weight: .black))
                    .foregroundStyle(F1.green)
            }
            .padding(.top, 24)

            VStack(spacing: 7) {
                Text("PASSWORD UPDATED")
                    .font(.system(size: 22, weight: .black))
                    .foregroundStyle(.white)

                Text("You can now sign in to \(viewModel.email) with your new password.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(F1.muted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            AuthPrimaryButton(
                title: "RETURN TO SIGN IN",
                icon: "arrow.right",
                action: { onReset(viewModel.email) }
            )
            .padding(.top, 4)

            Button {
                dismiss()
            } label: {
                Text("CLOSE")
                    .font(.system(size: 11, weight: .black))
                    .tracking(1.2)
                    .foregroundStyle(F1.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Actions

    private func reset() {
        Task {
            await viewModel.reset(using: session)
        }
    }
}
