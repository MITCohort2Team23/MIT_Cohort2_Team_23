<<<<<<< HEAD
import Foundation

// MARK: - Telemetry Source & Errors

nonisolated enum TelemetryProviderKind: String, Codable, Sendable {
    case fastF1 = "fastf1"
    case openF1 = "openf1"
}

nonisolated enum TelemetryDataStatus: String, Sendable {
    case live = "Live telemetry"
    case historical = "Historical telemetry"
    case cached = "Cached telemetry"

    var badgeText: String {
        switch self {
        case .live:       return "LIVE"
        case .historical: return "HISTORICAL"
        case .cached:     return "CACHED"
        }
    }
}

nonisolated enum TelemetryError: LocalizedError, Sendable {
    case invalidURL
    case networkUnavailable(String)
    case backendUnreachable(String)
    case httpError(Int, String)
    case emptyResponse(String)
    case decodingFailed(String)
    case allProvidersFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid telemetry endpoint URL."
        case .networkUnavailable(let msg):
            return "Network failure: \(msg)"
        case .backendUnreachable(let url):
            return "Historical telemetry service unreachable at \(url)."
        case .httpError(let code, let detail):
            return "Telemetry API error (\(code)): \(detail)"
        case .emptyResponse(let detail):
            return detail
        case .decodingFailed(let detail):
            return "Failed to decode telemetry response: \(detail)"
        case .allProvidersFailed(let detail):
            return detail
        }
    }
}

nonisolated enum TelemetryAPIConfig {
    static let openF1BaseURL = "https://api.openf1.org/v1"
    static let fastF1DefaultBaseURL = "http://127.0.0.1:8000"
}

// MARK: - OpenF1 Codable DTOs

nonisolated struct OpenF1ErrorDTO: Codable, Sendable {
    let detail: String?
}

nonisolated struct OpenF1SessionDTO: Codable, Sendable, Identifiable, Hashable {
    let sessionKey: Int
    let sessionType: String?
    let sessionName: String?
    let dateStart: String?
    let dateEnd: String?
    let meetingKey: Int?
    let circuitShortName: String?
    let countryName: String?
    let location: String?
    let year: Int?

    var id: Int { sessionKey }

    enum CodingKeys: String, CodingKey {
        case sessionKey = "session_key"
        case sessionType = "session_type"
        case sessionName = "session_name"
        case dateStart = "date_start"
        case dateEnd = "date_end"
        case meetingKey = "meeting_key"
        case circuitShortName = "circuit_short_name"
        case countryName = "country_name"
        case location
        case year
    }
}

nonisolated struct OpenF1DriverDTO: Codable, Sendable, Identifiable {
    let driverNumber: Int
    let broadcastName: String?
    let fullName: String?
    let nameAcronym: String?
    let teamName: String?
    let teamColour: String?
    let countryCode: String?

    var id: Int { driverNumber }

    enum CodingKeys: String, CodingKey {
        case driverNumber = "driver_number"
        case broadcastName = "broadcast_name"
        case fullName = "full_name"
        case nameAcronym = "name_acronym"
        case teamName = "team_name"
        case teamColour = "team_colour"
        case countryCode = "country_code"
    }
}

nonisolated struct OpenF1LapDTO: Codable, Sendable {
    let lapNumber: Int
    let driverNumber: Int
    let lapDuration: Double?
    let durationSector1: Double?
    let durationSector2: Double?
    let durationSector3: Double?
    let i1Speed: Double?
    let i2Speed: Double?
    let stSpeed: Double?
    let isPitOutLap: Bool?
    let dateStart: String?

    enum CodingKeys: String, CodingKey {
        case lapNumber = "lap_number"
        case driverNumber = "driver_number"
        case lapDuration = "lap_duration"
        case durationSector1 = "duration_sector_1"
        case durationSector2 = "duration_sector_2"
        case durationSector3 = "duration_sector_3"
        case i1Speed = "i1_speed"
        case i2Speed = "i2_speed"
        case stSpeed = "st_speed"
        case isPitOutLap = "is_pit_out_lap"
        case dateStart = "date_start"
    }
}

