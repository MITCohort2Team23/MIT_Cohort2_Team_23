//
//  RaceIntelHistoryView.swift
//  f1
//
//  Stage 5: Historical Race Thesis list with status, score, and drill-down.
//

import SwiftUI

struct RaceIntelHistoryView: View {
    @Bindable var store: RaceIntelStore

    var body: some View {
        Group {
            if store.theses.isEmpty {
                ContentUnavailableView(
                    "No Forecast History",
                    systemImage: "clock.arrow.circlepath",
                    description: Text("Your submitted Race Theses and post-race analyses will appear here.")
                )
                .background(F1.background)
            } else {
                ScrollView(showsIndicators: false) {
                    LazyVStack(spacing: 12) {
                        ForEach(store.theses) { thesis in
                            let breakdown = store.breakdown(for: thesis.raceId)
                            Button {
                                store.navigationPath.append(.analysis(raceId: thesis.raceId))
                            } label: {
                                RaceIntelCard {
                                    VStack(alignment: .leading, spacing: 10) {
                                        HStack {
                                            Text("ROUND \(thesis.round) · \(thesis.raceName)")
                                                .font(.subheadline.weight(.bold))
                                                .foregroundStyle(.white)
                                            Spacer()
                                            if let breakdown {
                                                RaceIntelStatusPill(
                                                    text: breakdown.isVerifiedOfficial
                                                        ? "+\(breakdown.totalPoints) PTS"
                                                        : "+\(breakdown.totalPoints) SIM",
                                                    icon: breakdown.isVerifiedOfficial ? "checkmark.circle.fill" : "sparkles",
                                                    tint: breakdown.isVerifiedOfficial ? F1.green : F1.yellow
                                                )
                                            } else {
                                                RaceIntelStatusPill(
                                                    text: "PENDING",
                                                    icon: "clock",
                                                    tint: F1.muted
                                                )
                                            }
                                        }

                                        Text("P1 \(thesis.p1DriverId) · P2 \(thesis.p2DriverId) · P3 \(thesis.p3DriverId)")
                                            .font(.caption.weight(.semibold).monospaced())
                                            .foregroundStyle(.white.opacity(0.9))

                                        HStack {
                                            Text(thesis.confidence.shortLabel)
                                            Spacer()
                                            Text(thesis.submittedAt.formatted(date: .abbreviated, time: .shortened))
                                        }
                                        .font(.caption)
                                        .foregroundStyle(F1.muted)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 44)
                }
                .contentMargins(.bottom, 24, for: .scrollContent)
                .background(F1.background.ignoresSafeArea())
            }
        }
        .navigationTitle("Forecast History")
        .navigationBarTitleDisplayMode(.inline)
    }
}
