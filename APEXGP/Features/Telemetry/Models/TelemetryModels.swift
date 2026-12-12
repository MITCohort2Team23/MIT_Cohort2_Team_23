<<<<<<< HEAD
import SwiftUI

enum FlowMetric: String, CaseIterable, Identifiable {
    case speed = "Speed"
    case brake = "Brake"
    case throttle = "Throttle"
    case drs = "DRS"
    case rpm = "RPM"
    case gear = "Gear"
    case tyrePerformance = "Tyre Performance"

    var id: String { rawValue }

    var yRange: ClosedRange<Double> {
        switch self {
        case .speed: return 0...360
        case .rpm:   return 2500...13500
        case .gear:  return 0...8.5
        default:     return 0...110
        }
    }

    var unit: String {
        switch self {
        case .speed: return "km/h"
        case .rpm:   return "RPM"
        case .gear:  return ""
        default:     return "%"
        }
    }

    var blurb: String {
        switch self {
        case .speed:
            return "Actual speed trace (km/h) aligned by track distance across the lap."
        case .brake:
            return "Brake application (%) showing exact braking zones into corners."
        case .throttle:
            return "Throttle trace (%): partial vs full power application out of corners."
        case .drs:
            return "DRS state (%): open (100%) vs closed (0%) from session car telemetry."
        case .rpm:
            return "Engine RPM: real power-unit revolutions per minute across gear shifts."
        case .gear:
            return "Gear selection (1–8): real gearbox upshifts and downshifts around the lap."
        case .tyrePerformance:
            return "Tyre condition estimate (%) grounded in actual stint compound, tyre age, and lap load."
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

struct TelemetrySessionOption: Identifiable, Hashable, Sendable {
    let id: String
    let year: Int
    let code: String
    let name: String
    let dateStart: String?
    let dateEnd: String?
    let openF1SessionKey: Int?
    let eventName: String?
    let isLiveAvailable: Bool

    static func defaultOptions(year: Int, circuit: GPCircuit) -> [TelemetrySessionOption] {
        [
            TelemetrySessionOption(id: "sess-\(year)-\(circuit.id)-Q", year: year, code: "Q", name: "Qualifying", dateStart: nil, dateEnd: nil, openF1SessionKey: nil, eventName: circuit.name, isLiveAvailable: false),
            TelemetrySessionOption(id: "sess-\(year)-\(circuit.id)-R", year: year, code: "R", name: "Race", dateStart: nil, dateEnd: nil, openF1SessionKey: nil, eventName: circuit.name, isLiveAvailable: false),
            TelemetrySessionOption(id: "sess-\(year)-\(circuit.id)-FP3", year: year, code: "FP3", name: "Practice 3", dateStart: nil, dateEnd: nil, openF1SessionKey: nil, eventName: circuit.name, isLiveAvailable: false),
            TelemetrySessionOption(id: "sess-\(year)-\(circuit.id)-FP2", year: year, code: "FP2", name: "Practice 2", dateStart: nil, dateEnd: nil, openF1SessionKey: nil, eventName: circuit.name, isLiveAvailable: false),
            TelemetrySessionOption(id: "sess-\(year)-\(circuit.id)-FP1", year: year, code: "FP1", name: "Practice 1", dateStart: nil, dateEnd: nil, openF1SessionKey: nil, eventName: circuit.name, isLiveAvailable: false)
        ]
    }
}

struct TyreStintInfo: Identifiable, Equatable, Sendable {
    let stintNumber: Int
    let compound: String
    let lapStart: Int
    let lapEnd: Int
    let lapsCount: Int
    let tyreAge: Int?
    let freshTyre: Bool?

    var id: Int { stintNumber }

    var compoundShort: String {
        switch compound.uppercased() {
        case "SOFT": return "S"
        case "MEDIUM": return "M"
        case "HARD": return "H"
        case "INTERMEDIATE": return "I"
        case "WET": return "W"
        default: return String(compound.prefix(1)).uppercased()
        }
    }

    var compoundColor: Color {
        switch compound.uppercased() {
        case "SOFT": return F1.red
        case "MEDIUM": return F1.yellow
        case "HARD": return .white
        case "INTERMEDIATE": return F1.green
        case "WET": return Color(hex: "3671C6")
        default: return F1.muted
        }
    }
}

struct LapSummaryInfo: Identifiable, Equatable, Sendable {
    let lapNumber: Int
    let lapTimeS: Double
    let sector1S: Double?
    let sector2S: Double?
    let sector3S: Double?
    let compound: String?
    let tyreLife: Int?
    let isPersonalBest: Bool

    var id: Int { lapNumber }

    var formattedTime: String {
        let m = Int(lapTimeS) / 60
        return String(format: "%d:%06.3f", m, lapTimeS - Double(m * 60))
    }
}

struct CarTelemetrySample: Equatable, Sendable {
    let speed: Double
    let rpm: Double
    let throttle: Double
    let brake: Double
    let gear: Double
    let drs: Double

    var isDRSOpen: Bool { drs >= 50 }
    var gearDisplay: String {
        let g = Int(gear.rounded())
        return g <= 0 ? "N" : "\(g)"
    }
}

struct LiveCarStatus: Equatable, Sendable {
    let driverNumber: Int
    let position: Int?
    let sample: CarTelemetrySample
    let timestamp: String
}

struct Matchup: Equatable {
    let id = UUID()
    let circuit: GPCircuit
    let a: GPDriver, b: GPDriver
    let colorA: Color, colorB: Color
    let pa: GPProfile, pb: GPProfile
    let provider: TelemetryProviderKind
    let dataStatus: TelemetryDataStatus
    let cachedAt: Date?
    let sessionTitle: String
    let sessionCode: String
    let seasonYear: Int
    let openF1SessionKey: Int?
    let driverNumbers: (Int?, Int?)
    let isLive: Bool
    let isPlaceholder: Bool
    let circuitLengthM: Double
    let lapNumbers: [Int?]
    let driverPositions: [Int?]
    let compounds: [String?]
    let tyreLives: [Int?]
    let tyreStints: [[TyreStintInfo]]
    let lapSummaries: [[LapSummaryInfo]]
    let rawTimestamps: [[String]]
    let statusSummary: String

    private let cache: [FlowMetric: [[Double]]]
    private let times: [[Double]]
    private let realSectors: [[Double?]]

    static func == (l: Matchup, r: Matchup) -> Bool { l.id == r.id }

    /// Placeholder initializer preserved solely so `DemoMatchup.shared` compiles;
    /// opening it triggers an automatic telemetry load in `TelemetryModel.open(_:)`.
    init(circuit: GPCircuit, a: GPDriver, b: GPDriver) {
        self.circuit = circuit; self.a = a; self.b = b
        colorA = a.color
        colorB = a.team == b.team ? Color(hex: "C040FF") : b.color
        let profA = GPProfile.make(a), profB = GPProfile.make(b)
        pa = profA; pb = profB
        provider = .fastF1
        dataStatus = .historical
        cachedAt = nil
        sessionTitle = "Loading Qualifying..."
        sessionCode = "Q"
        seasonYear = 2025
        openF1SessionKey = nil
        driverNumbers = (Int(a.number), Int(b.number))
        isLive = false
        isPlaceholder = true
        circuitLengthM = circuit.lengthM
        lapNumbers = [nil, nil]
        driverPositions = [nil, nil]
        compounds = [nil, nil]
        tyreLives = [nil, nil]
        tyreStints = [[], []]
        lapSummaries = [[], []]
        rawTimestamps = [[], []]
        statusSummary = "Loading telemetry..."
        realSectors = [[nil, nil, nil], [nil, nil, nil]]

        let zeros = [Double](repeating: 0, count: 201)
        cache = Dictionary(uniqueKeysWithValues: FlowMetric.allCases.map { ($0, [zeros, zeros]) })
        times = [zeros, zeros]
    }

    init(
        circuit: GPCircuit,
        a: GPDriver,
        b: GPDriver,
        provider: TelemetryProviderKind,
        dataStatus: TelemetryDataStatus,
        cachedAt: Date?,
        sessionTitle: String,
        sessionCode: String,
        seasonYear: Int,
        openF1SessionKey: Int?,
        driverNumbers: (Int?, Int?),
        isLive: Bool,
        circuitLengthM: Double,
        pa: GPProfile,
        pb: GPProfile,
        seriesA: [FlowMetric: [Double]],
        seriesB: [FlowMetric: [Double]],
        realSectors: [[Double?]],
        lapNumbers: [Int?],
        driverPositions: [Int?],
        compounds: [String?],
        tyreLives: [Int?],
        tyreStints: [[TyreStintInfo]],
        lapSummaries: [[LapSummaryInfo]],
        rawTimestamps: [[String]],
        statusSummary: String
    ) {
        self.circuit = circuit
        self.a = a
        self.b = b
        self.colorA = a.color
        self.colorB = a.team == b.team ? Color(hex: "C040FF") : b.color
        self.pa = pa
        self.pb = pb
        self.provider = provider
        self.dataStatus = dataStatus
        self.cachedAt = cachedAt
        self.sessionTitle = sessionTitle
        self.sessionCode = sessionCode
        self.seasonYear = seasonYear
        self.openF1SessionKey = openF1SessionKey
        self.driverNumbers = driverNumbers
        self.isLive = isLive
        self.isPlaceholder = false
        self.circuitLengthM = circuitLengthM
        self.realSectors = realSectors
        self.lapNumbers = lapNumbers
        self.driverPositions = driverPositions
        self.compounds = compounds
        self.tyreLives = tyreLives
        self.tyreStints = tyreStints
        self.lapSummaries = lapSummaries
        self.rawTimestamps = rawTimestamps
        self.statusSummary = statusSummary

        var combined: [FlowMetric: [[Double]]] = [:]
        for m in FlowMetric.allCases {
            combined[m] = [seriesA[m] ?? [], seriesB[m] ?? []]
        }
        self.cache = combined

        let sa = seriesA[.speed] ?? []
        let sb = seriesB[.speed] ?? []
        self.times = [
            sa.count > 1 ? FlowMath.time(sa, lap: max(pa.lap, 1), length: circuitLengthM) : [],
            sb.count > 1 ? FlowMath.time(sb, lap: max(pb.lap, 1), length: circuitLengthM) : []
        ]
    }

    var circuitData: CircuitData { CircuitData.matching(circuit) }

    func series(_ m: FlowMetric, _ i: Int) -> [Double] { cache[m]?[i] ?? [] }
    func color(_ i: Int) -> Color { i == 0 ? colorA : colorB }
    func driver(_ i: Int) -> GPDriver { i == 0 ? a : b }
    func profile(_ i: Int) -> GPProfile { i == 0 ? pa : pb }
    func time(_ i: Int, _ t: Double) -> Double { flowValue(times[i], t) }

    var winner: Int {
        if pa.lap > 0 && pb.lap > 0 { return pa.lap <= pb.lap ? 0 : 1 }
        return pa.top >= pb.top ? 0 : 1
    }

    var gap: Double {
        if pa.lap > 0 && pb.lap > 0 { return abs(pa.lap - pb.lap) }
        return 0
    }

    func lapString(_ i: Int) -> String {
        let l = profile(i).lap
        guard l > 0 else { return "--:--.---" }
        let m = Int(l) / 60
        return String(format: "%d:%06.3f", m, l - Double(m * 60))
    }

    func sectorTime(_ i: Int, _ s: Int) -> Double {
        if realSectors.indices.contains(i),
           realSectors[i].indices.contains(s),
           let exact = realSectors[i][s],
           exact > 0 {
            return exact
        }
        guard !times[i].isEmpty else { return 0 }
        return time(i, Double(s + 1) / 3) - time(i, Double(s) / 3)
    }

    func telemetrySample(driverIndex i: Int, at t: Double) -> CarTelemetrySample {
        CarTelemetrySample(
            speed: flowValue(series(.speed, i), t),
            rpm: flowValue(series(.rpm, i), t),
            throttle: flowValue(series(.throttle, i), t),
            brake: flowValue(series(.brake, i), t),
            gear: flowValue(series(.gear, i), t).rounded(),
            drs: flowValue(series(.drs, i), t)
        )
    }

    /// Actual DRS active zones detected from the telemetry trace.
    var drsZones: [(Double, Double)] {
        let drs = series(.drs, 0)
        guard drs.count > 2 else { return [] }
        var zones: [(Double, Double)] = []
        var startIdx: Int?
        for (idx, val) in drs.enumerated() {
            if val >= 50, startIdx == nil {
                startIdx = idx
            } else if val < 50, let s = startIdx {
                let t0 = Double(s) / Double(drs.count - 1)
                let t1 = Double(idx - 1) / Double(drs.count - 1)
                if t1 - t0 > 0.015 { zones.append((t0, t1)) }
                startIdx = nil
            }
        }
        if let s = startIdx {
            let t0 = Double(s) / Double(drs.count - 1)
            if 1.0 - t0 > 0.015 { zones.append((t0, 1.0)) }
        }
        return zones
    }
}

// MARK: - 4. TELEMETRY FLOW

enum TelemetryStep: Equatable {
    case circuit, drivers, versus, results
    case moment(KeyMoment)
}

struct FGeo: Equatable {
    let w: CGFloat, h: CGFloat, top: CGFloat
    var plotH: CGFloat { h - top }
    func x(_ t: Double) -> CGFloat { w * CGFloat(t) }
    func y(_ v: Double, _ r: ClosedRange<Double>) -> CGFloat {
        top + plotH * (1 - CGFloat((v - r.lowerBound) / (r.upperBound - r.lowerBound)))
    }
}
=======
import SwiftUI

enum FlowMetric: String, CaseIterable, Identifiable {
    case speed = "Speed"
    case brake = "Brake"
    case throttle = "Throttle"
    case drs = "DRS"
    case rpm = "RPM"
    case gear = "Gear"
    case tyrePerformance = "Tyre Performance"

    var id: String { rawValue }

    var yRange: ClosedRange<Double> {
        switch self {
        case .speed: return 0...360
        case .rpm:   return 2500...13500
        case .gear:  return 0...8.5
        default:     return 0...110
        }
    }

    var unit: String {
        switch self {
        case .speed: return "km/h"
        case .rpm:   return "RPM"
        case .gear:  return ""
        default:     return "%"
        }
    }

    var blurb: String {
        switch self {
        case .speed:
            return "Actual speed trace (km/h) aligned by track distance across the lap."
        case .brake:
            return "Brake application (%) showing exact braking zones into corners."
        case .throttle:
            return "Throttle trace (%): partial vs full power application out of corners."
        case .drs:
            return "DRS state (%): open (100%) vs closed (0%) from session car telemetry."
        case .rpm:
            return "Engine RPM: real power-unit revolutions per minute across gear shifts."
        case .gear:
            return "Gear selection (1–8): real gearbox upshifts and downshifts around the lap."
        case .tyrePerformance:
            return "Tyre condition estimate (%) grounded in actual stint compound, tyre age, and lap load."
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

struct TelemetrySessionOption: Identifiable, Hashable, Sendable {
    let id: String
    let year: Int
    let code: String
    let name: String
    let dateStart: String?
    let dateEnd: String?
    let openF1SessionKey: Int?
    let eventName: String?
    let isLiveAvailable: Bool

    static func defaultOptions(year: Int, circuit: GPCircuit) -> [TelemetrySessionOption] {
        [
            TelemetrySessionOption(id: "sess-\(year)-\(circuit.id)-Q", year: year, code: "Q", name: "Qualifying", dateStart: nil, dateEnd: nil, openF1SessionKey: nil, eventName: circuit.name, isLiveAvailable: false),
            TelemetrySessionOption(id: "sess-\(year)-\(circuit.id)-R", year: year, code: "R", name: "Race", dateStart: nil, dateEnd: nil, openF1SessionKey: nil, eventName: circuit.name, isLiveAvailable: false),
            TelemetrySessionOption(id: "sess-\(year)-\(circuit.id)-FP3", year: year, code: "FP3", name: "Practice 3", dateStart: nil, dateEnd: nil, openF1SessionKey: nil, eventName: circuit.name, isLiveAvailable: false),
            TelemetrySessionOption(id: "sess-\(year)-\(circuit.id)-FP2", year: year, code: "FP2", name: "Practice 2", dateStart: nil, dateEnd: nil, openF1SessionKey: nil, eventName: circuit.name, isLiveAvailable: false),
            TelemetrySessionOption(id: "sess-\(year)-\(circuit.id)-FP1", year: year, code: "FP1", name: "Practice 1", dateStart: nil, dateEnd: nil, openF1SessionKey: nil, eventName: circuit.name, isLiveAvailable: false)
        ]
    }
}

struct TyreStintInfo: Identifiable, Equatable, Sendable {
    let stintNumber: Int
    let compound: String
    let lapStart: Int
    let lapEnd: Int
    let lapsCount: Int
    let tyreAge: Int?
    let freshTyre: Bool?

    var id: Int { stintNumber }

    var compoundShort: String {
        switch compound.uppercased() {
        case "SOFT": return "S"
        case "MEDIUM": return "M"
        case "HARD": return "H"
        case "INTERMEDIATE": return "I"
        case "WET": return "W"
        default: return String(compound.prefix(1)).uppercased()
        }
    }

    var compoundColor: Color {
        switch compound.uppercased() {
        case "SOFT": return F1.red
        case "MEDIUM": return F1.yellow
        case "HARD": return .white
        case "INTERMEDIATE": return F1.green
        case "WET": return Color(hex: "3671C6")
        default: return F1.muted
        }
    }
}

struct LapSummaryInfo: Identifiable, Equatable, Sendable {
    let lapNumber: Int
    let lapTimeS: Double
    let sector1S: Double?
    let sector2S: Double?
    let sector3S: Double?
    let compound: String?
    let tyreLife: Int?
    let isPersonalBest: Bool

    var id: Int { lapNumber }

    var formattedTime: String {
        let m = Int(lapTimeS) / 60
        return String(format: "%d:%06.3f", m, lapTimeS - Double(m * 60))
    }
}

struct CarTelemetrySample: Equatable, Sendable {
    let speed: Double
    let rpm: Double
    let throttle: Double
    let brake: Double
    let gear: Double
    let drs: Double

    var isDRSOpen: Bool { drs >= 50 }
    var gearDisplay: String {
        let g = Int(gear.rounded())
        return g <= 0 ? "N" : "\(g)"
    }
}

struct LiveCarStatus: Equatable, Sendable {
    let driverNumber: Int
    let position: Int?
    let sample: CarTelemetrySample
    let timestamp: String
}

struct Matchup: Equatable {
    let id = UUID()
    let circuit: GPCircuit
    let a: GPDriver, b: GPDriver
    let colorA: Color, colorB: Color
    let pa: GPProfile, pb: GPProfile
    let provider: TelemetryProviderKind
    let dataStatus: TelemetryDataStatus
    let cachedAt: Date?
    let sessionTitle: String
    let sessionCode: String
    let seasonYear: Int
    let openF1SessionKey: Int?
    let driverNumbers: (Int?, Int?)
    let isLive: Bool
    let isPlaceholder: Bool
    let circuitLengthM: Double
    let lapNumbers: [Int?]
    let driverPositions: [Int?]
    let compounds: [String?]
    let tyreLives: [Int?]
    let tyreStints: [[TyreStintInfo]]
    let lapSummaries: [[LapSummaryInfo]]
    let rawTimestamps: [[String]]
    let statusSummary: String

    private let cache: [FlowMetric: [[Double]]]
    private let times: [[Double]]
    private let realSectors: [[Double?]]

    static func == (l: Matchup, r: Matchup) -> Bool { l.id == r.id }

    /// Placeholder initializer preserved solely so `DemoMatchup.shared` compiles;
    /// opening it triggers an automatic telemetry load in `TelemetryModel.open(_:)`.
    init(circuit: GPCircuit, a: GPDriver, b: GPDriver) {
        self.circuit = circuit; self.a = a; self.b = b
        colorA = a.color
        colorB = a.team == b.team ? Color(hex: "C040FF") : b.color
        let profA = GPProfile.make(a), profB = GPProfile.make(b)
        pa = profA; pb = profB
        provider = .fastF1
        dataStatus = .historical
        cachedAt = nil
        sessionTitle = "Loading Qualifying..."
        sessionCode = "Q"
        seasonYear = 2025
        openF1SessionKey = nil
        driverNumbers = (Int(a.number), Int(b.number))
        isLive = false
        isPlaceholder = true
        circuitLengthM = circuit.lengthM
        lapNumbers = [nil, nil]
        driverPositions = [nil, nil]
        compounds = [nil, nil]
        tyreLives = [nil, nil]
        tyreStints = [[], []]
        lapSummaries = [[], []]
        rawTimestamps = [[], []]
        statusSummary = "Loading telemetry..."
        realSectors = [[nil, nil, nil], [nil, nil, nil]]

        let zeros = [Double](repeating: 0, count: 201)
        cache = Dictionary(uniqueKeysWithValues: FlowMetric.allCases.map { ($0, [zeros, zeros]) })
        times = [zeros, zeros]
    }

    init(
        circuit: GPCircuit,
        a: GPDriver,
        b: GPDriver,
        provider: TelemetryProviderKind,
        dataStatus: TelemetryDataStatus,
        cachedAt: Date?,
        sessionTitle: String,
        sessionCode: String,
        seasonYear: Int,
        openF1SessionKey: Int?,
        driverNumbers: (Int?, Int?),
        isLive: Bool,
        circuitLengthM: Double,
        pa: GPProfile,
        pb: GPProfile,
        seriesA: [FlowMetric: [Double]],
        seriesB: [FlowMetric: [Double]],
        realSectors: [[Double?]],
        lapNumbers: [Int?],
        driverPositions: [Int?],
        compounds: [String?],
        tyreLives: [Int?],
        tyreStints: [[TyreStintInfo]],
        lapSummaries: [[LapSummaryInfo]],
        rawTimestamps: [[String]],
        statusSummary: String
    ) {
        self.circuit = circuit
        self.a = a
        self.b = b
        self.colorA = a.color
        self.colorB = a.team == b.team ? Color(hex: "C040FF") : b.color
        self.pa = pa
        self.pb = pb
        self.provider = provider
        self.dataStatus = dataStatus
        self.cachedAt = cachedAt
        self.sessionTitle = sessionTitle
        self.sessionCode = sessionCode
        self.seasonYear = seasonYear
        self.openF1SessionKey = openF1SessionKey
        self.driverNumbers = driverNumbers
        self.isLive = isLive
        self.isPlaceholder = false
        self.circuitLengthM = circuitLengthM
        self.realSectors = realSectors
        self.lapNumbers = lapNumbers
        self.driverPositions = driverPositions
        self.compounds = compounds
        self.tyreLives = tyreLives
        self.tyreStints = tyreStints
        self.lapSummaries = lapSummaries
        self.rawTimestamps = rawTimestamps
        self.statusSummary = statusSummary

        var combined: [FlowMetric: [[Double]]] = [:]
        for m in FlowMetric.allCases {
            combined[m] = [seriesA[m] ?? [], seriesB[m] ?? []]
        }
        self.cache = combined

        let sa = seriesA[.speed] ?? []
        let sb = seriesB[.speed] ?? []
        self.times = [
            sa.count > 1 ? FlowMath.time(sa, lap: max(pa.lap, 1), length: circuitLengthM) : [],
            sb.count > 1 ? FlowMath.time(sb, lap: max(pb.lap, 1), length: circuitLengthM) : []
        ]
    }

    var circuitData: CircuitData { CircuitData.matching(circuit) }

    func series(_ m: FlowMetric, _ i: Int) -> [Double] { cache[m]?[i] ?? [] }
    func color(_ i: Int) -> Color { i == 0 ? colorA : colorB }
    func driver(_ i: Int) -> GPDriver { i == 0 ? a : b }
    func profile(_ i: Int) -> GPProfile { i == 0 ? pa : pb }
    func time(_ i: Int, _ t: Double) -> Double { flowValue(times[i], t) }

    var winner: Int {
        if pa.lap > 0 && pb.lap > 0 { return pa.lap <= pb.lap ? 0 : 1 }
        return pa.top >= pb.top ? 0 : 1
    }

    var gap: Double {
        if pa.lap > 0 && pb.lap > 0 { return abs(pa.lap - pb.lap) }
        return 0
    }

    func lapString(_ i: Int) -> String {
        let l = profile(i).lap
        guard l > 0 else { return "--:--.---" }
        let m = Int(l) / 60
        return String(format: "%d:%06.3f", m, l - Double(m * 60))
    }

    func sectorTime(_ i: Int, _ s: Int) -> Double {
        if realSectors.indices.contains(i),
           realSectors[i].indices.contains(s),
           let exact = realSectors[i][s],
           exact > 0 {
            return exact
        }
        guard !times[i].isEmpty else { return 0 }
        return time(i, Double(s + 1) / 3) - time(i, Double(s) / 3)
    }

    func telemetrySample(driverIndex i: Int, at t: Double) -> CarTelemetrySample {
        CarTelemetrySample(
            speed: flowValue(series(.speed, i), t),
            rpm: flowValue(series(.rpm, i), t),
            throttle: flowValue(series(.throttle, i), t),
            brake: flowValue(series(.brake, i), t),
            gear: flowValue(series(.gear, i), t).rounded(),
            drs: flowValue(series(.drs, i), t)
        )
    }

    /// Actual DRS active zones detected from the telemetry trace.
    var drsZones: [(Double, Double)] {
        let drs = series(.drs, 0)
        guard drs.count > 2 else { return [] }
        var zones: [(Double, Double)] = []
        var startIdx: Int?
        for (idx, val) in drs.enumerated() {
            if val >= 50, startIdx == nil {
                startIdx = idx
            } else if val < 50, let s = startIdx {
                let t0 = Double(s) / Double(drs.count - 1)
                let t1 = Double(idx - 1) / Double(drs.count - 1)
                if t1 - t0 > 0.015 { zones.append((t0, t1)) }
                startIdx = nil
            }
        }
        if let s = startIdx {
            let t0 = Double(s) / Double(drs.count - 1)
            if 1.0 - t0 > 0.015 { zones.append((t0, 1.0)) }
        }
        return zones
    }
}

// MARK: - 4. TELEMETRY FLOW

enum TelemetryStep: Equatable {
    case circuit, drivers, versus, results
    case moment(KeyMoment)
}

struct FGeo: Equatable {
    let w: CGFloat, h: CGFloat, top: CGFloat
    var plotH: CGFloat { h - top }
    func x(_ t: Double) -> CGFloat { w * CGFloat(t) }
    func y(_ v: Double, _ r: ClosedRange<Double>) -> CGFloat {
        top + plotH * (1 - CGFloat((v - r.lowerBound) / (r.upperBound - r.lowerBound)))
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
