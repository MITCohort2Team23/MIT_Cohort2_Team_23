//
//  RaceIntelDNAView.swift
//  f1
//
//  Stage 6: Prediction DNA & Race IQ — separates Verified Race IQ from
//  DEMO Race IQ Preview, displays podium/P1/exact-slot accuracy, separate
//  confidence calibration, and progression-based Advanced Race Insights.
//

import SwiftUI

struct RaceIntelDNAView: View {
    @Bindable var store: RaceIntelStore
    @State private var showMetricsGuide = false

    private var activeIQ: RaceIntelRaceIQ {
        if store.verifiedRaceIQ.sampleSize > 0 {
            return store.verifiedRaceIQ
        }
        return store.isDemoMode ? store.demoRaceIQPreview : .empty
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                if activeIQ.sampleSize == 0 {
                    emptyStateCard
                } else {
                    raceIQHeroCard(activeIQ)
                    if activeIQ.isSimulatedPreview {
                        simulatedPreviewBanner(activeIQ)
                    } else if !activeIQ.isCalibrated {
                        calibratingBanner(activeIQ)
                    }
                    accuracyMetricsCard(activeIQ)
                    circuitTrendsCard
                    driverTrendsCard
                    advancedInsightsCard
                    methodologyCard
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 44)
        }
        .contentMargins(.bottom, 24, for: .scrollContent)
        .background(F1.background.ignoresSafeArea())
        .navigationTitle("Prediction DNA")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showMetricsGuide = true
                } label: {
                    Image(systemName: "info.circle")
                }
            }
        }
        .sheet(isPresented: $showMetricsGuide) {
            RaceIntelMetricsGuideSheet()
        }
    }

    private var emptyStateCard: some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 12) {
                RaceIntelStatusPill(text: "UNCALIBRATED · 0/3", icon: "waveform.path", tint: F1.muted)
                Text("Prediction DNA Unavailable")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                Text("Live verification currently unavailable with 0 scored events. Enable Demo Mode on Race Intelligence Home to explore Prediction DNA with simulated race data.")
                    .font(.subheadline)
                    .foregroundStyle(F1.muted)
            }
        }
    }

    private func raceIQHeroCard(_ iq: RaceIntelRaceIQ) -> some View {
        RaceIntelCard(borderColor: iq.isSimulatedPreview ? F1.yellow.opacity(0.35) : F1.red.opacity(0.35)) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(iq.isSimulatedPreview ? "DEMO RACE IQ PREVIEW" : "VERIFIED RACE IQ")
                        .font(.caption2.weight(.bold))
                        .tracking(1.4)
                        .foregroundStyle(iq.isSimulatedPreview ? F1.yellow : F1.red)
                    Spacer()
                    RaceIntelStatusPill(
                        text: iq.isSimulatedPreview ? "SIMULATED" : (iq.isCalibrated ? "CALIBRATED" : "CALIBRATING"),
                        icon: iq.isSimulatedPreview ? "sparkles" : (iq.isCalibrated ? "checkmark.seal.fill" : "dial.low.fill"),
                        tint: iq.isSimulatedPreview ? F1.yellow : (iq.isCalibrated ? F1.green : F1.yellow)
                    )
                }

                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(iq.index)")
                        .font(.system(size: 46, weight: .black, design: .monospaced))
                        .foregroundStyle(.white)
                    Text("/ 100")
                        .font(.subheadline.weight(.bold).monospaced())
                        .foregroundStyle(F1.muted)
                }

                Text(iq.tierTitle)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                Text("Based on \(iq.sampleSize) \(iq.isSimulatedPreview ? "simulated" : "verified") \(iq.sampleSize == 1 ? "race" : "races") · \(iq.totalPointsEarned) points earned")
                    .font(.caption)
                    .foregroundStyle(F1.muted)
            }
        }
    }

    private func simulatedPreviewBanner(_ iq: RaceIntelRaceIQ) -> some View {
        RaceIntelCard(borderColor: F1.yellow.opacity(0.35)) {
            HStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .foregroundStyle(F1.yellow)
                Text("Demo Preview: Computed from \(iq.sampleSize) simulated race evaluations. Verified production Race IQ requires at least 3 official live classifications.")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.9))
            }
        }
    }

    private func calibratingBanner(_ iq: RaceIntelRaceIQ) -> some View {
        RaceIntelCard(borderColor: F1.yellow.opacity(0.35)) {
            HStack(spacing: 10) {
                Image(systemName: "info.circle.fill")
                    .foregroundStyle(F1.yellow)
                Text("Sample-size requirement: \(iq.sampleSize) of \(iq.minimumSampleSize) verified scored races completed.")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.9))
            }
        }
    }

    private func accuracyMetricsCard(_ iq: RaceIntelRaceIQ) -> some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 14) {
                RaceIntelSectionHeader(eyebrow: "ACCURACY PROFILE", title: "Breakdown")

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    RaceIntelMetricTile(
                        label: "Podium Accuracy",
                        value: String(format: "%.0f%%", iq.podiumAccuracy),
                        detail: "Drivers finishing top 3"
                    )
                    RaceIntelMetricTile(
                        label: "First-Place (P1)",
                        value: String(format: "%.0f%%", iq.firstPlaceAccuracy),
                        detail: "Exact race winner calls"
                    )
                    RaceIntelMetricTile(
                        label: "Exact Slot Rate",
                        value: String(format: "%.0f%%", iq.exactPositionRate),
                        detail: "Exact P1/P2/P3 matches"
                    )
                    RaceIntelMetricTile(
                        label: "Confidence Match",
                        value: String(format: "%.0f%%", iq.confidenceCalibrationScore),
                        detail: "DNA only (excludes Race IQ)"
                    )
                }
            }
        }
    }

    private var circuitTrendsCard: some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 10) {
                RaceIntelSectionHeader(eyebrow: "CIRCUIT HISTORY", title: "Circuit-Specific Results")
                if store.circuitTrends.isEmpty {
                    Text("No scored circuits yet.")
                        .font(.caption)
                        .foregroundStyle(F1.muted)
                } else {
                    ForEach(store.circuitTrends) { item in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.raceName)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                Text("\(item.podiumHits)/3 podium · \(item.exactHits) exact")
                                    .font(.caption2)
                                    .foregroundStyle(F1.muted)
                            }
                            Spacer()
                            Text("+\(item.points) pts")
                                .font(.caption.weight(.bold).monospacedDigit())
                                .foregroundStyle(F1.yellow)
                        }
                        .padding(10)
                        .background(F1.surfaceHi.opacity(0.55), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
            }
        }
    }

    private var driverTrendsCard: some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 10) {
                RaceIntelSectionHeader(eyebrow: "SELECTION TRENDS", title: "Most Backed Drivers")
                if store.driverTrends.isEmpty {
                    Text("No driver selections recorded yet.")
                        .font(.caption)
                        .foregroundStyle(F1.muted)
                } else {
                    ForEach(store.driverTrends.prefix(4)) { trend in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(trend.driverName)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                Text(trend.team)
                                    .font(.caption2)
                                    .foregroundStyle(F1.muted)
                            }
                            Spacer()
                            Text("\(trend.selectionsCount)x · \(trend.p1Backings) P1")
                                .font(.caption.weight(.semibold).monospaced())
                                .foregroundStyle(F1.muted)
                        }
                        .padding(10)
                        .background(F1.surfaceHi.opacity(0.55), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
            }
        }
    }

    private var advancedInsightsCard: some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 12) {
                RaceIntelSectionHeader(
                    eyebrow: "PROGRESSION UNLOCKS",
                    title: "Advanced Race Insights",
                    trailingText: "Ranks"
                ) {
                    store.navigationPath.append(.careerRewards)
                }

                ForEach(store.advancedInsights) { insight in
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: insight.isUnlocked ? "chart.bar.xaxis" : "lock.fill")
                            .foregroundStyle(insight.isUnlocked ? F1.red : F1.muted)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(insight.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(insight.isUnlocked ? .white : F1.muted)
                            Text(insight.isUnlocked ? insight.detail : "Unlocks at \(insight.requiredRank.title) (\(insight.requiredRank.minXP) Demo XP)")
                                .font(.caption)
                                .foregroundStyle(F1.muted)
                            if insight.isUnlocked, let val = insight.metricValue {
                                Text(val)
                                    .font(.caption.weight(.bold).monospaced())
                                    .foregroundStyle(F1.green)
                            }
                        }
                        Spacer()
                    }
                    .padding(10)
                    .background(F1.surfaceHi.opacity(0.55), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
    }

    private var methodologyCard: some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 6) {
                Text("RACE IQ FORMULA")
                    .font(.caption2.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(F1.muted)
                Text("50% Podium Accuracy + 30% First-Place Accuracy + 20% Exact Slot Rate. Confidence calibration is analysed separately and never influences Race IQ.")
                    .font(.caption)
                    .foregroundStyle(F1.muted)
            }
        }
    }
}
