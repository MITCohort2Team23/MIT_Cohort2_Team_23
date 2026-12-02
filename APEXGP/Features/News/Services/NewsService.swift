import Foundation

enum NewsProvider: String {
    case currents = "Currents"
    case gnews = "GNews"
}

struct NewsFetchResult {
    let articles: [NewsArticle]
    let warningMessage: String?
}

enum NewsServiceError: LocalizedError {
    case missingAPIKey(NewsProvider)
    case invalidEndpoint(NewsProvider)
    case invalidResponse(NewsProvider)
    case httpStatus(NewsProvider, Int)
    case decodingFailed(NewsProvider)
    case networkFailure(NewsProvider)
    case providerRejected(NewsProvider)
    case allProvidersFailed(currents: String, gnews: String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey(let provider):
            return "\(provider.rawValue) API key is not configured."
        case .invalidEndpoint(let provider):
            return "\(provider.rawValue) request could not be created."
        case .invalidResponse(let provider):
            return "\(provider.rawValue) returned an invalid response."
        case .httpStatus(let provider, 429):
            return "\(provider.rawValue) rate limit reached. Try again later."
        case .httpStatus(let provider, let status):
            return "\(provider.rawValue) request failed (HTTP \(status))."
        case .decodingFailed(let provider):
            return "\(provider.rawValue) response could not be read."
        case .networkFailure(let provider):
            return "Could not connect to \(provider.rawValue). Check your connection."
        case .providerRejected(let provider):
            return "\(provider.rawValue) could not load news."
        case .allProvidersFailed(let currents, let gnews):
            return "Couldn’t load news from either source. \(currents) \(gnews)"
        }
    }
}

@MainActor
final class NewsService {
    static let shared = NewsService()

    private let session: URLSession
    private let currentsAPIKey: String?
    private let gnewsAPIKey: String?
    private let cacheLifetime: TimeInterval
    private let userDefaults: UserDefaults
    private var cachedArticles: [NewsArticle]
    private var cacheDate: Date?
    private var inFlightRequest: Task<NewsFetchResult, Error>?

    private static let cacheKey = "cachedMergedF1NewsArticles"
    private static let cacheDateKey = "cachedMergedF1NewsDate"

    init(
        session: URLSession = .shared,
        currentsAPIKey: String? = ProcessInfo.processInfo.environment["CURRENTS_API_KEY"]
            ?? Bundle.main.object(forInfoDictionaryKey: "CurrentsAPIKey") as? String,
        gnewsAPIKey: String? = ProcessInfo.processInfo.environment["GNEWS_API_KEY"]
            ?? Bundle.main.object(forInfoDictionaryKey: "GNewsAPIKey") as? String,
        cacheLifetime: TimeInterval = 15 * 60,
        userDefaults: UserDefaults = .standard
    ) {
        self.session = session
        self.currentsAPIKey = Self.validAPIKey(currentsAPIKey)
        self.gnewsAPIKey = Self.validAPIKey(gnewsAPIKey)
        self.cacheLifetime = cacheLifetime
        self.userDefaults = userDefaults

        if let data = userDefaults.data(forKey: Self.cacheKey),
           let articles = try? JSONDecoder().decode([NewsArticle].self, from: data) {
            cachedArticles = articles
        } else {
            cachedArticles = []
        }
        cacheDate = userDefaults.object(forKey: Self.cacheDateKey) as? Date
    }

    func fetchArticles(forceRefresh: Bool = false) async throws -> NewsFetchResult {
        if !forceRefresh,
           !cachedArticles.isEmpty,
           let cacheDate,
           Date().timeIntervalSince(cacheDate) < cacheLifetime {
            return NewsFetchResult(
                articles: Self.mergedAndSortedArticles(cachedArticles),
                warningMessage: nil
            )
        }

        if let inFlightRequest {
            return try await inFlightRequest.value
        }

        let requestTask = Task { try await fetchFromProviders() }
        inFlightRequest = requestTask
        defer { inFlightRequest = nil }
        return try await requestTask.value
    }

    private func fetchFromProviders() async throws -> NewsFetchResult {
        async let currentsResult = fetchCurrents()
        async let gnewsResult = fetchGNews()
        let (currents, gnews) = await (currentsResult, gnewsResult)

        let currentsArticles: [NewsArticle]?
        let currentsFailure: NewsServiceError?
        switch currents {
        case .success(let articles):
            currentsArticles = articles
            currentsFailure = nil
        case .failure(let error):
            currentsArticles = nil
            currentsFailure = error
        }

        let gnewsArticles: [NewsArticle]?
        let gnewsFailure: NewsServiceError?
        switch gnews {
        case .success(let articles):
            gnewsArticles = articles
            gnewsFailure = nil
        case .failure(let error):
            gnewsArticles = nil
            gnewsFailure = error
        }

        let failures = [currentsFailure, gnewsFailure].compactMap { $0 }

        guard currentsArticles != nil || gnewsArticles != nil else {
            guard !cachedArticles.isEmpty else {
                throw NewsServiceError.allProvidersFailed(
                    currents: currentsFailure?.localizedDescription ?? "Currents failed.",
                    gnews: gnewsFailure?.localizedDescription ?? "GNews failed."
                )
            }
            return NewsFetchResult(
                articles: Self.mergedAndSortedArticles(cachedArticles),
                warningMessage: "Showing saved news while both sources are unavailable."
            )
        }

        let fetchedArticles = (currentsArticles ?? []) + (gnewsArticles ?? [])
        let articles = Self.mergedAndSortedArticles(
            fetchedArticles + (failures.isEmpty ? [] : cachedArticles)
        )
        cachedArticles = articles
        cacheDate = Date()
        persistCache()

        return NewsFetchResult(
            articles: articles,
            warningMessage: failures.isEmpty
                ? nil
                : "\(failures.map(\.localizedDescription).joined(separator: " ")) Showing the news that could be loaded."
        )
    }

