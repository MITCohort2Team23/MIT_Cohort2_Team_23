<<<<<<< HEAD
import SwiftUI

// MARK: - 2. MODELS

struct GPCircuit: Identifiable, Equatable {
    let id: String
    let name: String
    let place: String
    let lengthM: Double
    let tint: Color
    let pts: [CGPoint]

    static func == (l: GPCircuit, r: GPCircuit) -> Bool { l.id == r.id }

    private static func p(_ a: [(Double, Double)]) -> [CGPoint] { a.map { CGPoint(x: $0.0, y: $0.1) } }

    static let all: [GPCircuit] = [
        GPCircuit(id: "AUS", name: "Australian Grand Prix", place: "Albert Park · Melbourne", lengthM: 5278,
                  tint: Color(hex: "2B6CB0"),
                  pts: p([(0.10, 0.55), (0.12, 0.30), (0.28, 0.12), (0.50, 0.18), (0.58, 0.34), (0.74, 0.22),
                          (0.90, 0.30), (0.92, 0.55), (0.78, 0.72), (0.84, 0.88), (0.60, 0.90), (0.48, 0.72),
                          (0.30, 0.84), (0.14, 0.78)])),
        GPCircuit(id: "CHN", name: "Chinese Grand Prix", place: "Shanghai International", lengthM: 5451,
                  tint: Color(hex: "C0392B"),
                  pts: p([(0.12, 0.62), (0.10, 0.38), (0.24, 0.22), (0.40, 0.30), (0.34, 0.46), (0.50, 0.52),
                          (0.68, 0.30), (0.88, 0.18), (0.92, 0.40), (0.78, 0.62), (0.82, 0.82), (0.55, 0.86),
                          (0.32, 0.80)])),
        GPCircuit(id: "BHR", name: "Bahrain Grand Prix", place: "Sakhir · Bahrain", lengthM: 5412,
                  tint: Color(hex: "D68910"),
                  pts: p([(0.12, 0.30), (0.34, 0.14), (0.58, 0.22), (0.50, 0.38), (0.72, 0.44), (0.90, 0.30),
                          (0.92, 0.62), (0.70, 0.84), (0.46, 0.74), (0.30, 0.88), (0.12, 0.70)])),
        GPCircuit(id: "ITA", name: "Italian Grand Prix", place: "Monza · Italy", lengthM: 5793,
                  tint: Color(hex: "1E8449"),
                  pts: p([(0.08, 0.50), (0.10, 0.22), (0.30, 0.12), (0.62, 0.12), (0.90, 0.20), (0.92, 0.46),
                          (0.80, 0.58), (0.66, 0.56), (0.58, 0.74), (0.40, 0.88), (0.18, 0.84), (0.08, 0.70)])),
        GPCircuit(id: "SGP", name: "Singapore Grand Prix", place: "Marina Bay · Singapore", lengthM: 4940,
                  tint: Color(hex: "8E44AD"),
                  pts: p([(0.10, 0.20), (0.40, 0.12), (0.46, 0.30), (0.70, 0.28), (0.90, 0.38), (0.84, 0.58),
                          (0.62, 0.52), (0.58, 0.72), (0.80, 0.86), (0.40, 0.90), (0.28, 0.68), (0.12, 0.62)])),
        GPCircuit(id: "MIA", name: "Miami Grand Prix", place: "Miami Gardens · USA", lengthM: 5412,
                  tint: Color(hex: "16A5A5"),
                  pts: p([(0.10, 0.40), (0.28, 0.18), (0.56, 0.16), (0.62, 0.34), (0.84, 0.30), (0.92, 0.54),
                          (0.76, 0.74), (0.52, 0.66), (0.36, 0.84), (0.16, 0.74)])),
        GPCircuit(id: "MON", name: "Monaco Grand Prix", place: "Monte Carlo · Monaco", lengthM: 3337,
                  tint: Color(hex: "E84393"),
                  pts: p([(0.14, 0.20), (0.44, 0.12), (0.70, 0.22), (0.88, 0.18), (0.92, 0.42), (0.74, 0.52),
                          (0.84, 0.70), (0.62, 0.88), (0.36, 0.76), (0.18, 0.84), (0.10, 0.50)])),
        GPCircuit(id: "IMO", name: "Emilia-Romagna Grand Prix", place: "Imola · Italy", lengthM: 4909,
                  tint: Color(hex: "D35400"),
                  pts: p([(0.12, 0.50), (0.20, 0.24), (0.44, 0.16), (0.64, 0.30), (0.86, 0.22), (0.90, 0.50),
                          (0.72, 0.62), (0.78, 0.82), (0.50, 0.88), (0.32, 0.70), (0.18, 0.78)]))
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
    let date: Date                 // race start (UTC)
    var customSessions: [RaceSession]? = nil
    var isPast: Bool { date < .now }
    var sessions: [RaceSession] {
        if let customSessions { return customSessions }
        return [("Practice 1", -2.145), ("Practice 2", -2.0), ("Practice 3", -1.104), ("Qualifying", -0.958), ("Race", 0)]
            .map { RaceSession(name: $0.0, date: date.addingTimeInterval($0.1 * 86_400)) }
    }
}

enum RaceCalendar {
    private static func utcDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = hour
        comps.minute = minute
        comps.timeZone = TimeZone(secondsFromGMT: 0)
        return Calendar(identifier: .gregorian).date(from: comps) ?? .now
    }

