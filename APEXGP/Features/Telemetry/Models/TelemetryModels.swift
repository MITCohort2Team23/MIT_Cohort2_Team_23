import SwiftUI

enum FlowMetric: String, CaseIterable, Identifiable {
    case speed = "Speed"
    case brake = "Brake"
    case throttle = "Throttle"
    case drs = "DRS"
    case rpm = "RPM"
    case tyrePerformance = "Tyre Performance"

    var id: String { rawValue }

    var yRange: ClosedRange<Double> {
        switch self {
        case .speed: return 40...360
        case .rpm:   return 4000...13500
        default:     return 0...110
        }
    }

    var unit: String {
        switch self {
        case .speed: return "km/h"
        case .rpm:   return "RPM"
        default:     return "%"
        }
    }

    var blurb: String {
        switch self {
        case .speed:
            return "Speed trace (km/h): how fast both drivers travel across the lap."
        case .brake:
            return "Brake trace (%): where and how hard each driver slows down."
        case .throttle:
            return "Throttle trace (%): partial vs full power application out of corners."
        case .drs:
            return "DRS trace (%): active (100%) and inactive (0%) rear-wing states."
        case .rpm:
            return "Engine RPM: gear-by-gear revolutions per minute across the lap."
        case .tyrePerformance:
            return "Estimated tyre condition (%) derived from speed and braking load (live tyre wear sensors not connected)."
        }
    }
}

enum FlowMoment: String, Identifiable, CaseIterable {
    case straight, turn11, turn12
    var id: String { rawValue }
    var title: String {
        switch self { case .straight: "Main Straight"; case .turn11: "Turn 11"; case .turn12: "Exit T12" }
    }
    var icon: String {
        switch self { case .straight: "flag.checkered"; case .turn11: "arrow.turn.down.right"; case .turn12: "arrow.up.right" }
    }
    var accent: Color {
        switch self { case .straight: F1.mclaren; case .turn11: F1.red; case .turn12: F1.purple }
    }
    var scrubT: Double {
        switch self { case .straight: 0.95; case .turn11: 0.62; case .turn12: 0.714 }
    }
}

struct Matchup: Equatable {
    let id = UUID()
    let circuit: GPCircuit
    let a: GPDriver, b: GPDriver
    let colorA: Color, colorB: Color
    let pa: GPProfile, pb: GPProfile
    private let cache: [FlowMetric: [[Double]]]
    private let times: [[Double]]

    static func == (l: Matchup, r: Matchup) -> Bool { l.id == r.id }

    init(circuit: GPCircuit, a: GPDriver, b: GPDriver) {
        self.circuit = circuit; self.a = a; self.b = b
        colorA = a.color
        colorB = a.team == b.team ? Color(hex: "C040FF") : b.color
        let profA = GPProfile.make(a), profB = GPProfile.make(b)
        pa = profA; pb = profB
        let sa = FlowMath.speedSeries(profA, circuitLength: circuit.lengthM)
        let sb = FlowMath.speedSeries(profB, circuitLength: circuit.lengthM)
        cache = Dictionary(uniqueKeysWithValues: FlowMetric.allCases.map {
            ($0, [FlowMath.series($0, speed: sa, drsDelay: 0), FlowMath.series($0, speed: sb, drsDelay: 0.006)])
        })
        times = [FlowMath.time(sa, lap: profA.lap, length: circuit.lengthM),
                 FlowMath.time(sb, lap: profB.lap, length: circuit.lengthM)]
    }

    func series(_ m: FlowMetric, _ i: Int) -> [Double] { cache[m]?[i] ?? [] }
    func color(_ i: Int) -> Color { i == 0 ? colorA : colorB }
    func driver(_ i: Int) -> GPDriver { i == 0 ? a : b }
    func profile(_ i: Int) -> GPProfile { i == 0 ? pa : pb }
    func time(_ i: Int, _ t: Double) -> Double { flowValue(times[i], t) }

    var winner: Int { pa.lap <= pb.lap ? 0 : 1 }
    var gap: Double { abs(pa.lap - pb.lap) }

    func lapString(_ i: Int) -> String {
        let l = profile(i).lap
        let m = Int(l) / 60
        return String(format: "%d:%06.3f", m, l - Double(m * 60))
    }

    func sectorTime(_ i: Int, _ s: Int) -> Double { time(i, Double(s + 1) / 3) - time(i, Double(s) / 3) }
}

// MARK: - 4. TELEMETRY FLOW

enum TelemetryStep: Equatable {
    case circuit, drivers, versus, results
    case moment(FlowMoment)
}

struct FGeo: Equatable {
    let w: CGFloat, h: CGFloat, top: CGFloat
    var plotH: CGFloat { h - top }
    func x(_ t: Double) -> CGFloat { w * CGFloat(t) }
    func y(_ v: Double, _ r: ClosedRange<Double>) -> CGFloat {
        top + plotH * (1 - CGFloat((v - r.lowerBound) / (r.upperBound - r.lowerBound)))
    }
}
