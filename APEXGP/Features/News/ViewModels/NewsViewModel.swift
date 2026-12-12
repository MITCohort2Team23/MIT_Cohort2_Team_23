<<<<<<< HEAD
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

    // MARK: - Editorial Sections

    func favouriteDriver(from rawIDs: String) -> GPDriver? {
        let firstID = rawIDs
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first(where: { !$0.isEmpty })
        guard let firstID else { return nil }
        return GPDriver.roster.first { $0.id == firstID }
    }

    var latestSectionItems: [NewsItem] {
        allItems
    }

    func driverSectionTitle(from rawIDs: String) -> String {
        if let driver = favouriteDriver(from: rawIDs) {
            return "For \(driver.full)"
        }
        return "Popular Drivers"
    }

    func driverSectionItems(from rawIDs: String) -> [NewsItem] {
        if let driver = favouriteDriver(from: rawIDs) {
            let matches = allItems.filter {
                $0.title.localizedCaseInsensitiveContains(driver.last) ||
                $0.summary.localizedCaseInsensitiveContains(driver.last) ||
                $0.source.localizedCaseInsensitiveContains(driver.team) ||
                ($0.speaker?.localizedCaseInsensitiveContains(driver.last) ?? false)
            }
            if !matches.isEmpty { return matches }
        }
        return allItems.filter { $0.category == .drivers || $0.sectionTag == .driver }
    }

    var raceWeekendSectionItems: [NewsItem] {
        let upcomingName = RaceCalendar.next?.circuit.name ?? ""
        let matches = allItems.filter {
            $0.sectionTag == .raceWeekend ||
            (!upcomingName.isEmpty && ($0.title.localizedCaseInsensitiveContains(upcomingName) || $0.summary.localizedCaseInsensitiveContains(upcomingName)))
        }
        return matches.isEmpty ? allItems.filter { $0.category == .features } : matches
    }

    var techAeroSectionItems: [NewsItem] {
        allItems.filter { $0.category == .technology || $0.sectionTag == .techAero || $0.title.localizedCaseInsensitiveContains("aero") }
    }

    var paddockQuotesSectionItems: [NewsItem] {
        allItems.filter { $0.sectionTag == .paddockQuotes || $0.speaker != nil }
    }

    var championshipSectionItems: [NewsItem] {
        allItems.filter { $0.sectionTag == .championship || $0.category == .teams }
    }
}
=======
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

    // MARK: - Editorial Sections

    func favouriteDriver(from rawIDs: String) -> GPDriver? {
        let firstID = rawIDs
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first(where: { !$0.isEmpty })
        guard let firstID else { return nil }
        return GPDriver.roster.first { $0.id == firstID }
    }

    var latestSectionItems: [NewsItem] {
        allItems
    }

    func driverSectionTitle(from rawIDs: String) -> String {
        if let driver = favouriteDriver(from: rawIDs) {
            return "For \(driver.full)"
        }
        return "Popular Drivers"
    }

    func driverSectionItems(from rawIDs: String) -> [NewsItem] {
        if let driver = favouriteDriver(from: rawIDs) {
            let matches = allItems.filter {
                $0.title.localizedCaseInsensitiveContains(driver.last) ||
                $0.summary.localizedCaseInsensitiveContains(driver.last) ||
                $0.source.localizedCaseInsensitiveContains(driver.team) ||
                ($0.speaker?.localizedCaseInsensitiveContains(driver.last) ?? false)
            }
            if !matches.isEmpty { return matches }
        }
        return allItems.filter { $0.category == .drivers || $0.sectionTag == .driver }
    }

    var raceWeekendSectionItems: [NewsItem] {
        let upcomingName = RaceCalendar.next?.circuit.name ?? ""
        let matches = allItems.filter {
            $0.sectionTag == .raceWeekend ||
            (!upcomingName.isEmpty && ($0.title.localizedCaseInsensitiveContains(upcomingName) || $0.summary.localizedCaseInsensitiveContains(upcomingName)))
        }
        return matches.isEmpty ? allItems.filter { $0.category == .features } : matches
    }

    var techAeroSectionItems: [NewsItem] {
        allItems.filter { $0.category == .technology || $0.sectionTag == .techAero || $0.title.localizedCaseInsensitiveContains("aero") }
    }

    var paddockQuotesSectionItems: [NewsItem] {
        allItems.filter { $0.sectionTag == .paddockQuotes || $0.speaker != nil }
    }

    var championshipSectionItems: [NewsItem] {
        allItems.filter { $0.sectionTag == .championship || $0.category == .teams }
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
