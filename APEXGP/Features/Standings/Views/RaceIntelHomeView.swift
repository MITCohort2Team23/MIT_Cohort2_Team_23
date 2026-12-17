//
//  RaceIntelHomeView.swift
//  f1
//
//  Stage 2: Race Intelligence Home — Demo/Live mode switch, upcoming Grand Prix,
//  countdown, Build/Edit Race Thesis action, Race IQ summary, recent forecast
//  history, and navigation to Prediction DNA, Race Call, and Career.
//

import SwiftUI

struct RaceIntelHomeView: View {
    @Bindable var store: RaceIntelStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false
    @State private var showMetricsGuide = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                headerSection
                modeBanner
                upcomingEventCard
                raceIQSummaryCard
                recentForecastHistorySection
                secondaryModulesSection
                if store.isDemoMode {
                    resetDemoSection
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 44)
        }
        .contentMargins(.bottom, 24, for: .scrollContent)
        .sheet(isPresented: $showMetricsGuide) {
            RaceIntelMetricsGuideSheet()
        }
        .onAppear {
            if !reduceMotion {
                withAnimation(.easeOut(duration: 0.35)) {
                    appeared = true
                }
            } else {
                appeared = true
            }
        }
        .task {
            await store.refreshEntryList()
        }
    }

    // MARK: - Header

    private var headerSection: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("RACE INTELLIGENCE")
                    .font(.caption2.weight(.bold))
                    .tracking(2.0)
                    .foregroundStyle(F1.red)
                Text("FORECAST BRIEF")
                    .font(.largeTitle.weight(.black))
                    .foregroundStyle(.white)
                Text("Structured Grand Prix theses, confidence calibration, and post-race analysis.")
                    .font(.caption)
                    .foregroundStyle(F1.muted)
            }
            Spacer()
            Button {
                showMetricsGuide = true
            } label: {
                Image(systemName: "info.circle")
                    .font(.title3)
                    .foregroundStyle(.white.opacity(0.85))
                    .frame(width: 44, height: 44)
                    .liquidGlassControl(in: Circle(), interactive: true)
                    .contentShape(Circle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("How Race Intelligence metrics work")
        }
        .opacity(appeared ? 1 : 0)
    }

    // MARK: - Demo / Live Mode Switcher

    private var modeBanner: some View {
        RaceIntelCard(padding: 12, borderColor: store.isDemoMode ? F1.yellow.opacity(0.35) : Color.white.opacity(0.08)) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    RaceIntelStatusPill(
                        text: store.isDemoMode ? "DEMO MODE ACTIVE" : "LIVE PRODUCTION",
                        icon: store.isDemoMode ? "sparkles" : "antenna.radiowaves.left.and.right",
                        tint: store.isDemoMode ? F1.yellow : F1.muted
                    )
                    Spacer()
                    Picker("Mode", selection: Binding(
                        get: { store.operatingMode },
                        set: { newMode in
                            Task { await store.setOperatingMode(newMode) }
                        }
                    )) {
                        ForEach(RaceIntelOperatingMode.allCases) { mode in
                            Text(mode.rawValue).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 190)
                }

                Text(store.isDemoMode
                     ? "Demo data loaded. Predictions are editable with simulated results so you can test the full workflow."
                     : "Live verification mode enforces real 2026 UTC race deadlines and live OpenF1 entry lists.")
                    .font(.caption2)
                    .foregroundStyle(F1.muted)
            }
        }
    }

    // MARK: - Upcoming Grand Prix Card

    private var upcomingEventCard: some View {
        let event = store.activeEvent
        let thesis = store.currentThesis
        let isLocked = store.isCurrentEventLocked

        return RaceIntelCard(borderColor: thesis != nil ? F1.green.opacity(0.32) : F1.red.opacity(0.32)) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(event.isDemoEvent
                             ? "DEMO SESSION · UPCOMING GRAND PRIX"
                             : "ROUND \(event.round) · UPCOMING GRAND PRIX")
                            .font(.caption2.weight(.bold))
                            .tracking(1.4)
                            .foregroundStyle(F1.red)
                        Text("\(event.flag) \(event.name)")
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                        Text(event.place)
                            .font(.caption)
                            .foregroundStyle(F1.muted)
                    }
                    Spacer()
                    RaceIntelStatusPill(
                        text: isLocked ? "LOCKED" : (thesis != nil ? "SUBMITTED" : store.deadlineCountdown()),
                        icon: isLocked ? "lock.fill" : (thesis != nil ? "checkmark.circle.fill" : "clock.fill"),
                        tint: thesis != nil ? F1.green : (isLocked ? F1.muted : F1.red)
                    )
                }

                Divider().overlay(Color.white.opacity(0.08))

                HStack(spacing: 16) {
                    eventMetaItem(label: "RACE START", value: event.raceDate.formatted(date: .abbreviated, time: .shortened))
                    Spacer()
                    eventMetaItem(label: "DEADLINE", value: event.predictionDeadline.formatted(date: .omitted, time: .shortened))
                    Spacer()
                    eventMetaItem(label: "CIRCUIT", value: String(format: "%.2f km", event.lengthMeters / 1000.0))
                }

                if let thesis {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(isLocked ? "LOCKED RACE THESIS" : "SAVED RACE THESIS (EDITABLE)")
                                .font(.caption2.weight(.bold))
                                .tracking(1.0)
                                .foregroundStyle(F1.green)
                            Spacer()
                            Text(thesis.confidence.shortLabel)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(F1.muted)
                        }

                        VStack(spacing: 8) {
                            RaceIntelDriverBadge(driver: store.driverInfo(for: thesis.p1DriverId), slotLabel: "P1")
                            RaceIntelDriverBadge(driver: store.driverInfo(for: thesis.p2DriverId), slotLabel: "P2")
                            RaceIntelDriverBadge(driver: store.driverInfo(for: thesis.p3DriverId), slotLabel: "P3")
                        }

                        HStack(spacing: 10) {
                            Button {
                                store.navigationPath.append(isLocked ? .thesisReview : .podiumBuilder)
                            } label: {
                                Label(isLocked ? "View Thesis" : "Edit Thesis", systemImage: isLocked ? "doc.text.magnifyingglass" : "pencil")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(F1.surfaceHi, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)

                            Button {
                                store.navigationPath.append(.analysis(raceId: event.id))
                            } label: {
                                Label("Race Analysis", systemImage: "chart.bar.doc.horizontal")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(F1.red, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                } else {
                    Button {
                        store.navigationPath.append(.podiumBuilder)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(isLocked ? "Deadline Passed" : "Build Your Race Thesis")
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(.white)
                                Text(isLocked
                                     ? "Forecast submissions are closed for this Grand Prix. Switch to Demo Mode to test."
                                     : "Select P1–P3 podium forecast and record confidence")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.78))
                            }
                            Spacer()
                            Image(systemName: isLocked ? "lock.fill" : "arrow.right")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(.white)
                        }
                        .padding(14)
                        .background(
                            isLocked ? F1.surfaceHi : F1.red,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(isLocked)
                }
            }
        }
    }

    private func eventMetaItem(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.caption2.weight(.bold))
                .tracking(0.8)
                .foregroundStyle(F1.muted)
            Text(value)
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.white)
        }
    }

    // MARK: - Race IQ & Overall Accuracy

    private var raceIQSummaryCard: some View {
        let displayIQ = store.isDemoMode && store.verifiedRaceIQ.sampleSize == 0
            ? store.demoRaceIQPreview
            : store.verifiedRaceIQ

        return RaceIntelCard {
            VStack(alignment: .leading, spacing: 14) {
                RaceIntelSectionHeader(
                    eyebrow: displayIQ.isSimulatedPreview ? "PREDICTION DNA · DEMO PREVIEW" : "PREDICTION DNA",
                    title: "Race IQ Summary",
                    trailingText: "Open DNA"
                ) {
                    store.navigationPath.append(.predictionDNA)
                }

                HStack(spacing: 12) {
                    RaceIntelMetricTile(
                        label: displayIQ.isSimulatedPreview ? "Demo Race IQ" : "Race IQ",
                        value: displayIQ.sampleSize == 0 ? "—" : "\(displayIQ.index)",
                        detail: displayIQ.tierTitle,
                        accent: displayIQ.isCalibrated ? .white : F1.muted
                    )
                    RaceIntelMetricTile(
                        label: "Overall Accuracy",
                        value: displayIQ.sampleSize == 0 ? "—" : String(format: "%.0f%%", displayIQ.overallAccuracy),
                        detail: displayIQ.sampleSize == 0
                            ? "No scored races yet"
                            : "\(displayIQ.sampleSize) \(displayIQ.isSimulatedPreview ? "simulated" : "verified") \(displayIQ.sampleSize == 1 ? "race" : "races")",
                        accent: displayIQ.sampleSize == 0 ? F1.muted : F1.green
                    )
                }

                if displayIQ.isSimulatedPreview {
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                            .font(.caption)
                            .foregroundStyle(F1.yellow)
                        Text("Simulated preview only — verified Race IQ requires 3+ official live classifications.")
                            .font(.caption)
                            .foregroundStyle(F1.muted)
                    }
                }
            }
        }
    }

    // MARK: - Recent Forecast History

    private var recentForecastHistorySection: some View {
        RaceIntelCard {
            VStack(alignment: .leading, spacing: 14) {
                RaceIntelSectionHeader(
                    eyebrow: "LOGBOOK",
                    title: "Recent Forecast History",
                    trailingText: store.theses.isEmpty ? nil : "View All"
                ) {
                    store.navigationPath.append(.history)
                }

                if store.theses.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("No forecasts recorded yet")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                        Text("Submit a Race Thesis for an upcoming Grand Prix to begin tracking accuracy.")
                            .font(.caption)
                            .foregroundStyle(F1.muted)
                    }
                    .padding(.vertical, 6)
                } else {
                    VStack(spacing: 10) {
                        ForEach(store.theses.prefix(3)) { thesis in
                            let breakdown = store.breakdown(for: thesis.raceId)
                            Button {
                                store.navigationPath.append(.analysis(raceId: thesis.raceId))
                            } label: {
                                HStack(spacing: 12) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("R\(thesis.round) · \(thesis.raceName)")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.white)
                                        Text("\(thesis.p1DriverId) · \(thesis.p2DriverId) · \(thesis.p3DriverId)  |  \(thesis.confidence.shortLabel)")
                                            .font(.caption.monospaced())
                                            .foregroundStyle(F1.muted)
                                    }
                                    Spacer()
                                    if let breakdown {
                                        Text("+\(breakdown.totalPoints) pts")
                                            .font(.caption.weight(.bold).monospacedDigit())
                                            .foregroundStyle(breakdown.isVerifiedOfficial ? F1.green : F1.yellow)
                                    } else {
                                        Text("Pending")
                                            .font(.caption.weight(.semibold))
                                            .foregroundStyle(F1.muted)
                                    }
                                    Image(systemName: "chevron.right")
                                        .font(.caption2)
                                        .foregroundStyle(F1.muted)
                                }
                                .padding(12)
                                .background(F1.surfaceHi, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Secondary Modules

    private var secondaryModulesSection: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
            Button {
                store.navigationPath.append(.raceCall)
            } label: {
                RaceIntelCard(padding: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Image(systemName: "scope")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(F1.red)
                        Text("Race Call")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                        Text(store.isDemoMode ? "Pit stops & tyres (Demo)" : "Live status")
                            .font(.caption2)
                            .foregroundStyle(F1.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(.plain)

            Button {
                store.navigationPath.append(.careerRewards)
            } label: {
                RaceIntelCard(padding: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Image(systemName: store.demoCareer.rank.badgeIcon)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(F1.red)
                        Text("Career & Ranks")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                        Text("\(store.demoCareer.demoXP) Demo XP")
                            .font(.caption2)
                            .foregroundStyle(F1.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(.plain)

            Button {
                store.navigationPath.append(.leagues)
            } label: {
                RaceIntelCard(padding: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Image(systemName: "person.3.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(F1.red)
                        Text("Analyst Leagues")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                        Text("\(store.demoLeagues.count) Demo Leagues")
                            .font(.caption2)
                            .foregroundStyle(F1.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(.plain)

            Button {
                store.navigationPath.append(.profile)
            } label: {
                RaceIntelCard(padding: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(F1.red)
                        Text("Analyst Profile")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.white)
                        Text(store.analystProfile.callsign)
                            .font(.caption2)
                            .foregroundStyle(F1.muted)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - Reset Demo Data

    private var resetDemoSection: some View {
        Button {
            store.resetDemoExperience()
        } label: {
            HStack {
                Image(systemName: "arrow.counterclockwise")
                Text("Reset Demo Sample Data")
                    .font(.caption.weight(.semibold))
            }
            .foregroundStyle(F1.muted)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(F1.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
