<<<<<<< HEAD
import Foundation
import SwiftUI

enum GridRivalsStep: Equatable {
    case roomSetup
    case circuitSelect
    case strategySetup
    case gridFormation
    case reactionRush
    case raceSimulation
    case finalClassification
}

struct GridRivalDriver: Identifiable, Equatable {
    let id: String
    let slotIndex: Int
    let name: String
    let initials: String
    let shortCode: String
    let color: Color
    let uiColor: UIColor
    let isUser: Bool
    var isReady: Bool
    var strategy: RaceStrategy
    var hasLockedStrategy: Bool
    var reactionMs: Int?
    var didJumpStart: Bool
    var startingGridPosition: Int

    var strategySummary: String {
        let codes = strategy.stintCompounds.map(\.shortCode).joined(separator: " → ")
        let stopLabel = strategy.pitStopCount == 1 ? "1 stop" : "\(strategy.pitStopCount) stops"
        return "\(codes) · \(stopLabel)"
    }

    static func defaultRoster(playerCount: Int, circuit: CircuitData) -> [GridRivalDriver] {
        let totalLaps = circuit.totalLaps
        let mid = max(2, Int((Double(totalLaps) * 0.45).rounded()))
        let p1 = max(2, Int((Double(totalLaps) * 0.30).rounded()))
        let p2 = max(p1 + 2, min(totalLaps - 2, Int((Double(totalLaps) * 0.65).rounded())))

        let all: [GridRivalDriver] = [
            GridRivalDriver(
                id: "YOU",
                slotIndex: 0,
                name: "You",
                initials: "YO",
                shortCode: "YOU",
                color: F1.red,
                uiColor: UIColor(red: 0.90, green: 0.06, blue: 0.12, alpha: 1.0),
                isUser: true,
                isReady: true,
                strategy: RaceStrategy.defaultStrategy(pitStops: 2, totalLaps: totalLaps),
                hasLockedStrategy: false,
                reactionMs: nil,
                didJumpStart: false,
                startingGridPosition: 1
            ),
            GridRivalDriver(
                id: "MAYA",
                slotIndex: 1,
                name: "Maya",
                initials: "MA",
                shortCode: "MAY",
                color: Color(hex: "27F4D2"),
                uiColor: UIColor(red: 0.15, green: 0.95, blue: 0.82, alpha: 1.0),
                isUser: false,
                isReady: true,
                strategy: RaceStrategy(pitStopCount: 2, pitLaps: [p1, p2], stintCompounds: [.soft, .medium, .hard]),
                hasLockedStrategy: true,
                reactionMs: nil,
                didJumpStart: false,
                startingGridPosition: 2
            ),
            GridRivalDriver(
                id: "LEO",
                slotIndex: 2,
                name: "Leo",
                initials: "LE",
                shortCode: "LEO",
                color: F1.mclaren,
                uiColor: UIColor(red: 1.0, green: 0.48, blue: 0.0, alpha: 1.0),
                isUser: false,
                isReady: true,
                strategy: RaceStrategy(pitStopCount: 1, pitLaps: [mid], stintCompounds: [.medium, .hard]),
                hasLockedStrategy: true,
                reactionMs: nil,
                didJumpStart: false,
                startingGridPosition: 3
            ),
            GridRivalDriver(
                id: "NIA",
                slotIndex: 3,
                name: "Nia",
                initials: "NI",
                shortCode: "NIA",
                color: F1.purple,
                uiColor: UIColor(red: 0.62, green: 0.30, blue: 0.95, alpha: 1.0),
                isUser: false,
                isReady: true,
                strategy: RaceStrategy(pitStopCount: 2, pitLaps: [p1 + 1, p2], stintCompounds: [.soft, .soft, .hard]),
                hasLockedStrategy: true,
                reactionMs: nil,
                didJumpStart: false,
                startingGridPosition: 4
            )
        ]

        return Array(all.prefix(playerCount == 2 ? 2 : 4))
    }
}

struct GridRivalCarTelemetry: Identifiable, Equatable {
    let id: String
    let driver: GridRivalDriver
    var position: Int
    var currentLap: Int
    var trackProgress: Double
    var pitBlend: Double
    var isInPit: Bool
    var isInPitBox: Bool
    var compound: TyreCompound
    var pitsCompleted: Int
    var speedKmh: Int
    var totalTime: Double
    var gapToLeader: Double
    var raceDistance: Double
}

struct GridRivalsRaceState: Equatable {
    var currentLap: Int
    var totalLaps: Int
    var elapsedTime: Double
    var cars: [GridRivalCarTelemetry] // Sorted by live running order (P1 first)
    var userCar: GridRivalCarTelemetry?
    var userPosition: Int
    var statusBanner: String?
    var isPaused: Bool
    var speedMultiplier: Double
    var isFinished: Bool
}

struct GridRivalsDriverResult: Identifiable, Equatable {
    let id: String
    let driver: GridRivalDriver
    let finalPosition: Int
    let startingPosition: Int
    let totalTime: Double
    let gapToWinner: Double
    let lapTimes: [Double]

    var fastestLap: Double { lapTimes.min() ?? 0 }
}

struct GridRivalsClassification: Equatable {
    let circuit: CircuitData
    let standings: [GridRivalsDriverResult]
    let winner: GridRivalsDriverResult?
    let insightSummary: String
}
=======
import Foundation
import SwiftUI

