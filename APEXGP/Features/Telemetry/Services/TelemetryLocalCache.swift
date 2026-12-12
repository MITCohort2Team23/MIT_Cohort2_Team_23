<<<<<<< HEAD
import Foundation

// MARK: - Local JSON Cache Schema (FileManager-backed, zero database)

nonisolated struct CachedTelemetryChannelsDTO: Codable, Sendable {
    let speed: [Double]
    let throttle: [Double]
    let rpm: [Double]
    let brake: [Double]
    let gear: [Double]
    let drs: [Double]
}

nonisolated struct CachedZoneMetricsDTO: Codable, Sendable {
    let top: Double
    let t11Brake: Double
    let t11Apex: Double
    let t11Exit: Double
    let t12Exit: Double
    let t12P50: Double
    let t12P100: Double
}

nonisolated struct CachedTyreStintDTO: Codable, Sendable {
    let stintNumber: Int
    let compound: String
    let lapStart: Int
    let lapEnd: Int
    let lapsCount: Int
    let tyreAge: Int?
    let freshTyre: Bool?
}

nonisolated struct CachedLapSummaryDTO: Codable, Sendable {
    let lapNumber: Int
    let lapTimeS: Double
    let sector1S: Double?
    let sector2S: Double?
    let sector3S: Double?
    let compound: String?
    let tyreLife: Int?
    let isPersonalBest: Bool
}

nonisolated struct CachedDriverPayloadDTO: Codable, Sendable {
    let code: String
    let driverNumber: String
    let fullName: String
    let teamName: String
    let teamColor: String?
    let position: Int?
    let lapNumber: Int?
    let lapTimeS: Double
    let sector1S: Double?
    let sector2S: Double?
    let sector3S: Double?
    let compound: String?
    let tyreLife: Int?
    let zoneMetrics: CachedZoneMetricsDTO
    let telemetry: CachedTelemetryChannelsDTO
    let timestamps: [String]
    let stints: [CachedTyreStintDTO]
    let laps: [CachedLapSummaryDTO]
}

nonisolated struct CachedDriverTelemetryDTO: Codable, Sendable {
    let schemaVersion: Int
    let cachedAt: Date
    let year: Int
    let circuitId: String
    let eventName: String
    let sessionCode: String
    let sessionName: String
    let sessionDateStart: String?
    let sessionDateEnd: String?
    let provider: TelemetryProviderKind
    let telemetryOrigin: String
    let circuitLengthM: Double
    let driver: CachedDriverPayloadDTO
}