nonisolated struct OpenF1CarDataDTO: Codable, Sendable {
    let date: String
    let driverNumber: Int
    let speed: Double?
    let rpm: Double?
    let throttle: Double?
    let brake: Double?
    let nGear: Int?
    let drs: Int?

    enum CodingKeys: String, CodingKey {
        case date
        case driverNumber = "driver_number"
        case speed
        case rpm
        case throttle
        case brake
        case nGear = "n_gear"
        case drs
    }
}

nonisolated struct OpenF1PositionDTO: Codable, Sendable {
    let date: String
    let driverNumber: Int
    let position: Int

    enum CodingKeys: String, CodingKey {
        case date
        case driverNumber = "driver_number"
        case position
    }
}

nonisolated struct OpenF1StintDTO: Codable, Sendable {
    let stintNumber: Int
    let driverNumber: Int
    let compound: String?
    let lapStart: Int?
    let lapEnd: Int?
    let tyreAgeAtStart: Int?

    enum CodingKeys: String, CodingKey {
        case stintNumber = "stint_number"
        case driverNumber = "driver_number"
        case compound
        case lapStart = "lap_start"
        case lapEnd = "lap_end"
        case tyreAgeAtStart = "tyre_age_at_start"
    }
}

// MARK: - FastF1 Backend Codable DTOs

nonisolated struct FastF1HealthDTO: Codable, Sendable {
    let status: String
    let fastf1Version: String
    let cacheMode: String
    let f1tvAuthenticated: Bool?

    enum CodingKeys: String, CodingKey {
        case status
        case fastf1Version = "fastf1_version"
        case cacheMode = "cache_mode"
        case f1tvAuthenticated = "f1tv_authenticated"
    }
}

nonisolated struct FastF1SessionsResponseDTO: Codable, Sendable {
    let source: String
    let year: Int
    let events: [FastF1EventDTO]
}

nonisolated struct FastF1EventDTO: Codable, Sendable {
    let roundNumber: Int?
    let eventName: String
    let location: String
    let country: String
    let sessions: [FastF1SessionItemDTO]

    enum CodingKeys: String, CodingKey {
        case roundNumber = "round_number"
        case eventName = "event_name"
        case location
        case country
        case sessions
    }
}

nonisolated struct FastF1SessionItemDTO: Codable, Sendable, Identifiable, Hashable {
    let code: String
    let name: String
    let dateUtc: String?

    var id: String { code }

    enum CodingKeys: String, CodingKey {
        case code
        case name
        case dateUtc = "date_utc"
    }
}

nonisolated struct FastF1DriversResponseDTO: Codable, Sendable {
    let source: String
    let year: Int
    let event: String
    let session: String
    let drivers: [FastF1DriverDTO]
}

nonisolated struct FastF1DriverDTO: Codable, Sendable, Identifiable {
    let code: String
    let driverNumber: String
    let firstName: String
    let lastName: String
    let fullName: String
    let teamName: String
    let teamColor: String?
    let position: Int?

    var id: String { code }

    enum CodingKeys: String, CodingKey {
        case code
        case driverNumber = "driver_number"
        case firstName = "first_name"
        case lastName = "last_name"
        case fullName = "full_name"
        case teamName = "team_name"
        case teamColor = "team_color"
        case position
    }
}

