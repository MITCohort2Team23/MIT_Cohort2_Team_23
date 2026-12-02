import Foundation
import Observation

@Observable
@MainActor
final class NewsViewModel {
    var selectedCategory: NewsCategory = .all
    var searchQuery: String = ""
    var isSearchVisible: Bool = false
    var selectedArticle: NewsArticle?
    private(set) var articles: [NewsArticle] = []
    private(set) var isLoading = false
    private(set) var errorMessage: String?

    @ObservationIgnored private let service: NewsService
    @ObservationIgnored private var hasLoaded = false

    init(service: NewsService? = nil, initialArticle: NewsArticle? = nil) {
        self.service = service ?? .shared
        self.selectedArticle = initialArticle
    }

    var filteredArticles: [NewsArticle] {
        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        return articles.filter { article in
            article.matches(category: selectedCategory)
                && (trimmed.isEmpty
                    || article.title.localizedCaseInsensitiveContains(trimmed)
                    || (article.author?.localizedCaseInsensitiveContains(trimmed) ?? false)
                    || (article.description?.localizedCaseInsensitiveContains(trimmed) ?? false))
        }
    }

    var featuredArticle: NewsArticle? {
        guard searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return filteredArticles.first
    }

    var listArticles: [NewsArticle] {
        guard let featured = featuredArticle else { return filteredArticles }
        return filteredArticles.filter { $0.id != featured.id }
    }

    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        await load(forceRefresh: false)
    }

    func refresh() async {
        await load(forceRefresh: true)
    }

    private func load(forceRefresh: Bool) async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }

        do {
            let response = try await service.fetchArticles(forceRefresh: forceRefresh)
            articles = response.articles
            errorMessage = response.warningMessage
            hasLoaded = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
