//
//  RaceIntelStore.swift
//  f1
//
//  Main @Observable store for the APEX GP Race Intelligence Standings experience.
//

import Foundation
import SwiftUI

@Observable
final class RaceIntelStore {
    // Navigation path inside Race Intelligence
    var navigationPath: [RaceIntelRoute] = []

    // Operating Mode (Demo Mode vs Live Production Mode)
    var operatingMode: RaceIntelOperatingMode

    // Events & Entry List
    var events: [RaceIntelEvent] = []
    var activeEvent: RaceIntelEvent
    var entryList: [RaceIntelEntryDriver] = []
    var entryListSource: RaceIntelDataSource = .unavailable
    var isLoadingEntryList = false
    var entryListError: String?

    // Draft Podium Forecast Builder state
    var activeSlot: PodiumSlot = .p1
    var draftP1: RaceIntelEntryDriver?
    var draftP2: RaceIntelEntryDriver?
    var draftP3: RaceIntelEntryDriver?
    var draftConfidence: RaceIntelConfidenceLevel = .confident
    var draftRaceCall: RaceIntelCallSelection = RaceIntelCallSelection()
    var draftNotes: String = ""

    // Submission state
    var isSubmitting = false
    var submissionError: String?
    var submissionConfirmedAt: Date?

    // Persisted Theses & Evaluations
    var theses: [RaceIntelThesis] = []
    var breakdownsByRaceId: [String: RaceIntelScoreBreakdown] = [:]
    var verifiedRaceIQ: RaceIntelRaceIQ = .empty
    var demoRaceIQPreview: RaceIntelRaceIQ = .empty
    var demoCareer: RaceIntelDemoCareerProgress
    var advancedInsights: [RaceIntelAdvancedInsight] = []
    var circuitTrends: [RaceIntelCircuitTrend] = []
    var driverTrends: [RaceIntelDriverTrend] = []
    var unlockedAchievementIds: Set<String> = []

    // Analyst Profile & Demo Leagues
    var analystProfile: RaceIntelAnalystProfile
    var demoLeagues: [RaceIntelDemoLeague] = []
    var leagueJoinError: String?
    var leagueJoinSuccess: String?

    private let dataService: RaceIntelDataService

    init(dataService: RaceIntelDataService = RaceIntelDataService()) {
        self.dataService = dataService
        let mode = dataService.loadOperatingMode()
        self.operatingMode = mode
        self.events = dataService.productionEvents()
        self.activeEvent = mode == .demo
            ? dataService.demoUpcomingEvent()
            : dataService.upcomingProductionEvent()
        let loadedTheses = dataService.loadTheses(mode: mode)
        self.theses = loadedTheses
        let loadedProfile = dataService.loadProfile()
        self.analystProfile = loadedProfile
        let savedAchievements = dataService.loadUnlockedAchievementIds()
        self.unlockedAchievementIds = savedAchievements
        self.demoCareer = dataService.mockProvider.demoCareerProgress(
            theses: loadedTheses,
            simulatedBreakdowns: [],
            persistedUnlockedIds: savedAchievements
        )

        if mode == .demo {
            self.entryList = dataService.mockProvider.demoEntryList()
            self.entryListSource = .localDemo
        }

        recomputeAnalytics()
        self.demoLeagues = dataService.loadDemoLeagues(
            profile: loadedProfile,
            userPoints: demoRaceIQPreview.totalPointsEarned,
            rank: demoCareer.rank
        )
        syncUserIntoLeagues()
        hydrateDraftFromExistingThesis()
    }

    var isDemoMode: Bool {
        operatingMode == .demo
    }

    // MARK: - Mode Switching & Demo Reset

    @MainActor
    func setOperatingMode(_ newMode: RaceIntelOperatingMode) async {
        guard operatingMode != newMode else { return }
        operatingMode = newMode
        dataService.saveOperatingMode(newMode)
        activeEvent = newMode == .demo
            ? dataService.demoUpcomingEvent()
            : dataService.upcomingProductionEvent()
        theses = dataService.loadTheses(mode: newMode)
        submissionConfirmedAt = nil
        submissionError = nil
        clearDraft()
        hydrateDraftFromExistingThesis()
        await refreshEntryList()
        recomputeAnalytics()
    }

    func resetDemoExperience() {
        theses = dataService.resetDemoData(existingTheses: theses)
        clearDraft()
        submissionConfirmedAt = nil
        submissionError = nil
        recomputeAnalytics()
        hydrateDraftFromExistingThesis()
    }

    // MARK: - Current Event & Deadline State

