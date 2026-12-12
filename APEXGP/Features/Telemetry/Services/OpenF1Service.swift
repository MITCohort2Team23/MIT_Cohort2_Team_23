<<<<<<< HEAD
import Foundation

/// Thread-safe pacer ensuring OpenF1 requests stay safely below the 3 requests/second free-tier limit.
private actor OpenF1RateLimiter {
    private var lastRequestTime: ContinuousClock.Instant?
    private let minInterval: Duration = .milliseconds(380)

    func waitTurn() async throws {
        let now = ContinuousClock.now
        if let last = lastRequestTime {
            let elapsed = last.duration(to: now)
            if elapsed < minInterval {
                try await Task.sleep(for: minInterval - elapsed)
            }
        }
        lastRequestTime = ContinuousClock.now
    }
}

/// Direct OpenF1 REST client (`https://api.openf1.org/v1`) using URLSession and Codable.
/// Used for speed, RPM, throttle, brake, gear, DRS, driver position, and live telemetry.
nonisolated final class OpenF1Service: Sendable {
    private let session: URLSession
    private let decoder: JSONDecoder
    private let rateLimiter = OpenF1RateLimiter()

    init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 20
            config.timeoutIntervalForResource = 30
            config.requestCachePolicy = .reloadIgnoringLocalCacheData
            self.session = URLSession(configuration: config)
        }
        self.decoder = JSONDecoder()
    }

    func fetchLatestSession() async throws -> OpenF1SessionDTO {
        let items: [OpenF1SessionDTO] = try await get(
            path: "sessions",
            query: [URLQueryItem(name: "session_key", value: "latest")]
        )
        guard let first = items.first else {
            throw TelemetryError.emptyResponse("No latest OpenF1 session found.")
        }
        return first
    }

    func fetchSessions(year: Int, countryOrLocation: String? = nil) async throws -> [OpenF1SessionDTO] {
        var query = [URLQueryItem(name: "year", value: String(year))]
        if let countryOrLocation, !countryOrLocation.isEmpty {
            query.append(URLQueryItem(name: "country_name", value: countryOrLocation))
        }
        var items: [OpenF1SessionDTO] = try await get(path: "sessions", query: query)
        if items.isEmpty, countryOrLocation != nil {
            items = try await get(path: "sessions", query: [URLQueryItem(name: "year", value: String(year))])
        }
        return items
    }

    func fetchDrivers(sessionKey: Int) async throws -> [OpenF1DriverDTO] {
        try await get(
            path: "drivers",
            query: [URLQueryItem(name: "session_key", value: String(sessionKey))]
        )
    }

    func fetchLaps(sessionKey: Int, driverNumber: Int) async throws -> [OpenF1LapDTO] {
        try await get(
            path: "laps",
            query: [
                URLQueryItem(name: "session_key", value: String(sessionKey)),
                URLQueryItem(name: "driver_number", value: String(driverNumber))
            ]
        )
    }

    func fetchPositions(sessionKey: Int, driverNumber: Int) async throws -> [OpenF1PositionDTO] {
        try await get(
            path: "position",
            query: [
                URLQueryItem(name: "session_key", value: String(sessionKey)),
                URLQueryItem(name: "driver_number", value: String(driverNumber))
            ]
        )
    }

    func fetchStints(sessionKey: Int, driverNumber: Int) async throws -> [OpenF1StintDTO] {
        try await get(
            path: "stints",
            query: [
                URLQueryItem(name: "session_key", value: String(sessionKey)),
                URLQueryItem(name: "driver_number", value: String(driverNumber))
            ]
        )
    }

    /// Fetches OpenF1 car telemetry (`speed`, `rpm`, `throttle`, `brake`, `n_gear`, `drs`)
    /// optionally bounded by ISO8601 `date>` / `date<` filters.
    func fetchCarData(
        sessionKey: Int,
        driverNumber: Int,
        dateAfter: String? = nil,
        dateBefore: String? = nil
    ) async throws -> [OpenF1CarDataDTO] {
        var components = URLComponents(string: "\(TelemetryAPIConfig.openF1BaseURL)/car_data")
        var items = [
            URLQueryItem(name: "session_key", value: String(sessionKey)),
            URLQueryItem(name: "driver_number", value: String(driverNumber))
        ]
        if let dateAfter {
            items.append(URLQueryItem(name: "date>", value: dateAfter))
        }
        if let dateBefore {
            items.append(URLQueryItem(name: "date<", value: dateBefore))
        }
        components?.queryItems = items
        guard let url = components?.url else { throw TelemetryError.invalidURL }
        return try await request(url: url)
    }

    private func get<T: Decodable>(path: String, query: [URLQueryItem]) async throws -> T {
        var components = URLComponents(string: "\(TelemetryAPIConfig.openF1BaseURL)/\(path)")
        components?.queryItems = query
        guard let url = components?.url else { throw TelemetryError.invalidURL }
        return try await request(url: url)
    }

    private func request<T: Decodable>(url: URL, attempt: Int = 0) async throws -> T {
        try await rateLimiter.waitTurn()

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(from: url)
        } catch let urlErr as URLError {
            if urlErr.code == .cancelled {
                throw CancellationError()
            }
            throw TelemetryError.networkUnavailable(urlErr.localizedDescription)
        } catch {
            throw TelemetryError.networkUnavailable(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw TelemetryError.networkUnavailable("Invalid HTTP response from OpenF1.")
        }

        if http.statusCode == 429 && attempt < 2 {
            try await Task.sleep(for: .milliseconds(1100))
            return try await request(url: url, attempt: attempt + 1)
        }

        if http.statusCode == 404 {
            let detail = (try? decoder.decode(OpenF1ErrorDTO.self, from: data).detail) ?? "No results found."
            throw TelemetryError.emptyResponse(detail)
        }

        guard (200..<300).contains(http.statusCode) else {
            let detail = (try? decoder.decode(OpenF1ErrorDTO.self, from: data).detail)
                ?? String(data: data, encoding: .utf8)
                ?? "HTTP \(http.statusCode)"
            throw TelemetryError.httpError(http.statusCode, detail)
        }

        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw TelemetryError.decodingFailed(error.localizedDescription)
        }
    }
}
=======
import Foundation