/// Manages historical telemetry JSON files on disk via Swift `FileManager`.
/// Folder layout: `Caches/F1TelemetryCache/{year}/{grand_prix}/{session}/{driver}.json`
/// Strictly excludes live/in-progress telemetry and never uses any database.
actor TelemetryLocalCache {
    static let shared = TelemetryLocalCache()
    static let currentSchemaVersion = 2

    private let fileManager = FileManager.default
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let rootURL: URL

    init(baseDirectory: URL? = nil) {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.sortedKeys]
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec

        if let baseDirectory {
            self.rootURL = baseDirectory.appendingPathComponent("F1TelemetryCache", isDirectory: true)
        } else {
            let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.rootURL = caches.appendingPathComponent("F1TelemetryCache", isDirectory: true)
        }
    }

    /// Reads and validates a cached historical driver telemetry JSON file.
    /// Automatically deletes corrupted or outdated files and returns `nil` on cache miss.
    func loadDriver(
        year: Int,
        grandPrix: String,
        circuitId: String,
        sessionCode: String,
        driverCode: String,
        requestedLap: Int?,
        maxAge: TimeInterval? = nil
    ) -> CachedDriverTelemetryDTO? {
        let fileURL = driverFileURL(
            year: year,
            grandPrix: grandPrix,
            sessionCode: sessionCode,
            driverCode: driverCode,
            requestedLap: requestedLap
        )

        guard fileManager.fileExists(atPath: fileURL.path) else {
            return nil
        }

        do {
            let data = try Data(contentsOf: fileURL)
            let entry = try decoder.decode(CachedDriverTelemetryDTO.self, from: data)

            // Validate schema, metadata identity, and aligned telemetry arrays
            guard entry.schemaVersion == Self.currentSchemaVersion,
                  entry.year == year,
                  entry.circuitId == circuitId,
                  entry.sessionCode.uppercased() == sessionCode.uppercased(),
                  entry.driver.code.uppercased() == driverCode.uppercased(),
                  isTelemetryValid(entry.driver.telemetry) else {
                try? fileManager.removeItem(at: fileURL)
                return nil
            }

            if let requestedLap, entry.driver.lapNumber != requestedLap {
                return nil
            }

            // Freshness check: recent sessions (< 24h old) expire after 15m; older historical sessions expire after 7 days
            let ttl = maxAge ?? defaultTTL(sessionDateEnd: entry.sessionDateEnd)
            if Date().timeIntervalSince(entry.cachedAt) > ttl {
                try? fileManager.removeItem(at: fileURL)
                return nil
            }

            return entry
        } catch {
            // Corrupted or incompatible JSON file — delete cleanly
            try? fileManager.removeItem(at: fileURL)
            return nil
        }
    }

    /// Saves a completed historical driver telemetry entry as a JSON file.
    /// Live telemetry must never be passed here.
    func saveDriver(
        _ entry: CachedDriverTelemetryDTO,
        requestedLap: Int?
    ) {
        guard entry.schemaVersion == Self.currentSchemaVersion,
              isTelemetryValid(entry.driver.telemetry) else {
            return
        }

        let fileURL = driverFileURL(
            year: entry.year,
            grandPrix: entry.eventName,
            sessionCode: entry.sessionCode,
            driverCode: entry.driver.code,
            requestedLap: requestedLap
        )

        let dirURL = fileURL.deletingLastPathComponent()
        do {
            if !fileManager.fileExists(atPath: dirURL.path) {
                try fileManager.createDirectory(at: dirURL, withIntermediateDirectories: true)
            }
            let data = try encoder.encode(entry)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            // Non-fatal cache write failure
        }
    }

    /// Removes cached files for a specific session (e.g., when refreshing cache).
    func removeSession(year: Int, grandPrix: String, sessionCode: String) {
        let dir = sessionDirectoryURL(year: year, grandPrix: grandPrix, sessionCode: sessionCode)
        try? fileManager.removeItem(at: dir)
    }

    /// Removes all locally cached telemetry JSON files.
    func clearAll() {
        try? fileManager.removeItem(at: rootURL)
    }

    /// Path exposed for diagnostics/testing.
    func filePath(
        year: Int,
        grandPrix: String,
        sessionCode: String,
        driverCode: String,
        requestedLap: Int? = nil
    ) -> URL {
        driverFileURL(
            year: year,
            grandPrix: grandPrix,
            sessionCode: sessionCode,
            driverCode: driverCode,
            requestedLap: requestedLap
        )
    }

    // MARK: - Helpers

    private func sessionDirectoryURL(year: Int, grandPrix: String, sessionCode: String) -> URL {
        let gpSlug = Self.slug(grandPrix)
        let sessSlug = Self.slug(sessionCode).uppercased()
        return rootURL
            .appendingPathComponent(String(year), isDirectory: true)
            .appendingPathComponent(gpSlug, isDirectory: true)
            .appendingPathComponent(sessSlug, isDirectory: true)
    }

    private func driverFileURL(
        year: Int,
        grandPrix: String,
        sessionCode: String,
        driverCode: String,
        requestedLap: Int?
    ) -> URL {
        let code = driverCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let filename = requestedLap.map { "\(code)_lap_\($0).json" } ?? "\(code).json"
        return sessionDirectoryURL(year: year, grandPrix: grandPrix, sessionCode: sessionCode)
            .appendingPathComponent(filename, isDirectory: false)
    }

    private func isTelemetryValid(_ t: CachedTelemetryChannelsDTO) -> Bool {
        let n = t.speed.count
        guard n >= 5 else { return false }
        return t.throttle.count == n
            && t.rpm.count == n
            && t.brake.count == n
            && t.gear.count == n
            && t.drs.count == n
    }

    private func defaultTTL(sessionDateEnd: String?) -> TimeInterval {
        if let endStr = sessionDateEnd, let endDate = Self.parseISO(endStr) {
            let age = Date().timeIntervalSince(endDate)
            if age >= 0 && age < 86_400 {
                return 900 // 15 minutes for sessions within the last 24h
            }
        }
        return 7 * 86_400 // 7 days for older historical sessions
    }

    private static func slug(_ raw: String) -> String {
        let lower = raw.lowercased()
        let cleaned = lower.map { ch -> Character in
            (ch.isLetter || ch.isNumber) ? ch : "-"
        }
        let collapsed = String(cleaned)
            .split(separator: "-", omittingEmptySubsequences: true)
            .joined(separator: "-")
        return collapsed.isEmpty ? "unknown" : collapsed
    }

    private static func parseISO(_ str: String) -> Date? {
        let isoFrac = ISO8601DateFormatter()
        isoFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = isoFrac.date(from: str) { return d }
        let isoPlain = ISO8601DateFormatter()
        isoPlain.formatOptions = [.withInternetDateTime]
        return isoPlain.date(from: str)
    }
}
=======
import Foundation