    var currentThesis: RaceIntelThesis? {
        theses.first(where: { $0.raceId == activeEvent.id })
    }

    var isDeadlinePassed: Bool {
        if isDemoMode && activeEvent.isDemoEvent {
            return false
        }
        return activeEvent.isDeadlinePassed()
    }

    /// In Demo Mode, the demo Grand Prix remains editable.
    /// In Live Mode, editing locks once the real 30-min-before-race deadline passes
    /// or if a thesis is marked locked.
    var isCurrentEventLocked: Bool {
        if isDemoMode && activeEvent.isDemoEvent {
            return false
        }
        if isDeadlinePassed { return true }
        if let existing = currentThesis, existing.status == .locked { return true }
        return false
    }

    func deadlineCountdown(at now: Date = .now) -> String {
        RaceIntelScoringEngine.countdownText(until: activeEvent.predictionDeadline, from: now)
    }

    var pickedCount: Int {
        [draftP1, draftP2, draftP3].compactMap { $0 }.count
    }

    var canProceedToReview: Bool {
        guard !isCurrentEventLocked,
              !entryList.isEmpty,
              let a = draftP1, let b = draftP2, let c = draftP3 else { return false }
        return Set([a.id, b.id, c.id]).count == 3
    }

    // MARK: - Entry List Loading

    @MainActor
    func refreshEntryList() async {
        guard !isLoadingEntryList else { return }
        isLoadingEntryList = true
        entryListError = nil
        let result = await dataService.fetchEntryList(for: activeEvent, mode: operatingMode)
        entryList = result.drivers
        entryListSource = result.source
        entryListError = result.errorMessage
        isLoadingEntryList = false
    }

    // MARK: - Podium Builder Actions

    func driver(for slot: PodiumSlot) -> RaceIntelEntryDriver? {
        switch slot {
        case .p1: return draftP1
        case .p2: return draftP2
        case .p3: return draftP3
        }
    }

    func assignedSlot(for driver: RaceIntelEntryDriver) -> PodiumSlot? {
        if draftP1?.id == driver.id { return .p1 }
        if draftP2?.id == driver.id { return .p2 }
        if draftP3?.id == driver.id { return .p3 }
        return nil
    }

    func selectDriver(_ driver: RaceIntelEntryDriver, for slot: PodiumSlot) {
        guard !isCurrentEventLocked, !entryList.isEmpty else { return }
        if let existingSlot = assignedSlot(for: driver), existingSlot != slot {
            return
        }
        setDriver(driver, for: slot)
        if let nextEmpty = PodiumSlot.allCases.first(where: { self.driver(for: $0) == nil }) {
            activeSlot = nextEmpty
        }
    }

    func clearSlot(_ slot: PodiumSlot) {
        guard !isCurrentEventLocked else { return }
        setDriver(nil, for: slot)
        activeSlot = slot
    }

    private func setDriver(_ driver: RaceIntelEntryDriver?, for slot: PodiumSlot) {
        switch slot {
        case .p1: draftP1 = driver
        case .p2: draftP2 = driver
        case .p3: draftP3 = driver
        }
    }

    private func clearDraft() {
        draftP1 = nil
        draftP2 = nil
        draftP3 = nil
        draftConfidence = .confident
        draftRaceCall = RaceIntelCallSelection()
        draftNotes = ""
        activeSlot = .p1
    }

    // MARK: - Submission (Editable Until Deadline, Confirmed After Persistence)

