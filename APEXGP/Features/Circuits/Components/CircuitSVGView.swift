<<<<<<< HEAD
//
//  CircuitSVGView.swift
//  f1
//
//  Created by Ameya Palamwar on 02/12/26.
//




import SwiftUI
import WebKit

struct CircuitSVGView: UIViewRepresentable {

    let fileName: String

    final class Coordinator {
        var loadedFileName: String?
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let webView = WKWebView()

        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.isUserInteractionEnabled = false
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never

        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard context.coordinator.loadedFileName != fileName else { return }

        guard let url = Self.svgURL(for: fileName) else {
            print("Circuit SVG not found: \(fileName).svg")
            return
        }

        context.coordinator.loadedFileName = fileName

        let gradient = Self.gradientColors(for: fileName)
        let bodyContent: String
        if let rawSVG = try? String(contentsOf: url, encoding: .utf8) {
            bodyContent = Self.normalizedSVG(rawSVG, startHex: gradient.0, endHex: gradient.1)
        } else {
            bodyContent = "<img src=\"\(url.lastPathComponent)\" alt=\"\(fileName)\">"
        }

        let html = """
        <!DOCTYPE html>
        <html>
        <head>
            <meta name="viewport"
                  content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
            <style>
                html, body {
                    margin: 0;
                    padding: 0;
                    width: 100%;
                    height: 100%;
                    overflow: hidden;
                    background: transparent;
                    display: flex;
                    align-items: center;
                    justify-content: center;
                }

                svg, img {
                    width: 100%;
                    height: 100%;
                    max-width: 100%;
                    max-height: 100%;
                    object-fit: contain;
                    display: block;
                    filter: drop-shadow(0 0 5px \(gradient.0)55);
                }
            </style>
        </head>
        <body>
            \(bodyContent)
        </body>
        </html>
        """

        webView.loadHTMLString(
            html,
            baseURL: url.deletingLastPathComponent()
        )
    }

    private static func svgURL(for fileName: String) -> URL? {
        Bundle.main.url(forResource: fileName, withExtension: "svg")
            ?? Bundle.main.url(forResource: fileName, withExtension: "svg", subdirectory: "Circuits")
    }

    private static func gradientColors(for fileName: String) -> (String, String) {
        switch fileName.lowercased() {
        case "melbourne-2":         return ("#38BDF8", "#F472B6")
        case "shanghai-1":          return ("#FB923C", "#FACC15")
        case "bahrain-1":           return ("#EF4444", "#EC4899")
        case "monza-7":             return ("#22C55E", "#F472B6")
        case "marina-bay-4":        return ("#EC4899", "#FB923C")
        case "miami-1":             return ("#F43F5E", "#EC4899")
        case "suzuka-2":            return ("#EF4444", "#F97316")
        case "jeddah-1":            return ("#14B8A6", "#38BDF8")
        case "montreal-6":          return ("#EF4444", "#F59E0B")
        case "monaco-6":            return ("#FACC15", "#EF4444")
        case "catalunya-6":         return ("#F97316", "#E11D48")
        case "spielberg-3":         return ("#3B82F6", "#06B6D4")
        case "silverstone-8":       return ("#3B82F6", "#A855F7")
        case "spa-francorchamps-4": return ("#F59E0B", "#EF4444")
        case "hungaroring-3":       return ("#22C55E", "#14B8A6")
        case "zandvoort-5":         return ("#FB923C", "#EC4899")
        case "madring-1":           return ("#EF4444", "#FACC15")
        case "baku-1":              return ("#06B6D4", "#A855F7")
        case "austin-1":            return ("#3B82F6", "#EF4444")
        case "mexico-city-3":       return ("#22C55E", "#FACC15")
        case "interlagos-2":        return ("#22C55E", "#FACC15")
        case "las-vegas-1":         return ("#A855F7", "#EC4899")
        case "lusail-1":            return ("#EC4899", "#8B5CF6")
        case "yas-marina-2":        return ("#38BDF8", "#14B8A6")
        default:                    return ("#EF4444", "#EC4899")
        }
    }