// MARK: - Local JSON Cache Schema (FileManager-backed, zero database)

nonisolated struct CachedTelemetryChannelsDTO: Codable, Sendable {
    let speed: [Double]
    let throttle: [Double]
    let rpm: [Double]
    let brake: [Double]
    let gear: [Double]
    let drs: [Double]
}

nonisolated struct CachedZoneMetricsDTO: Codable, Sendable {
    let top: Double
    let t11Brake: Double
    let t11Apex: Double
    let t11Exit: Double
    let t12Exit: Double
    let t12P50: Double
    let t12P100: Double
}

nonisolated struct CachedTyreStintDTO: Codable, Sendable {
    let stintNumber: Int
    let compound: String
    let lapStart: Int
    let lapEnd: Int
    let lapsCount: Int
    let tyreAge: Int?
    let freshTyre: Bool?
}

nonisolated struct CachedLapSummaryDTO: Codable, Sendable {
    let lapNumber: Int
    let lapTimeS: Double
    let sector1S: Double?
    let sector2S: Double?
    let sector3S: Double?
    let compound: String?
    let tyreLife: Int?
    let isPersonalBest: Bool
}

nonisolated struct CachedDriverPayloadDTO: Codable, Sendable {
    let code: String
    let driverNumber: String
    let fullName: String
    let teamName: String
    let teamColor: String?
    let position: Int?
    let lapNumber: Int?
    let lapTimeS: Double
    let sector1S: Double?
    let sector2S: Double?
    let sector3S: Double?
    let compound: String?
    let tyreLife: Int?
    let zoneMetrics: CachedZoneMetricsDTO
    let telemetry: CachedTelemetryChannelsDTO
    let timestamps: [String]
    let stints: [CachedTyreStintDTO]
    let laps: [CachedLapSummaryDTO]
}

nonisolated struct CachedDriverTelemetryDTO: Codable, Sendable {
    let schemaVersion: Int
    let cachedAt: Date
    let year: Int
    let circuitId: String
    let eventName: String
    let sessionCode: String
    let sessionName: String
    let sessionDateStart: String?
    let sessionDateEnd: String?
    let provider: TelemetryProviderKind
    let telemetryOrigin: String
    let circuitLengthM: Double
    let driver: CachedDriverPayloadDTO
}

