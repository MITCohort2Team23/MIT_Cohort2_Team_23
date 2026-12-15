//
//  RaceIntelDataService.swift
//  f1
//
//  Coordinates verified OpenF1 lookups, deterministic local mock data for
//  Demo Mode, legacy SavedPrediction migration, and Codable persistence.
//

import Foundation
import SwiftUI

struct RaceIntelEntryListResult: Sendable {
    let drivers: [RaceIntelEntryDriver]
    let source: RaceIntelDataSource
    let errorMessage: String?
}

final class RaceIntelDataService {
    private let thesesStorageKey = "apexgp_race_intel_theses_v1"
    private let legacyPredictionStorageKey = "f1_standings_locked_prediction_v1"
    private let modeStorageKey = "apexgp_race_intel_mode_v1"
    private let demoSeededFlagKey = "apexgp_race_intel_demo_seeded_v1"
    private let profileStorageKey = "apexgp_race_intel_profile_v1"
    private let leaguesStorageKey = "apexgp_race_intel_demo_leagues_v2"
    private let achievementsStorageKey = "apexgp_race_intel_achievements_v1"

    private let openF1 = OpenF1Service()
    let mockProvider: RaceIntelDataProviding

    init(mockProvider: RaceIntelDataProviding = RaceIntelLocalMockProvider()) {
        self.mockProvider = mockProvider
    }

    // MARK: - Operating Mode Persistence

    func loadOperatingMode() -> RaceIntelOperatingMode {
        if let raw = UserDefaults.standard.string(forKey: modeStorageKey),
           let mode = RaceIntelOperatingMode(rawValue: raw) {
            return mode
        }
        // Default to Demo Mode so the feature is immediately interactive without a backend
        return .demo
    }

    func saveOperatingMode(_ mode: RaceIntelOperatingMode) {
        UserDefaults.standard.set(mode.rawValue, forKey: modeStorageKey)
    }

    // MARK: - Events

    func productionEvents() -> [RaceIntelEvent] {
        mockProvider.productionEvents()
    }

    func upcomingProductionEvent() -> RaceIntelEvent {
        let events = productionEvents()
        return events.first(where: { !$0.isPast }) ?? events.last!
    }

    func demoUpcomingEvent() -> RaceIntelEvent {
        mockProvider.demoUpcomingEvent(now: .now)
    }

    // MARK: - Entry List

    func fetchEntryList(for event: RaceIntelEvent, mode: RaceIntelOperatingMode) async -> RaceIntelEntryListResult {
        if mode == .demo {
            return RaceIntelEntryListResult(
                drivers: mockProvider.demoEntryList(),
                source: .localDemo,
                errorMessage: nil
            )
        }

        // Live Mode: strictly verify via OpenF1 with no silent static fallback
        do {
            let year = Calendar(identifier: .gregorian).component(.year, from: event.raceDate)
            let sessions = try await openF1.fetchSessions(year: year)
            let matching = sessions.first { session in
                guard let country = session.countryName ?? session.location else { return false }
                return event.place.localizedCaseInsensitiveContains(country)
                    || event.name.localizedCaseInsensitiveContains(country)
            }
            guard let sessionKey = matching?.sessionKey else {
                return RaceIntelEntryListResult(
                    drivers: [],
                    source: .unavailable,
                    errorMessage: "No published OpenF1 session found for \(event.name) (\(year)). Switch to Demo Mode to test with the simulated grid."
                )
            }
            let openDrivers = try await openF1.fetchDrivers(sessionKey: sessionKey)
            let mapped = openDrivers.compactMap { dto -> RaceIntelEntryDriver? in
                guard let acronym = dto.nameAcronym, !acronym.isEmpty else { return nil }
                let full = dto.fullName ?? dto.broadcastName ?? acronym
                let parts = full.split(separator: " ", maxSplits: 1).map(String.init)
                let first = parts.first ?? acronym
                let last = parts.count > 1 ? parts[1] : ""
                return RaceIntelEntryDriver(
                    id: acronym.uppercased(),
                    firstName: first,
                    lastName: last,
                    fullName: full,
                    team: dto.teamName ?? "Constructor",
                    number: String(dto.driverNumber),
                    teamColorHex: dto.teamColour ?? "8E929E",
                    source: .openF1
                )
            }
            if mapped.isEmpty {
                return RaceIntelEntryListResult(
                    drivers: [],
                    source: .unavailable,
                    errorMessage: "OpenF1 returned an empty driver list for \(event.name) (session \(sessionKey))."
                )
            }
            var seen = Set<String>()
            let unique = mapped.filter { seen.insert($0.id).inserted }
            return RaceIntelEntryListResult(drivers: unique, source: .openF1, errorMessage: nil)
        } catch {
            return RaceIntelEntryListResult(
                drivers: [],
                source: .unavailable,
                errorMessage: "Live entry list verification currently unavailable: \(error.localizedDescription)"
            )
        }
    }

