<<<<<<< HEAD
import SwiftUI
import UIKit

enum F1 {
    static let background = Color(red: 0.035, green: 0.035, blue: 0.055)
    static let surface    = Color(red: 0.075, green: 0.075, blue: 0.10)
    static let surfaceHi  = Color(red: 0.12,  green: 0.12,  blue: 0.15)
    static let muted      = Color(red: 0.58,  green: 0.60,  blue: 0.66)
    static let red        = Color(red: 0.92,  green: 0.05,  blue: 0.12)
    static let darkRed    = Color(red: 0.60,  green: 0.02,  blue: 0.00)
    static let purple     = Color(red: 0.62,  green: 0.30,  blue: 0.95)
    static let mclaren    = Color(red: 1.0,   green: 0.48,  blue: 0.0)
    static let yellow     = Color(red: 1.0,   green: 0.78,  blue: 0.12)
    static let green      = Color(red: 0.20,  green: 0.82,  blue: 0.48)
    static let ferrari    = Color(hex: "E8002D")
    static let gold       = Color(hex: "FFD700")
    static let bronze     = Color(hex: "CD7F32")

    // Simulation HUD & upgraded TryOn card tokens
    static let hudBackground = Color(hex: "15151E")
    static let hudCard       = Color(hex: "1F1F2A")
    static let racingRed     = Color(hex: "E10600")

    static let redGradient = LinearGradient(colors: [red, darkRed], startPoint: .top, endPoint: .bottom)
    static let fadeWhite = LinearGradient(colors: [.white, .white.opacity(0.55)],
                                          startPoint: .top, endPoint: .bottom)
}

extension Color {
    /// Color(hex: "E8002D")
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        let v = UInt64(cleaned, radix: 16) ?? 0
        let r, g, b, a: UInt64
        switch cleaned.count {
        case 3:  (r, g, b, a) = (((v >> 8) & 0xF) * 17, ((v >> 4) & 0xF) * 17, (v & 0xF) * 17, 255)
        case 6:  (r, g, b, a) = ((v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF, 255)
        case 8:  (r, g, b, a) = ((v >> 24) & 0xFF, (v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF)
        default: (r, g, b, a) = (0, 0, 0, 255)
        }
        self.init(.sRGB, red: Double(r) / 255, green: Double(g) / 255,
                  blue: Double(b) / 255, opacity: Double(a) / 255)
    }

    /// Multiplies the RGB channels to create a darker shade for subtle card gradients.
    func darkened(_ factor: Double) -> Color {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard ui.getRed(&r, green: &g, blue: &b, alpha: &a) else { return self }
        return Color(.sRGB, red: Double(r) * factor, green: Double(g) * factor,
                     blue: Double(b) * factor, opacity: Double(a))
    }
}

// MARK: - Constructor palettes

extension F1 {
    /// Bright accent for a constructor, keyed by the team name carried on `GPDriver`.
    /// Unknown constructors fall back to the driver's existing model colour.
    static func teamAccent(for team: String) -> Color? {
        switch team {
        case "Ferrari":      return Color(hex: "E8002D")
        case "Red Bull":     return Color(hex: "3671C6")
        case "McLaren":      return Color(hex: "FF8000")
        case "Mercedes":     return Color(hex: "00A19C")
        case "Aston Martin": return Color(hex: "229971")
        case "Alpine":       return Color(hex: "0093CC")
        case "Williams":     return Color(hex: "1868DB")
        case "Haas":         return Color(hex: "B6BABD")
        case "Racing Bulls": return Color(hex: "6692FF")
        case "Audi":         return Color(hex: "E4002B")
        case "Cadillac":     return Color(hex: "D6B15E")
        default:             return nil
        }
    }
}

/// A dark, readable card palette derived from a constructor's accent colour.
struct TeamPalette {
    let accent: Color