/// Manages historical telemetry JSON files on disk via Swift `FileManager`.
/// Folder layout: `Caches/F1TelemetryCache/{year}/{grand_prix}/{session}/{driver}.json`
/// Strictly excludes live/in-progress telemetry and never uses any database.
actor TelemetryLocalCache {
    static let shared = TelemetryLocalCache()
    static let currentSchemaVersion = 2

    private let fileManager = FileManager.default
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder
    private let rootURL: URL

    init(baseDirectory: URL? = nil) {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.sortedKeys]
        self.encoder = enc

        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        self.decoder = dec

        if let baseDirectory {
            self.rootURL = baseDirectory.appendingPathComponent("F1TelemetryCache", isDirectory: true)
        } else {
            let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.rootURL = caches.appendingPathComponent("F1TelemetryCache", isDirectory: true)
        }
    }

    /// Reads and validates a cached historical driver telemetry JSON file.
    /// Automatically deletes corrupted or outdated files and returns `nil` on cache miss.
    func loadDriver(
        year: Int,
        grandPrix: String,
        circuitId: String,
        sessionCode: String,
        driverCode: String,
        requestedLap: Int?,
        maxAge: TimeInterval? = nil
    ) -> CachedDriverTelemetryDTO? {
        let fileURL = driverFileURL(
            year: year,
            grandPrix: grandPrix,
            sessionCode: sessionCode,
            driverCode: driverCode,
            requestedLap: requestedLap
        )

        guard fileManager.fileExists(atPath: fileURL.path) else {
            return nil
        }

        do {
            let data = try Data(contentsOf: fileURL)
            let entry = try decoder.decode(CachedDriverTelemetryDTO.self, from: data)

            // Validate schema, metadata identity, and aligned telemetry arrays
            guard entry.schemaVersion == Self.currentSchemaVersion,
                  entry.year == year,
                  entry.circuitId == circuitId,
                  entry.sessionCode.uppercased() == sessionCode.uppercased(),
                  entry.driver.code.uppercased() == driverCode.uppercased(),
                  isTelemetryValid(entry.driver.telemetry) else {
                try? fileManager.removeItem(at: fileURL)
                return nil
            }

            if let requestedLap, entry.driver.lapNumber != requestedLap {
                return nil
            }

            // Freshness check: recent sessions (< 24h old) expire after 15m; older historical sessions expire after 7 days
            let ttl = maxAge ?? defaultTTL(sessionDateEnd: entry.sessionDateEnd)
            if Date().timeIntervalSince(entry.cachedAt) > ttl {
                try? fileManager.removeItem(at: fileURL)
                return nil
            }

            return entry
        } catch {
            // Corrupted or incompatible JSON file — delete cleanly
            try? fileManager.removeItem(at: fileURL)
            return nil
        }
    }

    /// Saves a completed historical driver telemetry entry as a JSON file.
    /// Live telemetry must never be passed here.
    func saveDriver(
        _ entry: CachedDriverTelemetryDTO,
        requestedLap: Int?
    ) {
        guard entry.schemaVersion == Self.currentSchemaVersion,
              isTelemetryValid(entry.driver.telemetry) else {
            return
        }

        let fileURL = driverFileURL(
            year: entry.year,
            grandPrix: entry.eventName,
            sessionCode: entry.sessionCode,
            driverCode: entry.driver.code,
            requestedLap: requestedLap
        )

        let dirURL = fileURL.deletingLastPathComponent()
        do {
            if !fileManager.fileExists(atPath: dirURL.path) {
                try fileManager.createDirectory(at: dirURL, withIntermediateDirectories: true)
            }
            let data = try encoder.encode(entry)
            try data.write(to: fileURL, options: [.atomic])
        } catch {
            // Non-fatal cache write failure
        }
    }

    /// Removes cached files for a specific session (e.g., when refreshing cache).
    func removeSession(year: Int, grandPrix: String, sessionCode: String) {
        let dir = sessionDirectoryURL(year: year, grandPrix: grandPrix, sessionCode: sessionCode)
        try? fileManager.removeItem(at: dir)
    }

    /// Removes all locally cached telemetry JSON files.
    func clearAll() {
        try? fileManager.removeItem(at: rootURL)
    }

    /// Path exposed for diagnostics/testing.
    func filePath(
        year: Int,
        grandPrix: String,
        sessionCode: String,
        driverCode: String,
        requestedLap: Int? = nil
    ) -> URL {
        driverFileURL(
            year: year,
            grandPrix: grandPrix,
            sessionCode: sessionCode,
            driverCode: driverCode,
            requestedLap: requestedLap
        )
    }

    // MARK: - Helpers

    private func sessionDirectoryURL(year: Int, grandPrix: String, sessionCode: String) -> URL {
        let gpSlug = Self.slug(grandPrix)
        let sessSlug = Self.slug(sessionCode).uppercased()
        return rootURL
            .appendingPathComponent(String(year), isDirectory: true)
            .appendingPathComponent(gpSlug, isDirectory: true)
            .appendingPathComponent(sessSlug, isDirectory: true)
    }

    private func driverFileURL(
        year: Int,
        grandPrix: String,
        sessionCode: String,
        driverCode: String,
        requestedLap: Int?
    ) -> URL {
        let code = driverCode.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        let filename = requestedLap.map { "\(code)_lap_\($0).json" } ?? "\(code).json"
        return sessionDirectoryURL(year: year, grandPrix: grandPrix, sessionCode: sessionCode)
            .appendingPathComponent(filename, isDirectory: false)
    }

    private func isTelemetryValid(_ t: CachedTelemetryChannelsDTO) -> Bool {
        let n = t.speed.count
        guard n >= 5 else { return false }
        return t.throttle.count == n
            && t.rpm.count == n
            && t.brake.count == n
            && t.gear.count == n
            && t.drs.count == n
    }

    private func defaultTTL(sessionDateEnd: String?) -> TimeInterval {
        if let endStr = sessionDateEnd, let endDate = Self.parseISO(endStr) {
            let age = Date().timeIntervalSince(endDate)
            if age >= 0 && age < 86_400 {
                return 900 // 15 minutes for sessions within the last 24h
            }
        }
        return 7 * 86_400 // 7 days for older historical sessions
    }

    private static func slug(_ raw: String) -> String {
        let lower = raw.lowercased()
        let cleaned = lower.map { ch -> Character in
            (ch.isLetter || ch.isNumber) ? ch : "-"
        }
        let collapsed = String(cleaned)
            .split(separator: "-", omittingEmptySubsequences: true)
            .joined(separator: "-")
        return collapsed.isEmpty ? "unknown" : collapsed
    }

    private static func parseISO(_ str: String) -> Date? {
        let isoFrac = ISO8601DateFormatter()
        isoFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = isoFrac.date(from: str) { return d }
        let isoPlain = ISO8601DateFormatter()
        isoPlain.formatOptions = [.withInternetDateTime]
        return isoPlain.date(from: str)
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
