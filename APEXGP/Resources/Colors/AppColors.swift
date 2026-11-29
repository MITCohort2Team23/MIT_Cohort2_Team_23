import SwiftUI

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
}
