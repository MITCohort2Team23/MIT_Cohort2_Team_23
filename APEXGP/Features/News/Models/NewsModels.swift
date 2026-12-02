import Foundation

enum NewsCategory: String, CaseIterable, Identifiable {
    case all = "All"
    case teams = "Teams"
    case drivers = "Drivers"
    case technology = "Technology"
    case features = "Features"

    var id: String { rawValue }
}

struct CurrentsNewsResponse: Codable {
    let status: String?
    let news: [NewsArticle]
    let page: Int?

    private enum CodingKeys: String, CodingKey {
        case status
        case news
        case page
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        status = try container.decodeIfPresent(String.self, forKey: .status)
        news = try container.decodeIfPresent([NewsArticle].self, forKey: .news) ?? []
        page = try container.decodeIfPresent(Int.self, forKey: .page)
    }
}

struct NewsArticle: Codable, Identifiable, Equatable {
    let apiID: String?
    let title: String
    let description: String?
    let url: String?
    let author: String?
    let image: String?
    let language: String?
    let category: [String]?
    let sourceCategory: [String]?
    let published: String?
    let sourceNameOverride: String?

    private enum CodingKeys: String, CodingKey {
        case apiID = "id"
        case title
        case description
        case url
        case author
        case image
        case language
        case category
        case sourceCategory = "source_category"
        case published
        case sourceNameOverride = "source_name_override"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        apiID = try container.decodeIfPresent(String.self, forKey: .apiID)
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        description = try container.decodeIfPresent(String.self, forKey: .description)
        url = try container.decodeIfPresent(String.self, forKey: .url)
        author = try container.decodeIfPresent(String.self, forKey: .author)
        image = try container.decodeIfPresent(String.self, forKey: .image)
        language = try container.decodeIfPresent(String.self, forKey: .language)
        category = try container.decodeIfPresent(NewsLabels.self, forKey: .category)?.values
        sourceCategory = try container.decodeIfPresent(NewsLabels.self, forKey: .sourceCategory)?.values
        published = try container.decodeIfPresent(String.self, forKey: .published)
        sourceNameOverride = try container.decodeIfPresent(String.self, forKey: .sourceNameOverride)
    }

    init(
        apiID: String? = nil,
        title: String,
        description: String? = nil,
        url: String? = nil,
        author: String? = nil,
        image: String? = nil,
        language: String? = nil,
        category: [String]? = nil,
        sourceCategory: [String]? = nil,
        published: String? = nil,
        sourceNameOverride: String? = nil
    ) {
        self.apiID = apiID
        self.title = title
        self.description = description
        self.url = url
        self.author = author
        self.image = image
        self.language = language
        self.category = category
        self.sourceCategory = sourceCategory
        self.published = published
        self.sourceNameOverride = sourceNameOverride
    }

    var id: String {
        if let apiID = apiID?.trimmingCharacters(in: .whitespacesAndNewlines), !apiID.isEmpty {
            return apiID
        }
        if let canonicalURL {
            return canonicalURL
        }

        let stableValue = "\(title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased())|\(published ?? "")"
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in stableValue.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return String(hash, radix: 16)
    }

    var articleURL: URL? {
        Self.webURL(from: url)
    }

    var imageURL: URL? {
        Self.webURL(from: image)
    }

    var canonicalURL: String? {
        guard let articleURL, var components = URLComponents(url: articleURL, resolvingAgainstBaseURL: false) else {
            return nil
        }
        components.scheme = components.scheme?.lowercased()
        components.host = components.host?.lowercased()
        if components.host?.hasPrefix("www.") == true {
            components.host?.removeFirst(4)
        }
        let queryItems = components.queryItems?.filter { item in
            let name = item.name.lowercased()
            return !name.hasPrefix("utm_") && name != "fbclid" && name != "gclid"
        }
        components.queryItems = queryItems?.sorted {
            if $0.name == $1.name {
                return ($0.value ?? "") < ($1.value ?? "")
            }
            return $0.name < $1.name
        }
        if components.queryItems?.isEmpty == true {
            components.queryItems = nil
        }
        components.fragment = nil
        while components.path.count > 1 && components.path.hasSuffix("/") {
            components.path.removeLast()
        }
        return components.string
    }