/// Thread-safe pacer ensuring OpenF1 requests stay safely below the 3 requests/second free-tier limit.
private actor OpenF1RateLimiter {
    private var lastRequestTime: ContinuousClock.Instant?
    private let minInterval: Duration = .milliseconds(380)

    func waitTurn() async throws {
        let now = ContinuousClock.now
        if let last = lastRequestTime {
            let elapsed = last.duration(to: now)
            if elapsed < minInterval {
                try await Task.sleep(for: minInterval - elapsed)
            }
        }
        lastRequestTime = ContinuousClock.now
    }
}

/// Direct OpenF1 REST client (`https://api.openf1.org/v1`) using URLSession and Codable.
/// Used for speed, RPM, throttle, brake, gear, DRS, driver position, and live telemetry.
nonisolated final class OpenF1Service: Sendable {
    private let session: URLSession
    private let decoder: JSONDecoder
    private let rateLimiter = OpenF1RateLimiter()

    init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 20
            config.timeoutIntervalForResource = 30
            config.requestCachePolicy = .reloadIgnoringLocalCacheData
            self.session = URLSession(configuration: config)
        }
        self.decoder = JSONDecoder()
    }

    func fetchLatestSession() async throws -> OpenF1SessionDTO {
        let items: [OpenF1SessionDTO] = try await get(
            path: "sessions",
            query: [URLQueryItem(name: "session_key", value: "latest")]
        )
        guard let first = items.first else {
            throw TelemetryError.emptyResponse("No latest OpenF1 session found.")
        }
        return first
    }

    func fetchSessions(year: Int, countryOrLocation: String? = nil) async throws -> [OpenF1SessionDTO] {
        var query = [URLQueryItem(name: "year", value: String(year))]
        if let countryOrLocation, !countryOrLocation.isEmpty {
            query.append(URLQueryItem(name: "country_name", value: countryOrLocation))
        }
        var items: [OpenF1SessionDTO] = try await get(path: "sessions", query: query)
        if items.isEmpty, countryOrLocation != nil {
            items = try await get(path: "sessions", query: [URLQueryItem(name: "year", value: String(year))])
        }
        return items
    }

    func fetchDrivers(sessionKey: Int) async throws -> [OpenF1DriverDTO] {
        try await get(
            path: "drivers",
            query: [URLQueryItem(name: "session_key", value: String(sessionKey))]
        )
    }

    func fetchLaps(sessionKey: Int, driverNumber: Int) async throws -> [OpenF1LapDTO] {
        try await get(
            path: "laps",
            query: [
                URLQueryItem(name: "session_key", value: String(sessionKey)),
                URLQueryItem(name: "driver_number", value: String(driverNumber))
            ]
        )
    }

    func fetchPositions(sessionKey: Int, driverNumber: Int) async throws -> [OpenF1PositionDTO] {
        try await get(
            path: "position",
            query: [
                URLQueryItem(name: "session_key", value: String(sessionKey)),
                URLQueryItem(name: "driver_number", value: String(driverNumber))
            ]
        )
    }

    func fetchStints(sessionKey: Int, driverNumber: Int) async throws -> [OpenF1StintDTO] {
        try await get(
            path: "stints",
            query: [
                URLQueryItem(name: "session_key", value: String(sessionKey)),
                URLQueryItem(name: "driver_number", value: String(driverNumber))
            ]
        )
    }

    /// Fetches OpenF1 car telemetry (`speed`, `rpm`, `throttle`, `brake`, `n_gear`, `drs`)
    /// optionally bounded by ISO8601 `date>` / `date<` filters.
    func fetchCarData(
        sessionKey: Int,
        driverNumber: Int,
        dateAfter: String? = nil,
        dateBefore: String? = nil
    ) async throws -> [OpenF1CarDataDTO] {
        var components = URLComponents(string: "\(TelemetryAPIConfig.openF1BaseURL)/car_data")
        var items = [
            URLQueryItem(name: "session_key", value: String(sessionKey)),
            URLQueryItem(name: "driver_number", value: String(driverNumber))
        ]
        if let dateAfter {
            items.append(URLQueryItem(name: "date>", value: dateAfter))
        }
        if let dateBefore {
            items.append(URLQueryItem(name: "date<", value: dateBefore))
        }
        components?.queryItems = items
        guard let url = components?.url else { throw TelemetryError.invalidURL }
        return try await request(url: url)
    }

    private func get<T: Decodable>(path: String, query: [URLQueryItem]) async throws -> T {
        var components = URLComponents(string: "\(TelemetryAPIConfig.openF1BaseURL)/\(path)")
        components?.queryItems = query
        guard let url = components?.url else { throw TelemetryError.invalidURL }
        return try await request(url: url)
    }

    private func request<T: Decodable>(url: URL, attempt: Int = 0) async throws -> T {
        try await rateLimiter.waitTurn()

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(from: url)
        } catch let urlErr as URLError {
            if urlErr.code == .cancelled {
                throw CancellationError()
            }
            throw TelemetryError.networkUnavailable(urlErr.localizedDescription)
        } catch {
            throw TelemetryError.networkUnavailable(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw TelemetryError.networkUnavailable("Invalid HTTP response from OpenF1.")
        }

        if http.statusCode == 429 && attempt < 2 {
            try await Task.sleep(for: .milliseconds(1100))
            return try await request(url: url, attempt: attempt + 1)
        }

        if http.statusCode == 404 {
            let detail = (try? decoder.decode(OpenF1ErrorDTO.self, from: data).detail) ?? "No results found."
            throw TelemetryError.emptyResponse(detail)
        }

        guard (200..<300).contains(http.statusCode) else {
            let detail = (try? decoder.decode(OpenF1ErrorDTO.self, from: data).detail)
                ?? String(data: data, encoding: .utf8)
                ?? "HTTP \(http.statusCode)"
            throw TelemetryError.httpError(http.statusCode, detail)
        }

        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw TelemetryError.decodingFailed(error.localizedDescription)
        }
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
