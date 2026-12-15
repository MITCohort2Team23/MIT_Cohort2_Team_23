//
//  RaceIntelModels.swift
//  f1
//
//  Domain models for the APEX GP Race Intelligence Standings experience.
//

import Foundation
import SwiftUI

// MARK: - Operating Mode & Navigation

enum RaceIntelOperatingMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case demo = "Demo Mode"
    case live = "Live Mode"

    var id: String { rawValue }
}

enum RaceIntelRoute: Hashable {
    case podiumBuilder
    case thesisReview
    case analysis(raceId: String)
    case history
    case predictionDNA
    case raceCall
    case careerRewards
    case leagues
    case profile
}

// MARK: - Data Source Transparency

enum RaceIntelDataSource: String, Codable, Equatable, Sendable {
    case openF1 = "OpenF1 Live API"
    case localDemo = "DEMO DATA · Local Simulator"
    case staticCatalog = "SIMULATED · 2026 Race Catalog"
    case unavailable = "Unavailable"
}

// MARK: - Event & Entry List

struct RaceIntelEvent: Identifiable, Equatable, Hashable, Sendable {
    let id: String
    let round: Int
    let name: String
    let place: String
    let flag: String
    let lengthMeters: Double
    let raceDate: Date
    let predictionDeadline: Date
    let accentHex: String
    let isDemoEvent: Bool

    var isPast: Bool { raceDate < .now }

    func isDeadlinePassed(at now: Date = .now) -> Bool {
        if isDemoEvent { return false }
        return now >= predictionDeadline
    }
}

struct RaceIntelEntryDriver: Identifiable, Codable, Equatable, Hashable, Sendable {
    let id: String              // 3-letter code e.g. "NOR"
    let firstName: String
    let lastName: String
    let fullName: String
    let team: String
    let number: String
    let teamColorHex: String
    let source: RaceIntelDataSource

    var color: Color {
        F1.teamAccent(for: team) ?? Color(hex: teamColorHex)
    }
}

// MARK: - Confidence Record (5-Level, Non-Scoring)

enum RaceIntelConfidenceLevel: Int, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case speculative = 1
    case measured = 2
    case confident = 3
    case high = 4
    case conviction = 5

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .speculative: return "Speculative"
        case .measured:    return "Measured"
        case .confident:   return "Confident"
        case .high:        return "Strong"
        case .conviction:  return "Conviction"
        }
    }

    var shortLabel: String {
        "L\(rawValue) · \(label)"
    }

    var description: String {
        switch self {
        case .speculative: return "High uncertainty; exploratory read on pace or weather."
        case .measured:    return "Moderate read; expecting grid movement or strategy variance."
        case .confident:   return "Solid baseline backed by practice and qualifying pace."
        case .high:        return "Strong conviction in race pace and tyre degradation."
        case .conviction:  return "Maximum conviction across qualifying, pace, and track fit."
        }
    }

    var expectedAccuracy: Double {
        switch self {
        case .speculative: return 0.25
        case .measured:    return 0.40
        case .confident:   return 0.55
        case .high:        return 0.72
        case .conviction:  return 0.85
        }
    }

    var icon: String {
        switch self {
        case .speculative: return "waveform.path.ecg"
        case .measured:    return "gauge.with.dots.needle.33percent"
        case .confident:   return "gauge.with.dots.needle.50percent"
        case .high:        return "gauge.with.dots.needle.67percent"
        case .conviction:  return "scope"
        }
    }
}

// MARK: - Race Call (Permitted Categories Only)

enum RaceIntelCallCategory: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case winnerPitStopCount = "Winner's Pit-Stop Count"
    case winnerFinishingTyre = "Winner's Finishing Tyre Compound"

    var id: String { rawValue }

    var subtitle: String {
        switch self {
        case .winnerPitStopCount:  return "Total pit stops completed by the Grand Prix winner"
        case .winnerFinishingTyre: return "Tyre compound fitted on the winning car at the chequered flag"
        }
    }

    var icon: String {
        switch self {
        case .winnerPitStopCount:  return "wrench.and.screwdriver.fill"
        case .winnerFinishingTyre: return "circle.circle.fill"
        }
    }

    var options: [String] {
        switch self {
        case .winnerPitStopCount:  return ["1 Stop", "2 Stops", "3+ Stops"]
        case .winnerFinishingTyre: return ["Soft", "Medium", "Hard", "Intermediate", "Wet"]
        }
    }
}

struct RaceIntelCallSelection: Codable, Equatable, Hashable, Sendable {
    var winnerPitStopCount: String?
    var winnerFinishingTyre: String?