nonisolated struct FastF1CompareResponseDTO: Codable, Sendable {
    let source: String
    let telemetryOrigin: String?
    let isLive: Bool
    let year: Int
    let eventName: String
    let location: String
    let sessionCode: String
    let sessionName: String
    let circuitLengthM: Double
    let samples: Int
    let distanceM: [Double]
    let driverA: FastF1DriverCompareDTO
    let driverB: FastF1DriverCompareDTO

    enum CodingKeys: String, CodingKey {
        case source
        case telemetryOrigin = "telemetry_origin"
        case isLive = "is_live"
        case year
        case eventName = "event_name"
        case location
        case sessionCode = "session_code"
        case sessionName = "session_name"
        case circuitLengthM = "circuit_length_m"
        case samples
        case distanceM = "distance_m"
        case driverA = "driver_a"
        case driverB = "driver_b"
    }
}

nonisolated struct FastF1DriverCompareDTO: Codable, Sendable {
    let code: String
    let driverNumber: String
    let fullName: String
    let teamName: String
    let teamColor: String?
    let position: Int?
    let lapNumber: Int?
    let lapTimeS: Double?
    let sector1S: Double?
    let sector2S: Double?
    let sector3S: Double?
    let compound: String?
    let tyreLife: Int?
    let topSpeedKmh: Double
    let zoneMetrics: FastF1ZoneMetricsDTO
    let telemetry: FastF1TelemetryArraysDTO
    let stints: [FastF1StintDTO]
    let laps: [FastF1LapSummaryDTO]

    enum CodingKeys: String, CodingKey {
        case code
        case driverNumber = "driver_number"
        case fullName = "full_name"
        case teamName = "team_name"
        case teamColor = "team_color"
        case position
        case lapNumber = "lap_number"
        case lapTimeS = "lap_time_s"
        case sector1S = "sector_1_s"
        case sector2S = "sector_2_s"
        case sector3S = "sector_3_s"
        case compound
        case tyreLife = "tyre_life"
        case topSpeedKmh = "top_speed_kmh"
        case zoneMetrics = "zone_metrics"
        case telemetry
        case stints
        case laps
    }
}

nonisolated struct FastF1ZoneMetricsDTO: Codable, Sendable {
    let top: Double
    let t11Brake: Double
    let t11Apex: Double
    let t11Exit: Double
    let t12Exit: Double
    let t12P50: Double
    let t12P100: Double

    enum CodingKeys: String, CodingKey {
        case top
        case t11Brake = "t11_brake"
        case t11Apex = "t11_apex"
        case t11Exit = "t11_exit"
        case t12Exit = "t12_exit"
        case t12P50 = "t12_p50"
        case t12P100 = "t12_p100"
    }
}

nonisolated struct FastF1TelemetryArraysDTO: Codable, Sendable {
    let speed: [Double]
    let throttle: [Double]
    let rpm: [Double]
    let brake: [Double]
    let gear: [Double]
    let drs: [Double]
}

nonisolated struct FastF1StintDTO: Codable, Sendable, Identifiable {
    let stintNumber: Int
    let compound: String
    let lapStart: Int
    let lapEnd: Int
    let lapsCount: Int
    let tyreAge: Int?
    let freshTyre: Bool?

    var id: Int { stintNumber }

    enum CodingKeys: String, CodingKey {
        case stintNumber = "stint_number"
        case compound
        case lapStart = "lap_start"
        case lapEnd = "lap_end"
        case lapsCount = "laps_count"
        case tyreAge = "tyre_age"
        case freshTyre = "fresh_tyre"
    }
}

nonisolated struct FastF1LapSummaryDTO: Codable, Sendable, Identifiable {
    let lapNumber: Int
    let lapTimeS: Double
    let sector1S: Double?
    let sector2S: Double?
    let sector3S: Double?
    let compound: String?
    let tyreLife: Int?
    let isPersonalBest: Bool

    var id: Int { lapNumber }

    enum CodingKeys: String, CodingKey {
        case lapNumber = "lap_number"
        case lapTimeS = "lap_time_s"
        case sector1S = "sector_1_s"
        case sector2S = "sector_2_s"
        case sector3S = "sector_3_s"
        case compound
        case tyreLife = "tyre_life"
        case isPersonalBest = "is_personal_best"
    }
}
=======
import Foundation

