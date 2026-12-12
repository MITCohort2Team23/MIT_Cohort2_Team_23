<<<<<<< HEAD
//
//  StandingsPredictionModels.swift
//  f1
//
//  Modular models, scoring engine, and local persistence for the Standings
//  Podium Predictor user flow. Sample prototype data is clearly isolated so
//  it can be swapped for a live backend later.
//

import Foundation
import SwiftUI

// MARK: - Navigation & Categories

enum StandingsTabMode: String, CaseIterable, Identifiable {
    case predictor = "Predictor"
    case drivers   = "Drivers"
    var id: String { rawValue }
}

enum StandingsFlowStep: Equatable {
    case makePicks
    case predictionLocked
    case raceResults
    case leaderboard(LeaderboardCategory)
    case groupDetail(String) // group id
}

enum LeaderboardCategory: String, CaseIterable, Identifiable {
    case global  = "Global"
    case friends = "Friends"
    case groups  = "Groups"
    var id: String { rawValue }
}

// MARK: - Prediction Models

enum PodiumSlot: Int, CaseIterable, Codable, Identifiable {
    case p1 = 1
    case p2 = 2
    case p3 = 3

    var id: Int { rawValue }
    var label: String { "P\(rawValue)" }
    var title: String {
        switch self {
        case .p1: return "1st Place"
        case .p2: return "2nd Place"
        case .p3: return "3rd Place"
        }
    }
}

struct SavedPrediction: Codable, Equatable {
    let raceId: String
    let raceName: String
    let p1DriverId: String
    let p2DriverId: String
    let p3DriverId: String
    let lockedAt: Date

    func driverId(for slot: PodiumSlot) -> String {
        switch slot {
        case .p1: return p1DriverId
        case .p2: return p2DriverId
        case .p3: return p3DriverId
        }
    }
}

enum PickMatchOutcome: Equatable {
    case exact(points: Int)
    case podiumWrongSpot(points: Int)
    case miss

    var points: Int {
        switch self {
        case .exact(let pts): return pts
        case .podiumWrongSpot(let pts): return pts
        case .miss: return 0
        }
    }

    var badgeText: String {
        switch self {
        case .exact(let pts): return "+\(pts)"
        case .podiumWrongSpot(let pts): return "+\(pts)"
        case .miss: return "+0"
        }
    }

    var icon: String {
        switch self {
        case .exact: return "checkmark.circle.fill"
        case .podiumWrongSpot: return "minus.circle.fill"
        case .miss: return "xmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .exact: return F1.green
        case .podiumWrongSpot: return F1.yellow
        case .miss: return F1.muted
        }
    }
}

struct ScoredPickRow: Identifiable, Equatable {
    let slot: PodiumSlot
    let predictedDriver: GPDriver
    let actualDriver: GPDriver
    let outcome: PickMatchOutcome
    let longShotBonus: Int

    var id: Int { slot.rawValue }
    var totalPoints: Int { outcome.points + longShotBonus }
}

struct RaceResultSummary: Equatable {
    let raceName: String
    let circuitPlace: String
    let rows: [ScoredPickRow]
    let perfectPodiumBonus: Int
    let isSampleResult: Bool

    var totalPointsEarned: Int {
        rows.reduce(0) { $0 + $1.totalPoints } + perfectPodiumBonus
    }

    var pointsBreakdownText: String {
        let parts = rows.map { "\($0.totalPoints)" } + (perfectPodiumBonus > 0 ? ["\(perfectPodiumBonus)"] : [])
        return parts.joined(separator: " + ") + " = \(totalPointsEarned)"
    }
}

// MARK: - Leaderboard & Group Models

struct LeaderboardEntry: Identifiable, Codable, Equatable {
    let id: String
    let username: String
    let initials: String
    let avatarHex: String
    var totalPoints: Int
    var weeklyPoints: Int
    let isCurrentUser: Bool
    /// Recent race outcomes: "exact", "partial", "miss"
    let recentForm: [String]
}

struct PredictionGroup: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let inviteCode: String
    let iconName: String
    let accentHex: String
    var members: [LeaderboardEntry]

    var sortedMembers: [LeaderboardEntry] {
        members.sorted {
            if $0.totalPoints != $1.totalPoints { return $0.totalPoints > $1.totalPoints }
            return $0.username < $1.username
        }
    }

    func currentUserRank() -> Int? {
        guard let idx = sortedMembers.firstIndex(where: { $0.isCurrentUser }) else { return nil }
        return idx + 1
    }
}

// MARK: - Scoring Rules