    var hasAnySelection: Bool {
        winnerPitStopCount != nil || winnerFinishingTyre != nil
    }
}

// MARK: - Race Thesis

enum RaceIntelThesisStatus: String, Codable, Equatable, Hashable, Sendable {
    case submitted
    case locked
    case analyzed
}

struct RaceIntelThesis: Identifiable, Codable, Equatable, Hashable, Sendable {
    let id: UUID
    let raceId: String
    let round: Int
    let raceName: String
    let circuitPlace: String
    var p1DriverId: String
    var p2DriverId: String
    var p3DriverId: String
    var confidence: RaceIntelConfidenceLevel
    var raceCall: RaceIntelCallSelection?
    var notes: String
    var submittedAt: Date
    var lockedAt: Date?
    var status: RaceIntelThesisStatus
    var isDemoSeeded: Bool = false

    func driverId(for slot: PodiumSlot) -> String {
        switch slot {
        case .p1: return p1DriverId
        case .p2: return p2DriverId
        case .p3: return p3DriverId
        }
    }
}

// MARK: - Classification & Scoring

struct RaceIntelOfficialClassification: Equatable, Sendable {
    let raceId: String
    let podiumDriverIds: [String]
    let simulatedWinnerPitStops: String?
    let simulatedWinnerTyre: String?
    let sourceLabel: String
    let finalizedAt: Date?
    let isVerifiedOfficial: Bool
}

enum RaceIntelPickOutcome: Equatable, Sendable {
    case exact(points: Int)
    case podiumPartial(points: Int)
    case miss

    var points: Int {
        switch self {
        case .exact(let p): return p
        case .podiumPartial(let p): return p
        case .miss: return 0
        }
    }

    var label: String {
        switch self {
        case .exact: return "Exact"
        case .podiumPartial: return "Podium"
        case .miss: return "Miss"
        }
    }

    var badgeText: String {
        "+\(points)"
    }

    var icon: String {
        switch self {
        case .exact: return "checkmark.circle.fill"
        case .podiumPartial: return "minus.circle.fill"
        case .miss: return "xmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .exact: return F1.green
        case .podiumPartial: return F1.yellow
        case .miss: return F1.muted
        }
    }
}

struct RaceIntelPickRow: Identifiable, Equatable, Sendable {
    let slot: PodiumSlot
    let predictedDriver: RaceIntelEntryDriver
    let actualDriver: RaceIntelEntryDriver?
    let outcome: RaceIntelPickOutcome

    var id: Int { slot.rawValue }
}

struct RaceIntelScoreBreakdown: Identifiable, Equatable, Sendable {
    let id: UUID
    let raceId: String
    let raceName: String
    let circuitPlace: String
    let rows: [RaceIntelPickRow]
    let confidence: RaceIntelConfidenceLevel
    let totalPoints: Int
    let podiumHitCount: Int
    let exactHitCount: Int
    let officialSource: String
    let finalizedAt: Date?
    let isVerifiedOfficial: Bool
    let simulatedWinnerPitStops: String?
    let simulatedWinnerTyre: String?

    var accuracyPercent: Double {
        Double(podiumHitCount) / 3.0 * 100.0
    }
}

// MARK: - Race IQ & Prediction DNA

struct RaceIntelRaceIQ: Equatable, Sendable {
    let index: Int                  // 0...100 (performance-only, never affected by confidence)
    let tierTitle: String
    let sampleSize: Int
    let minimumSampleSize: Int
    let isCalibrated: Bool
    let isSimulatedPreview: Bool
    let overallAccuracy: Double     // 0...100
    let podiumAccuracy: Double      // 0...100
    let firstPlaceAccuracy: Double  // 0...100
    let exactPositionRate: Double   // 0...100
    let confidenceCalibrationScore: Double // Displayed separately in Prediction DNA only
    let totalPointsEarned: Int

    static let empty = RaceIntelRaceIQ(
        index: 0,
        tierTitle: "Uncalibrated",
        sampleSize: 0,
        minimumSampleSize: 3,
        isCalibrated: false,
        isSimulatedPreview: false,
        overallAccuracy: 0,
        podiumAccuracy: 0,
        firstPlaceAccuracy: 0,
        exactPositionRate: 0,
        confidenceCalibrationScore: 0,
        totalPointsEarned: 0
    )
}

// MARK: - Demo Career Progression, Ranks, Achievements & Profile

