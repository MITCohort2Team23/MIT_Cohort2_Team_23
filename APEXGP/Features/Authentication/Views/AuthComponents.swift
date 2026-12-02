import SwiftUI
import UIKit

// MARK: - Background

/// Existing app backdrop plus a faint circuit outline for F1 character.
struct AuthScreenBackground: View {
    var body: some View {
        ZStack {
            Backdrop()

            CircuitShape(pts: GPCircuit.named("MON").pts)
                .stroke(
                    F1.red.opacity(0.10),
                    style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round)
                )
                .frame(width: 310, height: 220)
                .rotationEffect(.degrees(-10))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .offset(x: 100, y: 26)
                .allowsHitTesting(false)

            CircuitShape(pts: GPCircuit.named("SGP").pts)
                .stroke(
                    F1.purple.opacity(0.07),
                    style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round)
                )
                .frame(width: 250, height: 190)
                .rotationEffect(.degrees(18))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .offset(x: -110, y: -30)
                .allowsHitTesting(false)
        }
    }
}

// MARK: - Branding

struct AuthLogo: View {
    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(F1.redGradient)
                Image(systemName: "flag.checkered")
                    .font(.system(size: 18, weight: .black))
                    .foregroundStyle(.white)
            }
            .frame(width: 42, height: 42)
            .shadow(color: F1.red.opacity(0.45), radius: 10, y: 4)

            VStack(alignment: .leading, spacing: 1) {
                Text("APEX GP")
                    .font(.system(size: 16, weight: .black))
                    .tracking(2.4)
                    .foregroundStyle(.white)
                Text("RACE COMPANION")
                    .font(.system(size: 8, weight: .bold))
                    .tracking(1.8)
                    .foregroundStyle(F1.muted)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("APEX GP Race Companion")
    }
}

// MARK: - Segmented control

struct AuthSegmentedControl: View {
    @Binding var mode: AuthenticationViewModel.Mode
    let onSelect: (AuthenticationViewModel.Mode) -> Void

    var body: some View {
        HStack(spacing: 6) {
            ForEach(AuthenticationViewModel.Mode.allCases) { item in
                let selected = mode == item

                Button {
                    withAnimation(.easeOut(duration: 0.2)) {
                        onSelect(item)
                    }
                } label: {
                    Text(item.rawValue)
                        .font(.system(size: 12, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(selected ? .white : F1.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(selected ? F1.surfaceHi : Color.clear)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .stroke(selected ? .white.opacity(0.14) : Color.clear, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(F1.surface, in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(.white.opacity(0.10), lineWidth: 1)
        )
    }
}

// MARK: - Text field

struct AuthTextField: View {
    let title: String
    let icon: String
    let placeholder: String
    @Binding var text: String

    var isSecure = false
    var isRevealed: Binding<Bool>? = nil
    var contentType: UITextContentType? = nil
    var keyboard: UIKeyboardType = .default
    var capitalization: TextInputAutocapitalization = .never
    var submitLabel: SubmitLabel = .next
    var error: String? = nil
    var onSubmit: () -> Void = {}

    private var isShowingPlainText: Bool {
        isRevealed?.wrappedValue ?? false
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(F1.muted)

            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(error == nil ? F1.muted : F1.red)
                    .frame(width: 18)

                Group {
                    if isSecure && !isShowingPlainText {
                        SecureField(
                            "",
                            text: $text,
                            prompt: Text(placeholder).foregroundStyle(F1.muted.opacity(0.9))
                        )
                        .textContentType(contentType)
                    } else {
                        TextField(
                            "",
                            text: $text,
                            prompt: Text(placeholder).foregroundStyle(F1.muted.opacity(0.9))
                        )
                        .textContentType(contentType)
                    }
                }
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white)
                .tint(F1.red)
                .textInputAutocapitalization(capitalization)
                .keyboardType(keyboard)
                .autocorrectionDisabled()
                .submitLabel(submitLabel)
                .onSubmit(onSubmit)

                if isSecure, let isRevealed {
                    Button {
                        isRevealed.wrappedValue.toggle()
                    } label: {
                        Image(systemName: isShowingPlainText ? "eye.slash.fill" : "eye.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(F1.muted)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(isShowingPlainText ? "Hide password" : "Show password")
                }
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 12)
            .background(F1.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(
                        error == nil ? Color.white.opacity(0.09) : F1.red.opacity(0.72),
                        lineWidth: error == nil ? 1 : 1.2
                    )
            )

            if let error {
                Label(error, systemImage: "exclamationmark.circle.fill")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(F1.red)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.18), value: error)
    }
}

// MARK: - Banners

struct AuthErrorBanner: View {
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(F1.red)
                .padding(.top, 1)

            Text(message)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(F1.red.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(F1.red.opacity(0.35), lineWidth: 1)
        )
    }
}

struct AuthNoticeBanner: View {
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(F1.green)
                .padding(.top, 1)

            Text(message)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(F1.green.opacity(0.08), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(F1.green.opacity(0.28), lineWidth: 1)
        )
    }
}

// MARK: - Buttons

struct AuthPrimaryButton: View {
    let title: String
    var icon: String? = "arrow.right"
    var isLoading = false
    var isEnabled = true
    let action: () -> Void

    private var isActive: Bool { isEnabled && !isLoading }

    var body: some View {
        HButton(feedback: .impact(weight: .medium), action: {
            if isActive { action() }
        }) {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .tint(.white)
                }

                Text(title)
                    .font(.system(size: 14, weight: .bold))
                    .tracking(0.4)

                if !isLoading, let icon {
                    Image(systemName: icon)
                        .font(.system(size: 12, weight: .bold))
                }
            }
            .foregroundStyle(isActive ? .white : F1.muted)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background {
                if isActive {
                    Capsule()
                        .fill(F1.redGradient)
                        .shadow(color: F1.red.opacity(0.5), radius: 12, y: 4)
                } else {
                    Capsule().fill(F1.surfaceHi)
                }
            }
        }
        .buttonStyle(PressStyle())
        .disabled(!isActive)
        .animation(.easeOut(duration: 0.18), value: isActive)
    }
}

struct AuthSocialButton: View {
    let provider: SocialProvider
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 7) {
                if provider == .apple {
                    Image(systemName: "apple.logo")
                        .font(.system(size: 14, weight: .semibold))
                } else {
                    Text("G")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                }

                Text(provider.rawValue)
                    .font(.system(size: 13, weight: .semibold))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(F1.surface, in: Capsule())
            .overlay(Capsule().stroke(.white.opacity(0.12), lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Continue with \(provider.rawValue)")
    }
}

// MARK: - Divider

struct AuthDivider: View {
    var body: some View {
        HStack(spacing: 10) {
            Rectangle()
                .fill(.white.opacity(0.10))
                .frame(height: 1)

            Text("OR CONTINUE WITH")
                .font(.system(size: 9, weight: .black))
                .tracking(1.4)
                .foregroundStyle(F1.muted)
                .fixedSize()

            Rectangle()
                .fill(.white.opacity(0.10))
                .frame(height: 1)
        }
    }
}