// MARK: - Telemetry Source & Errors

nonisolated enum TelemetryProviderKind: String, Codable, Sendable {
    case fastF1 = "fastf1"
    case openF1 = "openf1"
}

nonisolated enum TelemetryDataStatus: String, Sendable {
    case live = "Live telemetry"
    case historical = "Historical telemetry"
    case cached = "Cached telemetry"

    var badgeText: String {
        switch self {
        case .live:       return "LIVE"
        case .historical: return "HISTORICAL"
        case .cached:     return "CACHED"
        }
    }
}

nonisolated enum TelemetryError: LocalizedError, Sendable {
    case invalidURL
    case networkUnavailable(String)
    case backendUnreachable(String)
    case httpError(Int, String)
    case emptyResponse(String)
    case decodingFailed(String)
    case allProvidersFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid telemetry endpoint URL."
        case .networkUnavailable(let msg):
            return "Network failure: \(msg)"
        case .backendUnreachable(let url):
            return "Historical telemetry service unreachable at \(url)."
        case .httpError(let code, let detail):
            return "Telemetry API error (\(code)): \(detail)"
        case .emptyResponse(let detail):
            return detail
        case .decodingFailed(let detail):
            return "Failed to decode telemetry response: \(detail)"
        case .allProvidersFailed(let detail):
            return detail
        }
    }
}

nonisolated enum TelemetryAPIConfig {
    static let openF1BaseURL = "https://api.openf1.org/v1"
    static let fastF1DefaultBaseURL = "http://127.0.0.1:8000"
}

// MARK: - OpenF1 Codable DTOs

nonisolated struct OpenF1ErrorDTO: Codable, Sendable {
    let detail: String?
}

nonisolated struct OpenF1SessionDTO: Codable, Sendable, Identifiable, Hashable {
    let sessionKey: Int
    let sessionType: String?
    let sessionName: String?
    let dateStart: String?
    let dateEnd: String?
    let meetingKey: Int?
    let circuitShortName: String?
    let countryName: String?
    let location: String?
    let year: Int?

    var id: Int { sessionKey }

    enum CodingKeys: String, CodingKey {
        case sessionKey = "session_key"
        case sessionType = "session_type"
        case sessionName = "session_name"
        case dateStart = "date_start"
        case dateEnd = "date_end"
        case meetingKey = "meeting_key"
        case circuitShortName = "circuit_short_name"
        case countryName = "country_name"
        case location
        case year
    }
}

nonisolated struct OpenF1DriverDTO: Codable, Sendable, Identifiable {
    let driverNumber: Int
    let broadcastName: String?
    let fullName: String?
    let nameAcronym: String?
    let teamName: String?
    let teamColour: String?
    let countryCode: String?

    var id: Int { driverNumber }

    enum CodingKeys: String, CodingKey {
        case driverNumber = "driver_number"
        case broadcastName = "broadcast_name"
        case fullName = "full_name"
        case nameAcronym = "name_acronym"
        case teamName = "team_name"
        case teamColour = "team_colour"
        case countryCode = "country_code"
    }
}

nonisolated struct OpenF1LapDTO: Codable, Sendable {
    let lapNumber: Int
    let driverNumber: Int
    let lapDuration: Double?
    let durationSector1: Double?
    let durationSector2: Double?
    let durationSector3: Double?
    let i1Speed: Double?
    let i2Speed: Double?
    let stSpeed: Double?
    let isPitOutLap: Bool?
    let dateStart: String?

    enum CodingKeys: String, CodingKey {
        case lapNumber = "lap_number"
        case driverNumber = "driver_number"
        case lapDuration = "lap_duration"
        case durationSector1 = "duration_sector_1"
        case durationSector2 = "duration_sector_2"
        case durationSector3 = "duration_sector_3"
        case i1Speed = "i1_speed"
        case i2Speed = "i2_speed"
        case stSpeed = "st_speed"
        case isPitOutLap = "is_pit_out_lap"
        case dateStart = "date_start"
    }
}

