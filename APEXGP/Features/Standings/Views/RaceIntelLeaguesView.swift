//
//  RaceIntelLeaguesView.swift
//  f1
//
//  Demo Analyst Leagues — Weekly & Season demo leagues, movement deltas,
//  league scoring explanation, league creation, and invite-code joining.
//

import SwiftUI

struct RaceIntelLeaguesView: View {
    @Bindable var store: RaceIntelStore
    @State private var selectedCadence: RaceIntelLeagueCadence = .season
    @State private var selectedLeagueId: String?
    @State private var newLeagueName = ""
    @State private var inviteCodeInput = ""
    @State private var showCreateSheet = false
    @State private var showJoinSheet = false
    @State private var showMetricsGuide = false

    private var filteredLeagues: [RaceIntelDemoLeague] {
        let matching = store.demoLeagues.filter { $0.cadence == selectedCadence }
        return matching.isEmpty ? store.demoLeagues : matching
    }

    private var activeLeague: RaceIntelDemoLeague? {
        if let selectedLeagueId,
           let match = filteredLeagues.first(where: { $0.id == selectedLeagueId }) {
            return match
        }
        return filteredLeagues.first
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                headerCard
                if let success = store.leagueJoinSuccess {
                    RaceIntelCard(padding: 12, borderColor: F1.green.opacity(0.4)) {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(F1.green)
                            Text(success)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.white)
                            Spacer()
                        }
                    }
                }
                cadencePicker
                leaguePickerRow
                if let league = activeLeague {
                    leagueStandingsCard(league)
                }
                howPointsWorkCard
                actionsRow
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 44)
        }
        .contentMargins(.bottom, 24, for: .scrollContent)
        .background(F1.background.ignoresSafeArea())
        .navigationTitle("Analyst Leagues")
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
        .sheet(isPresented: $showCreateSheet) { createLeagueSheet }
        .sheet(isPresented: $showJoinSheet) { joinLeagueSheet }
        .sheet(isPresented: $showMetricsGuide) { RaceIntelMetricsGuideSheet() }
    }

    private var headerCard: some View {
        RaceIntelCard(borderColor: F1.yellow.opacity(0.35)) {
            VStack(alignment: .leading, spacing: 8) {
                RaceIntelStatusPill(text: "DEMO LEAGUES · LOCAL", icon: "sparkles", tint: F1.yellow)
                Text("Analyst Leagues")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(.white)
                Text("Simulated Weekly and Season leaderboards comparing your Race Points against local demo analysts. Create a league or join with MONZA1 / SUZUKA.")
                    .font(.caption)
                    .foregroundStyle(F1.muted)
            }
        }
    }

    private var cadencePicker: some View {
        Picker("Cadence", selection: $selectedCadence) {
            ForEach(RaceIntelLeagueCadence.allCases) { cadence in
                Text("\(cadence.rawValue) Leagues").tag(cadence)
            }
        }
        .pickerStyle(.segmented)
    }

    private var leaguePickerRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(filteredLeagues) { league in
                    let isSelected = activeLeague?.id == league.id
                    Button {
                        selectedLeagueId = league.id
                    } label: {
                        Text(league.name)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(isSelected ? .white : F1.muted)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(isSelected ? F1.red : F1.surface, in: Capsule())
                            .overlay(Capsule().stroke(Color.white.opacity(isSelected ? 0.2 : 0.08), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func leagueStandingsCard(_ league: RaceIntelDemoLeague) -> some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(league.name)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)
                        Text("\(league.cadence.rawValue) · Code: \(league.inviteCode)")
                            .font(.caption)
                            .foregroundStyle(F1.muted)
                    }
                    Spacer()
                    if let rank = league.currentUserRank() {
                        RaceIntelStatusPill(text: "#\(rank)", icon: "person.fill", tint: F1.green)
                    }
                }

                Divider().overlay(Color.white.opacity(0.08))

                VStack(spacing: 8) {
                    ForEach(Array(league.sortedMembers.enumerated()), id: \.element.id) { idx, member in
                        HStack(spacing: 12) {
                            Text("\(idx + 1)")
                                .font(.subheadline.weight(.black).monospacedDigit())
                                .foregroundStyle(idx == 0 ? F1.yellow : .white)
                                .frame(width: 22)

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(member.callsign)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(.white)
                                    if member.isCurrentUser {
                                        Text("YOU")
                                            .font(.caption2.weight(.black))
                                            .foregroundStyle(F1.red)
                                    }
                                }
                                Text("\(member.team) · \(member.rankTitle)")
                                    .font(.caption2)
                                    .foregroundStyle(F1.muted)
                            }

                            Spacer()

                            movementBadge(member.movementDelta)

                            Text("\(member.totalPoints) pts")
                                .font(.subheadline.weight(.bold).monospacedDigit())
                                .foregroundStyle(member.isCurrentUser ? F1.green : .white)
                        }
                        .padding(10)
                        .background(
                            member.isCurrentUser ? F1.surfaceHi : F1.background.opacity(0.45),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func movementBadge(_ delta: Int) -> some View {
        if delta > 0 {
            Label("\(delta)", systemImage: "arrow.up")
                .font(.caption2.weight(.bold))
                .foregroundStyle(F1.green)
        } else if delta < 0 {
            Label("\(abs(delta))", systemImage: "arrow.down")
                .font(.caption2.weight(.bold))
                .foregroundStyle(F1.red)
        } else {
            Text("—")
                .font(.caption2.weight(.bold))
                .foregroundStyle(F1.muted)
        }
    }

    private var howPointsWorkCard: some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 6) {
                Text("HOW LEAGUE POINTS ARE EARNED")
                    .font(.caption2.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(F1.red)
                Text("Weekly leagues rank your latest Grand Prix Race Points. Season leagues sum your Race Points across all scored events (P1=10, P2=8, P3=6, Partial=3). Confidence never changes league points.")
                    .font(.caption)
                    .foregroundStyle(F1.muted)
            }
        }
    }

    private var actionsRow: some View {
        HStack(spacing: 12) {
            Button {
                showCreateSheet = true
            } label: {
                Label("Create League", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(F1.surfaceHi, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)

            Button {
                store.leagueJoinError = nil
                store.leagueJoinSuccess = nil
                showJoinSheet = true
            } label: {
                Label("Join with Code", systemImage: "person.badge.plus")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(F1.red, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            }
            .buttonStyle(.plain)
        }
    }

    private var createLeagueSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Create a local \(selectedCadence.rawValue) Demo Analyst League.")
                    .font(.subheadline)
                    .foregroundStyle(F1.muted)

                TextField("League Name", text: $newLeagueName)
                    .padding(12)
                    .background(F1.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .foregroundStyle(.white)

                Button {
                    if let created = store.createDemoLeague(named: newLeagueName, cadence: selectedCadence) {
                        selectedLeagueId = created.id
                        newLeagueName = ""
                        showCreateSheet = false
                    }
                } label: {
                    Text("Create Demo League")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(14)
                        .background(F1.red, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(newLeagueName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Spacer()
            }
            .padding(18)
            .background(F1.background.ignoresSafeArea())
            .navigationTitle("Create League")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showCreateSheet = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var joinLeagueSheet: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Enter a demo invite code (try MONZA1 or SUZUKA).")
                    .font(.subheadline)
                    .foregroundStyle(F1.muted)

                TextField("Invite Code", text: $inviteCodeInput)
                    .textInputAutocapitalization(.characters)
                    .padding(12)
                    .background(F1.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .foregroundStyle(.white)

                if let err = store.leagueJoinError {
                    Text(err)
                        .font(.caption)
                        .foregroundStyle(F1.red)
                }

                Button {
                    if store.joinDemoLeague(code: inviteCodeInput) {
                        selectedCadence = store.demoLeagues.first?.cadence ?? .season
                        selectedLeagueId = store.demoLeagues.first?.id
                        inviteCodeInput = ""
                        showJoinSheet = false
                    }
                } label: {
                    Text("Join Demo League")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(14)
                        .background(F1.red, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)

                Spacer()
            }
            .padding(18)
            .background(F1.background.ignoresSafeArea())
            .navigationTitle("Join League")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showJoinSheet = false }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