    /// Ensures the SVG scales proportionally inside any container without clipping its stroke,
    /// and applies a subtle colour-coded gradient stroke to the track outline.
    private static func normalizedSVG(_ raw: String, startHex: String, endHex: String) -> String {
        guard let tagEnd = raw.range(of: ">") else { return raw }
        var openTag = String(raw[..<tagEnd.lowerBound])
        var rest = String(raw[tagEnd.lowerBound...])

        if !openTag.localizedCaseInsensitiveContains("viewBox") {
            let width = extractDimension("width", from: openTag) ?? 500
            let height = extractDimension("height", from: openTag) ?? 500
            let pad = 12.0
            openTag += " viewBox=\"-\(Int(pad)) -\(Int(pad)) \(Int(width + pad * 2)) \(Int(height + pad * 2))\""
        }

        if !openTag.localizedCaseInsensitiveContains("preserveAspectRatio") {
            openTag += " preserveAspectRatio=\"xMidYMid meet\""
        }

        openTag = openTag.replacingOccurrences(
            of: #"\swidth="[^"]*""#,
            with: "",
            options: .regularExpression
        )
        openTag = openTag.replacingOccurrences(
            of: #"\sheight="[^"]*""#,
            with: "",
            options: .regularExpression
        )
        openTag += " width=\"100%\" height=\"100%\""

        let defs = """
        ><defs><linearGradient id="circuitGrad" x1="0%" y1="0%" x2="100%" y2="100%"><stop offset="0%" stop-color="\(startHex)"/><stop offset="100%" stop-color="\(endHex)"/></linearGradient></defs>
        """
        if rest.hasPrefix(">") {
            rest = defs + rest.dropFirst()
        }
        rest = rest.replacingOccurrences(of: "stroke: #fff", with: "stroke: url(#circuitGrad)")
        rest = rest.replacingOccurrences(of: "stroke:#fff", with: "stroke:url(#circuitGrad)")
        rest = rest.replacingOccurrences(of: "stroke: #ffffff", with: "stroke: url(#circuitGrad)", options: .caseInsensitive)

        return openTag + rest
    }

    private static func extractDimension(_ attribute: String, from tag: String) -> Double? {
        let pattern = #"\b"# + attribute + #"=["']([0-9.]+)["']"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: tag, range: NSRange(tag.startIndex..., in: tag)),
              let range = Range(match.range(at: 1), in: tag) else {
            return nil
        }
        return Double(tag[range])
    }
}
=======
//
//  CircuitSVGView.swift
//  f1
//
//  Created by Ameya Palamwar on 02/12/26.
//




import SwiftUI
import WebKit

struct CircuitSVGView: UIViewRepresentable {

    let fileName: String

    final class Coordinator {
        var loadedFileName: String?
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let webView = WKWebView()

        webView.isOpaque = false
        webView.backgroundColor = .clear
        webView.isUserInteractionEnabled = false
        webView.scrollView.backgroundColor = .clear
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.bounces = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never

        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        guard context.coordinator.loadedFileName != fileName else { return }

        guard let url = Self.svgURL(for: fileName) else {
            print("Circuit SVG not found: \(fileName).svg")
            return
        }

        context.coordinator.loadedFileName = fileName

        let gradient = Self.gradientColors(for: fileName)
        let bodyContent: String
        if let rawSVG = try? String(contentsOf: url, encoding: .utf8) {
            bodyContent = Self.normalizedSVG(rawSVG, startHex: gradient.0, endHex: gradient.1)
        } else {
            bodyContent = "<img src=\"\(url.lastPathComponent)\" alt=\"\(fileName)\">"
        }

        let html = """
        <!DOCTYPE html>
        <html>
        <head>
            <meta name="viewport"
                  content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
            <style>
                html, body {
                    margin: 0;
                    padding: 0;
                    width: 100%;
                    height: 100%;
                    overflow: hidden;
                    background: transparent;
                    display: flex;
                    align-items: center;
                    justify-content: center;
                }

                svg, img {
                    width: 100%;
                    height: 100%;
                    max-width: 100%;
                    max-height: 100%;
                    object-fit: contain;
                    display: block;
                    filter: drop-shadow(0 0 5px \(gradient.0)55);
                }
            </style>
        </head>
        <body>
            \(bodyContent)
        </body>
        </html>
        """

        webView.loadHTMLString(
            html,
            baseURL: url.deletingLastPathComponent()
        )
    }

    private static func svgURL(for fileName: String) -> URL? {
        Bundle.main.url(forResource: fileName, withExtension: "svg")
            ?? Bundle.main.url(forResource: fileName, withExtension: "svg", subdirectory: "Circuits")
    }