enum GridRivalsStep: Equatable {
    case roomSetup
    case circuitSelect
    case strategySetup
    case gridFormation
    case reactionRush
    case raceSimulation
    case finalClassification
}

struct GridRivalDriver: Identifiable, Equatable {
    let id: String
    let slotIndex: Int
    let name: String
    let initials: String
    let shortCode: String
    let color: Color
    let uiColor: UIColor
    let isUser: Bool
    var isReady: Bool
    var strategy: RaceStrategy
    var hasLockedStrategy: Bool
    var reactionMs: Int?
    var didJumpStart: Bool
    var startingGridPosition: Int

    var strategySummary: String {
        let codes = strategy.stintCompounds.map(\.shortCode).joined(separator: " → ")
        let stopLabel = strategy.pitStopCount == 1 ? "1 stop" : "\(strategy.pitStopCount) stops"
        return "\(codes) · \(stopLabel)"
    }

    static func defaultRoster(playerCount: Int, circuit: CircuitData) -> [GridRivalDriver] {
        let totalLaps = circuit.totalLaps
        let mid = max(2, Int((Double(totalLaps) * 0.45).rounded()))
        let p1 = max(2, Int((Double(totalLaps) * 0.30).rounded()))
        let p2 = max(p1 + 2, min(totalLaps - 2, Int((Double(totalLaps) * 0.65).rounded())))

        let all: [GridRivalDriver] = [
            GridRivalDriver(
                id: "YOU",
                slotIndex: 0,
                name: "You",
                initials: "YO",
                shortCode: "YOU",
                color: F1.red,
                uiColor: UIColor(red: 0.90, green: 0.06, blue: 0.12, alpha: 1.0),
                isUser: true,
                isReady: true,
                strategy: RaceStrategy.defaultStrategy(pitStops: 2, totalLaps: totalLaps),
                hasLockedStrategy: false,
                reactionMs: nil,
                didJumpStart: false,
                startingGridPosition: 1
            ),
            GridRivalDriver(
                id: "MAYA",
                slotIndex: 1,
                name: "Maya",
                initials: "MA",
                shortCode: "MAY",
                color: Color(hex: "27F4D2"),
                uiColor: UIColor(red: 0.15, green: 0.95, blue: 0.82, alpha: 1.0),
                isUser: false,
                isReady: true,
                strategy: RaceStrategy(pitStopCount: 2, pitLaps: [p1, p2], stintCompounds: [.soft, .medium, .hard]),
                hasLockedStrategy: true,
                reactionMs: nil,
                didJumpStart: false,
                startingGridPosition: 2
            ),
            GridRivalDriver(
                id: "LEO",
                slotIndex: 2,
                name: "Leo",
                initials: "LE",
                shortCode: "LEO",
                color: F1.mclaren,
                uiColor: UIColor(red: 1.0, green: 0.48, blue: 0.0, alpha: 1.0),
                isUser: false,
                isReady: true,
                strategy: RaceStrategy(pitStopCount: 1, pitLaps: [mid], stintCompounds: [.medium, .hard]),
                hasLockedStrategy: true,
                reactionMs: nil,
                didJumpStart: false,
                startingGridPosition: 3
            ),
            GridRivalDriver(
                id: "NIA",
                slotIndex: 3,
                name: "Nia",
                initials: "NI",
                shortCode: "NIA",
                color: F1.purple,
                uiColor: UIColor(red: 0.62, green: 0.30, blue: 0.95, alpha: 1.0),
                isUser: false,
                isReady: true,
                strategy: RaceStrategy(pitStopCount: 2, pitLaps: [p1 + 1, p2], stintCompounds: [.soft, .soft, .hard]),
                hasLockedStrategy: true,
                reactionMs: nil,
                didJumpStart: false,
                startingGridPosition: 4
            )
        ]

        return Array(all.prefix(playerCount == 2 ? 2 : 4))
    }
}

struct GridRivalCarTelemetry: Identifiable, Equatable {
    let id: String
    let driver: GridRivalDriver
    var position: Int
    var currentLap: Int
    var trackProgress: Double
    var pitBlend: Double
    var isInPit: Bool
    var isInPitBox: Bool
    var compound: TyreCompound
    var pitsCompleted: Int
    var speedKmh: Int
    var totalTime: Double
    var gapToLeader: Double
    var raceDistance: Double
}

struct GridRivalsRaceState: Equatable {
    var currentLap: Int
    var totalLaps: Int
    var elapsedTime: Double
    var cars: [GridRivalCarTelemetry] // Sorted by live running order (P1 first)
    var userCar: GridRivalCarTelemetry?
    var userPosition: Int
    var statusBanner: String?
    var isPaused: Bool
    var speedMultiplier: Double
    var isFinished: Bool
}

struct GridRivalsDriverResult: Identifiable, Equatable {
    let id: String
    let driver: GridRivalDriver
    let finalPosition: Int
    let startingPosition: Int
    let totalTime: Double
    let gapToWinner: Double
    let lapTimes: [Double]

    var fastestLap: Double { lapTimes.min() ?? 0 }
}

struct GridRivalsClassification: Equatable {
    let circuit: CircuitData
    let standings: [GridRivalsDriverResult]
    let winner: GridRivalsDriverResult?
    let insightSummary: String
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