    var sourceName: String {
        if let sourceNameOverride = sourceNameOverride?.trimmingCharacters(in: .whitespacesAndNewlines),
           !sourceNameOverride.isEmpty {
            return sourceNameOverride
        }
        if let author = author?.trimmingCharacters(in: .whitespacesAndNewlines), !author.isEmpty {
            return author
        }
        return articleURL?.host?.replacingOccurrences(of: "www.", with: "") ?? "F1 News"
    }

    var publishedDate: Date? {
        guard let published, !published.isEmpty else { return nil }
        return Self.parseDate(published)
    }

    var publishedLabel: String {
        guard let published else { return "Date unavailable" }
        guard let publishedDate else { return published }
        return publishedDate.formatted(date: .abbreviated, time: .omitted)
    }

    var normalizedTitle: String {
        title
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    var relativePublishedLabel: String {
        guard let publishedDate else { return publishedLabel }

        let now = Date()
        let age = now.timeIntervalSince(publishedDate)
        if age >= 0, age < 60 {
            return "Just now"
        }
        if Calendar.current.isDateInYesterday(publishedDate) {
            return "Yesterday"
        }
        if age >= 0, age < 60 * 60 {
            return "\(Int(age / 60)) min ago"
        }
        if age >= 0, age < 24 * 60 * 60 {
            let hours = Int(age / (60 * 60))
            return hours == 1 ? "1 hour ago" : "\(hours) hours ago"
        }
        return publishedDate.formatted(date: .abbreviated, time: .omitted)
    }

    var summary: String? {
        guard let description = description?.trimmingCharacters(in: .whitespacesAndNewlines),
              !description.isEmpty else {
            return nil
        }
        return description
    }

    func matches(category filter: NewsCategory) -> Bool {
        guard filter != .all else { return true }
        let metadata = (category ?? []) + (sourceCategory ?? [])
        let searchable = ([title, description ?? ""] + metadata).joined(separator: " ").lowercased()

        let terms: [String]
        switch filter {
        case .all:
            return true
        case .teams:
            terms = ["team", "constructor", "ferrari", "red bull", "mclaren", "mercedes", "aston martin", "williams", "alpine", "haas"]
        case .drivers:
            terms = ["driver", "verstappen", "norris", "hamilton", "leclerc", "sainz", "russell", "alonso", "piastri"]
        case .technology:
            terms = ["technology", "technical", "power unit", "engine", "aero", "engineering"]
        case .features:
            terms = ["feature", "analysis", "opinion", "preview", "report"]
        }
        return terms.contains { searchable.contains($0) }
    }

    private static func webURL(from value: String?) -> URL? {
        guard let value = value?.trimmingCharacters(in: .whitespacesAndNewlines),
              let url = URL(string: value),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              url.host != nil else {
            return nil
        }
        return url
    }

    private static func parseDate(_ value: String) -> Date? {
        let fractionalFormatter = ISO8601DateFormatter()
        fractionalFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractionalFormatter.date(from: value) {
            return date
        }
        if let date = ISO8601DateFormatter().date(from: value) {
            return date
        }

        let currentsFormatter = DateFormatter()
        currentsFormatter.locale = Locale(identifier: "en_US_POSIX")
        currentsFormatter.calendar = Calendar(identifier: .gregorian)
        currentsFormatter.timeZone = TimeZone(secondsFromGMT: 0)
        currentsFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss Z"
        return currentsFormatter.date(from: value)
    }
}

private struct NewsLabels: Decodable {
    let values: [String]

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let value = try? container.decode(String.self) {
            values = [value]
        } else {
            values = try container.decode([String].self)
        }
    }
}