    static let all: [Race] = {
        let entries: [(round: Int, id: String, name: String, place: String, lengthM: Double, hex: String, date: Date, sessions: [RaceSession]?)] = [
            (1,  "AUS", "Australian Grand Prix",          "Albert Park · Melbourne",           5278, "2B6CB0", utcDate(2026, 3, 8, 4, 0), nil),
            (2,  "CHN", "Chinese Grand Prix",             "Shanghai International · China",    5451, "C0392B", utcDate(2026, 3, 15, 7, 0), nil),
            (3,  "JPN", "Japanese Grand Prix",            "Suzuka · Japan",                    5807, "E8002D", utcDate(2026, 3, 29, 5, 0), nil),
            (4,  "BHR", "Bahrain Grand Prix",             "Sakhir · Bahrain",                  5412, "D68910", utcDate(2026, 4, 12, 15, 0), nil),
            (5,  "KSA", "Saudi Arabian Grand Prix",       "Jeddah Corniche · Saudi Arabia",    6174, "229971", utcDate(2026, 4, 19, 17, 0), nil),
            (6,  "MIA", "Miami Grand Prix",               "Miami International · USA",         5412, "FF87BC", utcDate(2026, 5, 3, 20, 0), nil),
            (7,  "CAN", "Canadian Grand Prix",            "Gilles-Villeneuve · Montreal",      4361, "C0392B", utcDate(2026, 5, 24, 18, 0), nil),
            (8,  "MON", "Monaco Grand Prix",              "Monte Carlo · Monaco",              3337, "E8002D", utcDate(2026, 6, 7, 13, 0), nil),
            (9,  "CAT", "Barcelona-Catalunya Grand Prix", "Montmeló · Spain",                  4657, "D68910", utcDate(2026, 6, 14, 13, 0), nil),
            (10, "AUT", "Austrian Grand Prix",            "Red Bull Ring · Spielberg",         4318, "3671C6", utcDate(2026, 6, 28, 13, 0), nil),
            (11, "GBR", "British Grand Prix",             "Silverstone · United Kingdom",      5891, "2B6CB0", utcDate(2026, 7, 5, 14, 0), nil),
            (12, "BEL", "Belgian Grand Prix",             "Spa-Francorchamps · Belgium",       7004, "D68910", utcDate(2026, 7, 19, 13, 0), nil),
            (13, "HUN", "Hungarian Grand Prix",           "Hungaroring · Budapest",            4381, "1E8449", utcDate(2026, 7, 26, 13, 0), nil),
            (14, "NED", "Dutch Grand Prix",               "Zandvoort · Netherlands",           4259, "FF8000", utcDate(2026, 8, 23, 13, 0), nil),
            (15, "ITA", "Italian Grand Prix",             "Monza · Italy",                     5793, "1E8449", utcDate(2026, 9, 6, 13, 0), nil),
            (16, "MAD", "Spanish Grand Prix",             "Madrid · Spain",                    5470, "C0392B", utcDate(2026, 9, 13, 13, 0), nil),
            (17, "AZE", "Azerbaijan Grand Prix",          "Baku City Circuit · Azerbaijan",    6003, "27F4D2", utcDate(2026, 9, 26, 11, 0), nil),
            (18, "SGP", "Singapore Grand Prix",           "Marina Bay · Singapore",            4940, "C040FF", utcDate(2026, 10, 11, 12, 0), nil),
            (19, "USA", "United States Grand Prix",       "COTA · Austin, USA",                5513, "3671C6", utcDate(2026, 10, 25, 19, 0), nil),
            (20, "MEX", "Mexico City Grand Prix",         "Hermanos Rodríguez · Mexico",       4304, "1E8449", utcDate(2026, 11, 1, 20, 0), nil),
            (21, "BRA", "São Paulo Grand Prix",           "Interlagos · Brazil",               4309, "52E252", utcDate(2026, 11, 8, 17, 0), nil),
            (22, "LVG", "Las Vegas Grand Prix",           "Las Vegas Strip · USA",             6201, "E8002D", utcDate(2026, 11, 22, 4, 0), nil),
            (23, "ABU", "Abu Dhabi Grand Prix",           "Yas Marina · UAE",                  5281, "27F4D2", utcDate(2026, 12, 6, 13, 0), [
                RaceSession(name: "Practice 1", date: utcDate(2026, 12, 4, 9, 30)),
                RaceSession(name: "Practice 2", date: utcDate(2026, 12, 4, 13, 0)),
                RaceSession(name: "Practice 3", date: utcDate(2026, 12, 5, 10, 30)),
                RaceSession(name: "Qualifying", date: utcDate(2026, 12, 5, 14, 0)),
                RaceSession(name: "Race",       date: utcDate(2026, 12, 6, 13, 0))
            ])
        ]
        return entries.map { e in
            let circuit = GPCircuit(id: e.id, name: e.name, place: e.place, lengthM: e.lengthM, tint: Color(hex: e.hex), pts: [])
            return Race(id: e.id, round: e.round, circuit: circuit, date: e.date, customSessions: e.sessions)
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
        case "JPN": return "🇯🇵"
        case "BHR": return "🇧🇭"
        case "KSA": return "🇸🇦"
        case "MIA", "USA", "LVG": return "🇺🇸"
        case "CAN": return "🇨🇦"
        case "MON": return "🇲🇨"
        case "CAT", "MAD": return "🇪🇸"
        case "AUT": return "🇦🇹"
        case "GBR": return "🇬🇧"
        case "BEL": return "🇧🇪"
        case "HUN": return "🇭🇺"
        case "NED": return "🇳🇱"
        case "ITA", "IMO": return "🇮🇹"
        case "AZE": return "🇦🇿"
        case "SGP": return "🇸🇬"
        case "MEX": return "🇲🇽"
        case "BRA": return "🇧🇷"
        case "ABU": return "🇦🇪"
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
=======
import SwiftUI

// MARK: - 2. MODELS

struct GPCircuit: Identifiable, Equatable {
    let id: String
    let name: String
    let place: String
    let lengthM: Double
    let tint: Color
    let pts: [CGPoint]

    static func == (l: GPCircuit, r: GPCircuit) -> Bool { l.id == r.id }

    private static func p(_ a: [(Double, Double)]) -> [CGPoint] { a.map { CGPoint(x: $0.0, y: $0.1) } }

    static let all: [GPCircuit] = [
        GPCircuit(id: "AUS", name: "Australian Grand Prix", place: "Albert Park · Melbourne", lengthM: 5278,
                  tint: Color(hex: "2B6CB0"),
                  pts: p([(0.10, 0.55), (0.12, 0.30), (0.28, 0.12), (0.50, 0.18), (0.58, 0.34), (0.74, 0.22),
                          (0.90, 0.30), (0.92, 0.55), (0.78, 0.72), (0.84, 0.88), (0.60, 0.90), (0.48, 0.72),
                          (0.30, 0.84), (0.14, 0.78)])),
        GPCircuit(id: "CHN", name: "Chinese Grand Prix", place: "Shanghai International", lengthM: 5451,
                  tint: Color(hex: "C0392B"),
                  pts: p([(0.12, 0.62), (0.10, 0.38), (0.24, 0.22), (0.40, 0.30), (0.34, 0.46), (0.50, 0.52),
                          (0.68, 0.30), (0.88, 0.18), (0.92, 0.40), (0.78, 0.62), (0.82, 0.82), (0.55, 0.86),
                          (0.32, 0.80)])),
        GPCircuit(id: "BHR", name: "Bahrain Grand Prix", place: "Sakhir · Bahrain", lengthM: 5412,
                  tint: Color(hex: "D68910"),
                  pts: p([(0.12, 0.30), (0.34, 0.14), (0.58, 0.22), (0.50, 0.38), (0.72, 0.44), (0.90, 0.30),
                          (0.92, 0.62), (0.70, 0.84), (0.46, 0.74), (0.30, 0.88), (0.12, 0.70)])),
        GPCircuit(id: "ITA", name: "Italian Grand Prix", place: "Monza · Italy", lengthM: 5793,
                  tint: Color(hex: "1E8449"),
                  pts: p([(0.08, 0.50), (0.10, 0.22), (0.30, 0.12), (0.62, 0.12), (0.90, 0.20), (0.92, 0.46),
                          (0.80, 0.58), (0.66, 0.56), (0.58, 0.74), (0.40, 0.88), (0.18, 0.84), (0.08, 0.70)])),
        GPCircuit(id: "SGP", name: "Singapore Grand Prix", place: "Marina Bay · Singapore", lengthM: 4940,
                  tint: Color(hex: "8E44AD"),
                  pts: p([(0.10, 0.20), (0.40, 0.12), (0.46, 0.30), (0.70, 0.28), (0.90, 0.38), (0.84, 0.58),
                          (0.62, 0.52), (0.58, 0.72), (0.80, 0.86), (0.40, 0.90), (0.28, 0.68), (0.12, 0.62)])),
        GPCircuit(id: "MIA", name: "Miami Grand Prix", place: "Miami Gardens · USA", lengthM: 5412,
                  tint: Color(hex: "16A5A5"),
                  pts: p([(0.10, 0.40), (0.28, 0.18), (0.56, 0.16), (0.62, 0.34), (0.84, 0.30), (0.92, 0.54),
                          (0.76, 0.74), (0.52, 0.66), (0.36, 0.84), (0.16, 0.74)])),
        GPCircuit(id: "MON", name: "Monaco Grand Prix", place: "Monte Carlo · Monaco", lengthM: 3337,
                  tint: Color(hex: "E84393"),
                  pts: p([(0.14, 0.20), (0.44, 0.12), (0.70, 0.22), (0.88, 0.18), (0.92, 0.42), (0.74, 0.52),
                          (0.84, 0.70), (0.62, 0.88), (0.36, 0.76), (0.18, 0.84), (0.10, 0.50)])),
        GPCircuit(id: "IMO", name: "Emilia-Romagna Grand Prix", place: "Imola · Italy", lengthM: 4909,
                  tint: Color(hex: "D35400"),
                  pts: p([(0.12, 0.50), (0.20, 0.24), (0.44, 0.16), (0.64, 0.30), (0.86, 0.22), (0.90, 0.50),
                          (0.72, 0.62), (0.78, 0.82), (0.50, 0.88), (0.32, 0.70), (0.18, 0.78)]))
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
    let date: Date                 // race start (UTC)
    var customSessions: [RaceSession]? = nil
    var isPast: Bool { date < .now }
    var sessions: [RaceSession] {
        if let customSessions { return customSessions }
        return [("Practice 1", -2.145), ("Practice 2", -2.0), ("Practice 3", -1.104), ("Qualifying", -0.958), ("Race", 0)]
            .map { RaceSession(name: $0.0, date: date.addingTimeInterval($0.1 * 86_400)) }
    }
}

enum RaceCalendar {
    private static func utcDate(_ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int) -> Date {
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = hour
        comps.minute = minute
        comps.timeZone = TimeZone(secondsFromGMT: 0)
        return Calendar(identifier: .gregorian).date(from: comps) ?? .now
    }

    static let all: [Race] = {
        let entries: [(round: Int, id: String, name: String, place: String, lengthM: Double, hex: String, date: Date, sessions: [RaceSession]?)] = [
            (1,  "AUS", "Australian Grand Prix",          "Albert Park · Melbourne",           5278, "2B6CB0", utcDate(2026, 3, 8, 4, 0), nil),
            (2,  "CHN", "Chinese Grand Prix",             "Shanghai International · China",    5451, "C0392B", utcDate(2026, 3, 15, 7, 0), nil),
            (3,  "JPN", "Japanese Grand Prix",            "Suzuka · Japan",                    5807, "E8002D", utcDate(2026, 3, 29, 5, 0), nil),
            (4,  "BHR", "Bahrain Grand Prix",             "Sakhir · Bahrain",                  5412, "D68910", utcDate(2026, 4, 12, 15, 0), nil),
            (5,  "KSA", "Saudi Arabian Grand Prix",       "Jeddah Corniche · Saudi Arabia",    6174, "229971", utcDate(2026, 4, 19, 17, 0), nil),
            (6,  "MIA", "Miami Grand Prix",               "Miami International · USA",         5412, "FF87BC", utcDate(2026, 5, 3, 20, 0), nil),
            (7,  "CAN", "Canadian Grand Prix",            "Gilles-Villeneuve · Montreal",      4361, "C0392B", utcDate(2026, 5, 24, 18, 0), nil),
            (8,  "MON", "Monaco Grand Prix",              "Monte Carlo · Monaco",              3337, "E8002D", utcDate(2026, 6, 7, 13, 0), nil),
            (9,  "CAT", "Barcelona-Catalunya Grand Prix", "Montmeló · Spain",                  4657, "D68910", utcDate(2026, 6, 14, 13, 0), nil),
            (10, "AUT", "Austrian Grand Prix",            "Red Bull Ring · Spielberg",         4318, "3671C6", utcDate(2026, 6, 28, 13, 0), nil),
            (11, "GBR", "British Grand Prix",             "Silverstone · United Kingdom",      5891, "2B6CB0", utcDate(2026, 7, 5, 14, 0), nil),
            (12, "BEL", "Belgian Grand Prix",             "Spa-Francorchamps · Belgium",       7004, "D68910", utcDate(2026, 7, 19, 13, 0), nil),
            (13, "HUN", "Hungarian Grand Prix",           "Hungaroring · Budapest",            4381, "1E8449", utcDate(2026, 7, 26, 13, 0), nil),
            (14, "NED", "Dutch Grand Prix",               "Zandvoort · Netherlands",           4259, "FF8000", utcDate(2026, 8, 23, 13, 0), nil),
            (15, "ITA", "Italian Grand Prix",             "Monza · Italy",                     5793, "1E8449", utcDate(2026, 9, 6, 13, 0), nil),
            (16, "MAD", "Spanish Grand Prix",             "Madrid · Spain",                    5470, "C0392B", utcDate(2026, 9, 13, 13, 0), nil),
            (17, "AZE", "Azerbaijan Grand Prix",          "Baku City Circuit · Azerbaijan",    6003, "27F4D2", utcDate(2026, 9, 26, 11, 0), nil),
            (18, "SGP", "Singapore Grand Prix",           "Marina Bay · Singapore",            4940, "C040FF", utcDate(2026, 10, 11, 12, 0), nil),
            (19, "USA", "United States Grand Prix",       "COTA · Austin, USA",                5513, "3671C6", utcDate(2026, 10, 25, 19, 0), nil),
            (20, "MEX", "Mexico City Grand Prix",         "Hermanos Rodríguez · Mexico",       4304, "1E8449", utcDate(2026, 11, 1, 20, 0), nil),
            (21, "BRA", "São Paulo Grand Prix",           "Interlagos · Brazil",               4309, "52E252", utcDate(2026, 11, 8, 17, 0), nil),
            (22, "LVG", "Las Vegas Grand Prix",           "Las Vegas Strip · USA",             6201, "E8002D", utcDate(2026, 11, 22, 4, 0), nil),
            (23, "ABU", "Abu Dhabi Grand Prix",           "Yas Marina · UAE",                  5281, "27F4D2", utcDate(2026, 12, 6, 13, 0), [
                RaceSession(name: "Practice 1", date: utcDate(2026, 12, 4, 9, 30)),
                RaceSession(name: "Practice 2", date: utcDate(2026, 12, 4, 13, 0)),
                RaceSession(name: "Practice 3", date: utcDate(2026, 12, 5, 10, 30)),
                RaceSession(name: "Qualifying", date: utcDate(2026, 12, 5, 14, 0)),
                RaceSession(name: "Race",       date: utcDate(2026, 12, 6, 13, 0))
            ])
        ]
        return entries.map { e in
            let circuit = GPCircuit(id: e.id, name: e.name, place: e.place, lengthM: e.lengthM, tint: Color(hex: e.hex), pts: [])
            return Race(id: e.id, round: e.round, circuit: circuit, date: e.date, customSessions: e.sessions)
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
        case "JPN": return "🇯🇵"
        case "BHR": return "🇧🇭"
        case "KSA": return "🇸🇦"
        case "MIA", "USA", "LVG": return "🇺🇸"
        case "CAN": return "🇨🇦"
        case "MON": return "🇲🇨"
        case "CAT", "MAD": return "🇪🇸"
        case "AUT": return "🇦🇹"
        case "GBR": return "🇬🇧"
        case "BEL": return "🇧🇪"
        case "HUN": return "🇭🇺"
        case "NED": return "🇳🇱"
        case "ITA", "IMO": return "🇮🇹"
        case "AZE": return "🇦🇿"
        case "SGP": return "🇸🇬"
        case "MEX": return "🇲🇽"
        case "BRA": return "🇧🇷"
        case "ABU": return "🇦🇪"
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
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