    func submitThesis() -> Bool {
        submissionError = nil
        submissionConfirmedAt = nil

        guard !isDeadlinePassed else {
            submissionError = "The prediction deadline for \(activeEvent.name) has passed."
            return false
        }
        guard !entryList.isEmpty else {
            submissionError = "Cannot submit without an event entry list."
            return false
        }
        if !isDemoMode, let existing = currentThesis, existing.status == .locked {
            submissionError = "This Race Thesis is already locked and cannot be modified."
            return false
        }
        guard let p1 = draftP1, let p2 = draftP2, let p3 = draftP3,
              Set([p1.id, p2.id, p3.id]).count == 3 else {
            submissionError = "Select three distinct drivers for P1, P2, and P3."
            return false
        }

        isSubmitting = true
        defer { isSubmitting = false }

        let now = Date()
        let trimmedNotes = draftNotes.trimmingCharacters(in: .whitespacesAndNewlines)
        let callToSave = draftRaceCall.hasAnySelection ? draftRaceCall : nil

        var updatedTheses = theses
        if let existingIndex = updatedTheses.firstIndex(where: { $0.raceId == activeEvent.id }) {
            updatedTheses[existingIndex].p1DriverId = p1.id
            updatedTheses[existingIndex].p2DriverId = p2.id
            updatedTheses[existingIndex].p3DriverId = p3.id
            updatedTheses[existingIndex].confidence = draftConfidence
            updatedTheses[existingIndex].raceCall = callToSave
            updatedTheses[existingIndex].notes = trimmedNotes
            updatedTheses[existingIndex].submittedAt = now
            updatedTheses[existingIndex].status = .submitted
        } else {
            let thesis = RaceIntelThesis(
                id: UUID(),
                raceId: activeEvent.id,
                round: activeEvent.round,
                raceName: activeEvent.name,
                circuitPlace: activeEvent.place,
                p1DriverId: p1.id,
                p2DriverId: p2.id,
                p3DriverId: p3.id,
                confidence: draftConfidence,
                raceCall: callToSave,
                notes: trimmedNotes,
                submittedAt: now,
                lockedAt: nil,
                status: .submitted,
                isDemoSeeded: false
            )
            updatedTheses.insert(thesis, at: 0)
        }

        guard dataService.saveTheses(updatedTheses) else {
            submissionError = "Failed to persist your Race Thesis. Your draft has been preserved—please retry."
            return false
        }

        theses = updatedTheses.sorted { $0.submittedAt > $1.submittedAt }
        submissionConfirmedAt = now
        recomputeAnalytics()
        return true
    }

    // MARK: - Analysis & Analytics

    func thesis(for raceId: String) -> RaceIntelThesis? {
        theses.first(where: { $0.raceId == raceId })
    }

    func breakdown(for raceId: String) -> RaceIntelScoreBreakdown? {
        breakdownsByRaceId[raceId]
    }

    func driverInfo(for driverId: String) -> RaceIntelEntryDriver {
        dataService.displayDriver(for: driverId, entryList: entryList)
    }

    private func recomputeAnalytics() {
        var map: [String: RaceIntelScoreBreakdown] = [:]
        var verifiedBreakdowns: [RaceIntelScoreBreakdown] = []
        var simulatedBreakdowns: [RaceIntelScoreBreakdown] = []

        for idx in theses.indices {
            let t = theses[idx]
            if let classification = dataService.classificationLookup(
                for: t.raceId,
                mode: operatingMode,
                entryList: entryList
            ) {
                let breakdown = RaceIntelScoringEngine.evaluate(
                    thesis: t,
                    classification: classification,
                    roster: entryList
                )
                map[t.raceId] = breakdown
                if classification.isVerifiedOfficial {
                    verifiedBreakdowns.append(breakdown)
                    theses[idx].status = .analyzed
                } else {
                    simulatedBreakdowns.append(breakdown)
                }
            }
        }

        breakdownsByRaceId = map
        verifiedRaceIQ = RaceIntelScoringEngine.computeRaceIQ(from: verifiedBreakdowns, isSimulatedPreview: false)
        demoRaceIQPreview = RaceIntelScoringEngine.computeRaceIQ(from: simulatedBreakdowns, isSimulatedPreview: true)
        let career = dataService.mockProvider.demoCareerProgress(
            theses: theses,
            simulatedBreakdowns: simulatedBreakdowns,
            persistedUnlockedIds: unlockedAchievementIds
        )
        demoCareer = career
        let newlyUnlocked = Set(career.achievements.filter(\.isUnlocked).map(\.id))
        if newlyUnlocked != unlockedAchievementIds {
            unlockedAchievementIds = newlyUnlocked
            dataService.saveUnlockedAchievementIds(newlyUnlocked)
        }
        advancedInsights = dataService.mockProvider.advancedInsights(
            rank: career.rank,
            breakdowns: simulatedBreakdowns,
            theses: theses
        )
        circuitTrends = dataService.mockProvider.circuitTrends(from: simulatedBreakdowns)
        driverTrends = dataService.mockProvider.driverTrends(from: theses)
        syncUserIntoLeagues()
    }

    // MARK: - Profile & Demo Leagues

    func updateProfile(
        callsign: String,
        favoriteTeam: String,
        badgeIcon: String,
        title: String,
        frame: RaceIntelProfileFrame,
        theme: RaceIntelProfileTheme,
        showcasedAchievementIds: [String]
    ) {
        let trimmed = callsign.trimmingCharacters(in: .whitespacesAndNewlines)
        analystProfile.callsign = trimmed.isEmpty ? "APEX-01" : trimmed
        analystProfile.favoriteTeam = favoriteTeam
        analystProfile.selectedBadgeIcon = badgeIcon
        analystProfile.selectedTitle = title
        analystProfile.selectedFrame = frame
        analystProfile.selectedTheme = theme
        analystProfile.showcasedAchievementIds = Array(showcasedAchievementIds.prefix(3))
        dataService.saveProfile(analystProfile)
        syncUserIntoLeagues()
    }