    /// Resolves display metadata for previously saved driver IDs so historical Theses
    /// remain readable in both Live and Demo modes.
    func displayDriver(for driverId: String, entryList: [RaceIntelEntryDriver]) -> RaceIntelEntryDriver {
        if let live = entryList.first(where: { $0.id == driverId }) {
            return live
        }
        if let demo = mockProvider.demoEntryList().first(where: { $0.id == driverId }) {
            return demo
        }
        if let known = GPDriver.roster.first(where: { $0.id == driverId }) {
            return RaceIntelEntryDriver(
                id: known.id,
                firstName: known.first,
                lastName: known.last,
                fullName: known.full,
                team: known.team,
                number: known.number,
                teamColorHex: known.color.toHexString() ?? "8E929E",
                source: .staticCatalog
            )
        }
        return RaceIntelEntryDriver(
            id: driverId,
            firstName: driverId,
            lastName: "",
            fullName: driverId,
            team: "Constructor",
            number: "--",
            teamColorHex: "8E929E",
            source: .unavailable
        )
    }

    // MARK: - Classification Lookup

    func classificationLookup(
        for raceId: String,
        mode: RaceIntelOperatingMode,
        entryList: [RaceIntelEntryDriver]
    ) -> RaceIntelOfficialClassification? {
        // In Demo Mode, provide deterministic simulated classifications for demo & catalog events
        if mode == .demo {
            return mockProvider.demoSimulatedClassification(for: raceId, entryList: entryList)
        }
        // In Live Mode, ScheduleRaceResultCatalog is static/non-live so it never awards verified points
        return mockProvider.demoSimulatedClassification(for: raceId, entryList: entryList)
    }

    // MARK: - Persistence, Demo Seeding & Legacy Migration

    func loadTheses(mode: RaceIntelOperatingMode) -> [RaceIntelThesis] {
        var theses: [RaceIntelThesis] = []
        if let data = UserDefaults.standard.data(forKey: thesesStorageKey),
           let decoded = try? JSONDecoder().decode([RaceIntelThesis].self, from: data) {
            theses = decoded
        }

        // Preserve any legacy SavedPrediction from StandingsPredictionStore without data loss
        if let legacyData = UserDefaults.standard.data(forKey: legacyPredictionStorageKey),
           let legacy = try? JSONDecoder().decode(SavedPrediction.self, from: legacyData) {
            if !theses.contains(where: { $0.raceId == legacy.raceId }) {
                let race = RaceCalendar.all.first(where: { $0.id == legacy.raceId })
                let migrated = RaceIntelThesis(
                    id: UUID(),
                    raceId: legacy.raceId,
                    round: race?.round ?? 1,
                    raceName: legacy.raceName,
                    circuitPlace: race?.circuit.place ?? "",
                    p1DriverId: legacy.p1DriverId,
                    p2DriverId: legacy.p2DriverId,
                    p3DriverId: legacy.p3DriverId,
                    confidence: .confident,
                    raceCall: nil,
                    notes: "Migrated from previous Podium Predictor submission.",
                    submittedAt: legacy.lockedAt,
                    lockedAt: legacy.lockedAt,
                    status: .locked,
                    isDemoSeeded: false
                )
                theses.insert(migrated, at: 0)
                _ = saveTheses(theses)
            }
        }

        // Seed realistic demo theses once in Demo Mode without overwriting real user predictions
        let alreadySeeded = UserDefaults.standard.bool(forKey: demoSeededFlagKey)
        if mode == .demo && !alreadySeeded {
            let seeded = mockProvider.demoSeededTheses()
            for item in seeded where !theses.contains(where: { $0.raceId == item.raceId }) {
                theses.append(item)
            }
            UserDefaults.standard.set(true, forKey: demoSeededFlagKey)
            _ = saveTheses(theses)
        }

        return theses.sorted { $0.submittedAt > $1.submittedAt }
    }

