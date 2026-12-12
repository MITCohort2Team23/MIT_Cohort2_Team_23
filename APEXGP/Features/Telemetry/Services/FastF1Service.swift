<<<<<<< HEAD
import Foundation

/// HTTP client for the lightweight Python FastF1 backend (`backend/main.py`).
/// Used for historical telemetry, lap comparisons, sector analysis, and tyre stint info.
nonisolated final class FastF1Service: Sendable {
    private let baseURL: String
    private let session: URLSession
    private let decoder: JSONDecoder

    init(baseURL: String = TelemetryAPIConfig.fastF1DefaultBaseURL, session: URLSession? = nil) {
        self.baseURL = baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 45
            config.timeoutIntervalForResource = 60
            config.requestCachePolicy = .reloadIgnoringLocalCacheData
            self.session = URLSession(configuration: config)
        }
        self.decoder = JSONDecoder()
    }

    func checkHealth() async throws -> FastF1HealthDTO {
        try await get(path: "health", query: [])
    }

    func fetchSessions(year: Int, event: String? = nil) async throws -> FastF1SessionsResponseDTO {
        var query = [URLQueryItem(name: "year", value: String(year))]
        if let event, !event.isEmpty {
            query.append(URLQueryItem(name: "event", value: event))
        }
        return try await get(path: "api/fastf1/sessions", query: query)
    }

    func fetchDrivers(year: Int, event: String, sessionCode: String) async throws -> FastF1DriversResponseDTO {
        try await get(
            path: "api/fastf1/drivers",
            query: [
                URLQueryItem(name: "year", value: String(year)),
                URLQueryItem(name: "event", value: event),
                URLQueryItem(name: "session", value: sessionCode)
            ]
        )
    }

    func fetchComparison(
        year: Int,
        event: String,
        sessionCode: String,
        driverA: String,
        driverB: String,
        lapA: Int? = nil,
        lapB: Int? = nil,
        samples: Int = 201
    ) async throws -> FastF1CompareResponseDTO {
        var query = [
            URLQueryItem(name: "year", value: String(year)),
            URLQueryItem(name: "event", value: event),
            URLQueryItem(name: "session", value: sessionCode),
            URLQueryItem(name: "driver_a", value: driverA),
            URLQueryItem(name: "driver_b", value: driverB),
            URLQueryItem(name: "samples", value: String(samples))
        ]
        if let lapA {
            query.append(URLQueryItem(name: "lap_a", value: String(lapA)))
        }
        if let lapB {
            query.append(URLQueryItem(name: "lap_b", value: String(lapB)))
        }
        return try await get(path: "api/fastf1/compare", query: query)
    }

    private func get<T: Decodable>(path: String, query: [URLQueryItem]) async throws -> T {
        var components = URLComponents(string: "\(baseURL)/\(path)")
        if !query.isEmpty {
            components?.queryItems = query
        }
        guard let url = components?.url else { throw TelemetryError.invalidURL }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(from: url)
        } catch let urlErr as URLError {
            if urlErr.code == .cancelled {
                throw CancellationError()
            }
            if urlErr.code == .cannotConnectToHost || urlErr.code == .timedOut || urlErr.code == .networkConnectionLost {
                throw TelemetryError.backendUnreachable(baseURL)
            }
            throw TelemetryError.networkUnavailable(urlErr.localizedDescription)
        } catch {
            throw TelemetryError.networkUnavailable(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw TelemetryError.networkUnavailable("Invalid HTTP response from FastF1 backend.")
        }

        guard (200..<300).contains(http.statusCode) else {
            let detail = (try? decoder.decode(OpenF1ErrorDTO.self, from: data).detail)
                ?? String(data: data, encoding: .utf8)
                ?? "HTTP \(http.statusCode)"
            if http.statusCode == 404 {
                throw TelemetryError.emptyResponse(detail)
            }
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

/// HTTP client for the lightweight Python FastF1 backend (`backend/main.py`).
/// Used for historical telemetry, lap comparisons, sector analysis, and tyre stint info.
nonisolated final class FastF1Service: Sendable {
    private let baseURL: String
    private let session: URLSession
    private let decoder: JSONDecoder

    init(baseURL: String = TelemetryAPIConfig.fastF1DefaultBaseURL, session: URLSession? = nil) {
        self.baseURL = baseURL.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.ephemeral
            config.timeoutIntervalForRequest = 45
            config.timeoutIntervalForResource = 60
            config.requestCachePolicy = .reloadIgnoringLocalCacheData
            self.session = URLSession(configuration: config)
        }
        self.decoder = JSONDecoder()
    }

    func checkHealth() async throws -> FastF1HealthDTO {
        try await get(path: "health", query: [])
    }

    func fetchSessions(year: Int, event: String? = nil) async throws -> FastF1SessionsResponseDTO {
        var query = [URLQueryItem(name: "year", value: String(year))]
        if let event, !event.isEmpty {
            query.append(URLQueryItem(name: "event", value: event))
        }
        return try await get(path: "api/fastf1/sessions", query: query)
    }

    func fetchDrivers(year: Int, event: String, sessionCode: String) async throws -> FastF1DriversResponseDTO {
        try await get(
            path: "api/fastf1/drivers",
            query: [
                URLQueryItem(name: "year", value: String(year)),
                URLQueryItem(name: "event", value: event),
                URLQueryItem(name: "session", value: sessionCode)
            ]
        )
    }

    func fetchComparison(
        year: Int,
        event: String,
        sessionCode: String,
        driverA: String,
        driverB: String,
        lapA: Int? = nil,
        lapB: Int? = nil,
        samples: Int = 201
    ) async throws -> FastF1CompareResponseDTO {
        var query = [
            URLQueryItem(name: "year", value: String(year)),
            URLQueryItem(name: "event", value: event),
            URLQueryItem(name: "session", value: sessionCode),
            URLQueryItem(name: "driver_a", value: driverA),
            URLQueryItem(name: "driver_b", value: driverB),
            URLQueryItem(name: "samples", value: String(samples))
        ]
        if let lapA {
            query.append(URLQueryItem(name: "lap_a", value: String(lapA)))
        }
        if let lapB {
            query.append(URLQueryItem(name: "lap_b", value: String(lapB)))
        }
        return try await get(path: "api/fastf1/compare", query: query)
    }

    private func get<T: Decodable>(path: String, query: [URLQueryItem]) async throws -> T {
        var components = URLComponents(string: "\(baseURL)/\(path)")
        if !query.isEmpty {
            components?.queryItems = query
        }
        guard let url = components?.url else { throw TelemetryError.invalidURL }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(from: url)
        } catch let urlErr as URLError {
            if urlErr.code == .cancelled {
                throw CancellationError()
            }
            if urlErr.code == .cannotConnectToHost || urlErr.code == .timedOut || urlErr.code == .networkConnectionLost {
                throw TelemetryError.backendUnreachable(baseURL)
            }
            throw TelemetryError.networkUnavailable(urlErr.localizedDescription)
        } catch {
            throw TelemetryError.networkUnavailable(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else {
            throw TelemetryError.networkUnavailable("Invalid HTTP response from FastF1 backend.")
        }

        guard (200..<300).contains(http.statusCode) else {
            let detail = (try? decoder.decode(OpenF1ErrorDTO.self, from: data).detail)
                ?? String(data: data, encoding: .utf8)
                ?? "HTTP \(http.statusCode)"
            if http.statusCode == 404 {
                throw TelemetryError.emptyResponse(detail)
            }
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
