import SwiftUI

enum NewsCategory: String, CaseIterable, Identifiable {
    case all        = "All"
    case teams      = "Teams"
    case drivers    = "Drivers"
    case technology = "Technology"
    case features   = "Features"

    var id: String { rawValue }
}

struct NewsItem: Identifiable, Equatable {
    let id: String
    let source: String
    let age: String
    let title: String
    let icon: String
    let color: Color
    let asset: String
    let category: NewsCategory
    let summary: String

    /// Existing Home sample stories + additional sample stories per category.
    /// Replace with live feed items when an editorial backend is connected.
    static let sampleFeed: [NewsItem] = [
        NewsItem(
            id: "n1",
            source: "Ferrari",
            age: "2h ago",
            title: "Ferrari's Monza aero package: a closer look",
            icon: "wrench.and.screwdriver.fill",
            color: Color(hex: "E8002D"),
            asset: "news1",
            category: .teams,
            summary: "Sample editorial preview: Low-drag rear wing geometry and revised floor-edge strakes target straight-line efficiency through Monza's high-speed sectors."
        ),
        NewsItem(
            id: "n2",
            source: "Red Bull",
            age: "5h ago",
            title: "How Red Bull finds its edge through the corners",
            icon: "flag.checkered",
            color: Color(hex: "3671C6"),
            asset: "news2",
            category: .teams,
            summary: "Sample editorial preview: Mid-corner balance and front-axle stability remain key differentiators across medium- and high-speed chicanes."
        ),
        NewsItem(
            id: "n3",
            source: "Technology",
            age: "1d ago",
            title: "Inside the next generation of hybrid power",
            icon: "bolt.fill",
            color: F1.purple,
            asset: "news3",
            category: .technology,
            summary: "Sample editorial preview: Higher electrical deployment ratios and sustainable fuel formulations reshape energy management over a race stint."
        ),
        NewsItem(
            id: "n4",
            source: "Drivers",
            age: "1d ago",
            title: "Norris: \"We have good momentum heading into Monza\"",
            icon: "person.fill",
            color: F1.mclaren,
            asset: "news4",
            category: .drivers,
            summary: "Sample editorial preview: Lando Norris highlights qualifying consistency and tyre warm-up confidence ahead of the Italian Grand Prix weekend."
        ),
        NewsItem(
            id: "n5",
            source: "Race Previews",
            age: "2d ago",
            title: "Italian Grand Prix preview: What to expect at Monza",
            icon: "map.fill",
            color: Color(hex: "289E72"),
            asset: "news5",
            category: .features,
            summary: "Sample editorial preview: Slipstream strategy, heavy braking zones into Turn 1, and single-stop tyre durability will define Sunday's 53-lap battle."
        )
    ]
}
