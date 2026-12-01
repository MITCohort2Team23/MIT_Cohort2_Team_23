import SwiftUI
import UIKit

// MARK: - Country Flag Palette
//
// Circuit outlines on the Telemetry "SELECT CIRCUIT" screen are tinted with
// colours taken from the national flag of the country hosting each Grand Prix.
//
// Only the circuit outline/icon receives this treatment: card background,
// borders, typography, layout and the dark F1 theme are untouched, and no flag
// emoji or imagery is used. The circuit geometry (`CircuitShape`) is unchanged.
//
// The host country is resolved dynamically from each `GPCircuit`, so every
// Grand Prix — including newly added circuits — picks up flag colours
// automatically. Flag colours are kept as exact reference values; a separate,
// gentle dark-mode lift is applied only when rendering so very dark flag
// colours (e.g. navy) stay visible on the dark card. A premium fallback keeps
// unknown circuits/countries looking consistent.

/// Flag colours for a circuit outline, plus a vibrant accent used for the glow.
struct FlagPalette {

    /// Flag colours in flag order (exact reference colours).
    let colors: [Color]

    /// Vibrant flag colour chosen for the subtle glow, complementing the outline.
    let glow: Color

    /// Colours actually used for stroking: flag colours, with any very dark
    /// colour gently lifted for contrast on the dark F1 background.
    var strokeColors: [Color] {
        let lifted = colors.map { $0.liftedForDarkBackground() }
        return lifted.isEmpty ? [.white] : lifted
    }

