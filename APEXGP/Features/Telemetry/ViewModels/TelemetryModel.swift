import SwiftUI

// MARK: - 5. TELEMETRY MATHS ENGINE

/// Smooth, monotone curve through every anchor.
struct MonoCubic {
    let xs: [Double], ys: [Double], ms: [Double]

    init(_ pts: [(Double, Double)]) {
        let X = pts.map(\.0), Y = pts.map(\.1)
        let n = X.count
        precondition(n >= 2)
        var d = [Double](repeating: 0, count: n - 1)
        for i in 0..<(n - 1) { d[i] = (Y[i + 1] - Y[i]) / (X[i + 1] - X[i]) }
        var m = [Double](repeating: 0, count: n)
        m[0] = d[0]; m[n - 1] = d[n - 2]
        if n > 2 {
            for i in 1..<(n - 1) { m[i] = d[i - 1] * d[i] <= 0 ? 0 : (d[i - 1] + d[i]) / 2 }
        }
        for i in 0..<(n - 1) {
            if d[i] == 0 { m[i] = 0; m[i + 1] = 0 } else {
                let a = m[i] / d[i], b = m[i + 1] / d[i]
                let s = a * a + b * b
                if s > 9 { let tau = 3 / s.squareRoot(); m[i] = tau * a * d[i]; m[i + 1] = tau * b * d[i] }
            }
        }
        xs = X; ys = Y; ms = m
    }

    func value(_ x: Double) -> Double {
        var i = 0
        while i < xs.count - 2 && x > xs[i + 1] { i += 1 }
        let h = xs[i + 1] - xs[i]
        let t = (x - xs[i]) / h, t2 = t * t, t3 = t2 * t
        return (2 * t3 - 3 * t2 + 1) * ys[i] + (t3 - 2 * t2 + t) * h * ms[i]
             + (-2 * t3 + 3 * t2) * ys[i + 1] + (t3 - t2) * h * ms[i + 1]
    }
}

enum FlowMath {
    static let count = 201
    static let drs: [(Double, Double)] = [(0.0, 0.07), (0.49, 0.55), (0.89, 1.0)]

    static func anchors(_ p: GPProfile, circuitLength: Double) -> [(Double, Double)] {
        let top = p.top, s = top / 342, k = p.cornerK
        func r(_ v: Double) -> Double { min(v * s, top - 4) }
        func a(_ v: Double) -> Double { v * k }
        let len = max(circuitLength, 1)
        return [
            (0.000, top - 10), (0.035, top - 3), (0.070, top), (0.092, r(300)), (0.106, r(170)),
            (0.120, a(118)), (0.146, r(190)), (0.176, r(255)), (0.198, r(262)), (0.215, r(205)),
            (0.230, a(164)), (0.262, r(236)), (0.300, r(292)), (0.322, r(205)), (0.340, a(96)),
            (0.366, r(172)), (0.402, r(272)), (0.440, r(302)), (0.456, r(215)), (0.470, a(142)),
            (0.500, r(250)), (0.525, r(316)), (0.548, r(332)), (0.565, r(322)), (0.581, p.t11Brake),
            (0.620, p.t11Apex), (0.647, p.t11Exit), (0.668, r(215)), (0.695, a(118)), (0.705, p.t12Exit),
            (0.705 + 50 / len, p.t12p50), (0.705 + 100 / len, p.t12p100),
            (0.760, r(285)), (0.800, r(308)), (0.822, r(316)), (0.842, r(228)), (0.858, a(205)),
            (0.890, r(290)), (0.925, r(332)), (0.955, top), (1.000, top - 10)
        ]
    }

    static func speedSeries(_ p: GPProfile, circuitLength: Double) -> [Double] {
        let f = MonoCubic(anchors(p, circuitLength: circuitLength))
        return (0..<count).map { f.value(Double($0) / Double(count - 1)) }
    }

    static func smooth(_ a: [Double], window: Int = 2) -> [Double] {
        a.indices.map { i in
            let lo = max(0, i - window), hi = min(a.count - 1, i + window)
            return a[lo...hi].reduce(0, +) / Double(hi - lo + 1)
        }
    }

    static func brake(_ s: [Double]) -> [Double] {
        var out = [Double](repeating: 0, count: s.count)
        for i in 1..<s.count { out[i] = min(100, max(0, (s[i - 1] - s[i]) * 3.5)) }
        return smooth(out)
    }

    static func series(_ m: FlowMetric, speed s: [Double], drsDelay: Double) -> [Double] {
        switch m {
        case .speed: return s
        case .brake: return brake(s)
        case .throttle:
            let b = brake(s)
            return smooth(s.indices.map { i in
                let base = max(0, 100 - b[i] * 1.3)
                return s[i] < 130 ? base * 0.62 : base
            })
        case .drs:
            return smooth((0..<count).map { i in
                let t = Double(i) / Double(count - 1)
                return drs.contains { t >= $0.0 + drsDelay && t <= $0.1 } ? 100 : 0
            })
        case .rpm:
            // Realistic F1 8-speed gearbox RPM curve derived from speed
            return smooth(s.map { spd in
                let gearBand = 42.0
                let inGear = (spd.truncatingRemainder(dividingBy: gearBand)) / gearBand
                let baseRpm = 6200.0 + (spd / 350.0) * 4400.0 + inGear * 2100.0
                return min(13000.0, max(4500.0, baseRpm))
            }, window: 1)
        case .tyrePerformance:
            // Estimated tyre condition (%) over lap distance from cornering & braking load
            let b = brake(s)
            var condition = 100.0
            var out: [Double] = []
            out.reserveCapacity(s.count)
            for i in s.indices {
                let load = (b[i] * 0.0014) + (s[i] > 260 ? 0.045 : 0.025)
                condition = max(72.0, condition - load)
                out.append(condition)
            }
            return smooth(out, window: 2)
        }
    }

    static func time(_ s: [Double], lap: Double, length: Double) -> [Double] {
        let ds = length / Double(s.count - 1)
        var raw = [Double](repeating: 0, count: s.count)
        for i in 1..<s.count { raw[i] = raw[i - 1] + ds / (max((s[i] + s[i - 1]) / 2, 30) / 3.6) }
        let k = lap / raw[s.count - 1]
        return raw.map { $0 * k }
    }
}


/// Lives in RootTabView so switching tabs never loses your place.
@Observable
final class TelemetryModel {
    var step: TelemetryStep = .circuit
    var circuit: GPCircuit = GPCircuit.all[0]
    var you: GPDriver?
    var rival: GPDriver?
    var matchup: Matchup?
    var restoreToKeyMoments: Bool = false

    func startCompare() {
        guard let y = you, let r = rival else { return }
        matchup = Matchup(circuit: circuit, a: y, b: r)
        step = .versus
    }

    /// Jump straight to a ready-made comparison (used by the Home shortcut).
    func open(_ m: Matchup) {
        circuit = m.circuit
        you = m.a
        rival = m.b
        matchup = m
        step = .results
    }
}
