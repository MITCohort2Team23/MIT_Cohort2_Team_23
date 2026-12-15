//
//  RaceIntelProfileView.swift
//  f1
//
//  Analyst Profile & Customisation — Rank & XP, Total Race Points, Race IQ,
//  League position, Prediction History summary, Achievement Showcase,
//  unlocked Titles, Frames, and Themes.
//

import SwiftUI

struct RaceIntelProfileView: View {
    @Bindable var store: RaceIntelStore
    @State private var callsign: String = ""
    @State private var selectedTeam: String = "McLaren"
    @State private var selectedBadgeIcon: String = ""
    @State private var selectedTitle: String = ""
    @State private var selectedFrame: RaceIntelProfileFrame = .graphite
    @State private var selectedTheme: RaceIntelProfileTheme = .charcoal
    @State private var showcasedIds: [String] = []
    @State private var savedBanner = false

    private let teams = ["McLaren", "Ferrari", "Red Bull", "Mercedes", "Aston Martin", "Williams", "Alpine", "Racing Bulls", "Haas", "Kick Sauber"]

    private var primaryLeaguePositionText: String {
        guard let firstSeason = store.demoLeagues.first(where: { $0.cadence == .season }) ?? store.demoLeagues.first,
              let rank = firstSeason.currentUserRank() else {
            return "—"
        }
        return "#\(rank) in \(firstSeason.name)"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                profilePreviewCard
                statsSummaryCard
                achievementShowcaseCard
                callsignCard
                framesCard
                themesCard
                constructorCard
                unlockedTitlesCard
                saveButton
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 44)
        }
        .contentMargins(.bottom, 24, for: .scrollContent)
        .background(F1.background.ignoresSafeArea())
        .navigationTitle("Analyst Profile")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            callsign = store.analystProfile.callsign
            selectedTeam = store.analystProfile.favoriteTeam
            selectedBadgeIcon = store.analystProfile.selectedBadgeIcon
            selectedTitle = store.analystProfile.selectedTitle
            selectedFrame = store.analystProfile.selectedFrame
            selectedTheme = store.analystProfile.selectedTheme
            showcasedIds = store.analystProfile.showcasedAchievementIds
        }
    }

    private var profilePreviewCard: some View {
        let themeAccent = selectedTheme.accent
        let frameColor = selectedFrame.borderColor

        return RaceIntelCard(borderColor: frameColor) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 14) {
                    Image(systemName: selectedBadgeIcon.isEmpty ? store.demoCareer.rank.badgeIcon : selectedBadgeIcon)
                        .font(.title)
                        .foregroundStyle(themeAccent)
                        .frame(width: 54, height: 54)
                        .background(themeAccent.opacity(0.16), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(frameColor, lineWidth: 1.5)
                        )

                    VStack(alignment: .leading, spacing: 3) {
                        Text(callsign.isEmpty ? "APEX-01" : callsign)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                        Text(selectedTitle.isEmpty ? store.demoCareer.rank.title : selectedTitle)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(themeAccent)
                        Text("\(selectedTeam) · \(store.demoCareer.rank.title) · \(store.demoCareer.demoXP) XP")
                            .font(.caption2)
                            .foregroundStyle(F1.muted)
                    }
                    Spacer()
                }

                if !showcasedIds.isEmpty {
                    HStack(spacing: 8) {
                        ForEach(store.demoCareer.achievements.filter { showcasedIds.contains($0.id) }) { ach in
                            RaceIntelStatusPill(text: ach.title, icon: ach.icon, tint: F1.yellow)
                        }
                    }
                }
            }
        }
    }

    private var statsSummaryCard: some View {
        let iqText: String = {
            if store.verifiedRaceIQ.sampleSize > 0 {
                return "\(store.verifiedRaceIQ.index) (Verified)"
            }
            return store.isDemoMode && store.demoRaceIQPreview.sampleSize > 0
                ? "\(store.demoRaceIQPreview.index) (Demo Preview)"
                : "Uncalibrated"
        }()

        return RaceIntelCard {
            VStack(alignment: .leading, spacing: 12) {
                RaceIntelSectionHeader(eyebrow: "PERFORMANCE SUMMARY", title: "Analyst Record")

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    RaceIntelMetricTile(
                        label: "Total Race Points",
                        value: "\(store.demoRaceIQPreview.totalPointsEarned)",
                        detail: "Simulated event total"
                    )
                    RaceIntelMetricTile(
                        label: "Race IQ",
                        value: iqText,
                        detail: store.verifiedRaceIQ.sampleSize >= 3 ? "Verified" : "3+ verified needed"
                    )
                    RaceIntelMetricTile(
                        label: "Forecasts Logged",
                        value: "\(store.theses.count)",
                        detail: "\(store.breakdownsByRaceId.count) scored"
                    )
                    RaceIntelMetricTile(
                        label: "League Standing",
                        value: primaryLeaguePositionText,
                        detail: "Demo Analyst League"
                    )
                }
            }
        }
    }

    private var achievementShowcaseCard: some View {
        let unlocked = store.demoCareer.achievements.filter(\.isUnlocked)
        return RaceIntelCard {
            VStack(alignment: .leading, spacing: 10) {
                RaceIntelSectionHeader(
                    eyebrow: "SHOWCASE (MAX 3)",
                    title: "Pinned Achievements"
                )

                if unlocked.isEmpty {
                    Text("Unlock achievements in Career & Ranks to pin up to 3 badges on your profile.")
                        .font(.caption)
                        .foregroundStyle(F1.muted)
                } else {
                    ForEach(unlocked) { ach in
                        let pinned = showcasedIds.contains(ach.id)
                        Button {
                            if pinned {
                                showcasedIds.removeAll { $0 == ach.id }
                            } else if showcasedIds.count < 3 {
                                showcasedIds.append(ach.id)
                            }
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: ach.icon)
                                    .foregroundStyle(F1.yellow)
                                Text(ach.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                Spacer()
                                Image(systemName: pinned ? "pin.fill" : "pin")
                                    .foregroundStyle(pinned ? F1.red : F1.muted)
                            }
                            .padding(10)
                            .background(F1.surfaceHi.opacity(0.6), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var callsignCard: some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 8) {
                Text("ANALYST CALLSIGN")
                    .font(.caption2.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(F1.muted)
                TextField("Enter callsign", text: $callsign)
                    .padding(12)
                    .background(F1.surfaceHi, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .foregroundStyle(.white)
                    .tint(F1.red)
            }
        }
    }

    private var framesCard: some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 10) {
                RaceIntelSectionHeader(eyebrow: "UNLOCKS", title: "Profile Frames")

                ForEach(RaceIntelProfileFrame.allCases) { frame in
                    let unlocked = store.demoCareer.rank >= frame.requiredRank
                    let equipped = selectedFrame == frame
                    Button {
                        if unlocked { selectedFrame = frame }
                    } label: {
                        HStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(frame.borderColor, lineWidth: 2)
                                .frame(width: 24, height: 24)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(frame.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(unlocked ? .white : F1.muted)
                                Text(unlocked ? "Unlocked" : "Requires \(frame.requiredRank.title) (\(frame.requiredRank.minXP) XP)")
                                    .font(.caption2)
                                    .foregroundStyle(F1.muted)
                            }
                            Spacer()
                            if equipped {
                                RaceIntelStatusPill(text: "ACTIVE", icon: "checkmark", tint: F1.green)
                            } else if !unlocked {
                                Image(systemName: "lock.fill")
                                    .font(.caption)
                                    .foregroundStyle(F1.muted)
                            }
                        }
                        .padding(10)
                        .background(F1.surfaceHi.opacity(0.6), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(!unlocked)
                }
            }
        }
    }

    private var themesCard: some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 10) {
                RaceIntelSectionHeader(eyebrow: "UNLOCKS", title: "Profile Themes")

                ForEach(RaceIntelProfileTheme.allCases) { theme in
                    let unlocked = store.demoCareer.rank >= theme.requiredRank
                    let equipped = selectedTheme == theme
                    Button {
                        if unlocked { selectedTheme = theme }
                    } label: {
                        HStack(spacing: 12) {
                            Circle()
                                .fill(theme.accent)
                                .frame(width: 20, height: 20)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(theme.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(unlocked ? .white : F1.muted)
                                Text(unlocked ? "Unlocked" : "Requires \(theme.requiredRank.title) (\(theme.requiredRank.minXP) XP)")
                                    .font(.caption2)
                                    .foregroundStyle(F1.muted)
                            }
                            Spacer()
                            if equipped {
                                RaceIntelStatusPill(text: "ACTIVE", icon: "checkmark", tint: F1.green)
                            } else if !unlocked {
                                Image(systemName: "lock.fill")
                                    .font(.caption)
                                    .foregroundStyle(F1.muted)
                            }
                        }
                        .padding(10)
                        .background(F1.surfaceHi.opacity(0.6), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(!unlocked)
                }
            }
        }
    }

    private var constructorCard: some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 10) {
                RaceIntelSectionHeader(eyebrow: "ALLEGIANCE", title: "Constructor Team")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 8)], spacing: 8) {
                    ForEach(teams, id: \.self) { team in
                        let active = selectedTeam == team
                        let accent = F1.teamAccent(for: team) ?? F1.red
                        Button {
                            selectedTeam = team
                        } label: {
                            Text(team)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 9)
                                .background(active ? accent.opacity(0.3) : F1.surfaceHi, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .stroke(active ? accent : Color.white.opacity(0.06), lineWidth: 1.5)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var unlockedTitlesCard: some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 10) {
                RaceIntelSectionHeader(eyebrow: "UNLOCKS", title: "Rank Titles & Badges")

                ForEach(RaceIntelAnalystRank.allCases) { rank in
                    let unlocked = store.demoCareer.rank >= rank
                    let isEquipped = selectedTitle == rank.title
                    Button {
                        if unlocked {
                            selectedBadgeIcon = rank.badgeIcon
                            selectedTitle = rank.title
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: rank.badgeIcon)
                                .foregroundStyle(unlocked ? F1.red : F1.muted)
                                .frame(width: 24)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(rank.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(unlocked ? .white : F1.muted)
                                Text(unlocked ? "Unlocked" : "Requires \(rank.minXP) Analyst XP")
                                    .font(.caption2)
                                    .foregroundStyle(F1.muted)
                            }
                            Spacer()
                            if isEquipped {
                                RaceIntelStatusPill(text: "EQUIPPED", icon: "checkmark", tint: F1.green)
                            } else if !unlocked {
                                Image(systemName: "lock.fill")
                                    .font(.caption)
                                    .foregroundStyle(F1.muted)
                            }
                        }
                        .padding(10)
                        .background(F1.surfaceHi.opacity(0.6), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(!unlocked)
                }
            }
        }
    }

    private var saveButton: some View {
        VStack(spacing: 8) {
            if savedBanner {
                Text("Profile customisation saved.")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(F1.green)
            }
            Button {
                store.updateProfile(
                    callsign: callsign,
                    favoriteTeam: selectedTeam,
                    badgeIcon: selectedBadgeIcon,
                    title: selectedTitle,
                    frame: selectedFrame,
                    theme: selectedTheme,
                    showcasedAchievementIds: showcasedIds
                )
                savedBanner = true
            } label: {
                Text("Save Analyst Profile")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(16)
                    .background(F1.red, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }
}