    /// Diagonal gradient across the outline blending the flag colours.
    /// Multicolour flags become a smooth gradient; two-tone flags blend cleanly.
    var outlineGradient: LinearGradient {
        LinearGradient(
            colors: strokeColors,
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// Glow colour, lifted just enough to read on the dark background.
    var glowColor: Color { glow.liftedForDarkBackground(minLuminance: 0.20) }
}

// MARK: - Country Flag Database

/// A host nation's flag colours. `aliases` lets us match a country supplied
/// under any common name / ISO code.
struct CountryFlag {
    let country: String
    let aliases: [String]
    let hexes: [String]          // flag colours in flag order

    /// Keys (normalized) this flag can be found under.
    var keys: [String] { ([country] + aliases).map(CountryFlagPalette.normalize) }
}

enum CountryFlagPalette {

    /// Normalizes a country name / code for lookup.
    nonisolated static func normalize(_ s: String) -> String {
        s.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .folding(options: .diacriticInsensitive, locale: .current)
            .replacingOccurrences(of: ".", with: "")
    }

    // MARK: Known host nations (flag colours, flag order)
    //
    // Current + historical + likely F1 hosts. Adding a new Grand Prix only
    // requires `country` on `GPCircuit` matching one of these names/aliases;
    // `GPCircuit.tint` + white is used as a graceful fallback otherwise.
    static let allCountries: [CountryFlag] = [
        // --- F1 hosts in this app ---
        CountryFlag(country: "Australia", aliases: ["aus", "au", "australian"],
                    hexes: ["00247D", "FFFFFF", "C8102E"]),                 // navy, white, red
        CountryFlag(country: "China", aliases: ["chn", "cn", "chinese", "people's republic of china", "pr china"],
                    hexes: ["DE2910", "FFDE00"]),                           // red, yellow
        CountryFlag(country: "Bahrain", aliases: ["bhr", "bh", "bahraini"],
                    hexes: ["CE1126", "FFFFFF"]),                           // red, white
        CountryFlag(country: "Italy", aliases: ["ita", "it", "italian", "italia"],
                    hexes: ["008C45", "F4F5F0", "CD212A"]),                 // green, white, red
        CountryFlag(country: "Singapore", aliases: ["sgp", "sg", "singaporean"],
                    hexes: ["C8002F", "FFFFFF"]),                           // red, white
        CountryFlag(country: "United States", aliases: ["usa", "us", "u.s.", "u.s.a.", "america", "american",
                                                        "united states of america", "unitedstates"],
                    hexes: ["B22234", "FFFFFF", "3C3B6E"]),                 // red, white, blue
        CountryFlag(country: "Monaco", aliases: ["mon", "mc", "monagasque", "monegasque"],
                    hexes: ["CE1126", "FFFFFF"]),                           // red, white

        // --- Other current / historic F1 nations ---
        CountryFlag(country: "United Kingdom", aliases: ["uk", "gb", "gbr", "britain", "british", "england",
                                                        "great britain", "scotland", "wales", "united kingdom of great britain and northern ireland"],
                    hexes: ["012169", "FFFFFF", "C8102E"]),                 // blue, white, red
        CountryFlag(country: "Japan", aliases: ["jpn", "jp", "japanese"],
                    hexes: ["FFFFFF", "BC002D"]),                           // white, red
        CountryFlag(country: "Spain", aliases: ["esp", "es", "spanish", "espana", "españa"],
                    hexes: ["AA151B", "F1BF00", "AA151B"]),                 // red, yellow, red
        CountryFlag(country: "Germany", aliases: ["deu", "de", "german", "deutschland"],
                    hexes: ["000000", "DD0000", "FFCE00"]),                 // black, red, gold
        CountryFlag(country: "France", aliases: ["fra", "fr", "french"],
                    hexes: ["0055A4", "FFFFFF", "EF4135"]),                 // blue, white, red
        CountryFlag(country: "Netherlands", aliases: ["nld", "nl", "dutch", "holland"],
                    hexes: ["AE1C28", "FFFFFF", "21468B"]),                 // red, white, blue
        CountryFlag(country: "Belgium", aliases: ["bel", "be", "belgian"],
                    hexes: ["000000", "FDDA24", "EF3340"]),                 // black, yellow, red
        CountryFlag(country: "Austria", aliases: ["aut", "at", "austrian"],
                    hexes: ["ED2939", "FFFFFF", "ED2939"]),                 // red, white, red
        CountryFlag(country: "Canada", aliases: ["can", "ca", "canadian"],
                    hexes: ["D52B1E", "FFFFFF", "D52B1E"]),                 // red, white, red
        CountryFlag(country: "Brazil", aliases: ["bra", "br", "brazilian", "brasil"],
                    hexes: ["009C3B", "FEDF00", "002776"]),                 // green, yellow, blue
        CountryFlag(country: "Mexico", aliases: ["mex", "mx", "mexican"],
                    hexes: ["006847", "FFFFFF", "CE1126"]),                 // green, white, red
        CountryFlag(country: "United Arab Emirates", aliases: ["uae", "ae", "emirati", "abu dhabi"],
                    hexes: ["00732F", "FFFFFF", "FF0000", "000000"]),       // green, white, red, black
        CountryFlag(country: "Qatar", aliases: ["qat", "qa", "qatari"],
                    hexes: ["8A1538", "FFFFFF"]),                           // maroon, white
        CountryFlag(country: "Saudi Arabia", aliases: ["ksa", "sa", "saudi", "saudi arabian"],
                    hexes: ["006C35", "FFFFFF"]),                           // green, white
        CountryFlag(country: "Azerbaijan", aliases: ["aze", "az", "azerbaijani"],
                    hexes: ["00B5E2", "EF3340", "1E824C"]),                 // blue, red, green
        CountryFlag(country: "Hungary", aliases: ["hun", "hu", "hungarian"],
                    hexes: ["CE2939", "FFFFFF", "477050"]),                 // red, white, green
        CountryFlag(country: "Russia", aliases: ["rus", "ru", "russian"],
                    hexes: ["FFFFFF", "0039A6", "D52B1E"]),                 // white, blue, red
        CountryFlag(country: "Turkey", aliases: ["tur", "tr", "turkish", "türkiye", "turkiye"],
                    hexes: ["E30A17", "FFFFFF"]),                           // red, white
        CountryFlag(country: "South Korea", aliases: ["kor", "kr", "korean", "korea"],
                    hexes: ["FFFFFF", "C60C30", "003478", "000000"]),       // white, red, blue, black
        CountryFlag(country: "Vietnam", aliases: ["vnm", "vn", "vietnamese"],
                    hexes: ["DA251D", "FFFF00"]),                           // red, yellow
        CountryFlag(country: "Portugal", aliases: ["prt", "pt", "portuguese"],
                    hexes: ["006600", "FF0000"]),                           // green, red
        CountryFlag(country: "Argentina", aliases: ["arg", "ar", "argentine", "argentinian"],
                    hexes: ["74ACDF", "FFFFFF", "F6B40E"]),                 // light blue, white, gold
        CountryFlag(country: "Switzerland", aliases: ["che", "ch", "swiss"],
                    hexes: ["D52B1E", "FFFFFF"]),                           // red, white
        CountryFlag(country: "Sweden", aliases: ["swe", "se", "swedish"],
                    hexes: ["006AA7", "FECC00"]),                           // blue, yellow
        CountryFlag(country: "Norway", aliases: ["nor", "no", "norwegian"],
                    hexes: ["EF2B2D", "FFFFFF", "002868"]),                 // red, white, blue
        CountryFlag(country: "Denmark", aliases: ["dnk", "dk", "danish"],
                    hexes: ["C8102E", "FFFFFF"]),                           // red, white
        CountryFlag(country: "Finland", aliases: ["fin", "fi", "finnish"],
                    hexes: ["FFFFFF", "003580"]),                           // white, blue
        CountryFlag(country: "Poland", aliases: ["pol", "pl", "polish"],
                    hexes: ["FFFFFF", "DC143C"]),                           // white, red
        CountryFlag(country: "South Africa", aliases: ["rsa", "za", "south african"],
                    hexes: ["007749", "FFB81C", "000000", "DE3831", "FFFFFF", "002395"]),
        CountryFlag(country: "India", aliases: ["ind", "in", "indian"],
                    hexes: ["FF9933", "FFFFFF", "138808"]),                 // saffron, white, green
        CountryFlag(country: "Malaysia", aliases: ["mas", "my", "malaysian"],
                    hexes: ["CC0001", "FFFFFF", "010066", "FFCC00"]),       // red, white, blue, yellow
        CountryFlag(country: "Thailand", aliases: ["tha", "th", "thai"],
                    hexes: ["A51931", "F4F5F8", "2D2A4A"]),                 // red, white, blue
        CountryFlag(country: "Indonesia", aliases: ["idn", "id", "indonesian"],
                    hexes: ["CE1126", "FFFFFF"]),                           // red, white
        CountryFlag(country: "New Zealand", aliases: ["nzl", "nz", "new zealander", "kiwi"],
                    hexes: ["012169", "FFFFFF", "C8102E", "CC142B"]),       // blue, white, red
        CountryFlag(country: "Luxembourg", aliases: ["lux", "lu", "luxembourgish"],
                    hexes: ["ED2939", "FFFFFF", "00A1DE"])                  // red, white, light blue
    ]

    /// Fast lookup table keyed by normalized name/alias.
    static let lookup: [String: CountryFlag] = {
        var table: [String: CountryFlag] = [:]
        for flag in allCountries {
            for key in flag.keys where table[key] == nil { table[key] = flag }
        }
        return table
    }()

    // MARK: Resolution

    /// Flag palette for a country name / ISO code. Nil when unknown.
    static func palette(forCountry rawCountry: String?) -> FlagPalette? {
        guard let raw = rawCountry?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        let key = normalize(raw)
        guard let flag = lookup[key] else { return nil }
        return palette(for: flag)
    }

    static func palette(for flag: CountryFlag) -> FlagPalette {
        let colors = flag.hexes.map { Color(hex: $0) }
        return FlagPalette(colors: colors, glow: Self.glowColor(for: colors))
    }

    /// Circuit id -> host country, used when `GPCircuit.country` is not set.
    static let circuitCountry: [String: String] = [
        "AUS": "Australia",
        "CHN": "China",
        "BHR": "Bahrain",
        "ITA": "Italy",
        "IMO": "Italy",          // Emilia-Romagna GP, Imola
        "SGP": "Singapore",
        "MIA": "United States",  // Miami GP, USA
        "MON": "Monaco"
    ]

    /// Flag palette for a circuit, resolved dynamically:
    /// explicit `country` -> id map -> name/place inference -> graceful fallback.
    static func palette(for circuit: GPCircuit) -> FlagPalette {
        // 1. Explicit host country on the model.
        if let p = palette(forCountry: circuit.country) { return p }

        // 2. Known circuit id.
        if let country = circuitCountry[circuit.id.uppercased()], let p = palette(forCountry: country) { return p }

        // 3. Infer from Grand Prix name / location text. Only match whole-word
        //    keys of length >= 3 so short codes can't match inside other words.
        let haystack = " " + normalize("\(circuit.name) \(circuit.place) \(circuit.id)") + " "
        func wordContains(_ key: String) -> Bool {
            key.count >= 3 && haystack.contains(" \(key) ")
                || key.count >= 3 && haystack.contains(" \(key)·")
        }
        if let flag = allCountries.first(where: { flag in
            wordContains(normalize(flag.country)) || flag.aliases.contains { wordContains(normalize($0)) }
        }) { return palette(for: flag) }
        // Fall back to substring on full country name (e.g. "Australian" ⊃ "Australia").
        if let flag = allCountries.first(where: { haystack.contains(normalize($0.country)) }) {
            return palette(for: flag)
        }

        // 4. Graceful fallback: reuse the circuit's own accent + white, keep it visible.
        let tint = circuit.tint
        return FlagPalette(colors: [tint, .white], glow: tint)
    }

    /// Choose a vivid, mid-brightness flag colour for the glow; prefer colour
    /// over pure black/white so the glow always reads on the dark background.
    private static func glowColor(for colors: [Color]) -> Color {
        let vivid = colors.filter { $0.luminance > 0.10 && $0.luminance < 0.97 && $0.vibrancy > 0.12 }
        if let best = vivid.max(by: { $0.vibrancy < $1.vibrancy }) { return best }
        if let mid = colors.first(where: { $0.luminance > 0.10 && $0.luminance < 0.97 }) { return mid }
        return colors.first ?? .white
    }
}

// MARK: - GPCircuit convenience

extension GPCircuit {
    /// Flag-inspired palette for this circuit's host country. Reuses existing
    /// circuit data; resolves dynamically for every Grand Prix, old or new.
    var flagPalette: FlagPalette { CountryFlagPalette.palette(for: self) }

    /// Host country (explicit field, else resolved from id/name), for reference.
    var hostCountry: String {
        if !country.trimmingCharacters(in: .whitespaces).isEmpty { return country }
        if let mapped = CountryFlagPalette.circuitCountry[id.uppercased()] { return mapped }
        return ""
    }
}

// MARK: - Dark-background readability

extension Color {

    /// Relative luminance (0...1) using sRGB coefficients.
    var luminance: Double {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a) else { return 1 }
        return 0.2126 * Double(r) + 0.7152 * Double(g) + 0.0722 * Double(b)
    }

    /// Simple vibrancy measure (chroma range 0...1); pure black/white/gray = 0.
    var vibrancy: Double {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a) else { return 0 }
        let vals = [Double(r), Double(g), Double(b)]
        return (vals.max() ?? 0) - (vals.min() ?? 0)
    }

    /// Keeps exact flag colour for reference, but gently lifts very dark colours
    /// toward white just enough to stay visible on the dark F1 card. Hue is
    /// preserved; already-bright colours are returned unchanged.
    func liftedForDarkBackground(minLuminance: Double = 0.16) -> Color {
        let lum = luminance
        guard lum < minLuminance else { return self }
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard UIColor(self).getRed(&r, green: &g, blue: &b, alpha: &a) else { return self }
        let headroom = max(1.0 - lum, 0.001)
        let t = min((minLuminance - lum) / headroom, 0.5)   // blend toward white, hue-preserving
        func lift(_ c: CGFloat) -> Double { min(Double(c) + (1.0 - Double(c)) * t, 1.0) }
        return Color(.sRGB, red: lift(r), green: lift(g), blue: lift(b), opacity: Double(a))
    }
}
