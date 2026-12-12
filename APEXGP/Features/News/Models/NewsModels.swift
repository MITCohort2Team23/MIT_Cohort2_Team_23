<<<<<<< HEAD
import SwiftUI

enum NewsCategory: String, CaseIterable, Identifiable {
    case all        = "All"
    case teams      = "Teams"
    case drivers    = "Drivers"
    case technology = "Technology"
    case features   = "Features"

    var id: String { rawValue }
}

enum NewsSectionKind: String, CaseIterable, Identifiable {
    case latest = "Latest News"
    case driver = "Favourite Driver"
    case raceWeekend = "Race Weekend Hub"
    case techAero = "Tech & Aero"
    case paddockQuotes = "Paddock Quotes"
    case championship = "Team & Championship Watch"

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
    var speaker: String? = nil
    var sectionTag: NewsSectionKind = .latest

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
            summary: "Sample editorial preview: Slipstream strategy, heavy braking zones into Turn 1, and single-stop tyre durability will define Sunday's 53-lap battle.",
            sectionTag: .raceWeekend
        ),
        NewsItem(
            id: "n6",
            source: "Abu Dhabi GP",
            age: "1h ago",
            title: "Abu Dhabi GP weekend schedule, weather & tyre compounds",
            icon: "calendar",
            color: Color(hex: "27F4D2"),
            asset: "news6",
            category: .features,
            summary: "Softest C3-C4-C5 compounds return to Yas Marina for the 2026 season finale under floodlights.",
            sectionTag: .raceWeekend
        ),
        NewsItem(
            id: "n7",
            source: "Ferrari",
            age: "3h ago",
            title: "We left nothing on the table in qualifying prep",
            icon: "quote.bubble.fill",
            color: Color(hex: "E8002D"),
            asset: "news7",
            category: .drivers,
            summary: "Charles Leclerc reflects on Ferrari's final-round setup direction ahead of Friday practice in Abu Dhabi.",
            speaker: "Charles Leclerc",
            sectionTag: .paddockQuotes
        ),
        NewsItem(
            id: "n8",
            source: "McLaren",
            age: "4h ago",
            title: "Every tenth counts when the title goes down to the wire",
            icon: "quote.bubble.fill",
            color: Color(hex: "FF8000"),
            asset: "news8",
            category: .drivers,
            summary: "Lando Norris discusses McLaren's tyre warm-up focus for the twilight qualifying session.",
            speaker: "Lando Norris",
            sectionTag: .paddockQuotes
        ),
        NewsItem(
            id: "n9",
            source: "Championship",
            age: "5h ago",
            title: "How Yas Marina's layout decides the constructors' fight",
            icon: "trophy.fill",
            color: Color(hex: "F59E0B"),
            asset: "news9",
            category: .teams,
            summary: "Yas Marina's long straights and low-speed Sector 3 create a classic downforce trade-off for the season finale.",
            sectionTag: .championship
        ),
        NewsItem(
            id: "n10",
            source: "Red Bull",
            age: "6h ago",
            title: "Verstappen targets clean air and strong Sector 2 pace",
            icon: "person.fill",
            color: Color(hex: "3671C6"),
            asset: "news10",
            category: .drivers,
            summary: "Max Verstappen's long-run pace in final practice simulations shows strong traction out of Turn 9.",
            sectionTag: .driver
        )
    ]
}
=======
import SwiftUI

enum NewsCategory: String, CaseIterable, Identifiable {
    case all        = "All"
    case teams      = "Teams"
    case drivers    = "Drivers"
    case technology = "Technology"
    case features   = "Features"

    var id: String { rawValue }
}

enum NewsSectionKind: String, CaseIterable, Identifiable {
    case latest = "Latest News"
    case driver = "Favourite Driver"
    case raceWeekend = "Race Weekend Hub"
    case techAero = "Tech & Aero"
    case paddockQuotes = "Paddock Quotes"
    case championship = "Team & Championship Watch"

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
    var speaker: String? = nil
    var sectionTag: NewsSectionKind = .latest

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
            summary: "Sample editorial preview: Slipstream strategy, heavy braking zones into Turn 1, and single-stop tyre durability will define Sunday's 53-lap battle.",
            sectionTag: .raceWeekend
        ),
        NewsItem(
            id: "n6",
            source: "Abu Dhabi GP",
            age: "1h ago",
            title: "Abu Dhabi GP weekend schedule, weather & tyre compounds",
            icon: "calendar",
            color: Color(hex: "27F4D2"),
            asset: "news6",
            category: .features,
            summary: "Softest C3-C4-C5 compounds return to Yas Marina for the 2026 season finale under floodlights.",
            sectionTag: .raceWeekend
        ),
        NewsItem(
            id: "n7",
            source: "Ferrari",
            age: "3h ago",
            title: "We left nothing on the table in qualifying prep",
            icon: "quote.bubble.fill",
            color: Color(hex: "E8002D"),
            asset: "news7",
            category: .drivers,
            summary: "Charles Leclerc reflects on Ferrari's final-round setup direction ahead of Friday practice in Abu Dhabi.",
            speaker: "Charles Leclerc",
            sectionTag: .paddockQuotes
        ),
        NewsItem(
            id: "n8",
            source: "McLaren",
            age: "4h ago",
            title: "Every tenth counts when the title goes down to the wire",
            icon: "quote.bubble.fill",
            color: Color(hex: "FF8000"),
            asset: "news8",
            category: .drivers,
            summary: "Lando Norris discusses McLaren's tyre warm-up focus for the twilight qualifying session.",
            speaker: "Lando Norris",
            sectionTag: .paddockQuotes
        ),
        NewsItem(
            id: "n9",
            source: "Championship",
            age: "5h ago",
            title: "How Yas Marina's layout decides the constructors' fight",
            icon: "trophy.fill",
            color: Color(hex: "F59E0B"),
            asset: "news9",
            category: .teams,
            summary: "Yas Marina's long straights and low-speed Sector 3 create a classic downforce trade-off for the season finale.",
            sectionTag: .championship
        ),
        NewsItem(
            id: "n10",
            source: "Red Bull",
            age: "6h ago",
            title: "Verstappen targets clean air and strong Sector 2 pace",
            icon: "person.fill",
            color: Color(hex: "3671C6"),
            asset: "news10",
            category: .drivers,
            summary: "Max Verstappen's long-run pace in final practice simulations shows strong traction out of Turn 9.",
            sectionTag: .driver
        )
    ]
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