enum PredictionScoring {
    static let exactPositionPoints = 10
    static let podiumWrongSpotPoints = 4
    static let perfectPodiumBonus = 10
    static let longShotBonusPoints = 5

    /// Drivers outside the top 6 in the demo standings table qualify as long-shot picks.
    static let longShotDriverIDs: Set<String> = {
        let sorted = StandingsView.table.map(\.driver.id)
        return Set(sorted.dropFirst(6))
    }()

    static func isLongShot(_ driver: GPDriver) -> Bool {
        longShotDriverIDs.contains(driver.id)
    }

    static func evaluate(
        prediction: SavedPrediction,
        actualPodium: [GPDriver],
        raceName: String,
        circuitPlace: String
    ) -> RaceResultSummary {
        let driverById = Dictionary(uniqueKeysWithValues: GPDriver.roster.map { ($0.id, $0) })
        let actualIds = actualPodium.map(\.id)

        var rows: [ScoredPickRow] = []
        var exactCount = 0

        for (index, slot) in PodiumSlot.allCases.enumerated() {
            let predId = prediction.driverId(for: slot)
            let predicted = driverById[predId] ?? GPDriver.roster[0]
            let actual = actualPodium.indices.contains(index) ? actualPodium[index] : GPDriver.roster[index]

            let outcome: PickMatchOutcome
            let bonus: Int

            if predId == actual.id {
                outcome = .exact(points: exactPositionPoints)
                exactCount += 1
                bonus = isLongShot(predicted) ? longShotBonusPoints : 0
            } else if actualIds.contains(predId) {
                outcome = .podiumWrongSpot(points: podiumWrongSpotPoints)
                bonus = isLongShot(predicted) ? longShotBonusPoints : 0
            } else {
                outcome = .miss
                bonus = 0
            }

            rows.append(ScoredPickRow(
                slot: slot,
                predictedDriver: predicted,
                actualDriver: actual,
                outcome: outcome,
                longShotBonus: bonus
            ))
        }

        let perfectBonus = (exactCount == 3) ? perfectPodiumBonus : 0
        return RaceResultSummary(
            raceName: raceName,
            circuitPlace: circuitPlace,
            rows: rows,
            perfectPodiumBonus: perfectBonus,
            isSampleResult: true
        )
    }
}

=======
//
//  StandingsPredictionModels.swift
//  f1
//
//  Modular models, scoring engine, and local persistence for the Standings
//  Podium Predictor user flow. Sample prototype data is clearly isolated so
//  it can be swapped for a live backend later.
//

import Foundation
import SwiftUI

// MARK: - Navigation & Categories

enum StandingsTabMode: String, CaseIterable, Identifiable {
    case predictor = "Predictor"
    case drivers   = "Drivers"
    var id: String { rawValue }
}

enum StandingsFlowStep: Equatable {
    case makePicks
    case predictionLocked
    case raceResults
    case leaderboard(LeaderboardCategory)
    case groupDetail(String) // group id
}

enum LeaderboardCategory: String, CaseIterable, Identifiable {
    case global  = "Global"
    case friends = "Friends"
    case groups  = "Groups"
    var id: String { rawValue }
}

// MARK: - Prediction Models

enum PodiumSlot: Int, CaseIterable, Codable, Identifiable {
    case p1 = 1
    case p2 = 2
    case p3 = 3

    var id: Int { rawValue }
    var label: String { "P\(rawValue)" }
    var title: String {
        switch self {
        case .p1: return "1st Place"
        case .p2: return "2nd Place"
        case .p3: return "3rd Place"
        }
    }
}

struct SavedPrediction: Codable, Equatable {
    let raceId: String
    let raceName: String
    let p1DriverId: String
    let p2DriverId: String
    let p3DriverId: String
    let lockedAt: Date

    func driverId(for slot: PodiumSlot) -> String {
        switch slot {
        case .p1: return p1DriverId
        case .p2: return p2DriverId
        case .p3: return p3DriverId
        }
    }
}

enum PickMatchOutcome: Equatable {
    case exact(points: Int)
    case podiumWrongSpot(points: Int)
    case miss

    var points: Int {
        switch self {
        case .exact(let pts): return pts
        case .podiumWrongSpot(let pts): return pts
        case .miss: return 0
        }
    }

    var badgeText: String {
        switch self {
        case .exact(let pts): return "+\(pts)"
        case .podiumWrongSpot(let pts): return "+\(pts)"
        case .miss: return "+0"
        }
    }