    private func fetchCurrents() async -> Result<[NewsArticle], NewsServiceError> {
        guard let currentsAPIKey else {
            return .failure(.missingAPIKey(.currents))
        }

        var components = URLComponents(string: "https://api.currentsapi.services/v1/search")
        let endDate = Date()
        let startDate = endDate.addingTimeInterval(-7 * 24 * 60 * 60)
        components?.queryItems = [
            URLQueryItem(name: "keywords", value: "Formula 1"),
            URLQueryItem(name: "language", value: "en"),
            URLQueryItem(name: "page_size", value: "20"),
            URLQueryItem(name: "start_date", value: Self.rfc3339String(from: startDate)),
            URLQueryItem(name: "end_date", value: Self.rfc3339String(from: endDate))
        ]
        guard let url = components?.url else {
            return .failure(.invalidEndpoint(.currents))
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("Bearer \(currentsAPIKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let data = try await requestData(request, provider: .currents)
            let response = try JSONDecoder().decode(CurrentsNewsResponse.self, from: data)
            if let status = response.status?.lowercased(), status != "ok", status != "success" {
                return .failure(.providerRejected(.currents))
            }
            return .success(response.news)
        } catch let error as NewsServiceError {
            return .failure(error)
        } catch {
            return .failure(.decodingFailed(.currents))
        }
    }

    private func fetchGNews() async -> Result<[NewsArticle], NewsServiceError> {
        guard let gnewsAPIKey else {
            return .failure(.missingAPIKey(.gnews))
        }

        var components = URLComponents(string: "https://gnews.io/api/v4/search")
        let now = Date()
        components?.queryItems = [
            URLQueryItem(name: "q", value: "Formula 1"),
            URLQueryItem(name: "lang", value: "en"),
            URLQueryItem(name: "max", value: "10"),
            URLQueryItem(name: "sortby", value: "publishedAt"),
            URLQueryItem(name: "from", value: Self.rfc3339String(from: now.addingTimeInterval(-48 * 60 * 60))),
            URLQueryItem(name: "to", value: Self.rfc3339String(from: now.addingTimeInterval(-12 * 60 * 60))),
            URLQueryItem(name: "apikey", value: gnewsAPIKey)
        ]
        guard let url = components?.url else {
            return .failure(.invalidEndpoint(.gnews))
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let data = try await requestData(request, provider: .gnews)
            let response = try JSONDecoder().decode(GNewsResponse.self, from: data)
            return .success(response.articles.map(\.newsArticle))
        } catch let error as NewsServiceError {
            return .failure(error)
        } catch {
            return .failure(.decodingFailed(.gnews))
        }
    }

    private func requestData(_ request: URLRequest, provider: NewsProvider) async throws -> Data {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw NewsServiceError.networkFailure(provider)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw NewsServiceError.invalidResponse(provider)
        }
        guard (200..<300).contains(httpResponse.statusCode) else {
            throw NewsServiceError.httpStatus(provider, httpResponse.statusCode)
        }
        return data
    }

    private func persistCache() {
        guard let data = try? JSONEncoder().encode(cachedArticles) else { return }
        userDefaults.set(data, forKey: Self.cacheKey)
        userDefaults.set(cacheDate, forKey: Self.cacheDateKey)
    }

    private static func validAPIKey(_ value: String?) -> String? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty,
              !value.contains("$("),
              !value.hasPrefix("YOUR_") else {
            return nil
        }
        return value
    }

    private static func rfc3339String(from date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }

    private static func mergedAndSortedArticles(_ articles: [NewsArticle]) -> [NewsArticle] {
        let newestFirst = articles.enumerated().sorted { lhs, rhs in
            switch (lhs.element.publishedDate, rhs.element.publishedDate) {
            case let (leftDate?, rightDate?) where leftDate != rightDate:
                return leftDate > rightDate
            case (.some, .none):
                return true
            case (.none, .some):
                return false
            default:
                return lhs.offset < rhs.offset
            }
        }

        var seenURLs = Set<String>()
        var seenTitles = Set<String>()
        let uniqueArticles = newestFirst.compactMap { _, article -> NewsArticle? in
            let title = article.title.trimmingCharacters(in: .whitespacesAndNewlines)
            let normalizedTitle = article.normalizedTitle
            guard title.count >= 8,
                  title.rangeOfCharacter(from: .letters) != nil,
                  !["news", "breaking news", "article", "untitled"].contains(title.lowercased()),
                  !normalizedTitle.isEmpty else {
                return nil
            }

            guard !seenTitles.contains(normalizedTitle) else { return nil }
            if let canonicalURL = article.canonicalURL {
                guard !seenURLs.contains(canonicalURL) else { return nil }
                seenURLs.insert(canonicalURL)
            }
            seenTitles.insert(normalizedTitle)
            return article
        }

        return uniqueArticles
    }
}

private struct GNewsResponse: Decodable {
    let articles: [GNewsArticle]

    private enum CodingKeys: String, CodingKey {
        case articles
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        articles = try container.decodeIfPresent([GNewsArticle].self, forKey: .articles) ?? []
    }
}

private struct GNewsArticle: Decodable {
    let title: String?
    let description: String?
    let url: String?
    let image: String?
    let publishedAt: String?
    let source: GNewsSource?

    var newsArticle: NewsArticle {
        NewsArticle(
            title: title ?? "",
            description: description,
            url: url,
            image: image,
            published: publishedAt,
            sourceNameOverride: source?.name
        )
    }
}

private struct GNewsSource: Decodable {
    let name: String?
}