enum RaceIntelAnalystRank: Int, CaseIterable, Codable, Identifiable, Comparable, Sendable {
    case rookieAnalyst = 0
    case raceObserver = 1
    case gridStrategist = 2
    case raceMaster = 3
    case apexLegend = 4

    var id: Int { rawValue }

    static func < (lhs: RaceIntelAnalystRank, rhs: RaceIntelAnalystRank) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    var title: String {
        switch self {
        case .rookieAnalyst:  return "Rookie Analyst"
        case .raceObserver:   return "Race Observer"
        case .gridStrategist: return "Grid Strategist"
        case .raceMaster:     return "Race Master"
        case .apexLegend:     return "Apex Legend"
        }
    }

    var minXP: Int {
        switch self {
        case .rookieAnalyst:  return 0
        case .raceObserver:   return 200
        case .gridStrategist: return 450
        case .raceMaster:     return 800
        case .apexLegend:     return 1250
        }
    }

    var badgeIcon: String {
        switch self {
        case .rookieAnalyst:  return "person.badge.clock"
        case .raceObserver:   return "eye.circle.fill"
        case .gridStrategist: return "chart.xyaxis.line"
        case .raceMaster:     return "crown.fill"
        case .apexLegend:     return "flag.checkered.circle.fill"
        }
    }

    var unlockedBenefits: [String] {
        switch self {
        case .rookieAnalyst:  return ["Standard Graphite Frame", "Slot Hit Profile Insight"]
        case .raceObserver:   return ["Racing Red Frame", "Driver & Constructor Trends"]
        case .gridStrategist: return ["Pit Wall Carbon Frame", "High-Conviction Yield Insight"]
        case .raceMaster:     return ["Apex Gold Frame", "Strategy Alignment Insight"]
        case .apexLegend:     return ["Legend Platinum Frame", "Full Historical Pattern Suite"]
        }
    }

    static func rank(for xp: Int) -> RaceIntelAnalystRank {
        allCases.last(where: { xp >= $0.minXP }) ?? .rookieAnalyst
    }

    var nextRank: RaceIntelAnalystRank? {
        RaceIntelAnalystRank(rawValue: rawValue + 1)
    }
}

enum RaceIntelProfileFrame: String, CaseIterable, Codable, Identifiable, Sendable {
    case graphite = "graphite"
    case racingRed = "racing_red"
    case pitWallCarbon = "pit_wall_carbon"
    case apexGold = "apex_gold"
    case legendPlatinum = "legend_platinum"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .graphite:       return "Standard Graphite"
        case .racingRed:      return "Racing Red"
        case .pitWallCarbon:  return "Pit Wall Carbon"
        case .apexGold:       return "Apex Gold"
        case .legendPlatinum: return "Legend Platinum"
        }
    }

    var requiredRank: RaceIntelAnalystRank {
        switch self {
        case .graphite:       return .rookieAnalyst
        case .racingRed:      return .raceObserver
        case .pitWallCarbon:  return .gridStrategist
        case .apexGold:       return .raceMaster
        case .legendPlatinum: return .apexLegend
        }
    }

    var borderColor: Color {
        switch self {
        case .graphite:       return Color.white.opacity(0.16)
        case .racingRed:      return F1.red
        case .pitWallCarbon:  return Color(hex: "64C4FF")
        case .apexGold:       return F1.gold
        case .legendPlatinum: return Color(hex: "27F4D2")
        }
    }
}

enum RaceIntelProfileTheme: String, CaseIterable, Codable, Identifiable, Sendable {
    case charcoal = "charcoal"
    case crimson = "crimson"
    case papaya = "papaya"
    case silverArrows = "silver_arrows"
    case cobalt = "cobalt"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .charcoal:     return "Paddock Charcoal"
        case .crimson:      return "Scuderia Crimson"
        case .papaya:       return "Papaya Telemetry"
        case .silverArrows: return "Petronas Silver"
        case .cobalt:       return "Milton Keynes Cobalt"
        }
    }

    var requiredRank: RaceIntelAnalystRank {
        switch self {
        case .charcoal:     return .rookieAnalyst
        case .crimson:      return .raceObserver
        case .papaya:       return .gridStrategist
        case .silverArrows: return .raceMaster
        case .cobalt:       return .apexLegend
        }
    }

    var accent: Color {
        switch self {
        case .charcoal:     return Color(hex: "8E929E")
        case .crimson:      return Color(hex: "E8002D")
        case .papaya:       return Color(hex: "FF8000")
        case .silverArrows: return Color(hex: "00A19C")
        case .cobalt:       return Color(hex: "3671C6")
        }
    }
}

