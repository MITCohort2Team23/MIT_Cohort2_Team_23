//
//  RaceIntelCareerView.swift
//  f1
//
//  Stage 8: Career & Progression — Analyst Ranks, Achievements & Badges,
//  Demo XP & Demo GP Credits, and navigation to Profile & Analyst Leagues.
//

import SwiftUI

struct RaceIntelCareerView: View {
    @Bindable var store: RaceIntelStore
    @State private var showMetricsGuide = false

    private var career: RaceIntelDemoCareerProgress {
        store.demoCareer
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                heroCard
                rankLadderCard
                achievementsCard
                quickActionsRow
                separationNoticeCard
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 44)
        }
        .contentMargins(.bottom, 24, for: .scrollContent)
        .background(F1.background.ignoresSafeArea())
        .navigationTitle("Career & Ranks")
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

    private var heroCard: some View {
        let progress = career.nextTierXP > career.rank.minXP
            ? Double(career.demoXP - career.rank.minXP) / Double(career.nextTierXP - career.rank.minXP)
            : 1.0

        return RaceIntelCard(borderColor: F1.yellow.opacity(0.35)) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("DEMO PROGRESSION")
                        .font(.caption2.weight(.bold))
                        .tracking(1.4)
                        .foregroundStyle(F1.yellow)
                    Spacer()
                    RaceIntelStatusPill(text: "DEMO DATA", icon: "sparkles", tint: F1.yellow)
                }

                HStack(spacing: 12) {
                    Image(systemName: career.rank.badgeIcon)
                        .font(.title2)
                        .foregroundStyle(F1.red)
                        .frame(width: 44, height: 44)
                        .background(F1.red.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        Text(career.demoTier)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                        Text(career.rank.nextRank != nil
                             ? "\(max(0, career.nextTierXP - career.demoXP)) Demo XP to \(career.rank.nextRank!.title)"
                             : "Maximum Demo Rank Reached")
                            .font(.caption)
                            .foregroundStyle(F1.muted)
                    }
                }

                ProgressView(value: min(max(progress, 0), 1))
                    .tint(F1.red)

                HStack(spacing: 12) {
                    RaceIntelMetricTile(
                        label: "Demo XP",
                        value: "\(career.demoXP)",
                        detail: "Next rank: \(career.nextTierXP) XP"
                    )
                    RaceIntelMetricTile(
                        label: "Demo GP Credits",
                        value: "\(career.demoCredits)",
                        detail: "\(career.thesesSubmitted) theses logged"
                    )
                }
            }
        }
    }

    private var rankLadderCard: some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 10) {
                RaceIntelSectionHeader(eyebrow: "ANALYST RANKS", title: "Progression Ladder")

                ForEach(RaceIntelAnalystRank.allCases) { rank in
                    let unlocked = career.rank >= rank
                    let isCurrent = career.rank == rank
                    HStack(spacing: 12) {
                        Image(systemName: rank.badgeIcon)
                            .foregroundStyle(unlocked ? F1.red : F1.muted)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(rank.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(unlocked ? .white : F1.muted)
                            Text("\(rank.minXP) Analyst XP · \(rank.unlockedBenefits.joined(separator: ", "))")
                                .font(.caption2)
                                .foregroundStyle(F1.muted)
                        }
                        Spacer()
                        if isCurrent {
                            RaceIntelStatusPill(text: "CURRENT", icon: "star.fill", tint: F1.green)
                        } else if !unlocked {
                            Image(systemName: "lock.fill")
                                .font(.caption)
                                .foregroundStyle(F1.muted)
                        } else {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(F1.green)
                        }
                    }
                    .padding(10)
                    .background(F1.surfaceHi.opacity(0.55), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
    }

    private var achievementsCard: some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 12) {
                RaceIntelSectionHeader(
                    eyebrow: "DEMO BADGES",
                    title: "Demo Achievements (\(career.achievements.filter(\.isUnlocked).count)/\(career.achievements.count))"
                )

                ForEach(career.achievements) { ach in
                    HStack(spacing: 12) {
                        Image(systemName: ach.icon)
                            .font(.subheadline)
                            .foregroundStyle(ach.isUnlocked ? F1.yellow : F1.muted)
                            .frame(width: 32, height: 32)
                            .background(
                                (ach.isUnlocked ? F1.yellow : F1.muted).opacity(0.12),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                            )

                        VStack(alignment: .leading, spacing: 2) {
                            Text(ach.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(ach.isUnlocked ? .white : F1.muted)
                            Text(ach.isUnlocked ? ach.detail : ach.unlockConditionText)
                                .font(.caption)
                                .foregroundStyle(F1.muted)
                        }
                        Spacer()
                        Text("+\(ach.rewardXP) XP")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(ach.isUnlocked ? F1.green : F1.muted)
                    }
                    .padding(10)
                    .background(F1.surfaceHi.opacity(0.55), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
            }
        }
    }

    private var quickActionsRow: some View {
        HStack(spacing: 12) {
            Button {
                store.navigationPath.append(.profile)
            } label: {
                Label("Customise Profile", systemImage: "person.crop.circle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(F1.surfaceHi, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)

            Button {
                store.navigationPath.append(.leagues)
            } label: {
                Label("Analyst Leagues", systemImage: "person.3.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(F1.red, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    private var separationNoticeCard: some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 6) {
                Text("PROGRESSION & REWARD SEPARATION")
                    .font(.caption2.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(F1.muted)
                Text("Demo XP and Demo GP Credits unlock ranks, badges, and advanced insights locally. They are kept logically separate from Race IQ, prediction accuracy, and live production rewards.")
                    .font(.caption)
                    .foregroundStyle(F1.muted)
            }
        }
    }
}
