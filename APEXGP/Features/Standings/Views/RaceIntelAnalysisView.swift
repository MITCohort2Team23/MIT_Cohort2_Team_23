//
//  RaceIntelAnalysisView.swift
//  f1
//
//  Stage 5: Post-race analysis comparing predicted vs classification positions,
//  itemised scoring (P1=10, P2=8, P3=6, partial=3), simulated Race Call
//  comparison, confidence record, and honest provenance.
//

import SwiftUI

struct RaceIntelAnalysisView: View {
    @Bindable var store: RaceIntelStore
    let raceId: String

    private var thesis: RaceIntelThesis? {
        store.thesis(for: raceId)
    }

    private var breakdown: RaceIntelScoreBreakdown? {
        store.breakdown(for: raceId)
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                if let breakdown, let thesis {
                    scoreHeaderCard(breakdown)
                    comparisonCard(breakdown)
                    itemisedScoringCard(breakdown)
                    if let call = thesis.raceCall, call.hasAnySelection {
                        raceCallComparisonCard(call, breakdown: breakdown)
                    }
                    confidenceRecordCard(thesis)
                    provenanceCard(breakdown)
                } else if let thesis {
                    awaitingResultsCard(thesis)
                    lockedForecastCard(thesis)
                } else {
                    ContentUnavailableView(
                        "No Thesis Recorded",
                        systemImage: "doc.text",
                        description: Text("No Race Thesis was submitted for this Grand Prix.")
                    )
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 44)
        }
        .contentMargins(.bottom, 24, for: .scrollContent)
        .background(F1.background.ignoresSafeArea())
        .navigationTitle("Race Analysis")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func scoreHeaderCard(_ breakdown: RaceIntelScoreBreakdown) -> some View {
        RaceIntelCard(borderColor: breakdown.isVerifiedOfficial ? F1.red.opacity(0.35) : F1.yellow.opacity(0.35)) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(breakdown.isVerifiedOfficial ? "OFFICIAL RACE ANALYSIS" : "SIMULATED RACE ANALYSIS")
                        .font(.caption2.weight(.bold))
                        .tracking(1.4)
                        .foregroundStyle(breakdown.isVerifiedOfficial ? F1.red : F1.yellow)
                    Spacer()
                    if !breakdown.isVerifiedOfficial {
                        RaceIntelStatusPill(text: "SIMULATED", icon: "sparkles", tint: F1.yellow)
                    }
                }
                Text(breakdown.raceName)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                Text(breakdown.circuitPlace)
                    .font(.caption)
                    .foregroundStyle(F1.muted)

                Divider().overlay(Color.white.opacity(0.08))

