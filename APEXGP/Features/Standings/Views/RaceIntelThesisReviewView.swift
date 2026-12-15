//
//  RaceIntelThesisReviewView.swift
//  f1
//
//  Stage 4: Five-level Confidence Record, optional Race Call summary,
//  complete Thesis review, submission confirmation after persistence,
//  failure/retry handling, and deadline locking.
//

import SwiftUI

struct RaceIntelThesisReviewView: View {
    @Bindable var store: RaceIntelStore
    @State private var showSubmitConfirmation = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                if store.isCurrentEventLocked, let locked = store.currentThesis {
                    lockedBanner(locked)
                    podiumSummaryCard(
                        p1: store.driverInfo(for: locked.p1DriverId),
                        p2: store.driverInfo(for: locked.p2DriverId),
                        p3: store.driverInfo(for: locked.p3DriverId)
                    )
                    lockedConfidenceCard(locked.confidence)
                    if let call = locked.raceCall, call.hasAnySelection {
                        raceCallSummaryCard(call)
                    }
                    if !locked.notes.isEmpty {
                        notesReadOnlyCard(locked.notes)
                    }
                    analysisButton(for: locked.raceId)
                } else {
                    if let confirmedAt = store.submissionConfirmedAt {
                        submissionConfirmedBanner(confirmedAt)
                    }
                    if let p1 = store.draftP1, let p2 = store.draftP2, let p3 = store.draftP3 {
                        podiumSummaryCard(p1: p1, p2: p2, p3: p3)
                    }
                    confidenceSelectorCard
                    if store.isDemoMode {
                        raceCallPreviewCard
                    }
                    notesEditorCard
                    if let error = store.submissionError {
                        errorBanner(error)
                    }
                    submitButton
                    if store.currentThesis != nil {
                        analysisButton(for: store.activeEvent.id)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 44)
        }
        .contentMargins(.bottom, 24, for: .scrollContent)
        .background(F1.background.ignoresSafeArea())
        .navigationTitle(store.isCurrentEventLocked ? "Locked Thesis" : "Review & Confidence")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            store.currentThesis == nil
                ? "Submit Race Thesis for \(store.activeEvent.name)?"
                : "Update Race Thesis for \(store.activeEvent.name)?",
            isPresented: $showSubmitConfirmation,
            titleVisibility: .visible
        ) {
            Button(store.currentThesis == nil ? "Submit Thesis" : "Update Thesis") {
                _ = store.submitThesis()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your forecast and Confidence Record will be saved locally and remain editable until the deadline.")
        }
    }

    // MARK: - Banners

    private func lockedBanner(_ thesis: RaceIntelThesis) -> some View {
        RaceIntelCard(borderColor: F1.green.opacity(0.35)) {
            HStack(spacing: 12) {
                Image(systemName: "lock.shield.fill")
                    .font(.title2)
                    .foregroundStyle(F1.green)
                VStack(alignment: .leading, spacing: 3) {
                    Text("THESIS LOCKED")
                        .font(.caption.weight(.bold))
                        .tracking(1.2)
                        .foregroundStyle(F1.green)
                    Text("Submitted \((thesis.lockedAt ?? thesis.submittedAt).formatted(date: .abbreviated, time: .shortened))")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                    Text("\(store.activeEvent.flag) \(store.activeEvent.name)")
                        .font(.caption)
                        .foregroundStyle(F1.muted)
                }
                Spacer()
            }
        }
    }

    private func submissionConfirmedBanner(_ date: Date) -> some View {
        RaceIntelCard(borderColor: F1.green.opacity(0.35)) {
            HStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(F1.green)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Thesis Saved")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                    Text("Persisted at \(date.formatted(date: .omitted, time: .shortened)). Editable until deadline.")
                        .font(.caption)
                        .foregroundStyle(F1.muted)
                }
                Spacer()
            }
        }
    }

    // MARK: - Podium Summary

    private func podiumSummaryCard(
        p1: RaceIntelEntryDriver,
        p2: RaceIntelEntryDriver,
        p3: RaceIntelEntryDriver
    ) -> some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 12) {
                RaceIntelSectionHeader(eyebrow: "PODIUM FORECAST", title: "P1 · P2 · P3")
                RaceIntelDriverBadge(driver: p1, slotLabel: "P1")
                RaceIntelDriverBadge(driver: p2, slotLabel: "P2")
                RaceIntelDriverBadge(driver: p3, slotLabel: "P3")
            }
        }
    }

    // MARK: - Confidence Selector (5 Levels)

    private var confidenceSelectorCard: some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 14) {
                RaceIntelSectionHeader(eyebrow: "CALIBRATION", title: "Confidence Record")

                RaceIntelConfidenceBar(level: store.draftConfidence)

                Text("Confidence is recorded for Prediction DNA calibration only and never alters prediction points or Race IQ.")
                    .font(.caption)
                    .foregroundStyle(F1.muted)

                VStack(spacing: 8) {
                    ForEach(RaceIntelConfidenceLevel.allCases) { level in
                        let selected = store.draftConfidence == level
                        Button {
                            store.draftConfidence = level
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: level.icon)
                                    .font(.subheadline)
                                    .foregroundStyle(selected ? F1.red : F1.muted)
                                    .frame(width: 24)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(level.shortLabel)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(.white)
                                    Text(level.description)
                                        .font(.caption)
                                        .foregroundStyle(F1.muted)
                                        .multilineTextAlignment(.leading)
                                }
                                Spacer()
                                if selected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(F1.red)
                                }
                            }
                            .padding(12)
                            .background(
                                selected ? F1.surfaceHi : F1.background.opacity(0.5),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(selected ? F1.red.opacity(0.6) : Color.white.opacity(0.06), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func lockedConfidenceCard(_ level: RaceIntelConfidenceLevel) -> some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 10) {
                RaceIntelSectionHeader(eyebrow: "CONFIDENCE RECORD", title: level.shortLabel)
                RaceIntelConfidenceBar(level: level)
                Text(level.description)
                    .font(.caption)
                    .foregroundStyle(F1.muted)
            }
        }
    }

    // MARK: - Race Call (Demo Mode)

    private var raceCallPreviewCard: some View {
        RaceIntelCard {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("RACE CALL (DEMO)")
                        .font(.caption2.weight(.bold))
                        .tracking(1.2)
                        .foregroundStyle(F1.yellow)
                    if store.draftRaceCall.hasAnySelection {
                        let parts = [
                            store.draftRaceCall.winnerPitStopCount,
                            store.draftRaceCall.winnerFinishingTyre
                        ].compactMap { $0 }
                        Text(parts.joined(separator: " · "))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                    } else {
                        Text("Optional pit-stop & tyre call not set")
                            .font(.caption)
                            .foregroundStyle(F1.muted)
                    }
                }
                Spacer()
                Button("Configure") {
                    store.navigationPath.append(.raceCall)
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(F1.red)
                .buttonStyle(.plain)
            }
        }
    }

    private func raceCallSummaryCard(_ call: RaceIntelCallSelection) -> some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 6) {
                Text("RACE CALL")
                    .font(.caption2.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(F1.muted)
                if let stops = call.winnerPitStopCount {
                    Text("Winner's Pit Stops: \(stops)")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                }
                if let tyre = call.winnerFinishingTyre {
                    Text("Winner's Finishing Tyre: \(tyre)")
                        .font(.subheadline)
                        .foregroundStyle(.white)
                }
            }
        }
    }

    // MARK: - Notes

    private var notesEditorCard: some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("THESIS NOTES (OPTIONAL)")
                    .font(.caption2.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(F1.muted)
                TextField(
                    "Track conditions, tyre strategy, or qualifying pace rationale…",
                    text: $store.draftNotes,
                    axis: .vertical
                )
                .lineLimit(2...4)
                .font(.subheadline)
                .foregroundStyle(.white)
                .tint(F1.red)
            }
        }
    }

    private func notesReadOnlyCard(_ notes: String) -> some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 6) {
                Text("THESIS NOTES")
                    .font(.caption2.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(F1.muted)
                Text(notes)
                    .font(.subheadline)
                    .foregroundStyle(.white)
            }
        }
    }

    // MARK: - Error & Actions

    private func errorBanner(_ message: String) -> some View {
        RaceIntelCard(borderColor: F1.red.opacity(0.5)) {
            HStack(spacing: 10) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(F1.red)
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.white)
                Spacer()
                Button("Retry") {
                    _ = store.submitThesis()
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(F1.red)
            }
        }
    }

    private var submitButton: some View {
        Button {
            showSubmitConfirmation = true
        } label: {
            HStack {
                if store.isSubmitting {
                    ProgressView()
                        .tint(.white)
                } else {
                    Text(store.isDeadlinePassed
                         ? "Deadline Passed"
                         : (store.currentThesis == nil ? "Submit Race Thesis" : "Update Race Thesis"))
                        .font(.subheadline.weight(.bold))
                }
                Spacer()
                Image(systemName: store.isDeadlinePassed ? "lock.fill" : "checkmark.shield.fill")
            }
            .foregroundStyle(.white)
            .padding(16)
            .background(
                store.canProceedToReview && !store.isDeadlinePassed ? F1.red : F1.surfaceHi,
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .disabled(!store.canProceedToReview || store.isDeadlinePassed || store.isSubmitting)
    }

    private func analysisButton(for raceId: String) -> some View {
        Button {
            store.navigationPath.append(.analysis(raceId: raceId))
        } label: {
            HStack {
                Text("Open Race Analysis")
                    .font(.subheadline.weight(.bold))
                Spacer()
                Image(systemName: "arrow.right")
            }
            .foregroundStyle(.white)
            .padding(16)
            .background(F1.surfaceHi, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