nonisolated struct OpenF1CarDataDTO: Codable, Sendable {
    let date: String
    let driverNumber: Int
    let speed: Double?
    let rpm: Double?
    let throttle: Double?
    let brake: Double?
    let nGear: Int?
    let drs: Int?

    enum CodingKeys: String, CodingKey {
        case date
        case driverNumber = "driver_number"
        case speed
        case rpm
        case throttle
        case brake
        case nGear = "n_gear"
        case drs
    }
}

nonisolated struct OpenF1PositionDTO: Codable, Sendable {
    let date: String
    let driverNumber: Int
    let position: Int

    enum CodingKeys: String, CodingKey {
        case date
        case driverNumber = "driver_number"
        case position
    }
}

nonisolated struct OpenF1StintDTO: Codable, Sendable {
    let stintNumber: Int
    let driverNumber: Int
    let compound: String?
    let lapStart: Int?
    let lapEnd: Int?
    let tyreAgeAtStart: Int?

    enum CodingKeys: String, CodingKey {
        case stintNumber = "stint_number"
        case driverNumber = "driver_number"
        case compound
        case lapStart = "lap_start"
        case lapEnd = "lap_end"
        case tyreAgeAtStart = "tyre_age_at_start"
    }
}

// MARK: - FastF1 Backend Codable DTOs

nonisolated struct FastF1HealthDTO: Codable, Sendable {
    let status: String
    let fastf1Version: String
    let cacheMode: String
    let f1tvAuthenticated: Bool?

    enum CodingKeys: String, CodingKey {
        case status
        case fastf1Version = "fastf1_version"
        case cacheMode = "cache_mode"
        case f1tvAuthenticated = "f1tv_authenticated"
    }
}

nonisolated struct FastF1SessionsResponseDTO: Codable, Sendable {
    let source: String
    let year: Int
    let events: [FastF1EventDTO]
}

nonisolated struct FastF1EventDTO: Codable, Sendable {
    let roundNumber: Int?
    let eventName: String
    let location: String
    let country: String
    let sessions: [FastF1SessionItemDTO]

    enum CodingKeys: String, CodingKey {
        case roundNumber = "round_number"
        case eventName = "event_name"
        case location
        case country
        case sessions
    }
}

nonisolated struct FastF1SessionItemDTO: Codable, Sendable, Identifiable, Hashable {
    let code: String
    let name: String
    let dateUtc: String?

    var id: String { code }

    enum CodingKeys: String, CodingKey {
        case code
        case name
        case dateUtc = "date_utc"
    }
}

nonisolated struct FastF1DriversResponseDTO: Codable, Sendable {
    let source: String
    let year: Int
    let event: String
    let session: String
    let drivers: [FastF1DriverDTO]
}

nonisolated struct FastF1DriverDTO: Codable, Sendable, Identifiable {
    let code: String
    let driverNumber: String
    let firstName: String
    let lastName: String
    let fullName: String
    let teamName: String
    let teamColor: String?
    let position: Int?

    var id: String { code }

    enum CodingKeys: String, CodingKey {
        case code
        case driverNumber = "driver_number"
        case firstName = "first_name"
        case lastName = "last_name"
        case fullName = "full_name"
        case teamName = "team_name"
        case teamColor = "team_color"
        case position
    }
}

