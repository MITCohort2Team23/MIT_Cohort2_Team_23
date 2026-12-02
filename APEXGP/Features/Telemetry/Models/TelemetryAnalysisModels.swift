import Foundation
import SwiftUI

enum TelemetryChannel: String, CaseIterable, Sendable {
    case speed
    case throttle
    case brake
    case rpm
    case gear
    case drs
}

struct TelemetrySample: Identifiable, Equatable, Sendable {
    let id: Int
    let distanceM: Double
    let elapsedTimeS: Double?
    let speedKmh: Double
    let throttlePercent: Double?
    let brakePercent: Double?
    let rpm: Double?
    let gear: Double?
    let drs: Double?
    let x: Double?
    let y: Double?
}

struct QualifyingLap: Equatable, Sendable {
    let lapNumber: Int?
    let lapTimeS: Double?
    let source: String
    let availableChannels: Set<TelemetryChannel>
    let samples: [TelemetrySample]
}

struct DriverTelemetry: Equatable, Sendable {
    let driverCode: String
    let driverName: String
    let lap: QualifyingLap

    var lapNumber: Int? { lap.lapNumber }
    var lapTimeS: Double? { lap.lapTimeS }
    var source: String { lap.source }
    var availableChannels: Set<TelemetryChannel> { lap.availableChannels }
    var samples: [TelemetrySample] { lap.samples }
}

struct TrackCoordinate: Equatable, Sendable {
    let distanceM: Double
    let x: Double
    let y: Double
}

struct TrackCorner: Identifiable, Equatable, Sendable {
    let number: String
    let distanceM: Double
    let x: Double
    let y: Double

    var id: String { "\(number)-\(Int(distanceM.rounded()))" }
    var name: String { "Turn \(number)" }
}

struct CircuitGeometry: Equatable, Sendable {
    let circuitId: String
    let lapDistanceM: Double
    let coordinates: [TrackCoordinate]
    let corners: [TrackCorner]
    let source: String

    var isDrawable: Bool { coordinates.count >= 2 }
}

enum KeyMomentKind: String, CaseIterable, Sendable {
    case speedAdvantage
    case brakingPoint
    case minimumCornerSpeed
    case cornerExit
    case accelerationAdvantage
    case topSpeed
    case lapTimeChange

    var title: String {
        switch self {
        case .speedAdvantage: "Speed Advantage"
        case .brakingPoint: "Braking Point"
        case .minimumCornerSpeed: "Minimum Corner Speed"
        case .cornerExit: "Corner Exit"
        case .accelerationAdvantage: "Acceleration Advantage"
        case .topSpeed: "Top Speed"
        case .lapTimeChange: "Lap Time Change"
        }
    }

    var symbol: String {
        switch self {
        case .speedAdvantage: "speedometer"
        case .brakingPoint: "b.circle"
        case .minimumCornerSpeed: "arrow.turn.down.right"
        case .cornerExit: "arrow.up.right"
        case .accelerationAdvantage: "speedometer"
        case .topSpeed: "bolt"
        case .lapTimeChange: "stopwatch"
        }
    }
}

struct KeyMoment: Identifiable, Equatable, Sendable {
    let id: String
    let kind: KeyMomentKind
    let sectionName: String
    let distanceStartM: Double
    let distanceEndM: Double
    let driverACode: String
    let driverBCode: String
    let driverAValue: Double?
    let driverBValue: Double?
    let difference: Double?
    let unit: String
    let advantageDriverCode: String?
    let timeDeltaStartS: Double?
    let timeDeltaEndS: Double?

    var distanceMidpointM: Double { (distanceStartM + distanceEndM) / 2 }
}

struct TelemetryComparison: Equatable, Sendable {
    let circuitName: String
    let sessionTitle: String
    let driverA: DriverTelemetry
    let driverB: DriverTelemetry
    let geometry: CircuitGeometry?
    let distanceGridM: [Double]
    let distanceSource: String

    var hasMeasuredDistance: Bool { distanceSource == "FastF1 car telemetry distance" }
}

struct KeyMomentDetectionConfiguration: Sendable {
    var minimumSpeedDifferenceKmh = 5.0
    var minimumSpeedEventDistanceM = 100.0
    var minimumCornerSpeedDifferenceKmh = 2.0
    var minimumBrakePointDifferenceM = 15.0
    var brakeThresholdPercent = 10.0
    var cornerWindowRadiusM = 120.0
    var cornerExitDistanceM = 120.0
    var minimumCornerExitAccelerationDifferenceKmh = 3.0
    var minimumLapTimeChangeS = 0.05
}

enum TelemetryAnalysisError: LocalizedError {
    case insufficientSpeedData
    case noOverlappingDistance
    case measuredDistanceUnavailable

    var errorDescription: String? {
        switch self {
        case .insufficientSpeedData:
            "Not enough valid speed telemetry to compare these laps."
        case .noOverlappingDistance:
            "The selected laps do not have an overlapping distance range."
        case .measuredDistanceUnavailable:
            "This provider does not include measured lap distance, so distance-based events cannot be verified."
        }
    }
}
