//
//  RaceIntelComponents.swift
//  f1
//
//  Editorial motorsport analytics UI components for Race Intelligence.
//

import SwiftUI

struct RaceIntelCard<Content: View>: View {
    var padding: CGFloat = 16
    var borderColor: Color = Color.white.opacity(0.08)
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .padding(padding)
            .background(F1.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(borderColor, lineWidth: 1)
            )
    }
}

struct RaceIntelSectionHeader: View {
    let eyebrow: String
    let title: String
    var trailingText: String? = nil
    var trailingAction: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(eyebrow)
                    .font(.caption2.weight(.bold))
                    .tracking(1.6)
                    .foregroundStyle(F1.red)
                Text(title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
            }
            Spacer()
            if let trailingText, let trailingAction {
                Button(action: trailingAction) {
                    HStack(spacing: 4) {
                        Text(trailingText)
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.semibold))
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(F1.muted)
                    .padding(.horizontal, 8)
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct RaceIntelStatusPill: View {
    let text: String
    let icon: String
    var tint: Color = F1.muted

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.caption2.weight(.semibold))
            Text(text)
                .font(.caption2.weight(.bold))
                .tracking(0.5)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(tint.opacity(0.12), in: Capsule())
        .overlay(Capsule().stroke(tint.opacity(0.28), lineWidth: 1))
    }
}

struct RaceIntelMetricTile: View {
    let label: String
    let value: String
    var detail: String? = nil
    var accent: Color = .white

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .tracking(0.8)
                .foregroundStyle(F1.muted)
                .textCase(.uppercase)
            Text(value)
                .font(.title2.weight(.bold).monospacedDigit())
                .foregroundStyle(accent)
            if let detail {
                Text(detail)
                    .font(.caption2)
                    .foregroundStyle(F1.muted)
                    .lineLimit(2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(F1.surfaceHi, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.06), lineWidth: 1)
        )
    }
}

struct RaceIntelDriverBadge: View {
    let driver: RaceIntelEntryDriver
    var slotLabel: String? = nil

    var body: some View {
        HStack(spacing: 10) {
            if let slotLabel {
                Text(slotLabel)
                    .font(.caption.weight(.black).monospaced())
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(F1.surfaceHi, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            }

            RoundedRectangle(cornerRadius: 2)
                .fill(driver.color)
                .frame(width: 3, height: 28)

            VStack(alignment: .leading, spacing: 1) {
                Text(driver.fullName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Text("\(driver.team) · #\(driver.number)")
                    .font(.caption)
                    .foregroundStyle(F1.muted)
            }

            Spacer(minLength: 0)

            Text(driver.id)
                .font(.caption.weight(.bold).monospaced())
                .foregroundStyle(F1.muted)
        }
    }
}

struct RaceIntelConfidenceBar: View {
    let level: RaceIntelConfidenceLevel

    var body: some View {
        HStack(spacing: 4) {
            ForEach(RaceIntelConfidenceLevel.allCases) { item in
                RoundedRectangle(cornerRadius: 2)
                    .fill(item.rawValue <= level.rawValue ? F1.red : F1.surfaceHi)
                    .frame(height: 5)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Confidence level \(level.rawValue) of 5: \(level.label)")
    }
}

struct RaceIntelMetricsGuideSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    guideCard(
                        eyebrow: "SCORING",
                        title: "Race Points",
                        body: "Earned per Grand Prix from your P1–P3 podium forecast: Exact P1 = 10 pts, Exact P2 = 8 pts, Exact P3 = 6 pts, Correct podium driver in another slot = 3 pts, Miss = 0 pts. No hidden bonuses."
                    )
                    guideCard(
                        eyebrow: "PERFORMANCE RATING",
                        title: "Race IQ (0–100)",
                        body: "Measures prediction performance only: 50% Podium Accuracy + 30% First-Place Accuracy + 20% Exact Slot Rate. Production Race IQ requires at least 3 verified official classifications. Simulated results show a separate Demo Preview."
                    )
                    guideCard(
                        eyebrow: "CALIBRATION ONLY",
                        title: "Confidence Record (L1–L5)",
                        body: "Logs your conviction from Speculative (L1) to Conviction (L5) for Prediction DNA calibration analysis. Confidence never changes Race Points, Analyst XP, GP Credits, or Race IQ."
                    )
                    guideCard(
                        eyebrow: "PROGRESSION",
                        title: "Analyst XP & Demo Credits",
                        body: "Earned by submitting Race Theses, milestones, and achievements. Used to advance through Analyst Ranks and unlock profile frames, themes, and insights. Separate from Race IQ."
                    )
                    guideCard(
                        eyebrow: "PROGRESSION LADDER",
                        title: "Analyst Ranks",
                        body: "Five ranks from Rookie Analyst to Apex Legend. Each rank unlocks new profile frames, themes, titles, and deeper personal analytics."
                    )
                    guideCard(
                        eyebrow: "BADGES",
                        title: "Achievements",
                        body: "Unlocked only when real conditions are met (such as First Prediction, Perfect Podium, or Monaco Specialist). Unlocked badges award Analyst XP and can be pinned to your profile."
                    )
                    guideCard(
                        eyebrow: "COMPETITION",
                        title: "League Progression",
                        body: "Demo Weekly and Season leagues rank participants by Race Points earned from podium predictions. Movement indicators track rank changes."
                    )
                }
                .padding(18)
            }
            .background(F1.background.ignoresSafeArea())
            .navigationTitle("How Metrics Work")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func guideCard(eyebrow: String, title: String, body: String) -> some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 6) {
                Text(eyebrow)
                    .font(.caption2.weight(.bold))
                    .tracking(1.4)
                    .foregroundStyle(F1.red)
                Text(title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                Text(body)
                    .font(.caption)
                    .foregroundStyle(F1.muted)
            }
        }
    }
}
