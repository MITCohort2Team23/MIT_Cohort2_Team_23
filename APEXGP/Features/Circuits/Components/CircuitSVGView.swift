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

        let bodyContent: String
        if let rawSVG = try? String(contentsOf: url, encoding: .utf8) {
            bodyContent = Self.normalizedSVG(rawSVG)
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
                    filter: drop-shadow(0 0 6px rgba(255, 255, 255, 0.24));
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

    /// Ensures the SVG scales proportionally inside any container without clipping its 20px stroke.
    private static func normalizedSVG(_ raw: String) -> String {
        guard let tagEnd = raw.range(of: ">") else { return raw }
        var openTag = String(raw[..<tagEnd.lowerBound])
        let rest = String(raw[tagEnd.lowerBound...])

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
