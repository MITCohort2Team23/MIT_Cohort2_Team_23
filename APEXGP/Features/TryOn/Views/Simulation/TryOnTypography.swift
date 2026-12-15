// Created by Ameya Palamwar
import CoreText
import SwiftUI
import UIKit

@MainActor
enum TryOnTypography {
    private static let registeredFonts: Set<String> = {
        let names = ["BarlowCondensed-Bold", "DMSans-Bold", "DMSans-Regular"]
        return Set(names.filter { name in
            let subdirectories = ["TryOnRace", "Resources/TryOnRace"]
            let file = subdirectories.lazy.compactMap {
                Bundle.main.url(forResource: name, withExtension: "ttf", subdirectory: $0)
            }.first ?? Bundle.main.url(forResource: name, withExtension: "ttf")
            if let file {
                CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
            }
            return UIFont(name: name, size: 16) != nil
        })
    }()

    static func display(size: CGFloat, relativeTo: Font.TextStyle = .title3) -> Font {
        let name = "BarlowCondensed-Bold"
        return registeredFonts.contains(name)
            ? .custom(name, size: size, relativeTo: relativeTo)
            : .system(relativeTo, design: .rounded, weight: .bold)
    }

    static func control(size: CGFloat, bold: Bool = true, relativeTo: Font.TextStyle = .subheadline) -> Font {
        let name = bold ? "DMSans-Bold" : "DMSans-Regular"
        return registeredFonts.contains(name)
            ? .custom(name, size: size, relativeTo: relativeTo)
            : .system(relativeTo, weight: bold ? .bold : .regular)
    }
}
