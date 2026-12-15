//
//  RaceIntelPodiumBuilderView.swift
//  f1
//
//  Stage 3: Podium Forecast Builder with visual 3-step Podium Stage,
//  Pit Wall Driver Selector sheet, duplicate prevention, change/clear,
//  and explicit Continue action.
//

import SwiftUI

struct RaceIntelPodiumBuilderView: View {
    @Bindable var store: RaceIntelStore
    @State private var sheetSlot: PodiumSlot?

    private var isSelectionDisabled: Bool {
        store.isCurrentEventLocked || store.entryList.isEmpty || store.isLoadingEntryList
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                eventHeaderCard
                if store.isLoadingEntryList && store.entryList.isEmpty {
                    loadingEntryListCard
                } else if store.entryList.isEmpty {
                    unavailableEntryListCard
                } else {
                    podiumStagePreview
                    podiumSlotsSection
                    entryListStatusRow
                    continueButton
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 44)
        }
        .contentMargins(.bottom, 24, for: .scrollContent)
        .background(F1.background.ignoresSafeArea())
        .navigationTitle("Podium Forecast")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $sheetSlot) { slot in
            RaceIntelDriverSheet(store: store, slot: slot)
        }
        .task {
            if store.entryList.isEmpty {
                await store.refreshEntryList()
            }
        }
    }

    private var eventHeaderCard: some View {
        RaceIntelCard {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.activeEvent.isDemoEvent
                         ? "DEMO SESSION · PODIUM FORECAST"
                         : "ROUND \(store.activeEvent.round) · PODIUM FORECAST")
                        .font(.caption2.weight(.bold))
                        .tracking(1.3)
                        .foregroundStyle(F1.red)
                    Text("\(store.activeEvent.flag) \(store.activeEvent.name)")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                    Text("Tap any podium pedestal or slot card to open the Pit Wall Driver Selector.")
                        .font(.caption)
                        .foregroundStyle(F1.muted)
                }
                Spacer()
                RaceIntelStatusPill(
                    text: "\(store.pickedCount)/3",
                    icon: "list.number",
                    tint: store.canProceedToReview ? F1.green : F1.muted
                )
            }
        }
    }

    // MARK: - Visual 3-Position Podium Stage (P2 - P1 - P3)

    private var podiumStagePreview: some View {
        RaceIntelCard {
            HStack(alignment: .bottom, spacing: 10) {
                pedestalView(slot: .p2, height: 84)
                pedestalView(slot: .p1, height: 108)
                pedestalView(slot: .p3, height: 70)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func pedestalView(slot: PodiumSlot, height: CGFloat) -> some View {
        let driver = store.driver(for: slot)
        return Button {
            sheetSlot = slot
        } label: {
            VStack(spacing: 6) {
                Text(driver?.id ?? "—")
                    .font(.headline.weight(.black).monospaced())
                    .foregroundStyle(driver != nil ? .white : F1.muted)
                Text(driver?.team ?? "Select")
                    .font(.caption2)
                    .foregroundStyle(F1.muted)
                    .lineLimit(1)

                VStack {
                    Text(slot.label)
                        .font(.caption.weight(.black).monospaced())
                        .foregroundStyle(.white)
                }
                .frame(maxWidth: .infinity)
                .frame(height: height)
                .background(
                    (driver?.color ?? F1.surfaceHi).opacity(driver != nil ? 0.25 : 0.8),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(driver?.color ?? Color.white.opacity(0.08), lineWidth: 1.5)
                )
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .disabled(isSelectionDisabled)
    }

    private var loadingEntryListCard: some View {
        RaceIntelCard {
            HStack(spacing: 12) {
                ProgressView()
                VStack(alignment: .leading, spacing: 2) {
                    Text("Loading Event Entry List")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Text("Checking drivers for \(store.activeEvent.name)…")
                        .font(.caption)
                        .foregroundStyle(F1.muted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var unavailableEntryListCard: some View {
        RaceIntelCard(borderColor: F1.yellow.opacity(0.35)) {
            VStack(alignment: .leading, spacing: 12) {
                RaceIntelStatusPill(text: "LIVE ENTRY LIST UNAVAILABLE", icon: "person.3.slash", tint: F1.yellow)
                Text("Live Verification Currently Unavailable")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                Text(store.entryListError ?? "Live entry list is not yet published for \(store.activeEvent.name).")
                    .font(.caption)
                    .foregroundStyle(F1.muted)
                HStack(spacing: 10) {
                    Button {
                        Task { await store.refreshEntryList() }
                    } label: {
                        Label("Retry", systemImage: "arrow.clockwise")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(F1.surfaceHi, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Button {
                        Task { await store.setOperatingMode(.demo) }
                    } label: {
                        Label("Use Demo Mode", systemImage: "sparkles")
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

    private var podiumSlotsSection: some View {
        VStack(spacing: 12) {
            ForEach(PodiumSlot.allCases) { slot in
                let selected = store.driver(for: slot)
                RaceIntelCard(borderColor: selected != nil ? selected!.color.opacity(0.45) : Color.white.opacity(0.08)) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text(slot.label)
                                .font(.caption.weight(.black).monospaced())
                                .foregroundStyle(.white)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(F1.surfaceHi, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            Text(slot.title)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.white)
                            Spacer()
                            if selected != nil {
                                Button("Clear") {
                                    store.clearSlot(slot)
                                }
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(F1.muted)
                                .buttonStyle(.plain)
                                .disabled(isSelectionDisabled)
                            }
                        }

                        if let selected {
                            RaceIntelDriverBadge(driver: selected)
                        } else {
                            Text("No driver selected")
                                .font(.subheadline)
                                .foregroundStyle(F1.muted)
                        }

                        Button {
                            sheetSlot = slot
                        } label: {
                            HStack {
                                Image(systemName: selected == nil ? "plus.circle.fill" : "arrow.triangle.2.circlepath")
                                Text(selected == nil ? "Select \(slot.label) on Pit Wall" : "Change \(slot.label) Driver")
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(F1.surfaceHi, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .disabled(isSelectionDisabled)
                    }
                }
            }
        }
    }

    private var entryListStatusRow: some View {
        HStack(spacing: 8) {
            Image(systemName: store.entryListSource == .openF1 ? "checkmark.shield" : "sparkles")
                .font(.caption)
                .foregroundStyle(store.entryListSource == .openF1 ? F1.green : F1.yellow)
            Text("Entry list: \(store.entryList.count) drivers · \(store.entryListSource.rawValue)")
                .font(.caption)
                .foregroundStyle(F1.muted)
        }
    }

    private var continueButton: some View {
        Button {
            store.navigationPath.append(.thesisReview)
        } label: {
            HStack {
                Text("Continue to Confidence & Review")
                    .font(.subheadline.weight(.bold))
                Spacer()
                Image(systemName: "arrow.right")
                    .font(.subheadline.weight(.bold))
            }
            .foregroundStyle(.white)
            .padding(16)
            .background(
                store.canProceedToReview ? F1.red : F1.surfaceHi,
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .disabled(!store.canProceedToReview)
    }
}
