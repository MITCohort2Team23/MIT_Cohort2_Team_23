import SwiftUI

// MARK: - 2. MODELS

struct GPCircuit: Identifiable, Equatable {
    let id: String
    let name: String
    let place: String
    let lengthM: Double
    let tint: Color
    let pts: [CGPoint]
    /// Host country (e.g. "Australia", "Italy", "United States"). Drives
    /// flag-inspired circuit-outline colours; defaulted so newly added
    /// circuits keep working and can resolve a flag palette dynamically.
    var country: String = ""

    static func == (l: GPCircuit, r: GPCircuit) -> Bool { l.id == r.id }

    private static func p(_ a: [(Double, Double)]) -> [CGPoint] { a.map { CGPoint(x: $0.0, y: $0.1) } }

    static let all: [GPCircuit] = [
        GPCircuit(id: "AUS", name: "Australian Grand Prix", place: "Albert Park · Melbourne", lengthM: 5278,
                  tint: Color(hex: "2B6CB0"),
                  pts: p([(0.10, 0.55), (0.12, 0.30), (0.28, 0.12), (0.50, 0.18), (0.58, 0.34), (0.74, 0.22),
                          (0.90, 0.30), (0.92, 0.55), (0.78, 0.72), (0.84, 0.88), (0.60, 0.90), (0.48, 0.72),
                          (0.30, 0.84), (0.14, 0.78)]),
                  country: "Australia"),
        GPCircuit(id: "CHN", name: "Chinese Grand Prix", place: "Shanghai International", lengthM: 5451,
                  tint: Color(hex: "C0392B"),
                  pts: p([(0.12, 0.62), (0.10, 0.38), (0.24, 0.22), (0.40, 0.30), (0.34, 0.46), (0.50, 0.52),
                          (0.68, 0.30), (0.88, 0.18), (0.92, 0.40), (0.78, 0.62), (0.82, 0.82), (0.55, 0.86),
                          (0.32, 0.80)]),
                  country: "China"),
        GPCircuit(id: "BHR", name: "Bahrain Grand Prix", place: "Sakhir · Bahrain", lengthM: 5412,
                  tint: Color(hex: "D68910"),
                  pts: p([(0.12, 0.30), (0.34, 0.14), (0.58, 0.22), (0.50, 0.38), (0.72, 0.44), (0.90, 0.30),
                          (0.92, 0.62), (0.70, 0.84), (0.46, 0.74), (0.30, 0.88), (0.12, 0.70)]),
                  country: "Bahrain"),
        GPCircuit(id: "ITA", name: "Italian Grand Prix", place: "Monza · Italy", lengthM: 5793,
                  tint: Color(hex: "1E8449"),
                  pts: p([(0.08, 0.50), (0.10, 0.22), (0.30, 0.12), (0.62, 0.12), (0.90, 0.20), (0.92, 0.46),
                          (0.80, 0.58), (0.66, 0.56), (0.58, 0.74), (0.40, 0.88), (0.18, 0.84), (0.08, 0.70)]),
                  country: "Italy"),
        GPCircuit(id: "SGP", name: "Singapore Grand Prix", place: "Marina Bay · Singapore", lengthM: 4940,
                  tint: Color(hex: "8E44AD"),
                  pts: p([(0.10, 0.20), (0.40, 0.12), (0.46, 0.30), (0.70, 0.28), (0.90, 0.38), (0.84, 0.58),
                          (0.62, 0.52), (0.58, 0.72), (0.80, 0.86), (0.40, 0.90), (0.28, 0.68), (0.12, 0.62)]),
                  country: "Singapore"),
        GPCircuit(id: "MIA", name: "Miami Grand Prix", place: "Miami Gardens · USA", lengthM: 5412,
                  tint: Color(hex: "16A5A5"),
                  pts: p([(0.10, 0.40), (0.28, 0.18), (0.56, 0.16), (0.62, 0.34), (0.84, 0.30), (0.92, 0.54),
                          (0.76, 0.74), (0.52, 0.66), (0.36, 0.84), (0.16, 0.74)]),
                  country: "United States"),
        GPCircuit(id: "MON", name: "Monaco Grand Prix", place: "Monte Carlo · Monaco", lengthM: 3337,
                  tint: Color(hex: "E84393"),
                  pts: p([(0.14, 0.20), (0.44, 0.12), (0.70, 0.22), (0.88, 0.18), (0.92, 0.42), (0.74, 0.52),
                          (0.84, 0.70), (0.62, 0.88), (0.36, 0.76), (0.18, 0.84), (0.10, 0.50)]),
                  country: "Monaco"),
        GPCircuit(id: "IMO", name: "Emilia-Romagna Grand Prix", place: "Imola · Italy", lengthM: 4909,
                  tint: Color(hex: "D35400"),
                  pts: p([(0.12, 0.50), (0.20, 0.24), (0.44, 0.16), (0.64, 0.30), (0.86, 0.22), (0.90, 0.50),
                          (0.72, 0.62), (0.78, 0.82), (0.50, 0.88), (0.32, 0.70), (0.18, 0.78)]),
                  country: "Italy")
    ]

    static func named(_ id: String) -> GPCircuit { all.first { $0.id == id } ?? all[0] }
}