    var icon: String {
        switch self {
        case .exact: return "checkmark.circle.fill"
        case .podiumWrongSpot: return "minus.circle.fill"
        case .miss: return "xmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .exact: return F1.green
        case .podiumWrongSpot: return F1.yellow
        case .miss: return F1.muted
        }
    }
}

struct ScoredPickRow: Identifiable, Equatable {
    let slot: PodiumSlot
    let predictedDriver: GPDriver
    let actualDriver: GPDriver
    let outcome: PickMatchOutcome
    let longShotBonus: Int

    var id: Int { slot.rawValue }
    var totalPoints: Int { outcome.points + longShotBonus }
}

struct RaceResultSummary: Equatable {
    let raceName: String
    let circuitPlace: String
    let rows: [ScoredPickRow]
    let perfectPodiumBonus: Int
    let isSampleResult: Bool

    var totalPointsEarned: Int {
        rows.reduce(0) { $0 + $1.totalPoints } + perfectPodiumBonus
    }

    var pointsBreakdownText: String {
        let parts = rows.map { "\($0.totalPoints)" } + (perfectPodiumBonus > 0 ? ["\(perfectPodiumBonus)"] : [])
        return parts.joined(separator: " + ") + " = \(totalPointsEarned)"
    }
}

// MARK: - Leaderboard & Group Models

struct LeaderboardEntry: Identifiable, Codable, Equatable {
    let id: String
    let username: String
    let initials: String
    let avatarHex: String
    var totalPoints: Int
    var weeklyPoints: Int
    let isCurrentUser: Bool
    /// Recent race outcomes: "exact", "partial", "miss"
    let recentForm: [String]
}

struct PredictionGroup: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let inviteCode: String
    let iconName: String
    let accentHex: String
    var members: [LeaderboardEntry]

    var sortedMembers: [LeaderboardEntry] {
        members.sorted {
            if $0.totalPoints != $1.totalPoints { return $0.totalPoints > $1.totalPoints }
            return $0.username < $1.username
        }
    }

    func currentUserRank() -> Int? {
        guard let idx = sortedMembers.firstIndex(where: { $0.isCurrentUser }) else { return nil }
        return idx + 1
    }
}

// MARK: - Scoring Rules

enum PredictionScoring {
    static let exactPositionPoints = 10
    static let podiumWrongSpotPoints = 4
    static let perfectPodiumBonus = 10
    static let longShotBonusPoints = 5

    /// Drivers outside the top 6 in the demo standings table qualify as long-shot picks.
    static let longShotDriverIDs: Set<String> = {
        let sorted = StandingsView.table.map(\.driver.id)
        return Set(sorted.dropFirst(6))
    }()

    static func isLongShot(_ driver: GPDriver) -> Bool {
        longShotDriverIDs.contains(driver.id)
    }

    static func evaluate(
        prediction: SavedPrediction,
        actualPodium: [GPDriver],
        raceName: String,
        circuitPlace: String
    ) -> RaceResultSummary {
        let driverById = Dictionary(uniqueKeysWithValues: GPDriver.roster.map { ($0.id, $0) })
        let actualIds = actualPodium.map(\.id)

        var rows: [ScoredPickRow] = []
        var exactCount = 0

        for (index, slot) in PodiumSlot.allCases.enumerated() {
            let predId = prediction.driverId(for: slot)
            let predicted = driverById[predId] ?? GPDriver.roster[0]
            let actual = actualPodium.indices.contains(index) ? actualPodium[index] : GPDriver.roster[index]

            let outcome: PickMatchOutcome
            let bonus: Int

            if predId == actual.id {
                outcome = .exact(points: exactPositionPoints)
                exactCount += 1
                bonus = isLongShot(predicted) ? longShotBonusPoints : 0
            } else if actualIds.contains(predId) {
                outcome = .podiumWrongSpot(points: podiumWrongSpotPoints)
                bonus = isLongShot(predicted) ? longShotBonusPoints : 0
            } else {
                outcome = .miss
                bonus = 0
            }

            rows.append(ScoredPickRow(
                slot: slot,
                predictedDriver: predicted,
                actualDriver: actual,
                outcome: outcome,
                longShotBonus: bonus
            ))
        }

        let perfectBonus = (exactCount == 3) ? perfectPodiumBonus : 0
        return RaceResultSummary(
            raceName: raceName,
            circuitPlace: circuitPlace,
            rows: rows,
            perfectPodiumBonus: perfectBonus,
            isSampleResult: true
        )
    }
}

>>>>>>> a8465e09837115a82c87016604c71738d774ef19