    private static func gradientColors(for fileName: String) -> (String, String) {
        switch fileName.lowercased() {
        case "melbourne-2":         return ("#38BDF8", "#F472B6")
        case "shanghai-1":          return ("#FB923C", "#FACC15")
        case "bahrain-1":           return ("#EF4444", "#EC4899")
        case "monza-7":             return ("#22C55E", "#F472B6")
        case "marina-bay-4":        return ("#EC4899", "#FB923C")
        case "miami-1":             return ("#F43F5E", "#EC4899")
        case "suzuka-2":            return ("#EF4444", "#F97316")
        case "jeddah-1":            return ("#14B8A6", "#38BDF8")
        case "montreal-6":          return ("#EF4444", "#F59E0B")
        case "monaco-6":            return ("#FACC15", "#EF4444")
        case "catalunya-6":         return ("#F97316", "#E11D48")
        case "spielberg-3":         return ("#3B82F6", "#06B6D4")
        case "silverstone-8":       return ("#3B82F6", "#A855F7")
        case "spa-francorchamps-4": return ("#F59E0B", "#EF4444")
        case "hungaroring-3":       return ("#22C55E", "#14B8A6")
        case "zandvoort-5":         return ("#FB923C", "#EC4899")
        case "madring-1":           return ("#EF4444", "#FACC15")
        case "baku-1":              return ("#06B6D4", "#A855F7")
        case "austin-1":            return ("#3B82F6", "#EF4444")
        case "mexico-city-3":       return ("#22C55E", "#FACC15")
        case "interlagos-2":        return ("#22C55E", "#FACC15")
        case "las-vegas-1":         return ("#A855F7", "#EC4899")
        case "lusail-1":            return ("#EC4899", "#8B5CF6")
        case "yas-marina-2":        return ("#38BDF8", "#14B8A6")
        default:                    return ("#EF4444", "#EC4899")
        }
    }

    /// Ensures the SVG scales proportionally inside any container without clipping its stroke,
    /// and applies a subtle colour-coded gradient stroke to the track outline.
    private static func normalizedSVG(_ raw: String, startHex: String, endHex: String) -> String {
        guard let tagEnd = raw.range(of: ">") else { return raw }
        var openTag = String(raw[..<tagEnd.lowerBound])
        var rest = String(raw[tagEnd.lowerBound...])

        if !openTag.localizedCaseInsensitiveContains("viewBox") {
            let width = extractDimension("width", from: openTag) ?? 500
            let height = extractDimension("height", from: openTag) ?? 500
            let pad = 12.0
            openTag += " viewBox=\"-\(Int(pad)) -\(Int(pad)) \(Int(width + pad * 2)) \(Int(height + pad * 2))\""
        }

        if !openTag.localizedCaseInsensitiveContains("preserveAspectRatio") {
            openTag += " preserveAspectRatio=\"xMidYMid meet\""
        }

        openTag = openTag.replacingOccurrences(
            of: #"\swidth="[^"]*""#,
            with: "",
            options: .regularExpression
        )
        openTag = openTag.replacingOccurrences(
            of: #"\sheight="[^"]*""#,
            with: "",
            options: .regularExpression
        )
        openTag += " width=\"100%\" height=\"100%\""

        let defs = """
        ><defs><linearGradient id="circuitGrad" x1="0%" y1="0%" x2="100%" y2="100%"><stop offset="0%" stop-color="\(startHex)"/><stop offset="100%" stop-color="\(endHex)"/></linearGradient></defs>
        """
        if rest.hasPrefix(">") {
            rest = defs + rest.dropFirst()
        }
        rest = rest.replacingOccurrences(of: "stroke: #fff", with: "stroke: url(#circuitGrad)")
        rest = rest.replacingOccurrences(of: "stroke:#fff", with: "stroke:url(#circuitGrad)")
        rest = rest.replacingOccurrences(of: "stroke: #ffffff", with: "stroke: url(#circuitGrad)", options: .caseInsensitive)

        return openTag + rest
    }

    private static func extractDimension(_ attribute: String, from tag: String) -> Double? {
        let pattern = #"\b"# + attribute + #"=["']([0-9.]+)["']"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: tag, range: NSRange(tag.startIndex..., in: tag)),
              let range = Range(match.range(at: 1), in: tag) else {
            return nil
        }
        return Double(tag[range])
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
