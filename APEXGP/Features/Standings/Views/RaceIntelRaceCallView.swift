//
//  RaceIntelRaceCallView.swift
//  f1
//
//  Stage 7: Race Call — supports ONLY Winner's Pit-Stop Count and
//  Winner's Finishing Tyre Compound. Interactive in Demo Mode (clearly
//  labeled SIMULATED), and reports live verification unavailable in Live Mode.
//

import SwiftUI

struct RaceIntelRaceCallView: View {
    @Bindable var store: RaceIntelStore

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                if store.isDemoMode {
                    demoHeaderCard
                    categoryCard(
                        category: .winnerPitStopCount,
                        selection: Binding(
                            get: { store.draftRaceCall.winnerPitStopCount },
                            set: { store.draftRaceCall.winnerPitStopCount = $0 }
                        )
                    )
                    categoryCard(
                        category: .winnerFinishingTyre,
                        selection: Binding(
                            get: { store.draftRaceCall.winnerFinishingTyre },
                            set: { store.draftRaceCall.winnerFinishingTyre = $0 }
                        )
                    )
                    if store.draftRaceCall.hasAnySelection {
                        Button("Clear Race Call Selections") {
                            store.draftRaceCall = RaceIntelCallSelection()
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(F1.red)
                    }

                    Button {
                        if store.canProceedToReview {
                            store.navigationPath.append(.thesisReview)
                        } else {
                            store.navigationPath.append(.podiumBuilder)
                        }
                    } label: {
                        HStack {
                            Text(store.canProceedToReview ? "Continue to Thesis Review" : "Continue to Podium Builder")
                                .font(.subheadline.weight(.bold))
                            Spacer()
                            Image(systemName: "arrow.right")
                        }
                        .foregroundStyle(.white)
                        .padding(16)
                        .background(F1.red, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                } else {
                    liveUnavailableCard
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 44)
        }
        .contentMargins(.bottom, 24, for: .scrollContent)
        .background(F1.background.ignoresSafeArea())
        .navigationTitle("Race Call")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var demoHeaderCard: some View {
        RaceIntelCard(borderColor: F1.yellow.opacity(0.35)) {
            VStack(alignment: .leading, spacing: 8) {
                RaceIntelStatusPill(text: "DEMO DATA · SIMULATED", icon: "sparkles", tint: F1.yellow)
                Text("Strategy Race Call")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                Text("Select your simulated Race Call for \(store.activeEvent.name). Selections are saved with your Race Thesis and compared against simulated race strategy.")
                    .font(.caption)
                    .foregroundStyle(F1.muted)
            }
        }
    }

    private func categoryCard(category: RaceIntelCallCategory, selection: Binding<String?>) -> some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: category.icon)
                        .foregroundStyle(F1.red)
                    Text(category.rawValue)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                }
                Text(category.subtitle)
                    .font(.caption)
                    .foregroundStyle(F1.muted)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) {
                    ForEach(category.options, id: \.self) { option in
                        let isSelected = selection.wrappedValue == option
                        Button {
                            selection.wrappedValue = isSelected ? nil : option
                        } label: {
                            Text(option)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(
                                    isSelected ? F1.red : F1.surfaceHi,
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .stroke(isSelected ? F1.red : Color.white.opacity(0.08), lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var liveUnavailableCard: some View {
        RaceIntelCard(borderColor: F1.yellow.opacity(0.35)) {
            VStack(alignment: .leading, spacing: 12) {
                RaceIntelStatusPill(text: "LIVE VERIFICATION UNAVAILABLE", icon: "clock", tint: F1.yellow)
                Text("Race Call Unavailable in Live Mode")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                Text("Live verification for Winner's Pit-Stop Count and Winner's Finishing Tyre Compound is currently unavailable. Switch to Demo Mode to test Race Call with simulated data.")
                    .font(.caption)
                    .foregroundStyle(F1.muted)

                Button {
                    Task { await store.setOperatingMode(.demo) }
                } label: {
                    Label("Switch to Demo Mode", systemImage: "sparkles")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(F1.red, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