    var backgroundTop: Color { accent.darkened(0.30) }
    var backgroundBottom: Color { accent.darkened(0.10) }
    var border: Color { accent.opacity(0.55) }
}

extension GPDriver {
    /// Constructor colours for favourite-driver cards, derived from the team model.
    var teamPalette: TeamPalette {
        TeamPalette(accent: F1.teamAccent(for: team) ?? color)
    }
}

=======
import SwiftUI
import UIKit

enum F1 {
    static let background = Color(red: 0.035, green: 0.035, blue: 0.055)
    static let surface    = Color(red: 0.075, green: 0.075, blue: 0.10)
    static let surfaceHi  = Color(red: 0.12,  green: 0.12,  blue: 0.15)
    static let muted      = Color(red: 0.58,  green: 0.60,  blue: 0.66)
    static let red        = Color(red: 0.92,  green: 0.05,  blue: 0.12)
    static let darkRed    = Color(red: 0.60,  green: 0.02,  blue: 0.00)
    static let purple     = Color(red: 0.62,  green: 0.30,  blue: 0.95)
    static let mclaren    = Color(red: 1.0,   green: 0.48,  blue: 0.0)
    static let yellow     = Color(red: 1.0,   green: 0.78,  blue: 0.12)
    static let green      = Color(red: 0.20,  green: 0.82,  blue: 0.48)
    static let ferrari    = Color(hex: "E8002D")
    static let gold       = Color(hex: "FFD700")
    static let bronze     = Color(hex: "CD7F32")

    // Simulation HUD & upgraded TryOn card tokens
    static let hudBackground = Color(hex: "15151E")
    static let hudCard       = Color(hex: "1F1F2A")
    static let racingRed     = Color(hex: "E10600")

    static let redGradient = LinearGradient(colors: [red, darkRed], startPoint: .top, endPoint: .bottom)
    static let fadeWhite = LinearGradient(colors: [.white, .white.opacity(0.55)],
                                          startPoint: .top, endPoint: .bottom)
}

extension Color {
    /// Color(hex: "E8002D")
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        let v = UInt64(cleaned, radix: 16) ?? 0
        let r, g, b, a: UInt64
        switch cleaned.count {
        case 3:  (r, g, b, a) = (((v >> 8) & 0xF) * 17, ((v >> 4) & 0xF) * 17, (v & 0xF) * 17, 255)
        case 6:  (r, g, b, a) = ((v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF, 255)
        case 8:  (r, g, b, a) = ((v >> 24) & 0xFF, (v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF)
        default: (r, g, b, a) = (0, 0, 0, 255)
        }
        self.init(.sRGB, red: Double(r) / 255, green: Double(g) / 255,
                  blue: Double(b) / 255, opacity: Double(a) / 255)
    }

    /// Multiplies the RGB channels to create a darker shade for subtle card gradients.
    func darkened(_ factor: Double) -> Color {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard ui.getRed(&r, green: &g, blue: &b, alpha: &a) else { return self }
        return Color(.sRGB, red: Double(r) * factor, green: Double(g) * factor,
                     blue: Double(b) * factor, opacity: Double(a))
    }
}

// MARK: - Constructor palettes

extension F1 {
    /// Bright accent for a constructor, keyed by the team name carried on `GPDriver`.
    /// Unknown constructors fall back to the driver's existing model colour.
    static func teamAccent(for team: String) -> Color? {
        switch team {
        case "Ferrari":      return Color(hex: "E8002D")
        case "Red Bull":     return Color(hex: "3671C6")
        case "McLaren":      return Color(hex: "FF8000")
        case "Mercedes":     return Color(hex: "00A19C")
        case "Aston Martin": return Color(hex: "229971")
        case "Alpine":       return Color(hex: "0093CC")
        case "Williams":     return Color(hex: "1868DB")
        case "Haas":         return Color(hex: "B6BABD")
        case "Racing Bulls": return Color(hex: "6692FF")
        case "Audi":         return Color(hex: "E4002B")
        case "Cadillac":     return Color(hex: "D6B15E")
        default:             return nil
        }
    }
}

/// A dark, readable card palette derived from a constructor's accent colour.
struct TeamPalette {
    let accent: Color

    var backgroundTop: Color { accent.darkened(0.30) }
    var backgroundBottom: Color { accent.darkened(0.10) }
    var border: Color { accent.opacity(0.55) }
}

extension GPDriver {
    /// Constructor colours for favourite-driver cards, derived from the team model.
    var teamPalette: TeamPalette {
        TeamPalette(accent: F1.teamAccent(for: team) ?? color)
    }
}

>>>>>>> a8465e09837115a82c87016604c71738d774ef19
