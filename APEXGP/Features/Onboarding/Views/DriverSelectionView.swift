import SwiftUI

struct DriverSelectionView: View {
    @Environment(SessionStore.self) private var session

    @State private var selectedDriverID: String?
    @State private var isSaving = false
    @State private var errorMessage: String?

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private var selectedDriver: GPDriver? {
        guard let selectedDriverID else { return nil }
        return GPDriver.roster.first { $0.id == selectedDriverID }
    }

    var body: some View {
        ZStack {
            AuthScreenBackground()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    header

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(GPDriver.roster) { driver in
                            driverCard(driver)
                        }
                    }
                    .padding(.top, 2)
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 20)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomBar
        }
        .sensoryFeedback(.selection, trigger: selectedDriverID)
        .onAppear {
            if selectedDriverID == nil {
                selectedDriverID = session.currentUser?.favouriteDriverID
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                HButton(feedback: .impact(weight: .light), action: {
                    session.backToAuthentication()
                }) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(F1.surfaceHi, in: Circle())
                        .overlay(Circle().stroke(.white.opacity(0.12), lineWidth: 1))
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Back to sign in")

                Spacer()

                Text("STEP 1 OF 2")
                    .font(.system(size: 10, weight: .black))
                    .tracking(1.6)
                    .foregroundStyle(F1.red)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(F1.red.opacity(0.14), in: Capsule())
                    .overlay(Capsule().stroke(F1.red.opacity(0.35), lineWidth: 1))
            }

            HStack(spacing: 5) {
                Capsule()
                    .fill(F1.red)
                    .frame(height: 3)
                Capsule()
                    .fill(.white.opacity(0.12))
                    .frame(height: 3)
            }

            VStack(alignment: .leading, spacing: 6) {
                Eyebrow(text: "ONBOARDING · GRID PROFILE")

                Text("WHO'S YOUR DRIVER?")
                    .font(.system(size: 28, weight: .black))
                    .foregroundStyle(F1.fadeWhite)
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)

                Text("Choose your favourite driver and make the grid yours.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(F1.muted)
            }
        }
    }

    // MARK: - Driver card

    private func driverCard(_ driver: GPDriver) -> some View {
        let isSelected = selectedDriverID == driver.id
        let palette = driver.teamPalette

        return Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.82)) {
                selectedDriverID = isSelected ? nil : driver.id
            }
            errorMessage = nil
        } label: {
            ZStack(alignment: .topTrailing) {
                LinearGradient(
                    colors: [palette.backgroundTop, palette.backgroundBottom],
                    startPoint: .topTrailing,
                    endPoint: .bottomLeading
                )

                Text(driver.number)
                    .font(.system(size: 78, weight: .black, design: .rounded))
                    .foregroundStyle(palette.accent.opacity(0.20))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(.leading, 10)
                    .offset(y: -6)

                SafePhoto(asset: driver.asset)
                    .frame(width: 100, height: 142)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .opacity(0.95)

                LinearGradient(
                    colors: [.clear, .black.opacity(0.20), .black.opacity(0.88)],
                    startPoint: .top,
                    endPoint: .bottom
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text("#\(driver.number)")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .foregroundStyle(palette.accent)

                    Text(driver.full)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.72)

                    Text(driver.team)
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.66))
                        .lineLimit(1)
                }
                .padding(11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(maxHeight: .infinity, alignment: .bottom)

                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .black))
                        .foregroundStyle(.white)
                        .frame(width: 24, height: 24)
                        .background(F1.red, in: Circle())
                        .overlay(Circle().stroke(.white.opacity(0.45), lineWidth: 1))
                        .shadow(color: F1.red.opacity(0.5), radius: 6)
                        .padding(9)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .frame(height: 184)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(
                        isSelected ? F1.red : Color.white.opacity(0.10),
                        lineWidth: isSelected ? 2 : 1
                    )
            }
            .shadow(color: isSelected ? F1.red.opacity(0.38) : .clear, radius: 12, y: 5)
            .scaleEffect(isSelected ? 1.015 : 1)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("\(driver.full), \(driver.team), number \(driver.number)")
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
    }

    // MARK: - Bottom action area

    private var bottomBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 6) {
                Text("YOUR PICK:")
                    .font(.system(size: 10, weight: .black))
                    .tracking(1.4)
                    .foregroundStyle(F1.muted)

                Text(selectedDriver?.full.uppercased() ?? "NONE SELECTED")
                    .font(.system(size: 12, weight: .black))
                    .foregroundStyle(selectedDriver == nil ? F1.muted : .white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                Spacer(minLength: 8)

                if let selectedDriver = selectedDriver {
                    Circle()
                        .fill(selectedDriver.teamPalette.accent)
                        .frame(width: 7, height: 7)
                }
            }

            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.circle.fill")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(F1.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }

            AuthPrimaryButton(
                title: isSaving ? "SAVING..." : "CONTINUE",
                isLoading: isSaving,
                isEnabled: selectedDriver != nil && !isSaving,
                action: saveAndContinue
            )

            Button {
                chooseLater()
            } label: {
                Text("I'LL CHOOSE LATER")
                    .font(.system(size: 11, weight: .black))
                    .tracking(1.1)
                    .foregroundStyle(F1.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isSaving)
        }
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 4)
        .background(.ultraThinMaterial)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(.white.opacity(0.08))
                .frame(height: 1)
        }
    }

    // MARK: - Actions

    private func saveAndContinue() {
        guard !isSaving, let driverID = selectedDriverID else { return }

        errorMessage = nil
        isSaving = true

        Task {
            await Task.yield()
            defer { isSaving = false }

            do {
                try session.completeOnboarding(favouriteDriverID: driverID)
            } catch {
                errorMessage = message(for: error)
            }
        }
    }

    private func chooseLater() {
        guard !isSaving else { return }

        errorMessage = nil
        isSaving = true

        Task {
            await Task.yield()
            defer { isSaving = false }

            do {
                try session.completeOnboarding(favouriteDriverID: nil)
            } catch {
                errorMessage = message(for: error)
            }
        }
    }

    private func message(for error: Error) -> String {
        if let authError = error as? AuthenticationError,
           let description = authError.errorDescription {
            return description
        }
        return error.localizedDescription
    }
}