struct RaceIntelAchievement: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let detail: String
    let icon: String
    let isUnlocked: Bool
    let rewardXP: Int
    let rewardCredits: Int
    let unlockConditionText: String
}

struct RaceIntelAdvancedInsight: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let detail: String
    let metricValue: String?
    let requiredRank: RaceIntelAnalystRank
    let isUnlocked: Bool
}

struct RaceIntelCircuitTrend: Identifiable, Equatable, Sendable {
    let id: String
    let raceName: String
    let points: Int
    let podiumHits: Int
    let exactHits: Int
}

struct RaceIntelDriverTrend: Identifiable, Equatable, Sendable {
    let id: String
    let driverName: String
    let team: String
    let selectionsCount: Int
    let p1Backings: Int
}

enum RaceIntelLeagueCadence: String, CaseIterable, Codable, Identifiable, Sendable {
    case weekly = "Weekly"
    case season = "Season"
    var id: String { rawValue }
}

struct RaceIntelLeagueMember: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let callsign: String
    let team: String
    let rankTitle: String
    var totalPoints: Int
    var movementDelta: Int
    let isCurrentUser: Bool
}

struct RaceIntelDemoLeague: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let name: String
    let inviteCode: String
    let cadence: RaceIntelLeagueCadence
    let description: String
    var members: [RaceIntelLeagueMember]

    var sortedMembers: [RaceIntelLeagueMember] {
        members.sorted {
            if $0.totalPoints != $1.totalPoints { return $0.totalPoints > $1.totalPoints }
            return $0.callsign < $1.callsign
        }
    }

    func currentUserRank() -> Int? {
        guard let idx = sortedMembers.firstIndex(where: { $0.isCurrentUser }) else { return nil }
        return idx + 1
    }
}

struct RaceIntelAnalystProfile: Codable, Equatable, Sendable {
    var callsign: String
    var favoriteTeam: String
    var selectedBadgeIcon: String
    var selectedTitle: String
    var selectedFrame: RaceIntelProfileFrame
    var selectedTheme: RaceIntelProfileTheme
    var showcasedAchievementIds: [String]

    init(
        callsign: String,
        favoriteTeam: String,
        selectedBadgeIcon: String,
        selectedTitle: String,
        selectedFrame: RaceIntelProfileFrame,
        selectedTheme: RaceIntelProfileTheme,
        showcasedAchievementIds: [String]
    ) {
        self.callsign = callsign
        self.favoriteTeam = favoriteTeam
        self.selectedBadgeIcon = selectedBadgeIcon
        self.selectedTitle = selectedTitle
        self.selectedFrame = selectedFrame
        self.selectedTheme = selectedTheme
        self.showcasedAchievementIds = showcasedAchievementIds
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.callsign = try c.decodeIfPresent(String.self, forKey: .callsign) ?? "APEX-01"
        self.favoriteTeam = try c.decodeIfPresent(String.self, forKey: .favoriteTeam) ?? "McLaren"
        self.selectedBadgeIcon = try c.decodeIfPresent(String.self, forKey: .selectedBadgeIcon) ?? "person.badge.clock"
        self.selectedTitle = try c.decodeIfPresent(String.self, forKey: .selectedTitle) ?? "Rookie Analyst"
        self.selectedFrame = try c.decodeIfPresent(RaceIntelProfileFrame.self, forKey: .selectedFrame) ?? .graphite
        self.selectedTheme = try c.decodeIfPresent(RaceIntelProfileTheme.self, forKey: .selectedTheme) ?? .charcoal
        self.showcasedAchievementIds = try c.decodeIfPresent([String].self, forKey: .showcasedAchievementIds) ?? []
    }

    static let defaultProfile = RaceIntelAnalystProfile(
        callsign: "APEX-01",
        favoriteTeam: "McLaren",
        selectedBadgeIcon: "person.badge.clock",
        selectedTitle: "Rookie Analyst",
        selectedFrame: .graphite,
        selectedTheme: .charcoal,
        showcasedAchievementIds: []
    )
}

struct RaceIntelCareerMilestone: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let detail: String
    let isCompleted: Bool
    let rewardLabel: String
}

struct RaceIntelDemoCareerProgress: Equatable, Sendable {
    let rank: RaceIntelAnalystRank
    let demoTier: String
    let demoCredits: Int
    let demoXP: Int
    let nextTierXP: Int
    let thesesSubmitted: Int
    let milestones: [RaceIntelCareerMilestone]
    let achievements: [RaceIntelAchievement]
}