                HStack(spacing: 12) {
                    RaceIntelMetricTile(
                        label: breakdown.isVerifiedOfficial ? "Official Score" : "Simulated Score",
                        value: "\(breakdown.totalPoints) pts",
                        detail: "\(breakdown.exactHitCount) exact · \(breakdown.podiumHitCount)/3 podium",
                        accent: .white
                    )
                    RaceIntelMetricTile(
                        label: "Accuracy",
                        value: String(format: "%.0f%%", breakdown.accuracyPercent),
                        detail: breakdown.confidence.shortLabel,
                        accent: F1.green
                    )
                }
            }
        }
    }

    private func comparisonCard(_ breakdown: RaceIntelScoreBreakdown) -> some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 14) {
                RaceIntelSectionHeader(
                    eyebrow: breakdown.isVerifiedOfficial ? "OFFICIAL CLASSIFICATION" : "SIMULATED CLASSIFICATION",
                    title: "Predicted vs Result"
                )

                ForEach(breakdown.rows) { row in
                    HStack(spacing: 12) {
                        Text(row.slot.label)
                            .font(.caption.weight(.black).monospaced())
                            .foregroundStyle(.white)
                            .frame(width: 28, height: 28)
                            .background(F1.surfaceHi, in: RoundedRectangle(cornerRadius: 7, style: .continuous))

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Predicted: \(row.predictedDriver.fullName)")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                            Text("\(breakdown.isVerifiedOfficial ? "Official" : "Simulated"): \(row.actualDriver?.fullName ?? "Unavailable")")
                                .font(.caption)
                                .foregroundStyle(F1.muted)
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: 2) {
                            HStack(spacing: 4) {
                                Image(systemName: row.outcome.icon)
                                Text(row.outcome.label)
                            }
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(row.outcome.color)

                            Text(row.outcome.badgeText)
                                .font(.caption.weight(.bold).monospacedDigit())
                                .foregroundStyle(.white)
                        }
                    }
                    .padding(10)
                    .background(F1.surfaceHi.opacity(0.6), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
    }

    private func itemisedScoringCard(_ breakdown: RaceIntelScoreBreakdown) -> some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 10) {
                RaceIntelSectionHeader(eyebrow: "BREAKDOWN", title: "Itemised Scoring")

                ForEach(breakdown.rows) { row in
                    scoreLine("\(row.slot.label) · \(row.predictedDriver.id) (\(row.outcome.label))", points: row.outcome.points)
                }

                Divider().overlay(Color.white.opacity(0.08))

                HStack {
                    Text(breakdown.isVerifiedOfficial ? "Total Official Points" : "Simulated Points (Preview)")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                    Spacer()
                    Text("\(breakdown.totalPoints) pts")
                        .font(.subheadline.weight(.black).monospacedDigit())
                        .foregroundStyle(F1.red)
                }
            }
        }
    }

    private func raceCallComparisonCard(_ call: RaceIntelCallSelection, breakdown: RaceIntelScoreBreakdown) -> some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 10) {
                RaceIntelSectionHeader(eyebrow: "RACE CALL (SIMULATED)", title: "Strategy Read")

                if let stops = call.winnerPitStopCount {
                    let simStops = breakdown.simulatedWinnerPitStops ?? "Unavailable"
                    let match = stops == simStops
                    HStack {
                        Text("Winner's Pit Stops: \(stops)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                        Spacer()
                        Text("Simulated: \(simStops)")
                            .font(.caption)
                            .foregroundStyle(match ? F1.green : F1.muted)
                    }
                }
                if let tyre = call.winnerFinishingTyre {
                    let simTyre = breakdown.simulatedWinnerTyre ?? "Unavailable"
                    let match = tyre == simTyre
                    HStack {
                        Text("Finishing Tyre: \(tyre)")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                        Spacer()
                        Text("Simulated: \(simTyre)")
                            .font(.caption)
                            .foregroundStyle(match ? F1.green : F1.muted)
                    }
                }
            }
        }
    }

    private func scoreLine(_ title: String, points: Int) -> some View {
        HStack {
            Text(title)
                .font(.caption)
                .foregroundStyle(F1.muted)
            Spacer()
            Text("+\(points)")
                .font(.caption.weight(.bold).monospacedDigit())
                .foregroundStyle(points > 0 ? F1.green : F1.muted)
        }
    }

    private func confidenceRecordCard(_ thesis: RaceIntelThesis) -> some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 8) {
                RaceIntelSectionHeader(eyebrow: "CONFIDENCE RECORD", title: thesis.confidence.shortLabel)
                RaceIntelConfidenceBar(level: thesis.confidence)
                if !thesis.notes.isEmpty {
                    Text(thesis.notes)
                        .font(.caption)
                        .foregroundStyle(F1.muted)
                }
            }
        }
    }

    private func provenanceCard(_ breakdown: RaceIntelScoreBreakdown) -> some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 6) {
                Text("VERIFICATION & SOURCE")
                    .font(.caption2.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(F1.muted)
                Text("Source: \(breakdown.officialSource)")
                    .font(.caption)
                    .foregroundStyle(.white)
                if let finalizedAt = breakdown.finalizedAt {
                    Text("Finalized: \(finalizedAt.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(F1.muted)
                } else {
                    Text("Simulated results never award verified production Race IQ.")
                        .font(.caption)
                        .foregroundStyle(F1.muted)
                }
            }
        }
    }

    private func awaitingResultsCard(_ thesis: RaceIntelThesis) -> some View {
        RaceIntelCard(borderColor: F1.yellow.opacity(0.35)) {
            VStack(alignment: .leading, spacing: 8) {
                RaceIntelStatusPill(text: "AWAITING CLASSIFICATION", icon: "clock.badge.exclamationmark", tint: F1.yellow)
                Text(thesis.raceName)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                Text("Official race classification has not yet been finalized for this Grand Prix.")
                    .font(.caption)
                    .foregroundStyle(F1.muted)
            }
        }
    }

    private func lockedForecastCard(_ thesis: RaceIntelThesis) -> some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 10) {
                RaceIntelSectionHeader(eyebrow: "RECORDED THESIS", title: "Submitted Forecast")
                RaceIntelDriverBadge(driver: store.driverInfo(for: thesis.p1DriverId), slotLabel: "P1")
                RaceIntelDriverBadge(driver: store.driverInfo(for: thesis.p2DriverId), slotLabel: "P2")
                RaceIntelDriverBadge(driver: store.driverInfo(for: thesis.p3DriverId), slotLabel: "P3")
                Text("Confidence: \(thesis.confidence.shortLabel) · Submitted \(thesis.submittedAt.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption)
                    .foregroundStyle(F1.muted)
            }
        }
    }
}
