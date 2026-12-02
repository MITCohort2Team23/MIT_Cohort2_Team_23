import SwiftUI

struct AuthenticationView: View {
    @Environment(SessionStore.self) private var session
    @State private var viewModel = AuthenticationViewModel()

    var body: some View {
        ZStack {
            AuthScreenBackground()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    AuthLogo()
                        .padding(.top, 6)

                    header

                    AuthSegmentedControl(mode: $viewModel.mode) { mode in
                        viewModel.select(mode)
                    }

                    form

                    if let formError = viewModel.formError {
                        AuthErrorBanner(message: formError)
                            .transition(.opacity)
                    }

                    if let infoMessage = viewModel.infoMessage {
                        AuthNoticeBanner(message: infoMessage)
                            .transition(.opacity)
                    }

                    AuthPrimaryButton(
                        title: viewModel.mode == .signIn ? "SIGN IN" : "CREATE ACCOUNT",
                        isLoading: viewModel.isSubmitting,
                        isEnabled: !viewModel.isSubmitting,
                        action: submit
                    )

                    AuthDivider()

                    HStack(spacing: 10) {
                        ForEach(SocialProvider.allCases) { provider in
                            AuthSocialButton(provider: provider) {
                                continueWith(provider)
                            }
                        }
                    }
                    .disabled(viewModel.isSubmitting)

                    Text("Your profile and favourite driver are saved to your account.")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(F1.muted.opacity(0.8))
                        .frame(maxWidth: .infinity, alignment: .center)
                        .multilineTextAlignment(.center)
                        .padding(.top, 2)
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 28)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .sheet(isPresented: $viewModel.showForgotPassword) {
            ForgotPasswordView(initialEmail: viewModel.email) { email in
                viewModel.showForgotPassword = false
                viewModel.email = email
                if viewModel.mode != .signIn {
                    viewModel.select(.signIn)
                }
                viewModel.clearErrors()
                viewModel.infoMessage = "Password updated. Sign in with your new password."
            }
            .environment(session)
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Eyebrow(text: viewModel.mode == .signIn ? "MEMBERS' PADDOCK" : "JOIN THE GRID")

            Text("WELCOME TO THE GRID")
                .font(.system(size: 30, weight: .black))
                .foregroundStyle(F1.fadeWhite)
                .lineLimit(2)
                .minimumScaleFactor(0.82)

            Text("Your race. Your data. Your experience.")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(F1.muted)
        }
    }

    // MARK: - Form

    private var form: some View {
        VStack(spacing: 14) {
            if viewModel.mode == .signUp {
                AuthTextField(
                    title: "Full name",
                    icon: "person.fill",
                    placeholder: "Your full name",
                    text: $viewModel.fullName,
                    contentType: UITextContentType.name,
                    capitalization: .words,
                    error: viewModel.nameError
                )
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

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
                title: "Password",
                icon: "lock.fill",
                placeholder: viewModel.mode == .signUp ? "At least 8 characters" : "Your password",
                text: $viewModel.password,
                isSecure: true,
                isRevealed: $viewModel.showPassword,
                contentType: viewModel.mode == .signUp ? UITextContentType.newPassword : UITextContentType.password,
                submitLabel: viewModel.mode == .signUp ? .next : .go,
                error: viewModel.passwordError,
                onSubmit: {
                    if viewModel.mode == .signIn { submit() }
                }
            )

            if viewModel.mode == .signUp {
                AuthTextField(
                    title: "Confirm password",
                    icon: "lock.rotation",
                    placeholder: "Repeat your password",
                    text: $viewModel.confirmPassword,
                    isSecure: true,
                    isRevealed: $viewModel.showConfirmPassword,
                    contentType: UITextContentType.newPassword,
                    submitLabel: .go,
                    error: viewModel.confirmPasswordError,
                    onSubmit: submit
                )

                passwordHint
                    .transition(.opacity)
            } else {
                forgotPasswordLink
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: viewModel.mode)
    }

    private var passwordHint: some View {
        HStack(spacing: 5) {
            Image(systemName: "info.circle")
                .font(.system(size: 10, weight: .semibold))
            Text("At least 8 characters, with a letter and a number.")
                .font(.system(size: 10, weight: .medium))
        }
        .foregroundStyle(F1.muted)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var forgotPasswordLink: some View {
        HStack {
            Spacer()
            Button {
                viewModel.showForgotPassword = true
            } label: {
                Text("Forgot Password?")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(F1.red)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Actions

    private func submit() {
        Task {
            await viewModel.submit(using: session)
        }
    }

    private func continueWith(_ provider: SocialProvider) {
        Task {
            await viewModel.continueWith(provider, using: session)
        }
    }
}