    @discardableResult
    func createDemoLeague(named rawName: String, cadence: RaceIntelLeagueCadence = .season) -> RaceIntelDemoLeague? {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let chars = Array("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")
        let code = String((0..<6).map { _ in chars.randomElement()! })
        let pts = leaguePoints(for: cadence)
        let userMember = RaceIntelLeagueMember(
            id: "user_you",
            callsign: analystProfile.callsign,
            team: analystProfile.favoriteTeam,
            rankTitle: demoCareer.rank.title,
            totalPoints: pts,
            movementDelta: 0,
            isCurrentUser: true
        )
        let league = RaceIntelDemoLeague(
            id: "dlg_\(UUID().uuidString.prefix(8))",
            name: trimmed,
            inviteCode: code,
            cadence: cadence,
            description: "Custom \(cadence.rawValue) Demo Analyst League",
            members: [userMember]
        )
        demoLeagues.insert(league, at: 0)
        dataService.saveDemoLeagues(demoLeagues)
        return league
    }

    func joinDemoLeague(code rawCode: String) -> Bool {
        leagueJoinError = nil
        leagueJoinSuccess = nil
        let normalized = rawCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard !normalized.isEmpty else {
            leagueJoinError = "Enter an invite code (e.g. MONZA1 or SUZUKA)."
            return false
        }
        if let existing = demoLeagues.first(where: { $0.inviteCode.uppercased() == normalized }) {
            leagueJoinError = "Already a member of \(existing.name)."
            return false
        }
        guard var template = dataService.mockProvider.joinableDemoLeague(forCode: normalized) else {
            leagueJoinError = "Unknown demo code. Try MONZA1 or SUZUKA."
            return false
        }
        let userMember = RaceIntelLeagueMember(
            id: "user_you",
            callsign: analystProfile.callsign,
            team: analystProfile.favoriteTeam,
            rankTitle: demoCareer.rank.title,
            totalPoints: leaguePoints(for: template.cadence),
            movementDelta: 1,
            isCurrentUser: true
        )
        if !template.members.contains(where: { $0.isCurrentUser }) {
            template.members.append(userMember)
        }
        demoLeagues.insert(template, at: 0)
        dataService.saveDemoLeagues(demoLeagues)
        leagueJoinSuccess = "Joined \(template.name)!"
        return true
    }

    private func leaguePoints(for cadence: RaceIntelLeagueCadence) -> Int {
        switch cadence {
        case .season:
            return demoRaceIQPreview.totalPointsEarned
        case .weekly:
            if let latestThesis = theses.first, let latest = breakdownsByRaceId[latestThesis.raceId] {
                return latest.totalPoints
            }
            return 0
        }
    }

    private func syncUserIntoLeagues() {
        guard !demoLeagues.isEmpty else { return }
        for i in demoLeagues.indices {
            let pts = leaguePoints(for: demoLeagues[i].cadence)
            if let idx = demoLeagues[i].members.firstIndex(where: { $0.isCurrentUser }) {
                let prevPts = demoLeagues[i].members[idx].totalPoints
                let delta = pts > prevPts ? 1 : demoLeagues[i].members[idx].movementDelta
                demoLeagues[i].members[idx] = RaceIntelLeagueMember(
                    id: "user_you",
                    callsign: analystProfile.callsign,
                    team: analystProfile.favoriteTeam,
                    rankTitle: demoCareer.rank.title,
                    totalPoints: pts,
                    movementDelta: delta,
                    isCurrentUser: true
                )
            }
        }
        dataService.saveDemoLeagues(demoLeagues)
    }

    private func hydrateDraftFromExistingThesis() {
        guard let existing = currentThesis else { return }
        draftP1 = driverInfo(for: existing.p1DriverId)
        draftP2 = driverInfo(for: existing.p2DriverId)
        draftP3 = driverInfo(for: existing.p3DriverId)
        draftConfidence = existing.confidence
        draftRaceCall = existing.raceCall ?? RaceIntelCallSelection()
        draftNotes = existing.notes
    }

    // MARK: - Navigation Helpers

    func resetToHome() {
        navigationPath.removeAll()
    }
}