struct GPDriver: Identifiable, Equatable {
    let id: String
    let first: String
    let last: String
    let team: String
    let number: String
    let asset: String
    let color: Color

    var full: String { "\(first) \(last)" }

    private static func d(_ id: String, _ f: String, _ l: String, _ team: String,
                          _ n: String, _ hex: String) -> GPDriver {
        GPDriver(id: id, first: f, last: l, team: team, number: n, asset: f, color: Color(hex: hex))
    }

    static let roster: [GPDriver] = [
        d("HUL", "Nico", "Hülkenberg", "Kick Sauber", "27", "52E252"),
        d("ALB", "Alex", "Albon", "Williams", "23", "64C4FF"),
        d("LEC", "Charles", "Leclerc", "Ferrari", "16", "E8002D"),
        d("ANT", "Kimi", "Antonelli", "Mercedes", "12", "27F4D2"),
        d("RUS", "George", "Russell", "Mercedes", "63", "27F4D2"),
        d("NOR", "Lando", "Norris", "McLaren", "4", "FF8000"),
        d("SAI", "Carlos", "Sainz", "Williams", "55", "64C4FF"),
        d("VER", "Max", "Verstappen", "Red Bull", "1", "3671C6"),
        d("PIA", "Oscar", "Piastri", "McLaren", "81", "FF8000"),
        d("HAM", "Lewis", "Hamilton", "Ferrari", "44", "E8002D"),
        d("ALO", "Fernando", "Alonso", "Aston Martin", "14", "229971"),
        d("GAS", "Pierre", "Gasly", "Alpine", "10", "FF87BC")
    ]

    /// Computed once, not on every render.
    static let teams: [String] = Array(Set(roster.map(\.team))).sorted()
}

// ---- Race calendar (demo data, dates are relative to "now" so the home screen always looks live)

struct RaceSession: Identifiable {
    let id = UUID()
    let name: String
    let date: Date
}

struct Race: Identifiable {
    let id: String
    let round: Int
    let circuit: GPCircuit
    let date: Date                 // race start
    var isPast: Bool { date < .now }
    var sessions: [RaceSession] {
        [("Practice 1", -2.1), ("Practice 2", -2.0 + 0.1), ("Qualifying", -1.0), ("Race", 0)]
            .map { RaceSession(name: $0.0, date: date.addingTimeInterval($0.1 * 86_400)) }
    }
}

enum RaceCalendar {
    static let all: [Race] = {
        let offsets: [(String, Double)] = [
            ("AUS", -63), ("CHN", -49), ("BHR", -35), ("IMO", -21), ("MON", -7),
            ("MIA", 9), ("ITA", 23), ("SGP", 37)
        ]
        return offsets.enumerated().map { i, o in
            Race(id: o.0, round: i + 1, circuit: .named(o.0),
                 date: Date.now.addingTimeInterval(o.1 * 86_400 + 3_600 * 14))
        }
    }()
    static var next: Race? { all.first { !$0.isPast } }
    static var last: Race? { all.last { $0.isPast } }
}

// ---- Telemetry profile

struct GPProfile {
    let top, t11Brake, t11Apex, t11Exit, t12Exit, t12p50, t12p100, cornerK, lap: Double
    var gain: Double { t12p100 - t12Exit }

    static func make(_ d: GPDriver) -> GPProfile {
        switch d.id {
        case "NOR":
            return GPProfile(top: 342, t11Brake: 305, t11Apex: 142, t11Exit: 255,
                             t12Exit: 135, t12p50: 195, t12p100: 240, cornerK: 1.0, lap: 72.967)
        case "LEC":
            return GPProfile(top: 348, t11Brake: 298, t11Apex: 135, t11Exit: 248,
                             t12Exit: 132, t12p50: 186, t12p100: 225, cornerK: 0.985, lap: 72.945)
        default:
            let seed = Int(d.number) ?? 7
            func r(_ k: Int) -> Double { flowRand(seed, k) }
            let exit12 = 127 + r(5) * 14
            let p50 = exit12 + 50 + r(6) * 14
            let p100 = p50 + 38 + r(7) * 14
            return GPProfile(top: 337 + r(1) * 13, t11Brake: 296 + r(2) * 16,
                             t11Apex: 130 + r(3) * 18, t11Exit: 243 + r(4) * 18,
                             t12Exit: exit12, t12p50: p50, t12p100: p100,
                             cornerK: 0.97 + r(8) * 0.06, lap: 72.5 + r(9) * 1.0)
        }
    }
}

extension GPCircuit {
    var flag: String {
        switch id {
        case "AUS": return "🇦🇺"
        case "CHN": return "🇨🇳"
        case "BHR": return "🇧🇭"
        case "ITA", "IMO": return "🇮🇹"
        case "SGP": return "🇸🇬"
        case "MIA": return "🇺🇸"
        case "MON": return "🇲🇨"
        default:    return "🏁"
        }
    }
}

extension GPDriver {
    static func named(_ id: String) -> GPDriver { roster.first { $0.id == id } ?? roster[0] }
}

/// Built once, shared by the Home shortcut and the Telemetry tab.
enum DemoMatchup {
    static let shared = Matchup(circuit: .named("AUS"), a: .named("NOR"), b: .named("LEC"))
}