nonisolated struct FastF1CompareResponseDTO: Codable, Sendable {
    let source: String
    let telemetryOrigin: String?
    let isLive: Bool
    let year: Int
    let eventName: String
    let location: String
    let sessionCode: String
    let sessionName: String
    let circuitLengthM: Double
    let samples: Int
    let distanceM: [Double]
    let driverA: FastF1DriverCompareDTO
    let driverB: FastF1DriverCompareDTO

    enum CodingKeys: String, CodingKey {
        case source
        case telemetryOrigin = "telemetry_origin"
        case isLive = "is_live"
        case year
        case eventName = "event_name"
        case location
        case sessionCode = "session_code"
        case sessionName = "session_name"
        case circuitLengthM = "circuit_length_m"
        case samples
        case distanceM = "distance_m"
        case driverA = "driver_a"
        case driverB = "driver_b"
    }
}

nonisolated struct FastF1DriverCompareDTO: Codable, Sendable {
    let code: String
    let driverNumber: String
    let fullName: String
    let teamName: String
    let teamColor: String?
    let position: Int?
    let lapNumber: Int?
    let lapTimeS: Double?
    let sector1S: Double?
    let sector2S: Double?
    let sector3S: Double?
    let compound: String?
    let tyreLife: Int?
    let topSpeedKmh: Double
    let zoneMetrics: FastF1ZoneMetricsDTO
    let telemetry: FastF1TelemetryArraysDTO
    let stints: [FastF1StintDTO]
    let laps: [FastF1LapSummaryDTO]

    enum CodingKeys: String, CodingKey {
        case code
        case driverNumber = "driver_number"
        case fullName = "full_name"
        case teamName = "team_name"
        case teamColor = "team_color"
        case position
        case lapNumber = "lap_number"
        case lapTimeS = "lap_time_s"
        case sector1S = "sector_1_s"
        case sector2S = "sector_2_s"
        case sector3S = "sector_3_s"
        case compound
        case tyreLife = "tyre_life"
        case topSpeedKmh = "top_speed_kmh"
        case zoneMetrics = "zone_metrics"
        case telemetry
        case stints
        case laps
    }
}

nonisolated struct FastF1ZoneMetricsDTO: Codable, Sendable {
    let top: Double
    let t11Brake: Double
    let t11Apex: Double
    let t11Exit: Double
    let t12Exit: Double
    let t12P50: Double
    let t12P100: Double

    enum CodingKeys: String, CodingKey {
        case top
        case t11Brake = "t11_brake"
        case t11Apex = "t11_apex"
        case t11Exit = "t11_exit"
        case t12Exit = "t12_exit"
        case t12P50 = "t12_p50"
        case t12P100 = "t12_p100"
    }
}

nonisolated struct FastF1TelemetryArraysDTO: Codable, Sendable {
    let speed: [Double]
    let throttle: [Double]
    let rpm: [Double]
    let brake: [Double]
    let gear: [Double]
    let drs: [Double]
}

nonisolated struct FastF1StintDTO: Codable, Sendable, Identifiable {
    let stintNumber: Int
    let compound: String
    let lapStart: Int
    let lapEnd: Int
    let lapsCount: Int
    let tyreAge: Int?
    let freshTyre: Bool?

    var id: Int { stintNumber }

    enum CodingKeys: String, CodingKey {
        case stintNumber = "stint_number"
        case compound
        case lapStart = "lap_start"
        case lapEnd = "lap_end"
        case lapsCount = "laps_count"
        case tyreAge = "tyre_age"
        case freshTyre = "fresh_tyre"
    }
}

nonisolated struct FastF1LapSummaryDTO: Codable, Sendable, Identifiable {
    let lapNumber: Int
    let lapTimeS: Double
    let sector1S: Double?
    let sector2S: Double?
    let sector3S: Double?
    let compound: String?
    let tyreLife: Int?
    let isPersonalBest: Bool

    var id: Int { lapNumber }

    enum CodingKeys: String, CodingKey {
        case lapNumber = "lap_number"
        case lapTimeS = "lap_time_s"
        case sector1S = "sector_1_s"
        case sector2S = "sector_2_s"
        case sector3S = "sector_3_s"
        case compound
        case tyreLife = "tyre_life"
        case isPersonalBest = "is_personal_best"
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
