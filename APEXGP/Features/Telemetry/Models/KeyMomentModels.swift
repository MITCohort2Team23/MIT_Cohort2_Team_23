<<<<<<< HEAD
import SwiftUI

// MARK: - Key Moment Types

enum KeyMomentType: String, Codable, Sendable {
    case brakingAdvantage = "Braking Advantage"
    case apexSpeed = "Apex Speed"
    case cornerExit = "Corner Exit"
    case straightLineSpeed = "Straight-Line Speed"
    case throttleApplication = "Throttle Application"
    case timeGainLoss = "Section Time Delta"

    var icon: String {
        switch self {
        case .brakingAdvantage: return "exclamationmark.octagon.fill"
        case .apexSpeed: return "arrow.turn.down.right"
        case .cornerExit: return "arrow.up.right"
        case .straightLineSpeed: return "flag.checkered"
        case .throttleApplication: return "gauge.with.needle.fill"
        case .timeGainLoss: return "stopwatch.fill"
        }
    }

    var accent: Color {
        switch self {
        case .brakingAdvantage: return F1.red
        case .apexSpeed: return F1.purple
        case .cornerExit: return F1.green
        case .straightLineSpeed: return F1.mclaren
        case .throttleApplication: return F1.yellow
        case .timeGainLoss: return Color(hex: "3671C6")
        }
    }
}

// MARK: - Circuit Section

enum CircuitSectionKind: String, Sendable {
    case corner
    case straight
}

struct CircuitSection: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let kind: CircuitSectionKind
    let tStart: Double
    let tEnd: Double
    let apexT: Double?
    let coordinates: [CGPoint]
}

// MARK: - Aligned Telemetry Sample

struct AlignedTelemetryPoint: Equatable, Sendable {
    let t: Double
    let distanceM: Double
    let speedA: Double
    let speedB: Double
    let brakeA: Double
    let brakeB: Double
    let throttleA: Double
    let throttleB: Double
    let gearA: Double
    let gearB: Double
    let rpmA: Double
    let rpmB: Double
    let timeA: Double
    let timeB: Double
}

// MARK: - Metric Comparison

struct MomentMetricComparison: Identifiable, Equatable, Sendable {
    let id = UUID()
    let label: String
    let unit: String
    let valueA: Double
    let valueB: Double
    let formattedA: String
    let formattedB: String
    let deltaText: String
    let advantageDriverIndex: Int?
}

// MARK: - Key Moment

struct KeyMoment: Identifiable, Equatable {
    let id = UUID()
    let section: CircuitSection
    let type: KeyMomentType
    let title: String
    let shortDescription: String
    let primaryMetricText: String
    let advantageDriverIndex: Int?
    let significanceScore: Double
    let comparisons: [MomentMetricComparison]
    let samples: [AlignedTelemetryPoint]
    let timeDeltaSeconds: Double?
    let explanation: String

    static func == (lhs: KeyMoment, rhs: KeyMoment) -> Bool {
        lhs.id == rhs.id
    }
}
=======
import SwiftUI

// MARK: - Key Moment Types

enum KeyMomentType: String, Codable, Sendable {
    case brakingAdvantage = "Braking Advantage"
    case apexSpeed = "Apex Speed"
    case cornerExit = "Corner Exit"
    case straightLineSpeed = "Straight-Line Speed"
    case throttleApplication = "Throttle Application"
    case timeGainLoss = "Section Time Delta"

    var icon: String {
        switch self {
        case .brakingAdvantage: return "exclamationmark.octagon.fill"
        case .apexSpeed: return "arrow.turn.down.right"
        case .cornerExit: return "arrow.up.right"
        case .straightLineSpeed: return "flag.checkered"
        case .throttleApplication: return "gauge.with.needle.fill"
        case .timeGainLoss: return "stopwatch.fill"
        }
    }

    var accent: Color {
        switch self {
        case .brakingAdvantage: return F1.red
        case .apexSpeed: return F1.purple
        case .cornerExit: return F1.green
        case .straightLineSpeed: return F1.mclaren
        case .throttleApplication: return F1.yellow
        case .timeGainLoss: return Color(hex: "3671C6")
        }
    }
}

// MARK: - Circuit Section

enum CircuitSectionKind: String, Sendable {
    case corner
    case straight
}

struct CircuitSection: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let kind: CircuitSectionKind
    let tStart: Double
    let tEnd: Double
    let apexT: Double?
    let coordinates: [CGPoint]
}

// MARK: - Aligned Telemetry Sample

struct AlignedTelemetryPoint: Equatable, Sendable {
    let t: Double
    let distanceM: Double
    let speedA: Double
    let speedB: Double
    let brakeA: Double
    let brakeB: Double
    let throttleA: Double
    let throttleB: Double
    let gearA: Double
    let gearB: Double
    let rpmA: Double
    let rpmB: Double
    let timeA: Double
    let timeB: Double
}

// MARK: - Metric Comparison

struct MomentMetricComparison: Identifiable, Equatable, Sendable {
    let id = UUID()
    let label: String
    let unit: String
    let valueA: Double
    let valueB: Double
    let formattedA: String
    let formattedB: String
    let deltaText: String
    let advantageDriverIndex: Int?
}

// MARK: - Key Moment

struct KeyMoment: Identifiable, Equatable {
    let id = UUID()
    let section: CircuitSection
    let type: KeyMomentType
    let title: String
    let shortDescription: String
    let primaryMetricText: String
    let advantageDriverIndex: Int?
    let significanceScore: Double
    let comparisons: [MomentMetricComparison]
    let samples: [AlignedTelemetryPoint]
    let timeDeltaSeconds: Double?
    let explanation: String

    static func == (lhs: KeyMoment, rhs: KeyMoment) -> Bool {
        lhs.id == rhs.id
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
