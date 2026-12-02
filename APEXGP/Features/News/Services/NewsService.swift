import Foundation

enum NewsServiceError: LocalizedError {
    case missingAPIKey
    case invalidEndpoint
    case invalidResponse
    case httpStatus(Int)
    case apiRejected(String)
    case decodingFailed
    case networkFailure

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "Set CURRENTS_API_KEY in the app's environment or Info.plist to load live news."
        case .invalidEndpoint:
            return "The Currents API request could not be created."
        case .invalidResponse:
            return "The Currents API returned an invalid response."
        case .httpStatus(let status):
            return "Currents API request failed (HTTP \(status)). Try again later."
        case .apiRejected(let status):
            return "Currents API could not load news (status: \(status))."
        case .decodingFailed:
            return "The Currents API response could not be read."
        case .networkFailure:
            return "Could not connect to Currents API. Check your connection and try again."
        }
    }
}

@MainActor
final class NewsService {
    static let shared = NewsService()

    private let session: URLSession
    private let apiKey: String?
    private let cacheLifetime: TimeInterval
    private var cachedArticles: [NewsArticle]?
    private var cacheDate: Date?
    private var inFlightRequest: Task<[NewsArticle], Error>?

    init(
        session: URLSession = .shared,
        apiKey: String? = ProcessInfo.processInfo.environment["CURRENTS_API_KEY"]
            ?? Bundle.main.object(forInfoDictionaryKey: "CurrentsAPIKey") as? String,
        cacheLifetime: TimeInterval = 15 * 60
    ) {
        self.session = session
        self.apiKey = apiKey?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.cacheLifetime = cacheLifetime
    }

    func fetchArticles(forceRefresh: Bool = false) async throws -> [NewsArticle] {
        if !forceRefresh,
           let cachedArticles,
           let cacheDate,
           Date().timeIntervalSince(cacheDate) < cacheLifetime {
            return cachedArticles
        }

        if let inFlightRequest {
            return try await inFlightRequest.value
        }

        guard let apiKey,
              !apiKey.isEmpty,
              !apiKey.contains("$("),
              apiKey != "YOUR_CURRENTS_API_KEY" else {
            throw NewsServiceError.missingAPIKey
        }

        let requestTask = Task { try await performRequest(apiKey: apiKey) }
        inFlightRequest = requestTask
        defer { inFlightRequest = nil }

        let articles = try await requestTask.value
        cachedArticles = articles
        cacheDate = Date()
        return articles
    }

    private func performRequest(apiKey: String) async throws -> [NewsArticle] {
        var components = URLComponents(string: "https://api.currentsapi.services/v1/search")
        components?.queryItems = [
            URLQueryItem(name: "keywords", value: "Formula 1"),
            URLQueryItem(name: "language", value: "en"),
            URLQueryItem(name: "page_size", value: "10")
        ]
        guard let url = components?.url else {
            throw NewsServiceError.invalidEndpoint
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw NewsServiceError.networkFailure
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw NewsServiceError.invalidResponse
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw NewsServiceError.httpStatus(httpResponse.statusCode)
        }

        let decoded: CurrentsNewsResponse
        do {
            decoded = try JSONDecoder().decode(CurrentsNewsResponse.self, from: data)
        } catch {
            throw NewsServiceError.decodingFailed
        }

        if let status = decoded.status?.lowercased(), status != "ok", status != "success" {
            throw NewsServiceError.apiRejected(status)
        }
        return decoded.news
    }
}
