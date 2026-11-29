import Foundation
import SwiftUI

@Observable
final class NewsViewModel {
    var selectedCategory: NewsCategory = .all
    var searchQuery: String = ""
    var isSearchVisible: Bool = false
    var selectedArticle: NewsItem?

    let allItems: [NewsItem]

    init(items: [NewsItem] = NewsItem.sampleFeed, initialArticle: NewsItem? = nil) {
        self.allItems = items
        self.selectedArticle = initialArticle
    }

    var filteredItems: [NewsItem] {
        let byCategory: [NewsItem]
        if selectedCategory == .all {
            byCategory = allItems
        } else {
            byCategory = allItems.filter { $0.category == selectedCategory }
        }

        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return byCategory }
        return byCategory.filter {
            $0.title.localizedCaseInsensitiveContains(trimmed)
            || $0.source.localizedCaseInsensitiveContains(trimmed)
            || $0.category.rawValue.localizedCaseInsensitiveContains(trimmed)
        }
    }

    /// Shows the top article of the active category as the featured hero card when not searching.
    var featuredItem: NewsItem? {
        guard searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        return filteredItems.first
    }

    var listItems: [NewsItem] {
        guard let featured = featuredItem else { return filteredItems }
        return filteredItems.filter { $0.id != featured.id }
    }
}