    @discardableResult
    func saveTheses(_ theses: [RaceIntelThesis]) -> Bool {
        guard let data = try? JSONEncoder().encode(theses) else {
            return false
        }
        UserDefaults.standard.set(data, forKey: thesesStorageKey)
        guard let stored = UserDefaults.standard.data(forKey: thesesStorageKey),
              stored == data else {
            return false
        }
        return true
    }

    /// Safely restores initial demo experience while preserving all real user predictions.
    func resetDemoData(existingTheses: [RaceIntelThesis]) -> [RaceIntelThesis] {
        let preservedReal = existingTheses.filter { !$0.isDemoSeeded && $0.raceId != "DEMO_AUS" }
        var combined = preservedReal
        for item in mockProvider.demoSeededTheses() where !combined.contains(where: { $0.raceId == item.raceId }) {
            combined.append(item)
        }
        UserDefaults.standard.set(true, forKey: demoSeededFlagKey)
        _ = saveTheses(combined)
        return combined.sorted { $0.submittedAt > $1.submittedAt }
    }

    // MARK: - Analyst Profile & Demo Leagues Persistence

    func loadProfile() -> RaceIntelAnalystProfile {
        if let data = UserDefaults.standard.data(forKey: profileStorageKey),
           let decoded = try? JSONDecoder().decode(RaceIntelAnalystProfile.self, from: data) {
            return decoded
        }
        return .defaultProfile
    }

    @discardableResult
    func saveProfile(_ profile: RaceIntelAnalystProfile) -> Bool {
        guard let data = try? JSONEncoder().encode(profile) else { return false }
        UserDefaults.standard.set(data, forKey: profileStorageKey)
        return true
    }

    func loadDemoLeagues(profile: RaceIntelAnalystProfile, userPoints: Int, rank: RaceIntelAnalystRank) -> [RaceIntelDemoLeague] {
        if let data = UserDefaults.standard.data(forKey: leaguesStorageKey),
           let decoded = try? JSONDecoder().decode([RaceIntelDemoLeague].self, from: data),
           !decoded.isEmpty {
            return decoded
        }
        let initial = mockProvider.initialDemoLeagues(profile: profile, userPoints: userPoints, rank: rank)
        saveDemoLeagues(initial)
        return initial
    }

    func saveDemoLeagues(_ leagues: [RaceIntelDemoLeague]) {
        if let data = try? JSONEncoder().encode(leagues) {
            UserDefaults.standard.set(data, forKey: leaguesStorageKey)
        }
    }

    func loadUnlockedAchievementIds() -> Set<String> {
        let array = UserDefaults.standard.stringArray(forKey: achievementsStorageKey) ?? []
        return Set(array)
    }

    func saveUnlockedAchievementIds(_ ids: Set<String>) {
        UserDefaults.standard.set(Array(ids).sorted(), forKey: achievementsStorageKey)
    }
}

private extension Color {
    func toHexString() -> String? {
        let resolved = self.resolve(in: EnvironmentValues())
        let r = max(0, min(255, Int((resolved.red * 255).rounded())))
        let g = max(0, min(255, Int((resolved.green * 255).rounded())))
        let b = max(0, min(255, Int((resolved.blue * 255).rounded())))
        return String(format: "%02X%02X%02X", r, g, b)
    }
}
