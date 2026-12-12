<<<<<<< HEAD
//
//  SVGTrackGeometry.swift
//  f1
//
//  Parses real F1 circuit centerline points directly from the SVG assets in APEXGP/Resources/Circuits/.
//

import CoreGraphics
import Foundation

enum SVGTrackGeometry {

    /// Loads and samples the first `<path d="...">` from the named `.svg` resource into a closed loop
    /// of `(x, y)` points in normalized SVG space (centered around `(0.5, 0.5)` with aspect ratio preserved).
    static func points(for svgFileName: String) -> [CGPoint] {
        guard let url = svgURL(for: svgFileName),
              let svgString = try? String(contentsOf: url, encoding: .utf8) else {
            return fallbackCircle()
        }
        return points(fromSVGString: svgString)
    }

    static func points(fromSVGString svgString: String) -> [CGPoint] {
        guard let pathData = extractFirstPathD(from: svgString) else {
            return fallbackCircle()
        }

        let rawPoints = parsePath(pathData)
        let deduped = deduplicate(rawPoints, minDistance: 0.25)
        guard deduped.count >= 8 else { return fallbackCircle() }

        let canvasSize = extractCanvasSize(from: svgString)
        let halfW = canvasSize.width * 0.5
        let halfH = canvasSize.height * 0.5
        let scale = max(canvasSize.width, canvasSize.height, 1.0)

        // Preserve exact 1:1 SVG aspect ratio around (0.5, 0.5)
        let normalized = deduped.map { pt in
            CGPoint(
                x: 0.5 + (pt.x - halfW) / scale,
                y: 0.5 + (pt.y - halfH) / scale
            )
        }

        return rotatedToMainStraight(normalized)
    }

    private static func svgURL(for fileName: String) -> URL? {
        Bundle.main.url(forResource: fileName, withExtension: "svg")
            ?? Bundle.main.url(forResource: fileName, withExtension: "svg", subdirectory: "Circuits")
    }

    private static func extractCanvasSize(from svg: String) -> CGSize {
        let w = extractNumberAttribute("width", from: svg) ?? 500
        let h = extractNumberAttribute("height", from: svg) ?? 500
        return CGSize(width: w, height: h)
    }

    private static func extractNumberAttribute(_ attr: String, from svg: String) -> CGFloat? {
        let pattern = #"\b"# + attr + #"=["']([0-9.]+)["']"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: svg, range: NSRange(svg.startIndex..., in: svg)),
              let range = Range(match.range(at: 1), in: svg),
              let val = Double(svg[range]) else {
            return nil
        }
        return CGFloat(val)
    }

    private static func extractFirstPathD(from svg: String) -> String? {
        let pattern = #"<path[^>]*\bd\s*=\s*"([^"]+)""#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]),
              let match = regex.firstMatch(in: svg, range: NSRange(svg.startIndex..., in: svg)),
              let range = Range(match.range(at: 1), in: svg) else {
            return nil
        }
        return String(svg[range])
    }

    // MARK: - Full-Spec SVG Path `d` Parser

    private static func parsePath(_ d: String) -> [CGPoint] {
        let scanner = PathScanner(d)
        var points: [CGPoint] = []
        var current = CGPoint.zero
        var subpathStart = CGPoint.zero
        var lastCubicControl: CGPoint?
        var lastQuadControl: CGPoint?
        var command: Character?

        while !scanner.isAtEnd {
            scanner.skipSeparators()
            if scanner.isAtEnd { break }

            if let nextCmd = scanner.peekCommand() {
                command = nextCmd
                scanner.advance()
            } else if command == nil {
                break
            }

            guard let cmd = command else { break }

            switch cmd {
            case "M", "m":
                guard let x = scanner.readNumber(), let y = scanner.readNumber() else { return points }
                let target = cmd == "m" ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                current = target
                subpathStart = target
                points.append(current)
                // Subsequent coordinate pairs after M/m are treated as implicit L/l per SVG spec
                command = (cmd == "M") ? "L" : "l"
                lastCubicControl = nil
                lastQuadControl = nil

            case "L", "l":
                guard let x = scanner.readNumber(), let y = scanner.readNumber() else { return points }
                let target = cmd == "l" ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                appendLine(from: current, to: target, into: &points)
                current = target
                lastCubicControl = nil
                lastQuadControl = nil

            case "H", "h":
                guard let x = scanner.readNumber() else { return points }
                let target = CGPoint(x: cmd == "h" ? current.x + x : x, y: current.y)
                appendLine(from: current, to: target, into: &points)
                current = target
                lastCubicControl = nil
                lastQuadControl = nil

            case "V", "v":
                guard let y = scanner.readNumber() else { return points }
                let target = CGPoint(x: current.x, y: cmd == "v" ? current.y + y : y)
                appendLine(from: current, to: target, into: &points)
                current = target
                lastCubicControl = nil
                lastQuadControl = nil

            case "C", "c":
                guard let x1 = scanner.readNumber(), let y1 = scanner.readNumber(),
                      let x2 = scanner.readNumber(), let y2 = scanner.readNumber(),
                      let x = scanner.readNumber(), let y = scanner.readNumber() else { return points }
                let rel = (cmd == "c")
                let c1 = rel ? CGPoint(x: current.x + x1, y: current.y + y1) : CGPoint(x: x1, y: y1)
                let c2 = rel ? CGPoint(x: current.x + x2, y: current.y + y2) : CGPoint(x: x2, y: y2)
                let end = rel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                appendCubic(p0: current, c1: c1, c2: c2, p3: end, into: &points)
                lastCubicControl = c2
                lastQuadControl = nil
                current = end

            case "S", "s":
                guard let x2 = scanner.readNumber(), let y2 = scanner.readNumber(),
                      let x = scanner.readNumber(), let y = scanner.readNumber() else { return points }
                let rel = (cmd == "s")
                let c1: CGPoint = {
                    if let prev = lastCubicControl {
                        return CGPoint(x: 2 * current.x - prev.x, y: 2 * current.y - prev.y)
                    }
                    return current
                }()
                let c2 = rel ? CGPoint(x: current.x + x2, y: current.y + y2) : CGPoint(x: x2, y: y2)
                let end = rel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                appendCubic(p0: current, c1: c1, c2: c2, p3: end, into: &points)
                lastCubicControl = c2
                lastQuadControl = nil
                current = end

            case "Q", "q":
                guard let x1 = scanner.readNumber(), let y1 = scanner.readNumber(),
                      let x = scanner.readNumber(), let y = scanner.readNumber() else { return points }
                let rel = (cmd == "q")
                let c1 = rel ? CGPoint(x: current.x + x1, y: current.y + y1) : CGPoint(x: x1, y: y1)
                let end = rel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                appendQuad(p0: current, c1: c1, p2: end, into: &points)
                lastQuadControl = c1
                lastCubicControl = nil
                current = end

            case "T", "t":
                guard let x = scanner.readNumber(), let y = scanner.readNumber() else { return points }
                let rel = (cmd == "t")
                let c1: CGPoint = {
                    if let prev = lastQuadControl {
                        return CGPoint(x: 2 * current.x - prev.x, y: 2 * current.y - prev.y)
                    }
                    return current
                }()
                let end = rel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                appendQuad(p0: current, c1: c1, p2: end, into: &points)
                lastQuadControl = c1
                lastCubicControl = nil
                current = end

            case "A", "a":
                guard let rx = scanner.readNumber(), let ry = scanner.readNumber(),
                      let rot = scanner.readNumber(),
                      let largeArc = scanner.readFlag(), let sweep = scanner.readFlag(),
                      let x = scanner.readNumber(), let y = scanner.readNumber() else { return points }
                let end = (cmd == "a") ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                appendArc(from: current, rx: abs(rx), ry: abs(ry), xAxisRotationDeg: rot, largeArc: largeArc, sweep: sweep, to: end, into: &points)
                current = end
                lastCubicControl = nil
                lastQuadControl = nil

            case "Z", "z":
                appendLine(from: current, to: subpathStart, into: &points)
                current = subpathStart
                lastCubicControl = nil
                lastQuadControl = nil

            default:
                return points
            }
        }

        return points
    }

    private static func appendLine(from a: CGPoint, to b: CGPoint, into points: inout [CGPoint]) {
        let dist = hypot(b.x - a.x, b.y - a.y)
        guard dist > 0.25 else { return }
        let steps = max(1, Int(ceil(dist / 6.0)))
        for k in 1...steps {
            let t = CGFloat(k) / CGFloat(steps)
            points.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
        }
    }

    private static func appendCubic(p0: CGPoint, c1: CGPoint, c2: CGPoint, p3: CGPoint, into points: inout [CGPoint]) {
        let chord = hypot(p3.x - p0.x, p3.y - p0.y)
        let poly = hypot(c1.x - p0.x, c1.y - p0.y) + hypot(c2.x - c1.x, c2.y - c1.y) + hypot(p3.x - c2.x, p3.y - c2.y)
        let approxLen = 0.5 * (chord + poly)
        let steps = min(32, max(6, Int(ceil(approxLen / 4.5))))

        for k in 1...steps {
            let t = CGFloat(k) / CGFloat(steps)
            let mt = 1.0 - t
            let mt2 = mt * mt
            let t2 = t * t
            let x = mt2 * mt * p0.x + 3 * mt2 * t * c1.x + 3 * mt * t2 * c2.x + t2 * t * p3.x
            let y = mt2 * mt * p0.y + 3 * mt2 * t * c1.y + 3 * mt * t2 * c2.y + t2 * t * p3.y
            points.append(CGPoint(x: x, y: y))
        }
    }

    private static func appendQuad(p0: CGPoint, c1: CGPoint, p2: CGPoint, into points: inout [CGPoint]) {
        let approxLen = hypot(c1.x - p0.x, c1.y - p0.y) + hypot(p2.x - c1.x, p2.y - c1.y)
        let steps = min(24, max(5, Int(ceil(approxLen / 4.5))))

        for k in 1...steps {
            let t = CGFloat(k) / CGFloat(steps)
            let mt = 1.0 - t
            let x = mt * mt * p0.x + 2 * mt * t * c1.x + t * t * p2.x
            let y = mt * mt * p0.y + 2 * mt * t * c1.y + t * t * p2.y
            points.append(CGPoint(x: x, y: y))
        }
    }

    /// W3C SVG F.6.5/F.6.6 endpoint-to-center elliptical arc parameterization.
    private static func appendArc(
        from p0: CGPoint,
        rx initialRx: CGFloat,
        ry initialRy: CGFloat,
        xAxisRotationDeg: Double,
        largeArc: Bool,
        sweep: Bool,
        to p1: CGPoint,
        into points: inout [CGPoint]
    ) {
        if hypot(p1.x - p0.x, p1.y - p0.y) < 1e-4 { return }
        if initialRx < 1e-5 || initialRy < 1e-5 {
            appendLine(from: p0, to: p1, into: &points)
            return
        }

        var rx = Double(initialRx)
        var ry = Double(initialRy)
        let phi = xAxisRotationDeg * .pi / 180.0
        let cphi = cos(phi)
        let sphi = sin(phi)

        let dx2 = Double(p0.x - p1.x) * 0.5
        let dy2 = Double(p0.y - p1.y) * 0.5
        let x1p = cphi * dx2 + sphi * dy2
        let y1p = -sphi * dx2 + cphi * dy2

        let lambda = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
        if lambda > 1.0 {
            let s = sqrt(lambda)
            rx *= s
            ry *= s
        }

        let rx2 = rx * rx
        let ry2 = ry * ry
        let x1p2 = x1p * x1p
        let y1p2 = y1p * y1p

        let denom = rx2 * y1p2 + ry2 * x1p2
        let numer = max(0.0, rx2 * ry2 - rx2 * y1p2 - ry2 * x1p2)
        var factor = denom > 1e-12 ? sqrt(numer / denom) : 0.0
        if largeArc == sweep { factor = -factor }

        let cxp = factor * (rx * y1p) / ry
        let cyp = factor * -(ry * x1p) / rx

        let cx = cphi * cxp - sphi * cyp + Double(p0.x + p1.x) * 0.5
        let cy = sphi * cxp + cphi * cyp + Double(p0.y + p1.y) * 0.5

        func vecAngle(_ ux: Double, _ uy: Double, _ vx: Double, _ vy: Double) -> Double {
            let dot = ux * vx + uy * vy
            let mag = hypot(ux, uy) * hypot(vx, vy)
            let clamped = max(-1.0, min(1.0, dot / max(mag, 1e-12)))
            let ang = acos(clamped)
            return (ux * vy - uy * vx) < 0 ? -ang : ang
        }

        let vx0 = (x1p - cxp) / rx
        let vy0 = (y1p - cyp) / ry
        let vx1 = (-x1p - cxp) / rx
        let vy1 = (-y1p - cyp) / ry

        let theta1 = vecAngle(1, 0, vx0, vy0)
        var dTheta = vecAngle(vx0, vy0, vx1, vy1)
        if !sweep && dTheta > 0 { dTheta -= 2 * .pi }
        if sweep && dTheta < 0 { dTheta += 2 * .pi }

        let approxArcLen = abs(dTheta) * max(rx, ry)
        let steps = min(36, max(4, Int(ceil(max(abs(dTheta) / (.pi / 16.0), approxArcLen / 5.0)))))
        for k in 1...steps {
            let th = theta1 + dTheta * (Double(k) / Double(steps))
            let pxp = rx * cos(th)
            let pyp = ry * sin(th)
            let x = cphi * pxp - sphi * pyp + cx
            let y = sphi * pxp + cphi * pyp + cy
            points.append(CGPoint(x: x, y: y))
        }
    }

    // MARK: - Loop Cleanup & Straight Alignment

    private static func deduplicate(_ pts: [CGPoint], minDistance: CGFloat) -> [CGPoint] {
        var result: [CGPoint] = []
        result.reserveCapacity(pts.count)
        for p in pts {
            if let last = result.last {
                if hypot(p.x - last.x, p.y - last.y) >= minDistance {
                    result.append(p)
                }
            } else {
                result.append(p)
            }
        }
        if result.count > 2,
           let first = result.first,
           let last = result.last,
           hypot(first.x - last.x, first.y - last.y) < minDistance {
            result.removeLast()
        }
        return result
    }

    /// Rotates the closed loop so index `0` (start/finish & pit lane) lies on the longest straight section.
    private static func rotatedToMainStraight(_ pts: [CGPoint]) -> [CGPoint] {
        let n = pts.count
        guard n > 12 else { return pts }

        let window = max(4, min(14, n / 24))
        var bestIdx = 0
        var bestScore = -CGFloat.infinity

        for i in 0..<n {
            var spanLen: CGFloat = 0
            var totalTurn: CGFloat = 0
            for off in -window..<window {
                let a = pts[(i + off + n) % n]
                let b = pts[(i + off + 1 + n) % n]
                let c = pts[(i + off + 2 + n) % n]
                let v1 = CGPoint(x: b.x - a.x, y: b.y - a.y)
                let v2 = CGPoint(x: c.x - b.x, y: c.y - b.y)
                let l1 = hypot(v1.x, v1.y)
                let l2 = hypot(v2.x, v2.y)
                spanLen += l1
                if l1 > 1e-6 && l2 > 1e-6 {
                    let dot = max(-1.0, min(1.0, (v1.x * v2.x + v1.y * v2.y) / (l1 * l2)))
                    totalTurn += acos(dot)
                }
            }
            // Prefer straightest, longest span
            let score = spanLen / (totalTurn + 0.05)
            if score > bestScore {
                bestScore = score
                bestIdx = i
            }
        }

        guard bestIdx != 0 else { return pts }
        return Array(pts[bestIdx...] + pts[..<bestIdx])
    }

    private static func fallbackCircle() -> [CGPoint] {
        (0..<64).map { i in
            let a = Double(i) / 64.0 * 2.0 * .pi
            return CGPoint(x: 0.5 + 0.35 * cos(a), y: 0.5 + 0.35 * sin(a))
        }
    }
}

// MARK: - Lightweight SVG Path Tokenizer

private final class PathScanner {
    private let chars: [Character]
    private var idx = 0

    init(_ string: String) {
        self.chars = Array(string)
    }

    var isAtEnd: Bool { idx >= chars.count }

    func advance() {
        if idx < chars.count { idx += 1 }
    }

    func skipSeparators() {
        while idx < chars.count && (chars[idx].isWhitespace || chars[idx] == ",") {
            idx += 1
        }
    }

    func peekCommand() -> Character? {
        guard idx < chars.count else { return nil }
        let c = chars[idx]
        return c.isLetter ? c : nil
    }

    func readFlag() -> Bool? {
        skipSeparators()
        guard idx < chars.count else { return nil }
        let c = chars[idx]
        if c == "0" || c == "1" {
            idx += 1
            return c == "1"
        }
        return nil
    }

    func readNumber() -> CGFloat? {
        skipSeparators()
        guard idx < chars.count else { return nil }

        let start = idx
        if chars[idx] == "+" || chars[idx] == "-" {
            idx += 1
        }

        var hasDigits = false
        while idx < chars.count && chars[idx].isNumber {
            hasDigits = true
            idx += 1
        }

        if idx < chars.count && chars[idx] == "." {
            idx += 1
            while idx < chars.count && chars[idx].isNumber {
                hasDigits = true
                idx += 1
            }
        }

        guard hasDigits else {
            idx = start
            return nil
        }

        if idx < chars.count && (chars[idx] == "e" || chars[idx] == "E") {
            let expStart = idx
            idx += 1
            if idx < chars.count && (chars[idx] == "+" || chars[idx] == "-") {
                idx += 1
            }
            var expDigits = false
            while idx < chars.count && chars[idx].isNumber {
                expDigits = true
                idx += 1
            }
            if !expDigits {
                idx = expStart
            }
        }

        guard let val = Double(String(chars[start..<idx])) else {
            idx = start
            return nil
        }
        return CGFloat(val)
    }
}
=======
//
//  SVGTrackGeometry.swift
//  f1
//
//  Parses real F1 circuit centerline points directly from the SVG assets in APEXGP/Resources/Circuits/.
//

import CoreGraphics
import Foundation

enum SVGTrackGeometry {

    /// Loads and samples the first `<path d="...">` from the named `.svg` resource into a closed loop
    /// of `(x, y)` points in normalized SVG space (centered around `(0.5, 0.5)` with aspect ratio preserved).
    static func points(for svgFileName: String) -> [CGPoint] {
        guard let url = svgURL(for: svgFileName),
              let svgString = try? String(contentsOf: url, encoding: .utf8) else {
            return fallbackCircle()
        }
        return points(fromSVGString: svgString)
    }

    static func points(fromSVGString svgString: String) -> [CGPoint] {
        guard let pathData = extractFirstPathD(from: svgString) else {
            return fallbackCircle()
        }

        let rawPoints = parsePath(pathData)
        let deduped = deduplicate(rawPoints, minDistance: 0.25)
        guard deduped.count >= 8 else { return fallbackCircle() }

        let canvasSize = extractCanvasSize(from: svgString)
        let halfW = canvasSize.width * 0.5
        let halfH = canvasSize.height * 0.5
        let scale = max(canvasSize.width, canvasSize.height, 1.0)

        // Preserve exact 1:1 SVG aspect ratio around (0.5, 0.5)
        let normalized = deduped.map { pt in
            CGPoint(
                x: 0.5 + (pt.x - halfW) / scale,
                y: 0.5 + (pt.y - halfH) / scale
            )
        }

        return rotatedToMainStraight(normalized)
    }

    private static func svgURL(for fileName: String) -> URL? {
        Bundle.main.url(forResource: fileName, withExtension: "svg")
            ?? Bundle.main.url(forResource: fileName, withExtension: "svg", subdirectory: "Circuits")
    }

    private static func extractCanvasSize(from svg: String) -> CGSize {
        let w = extractNumberAttribute("width", from: svg) ?? 500
        let h = extractNumberAttribute("height", from: svg) ?? 500
        return CGSize(width: w, height: h)
    }

    private static func extractNumberAttribute(_ attr: String, from svg: String) -> CGFloat? {
        let pattern = #"\b"# + attr + #"=["']([0-9.]+)["']"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: svg, range: NSRange(svg.startIndex..., in: svg)),
              let range = Range(match.range(at: 1), in: svg),
              let val = Double(svg[range]) else {
            return nil
        }
        return CGFloat(val)
    }

    private static func extractFirstPathD(from svg: String) -> String? {
        let pattern = #"<path[^>]*\bd\s*=\s*"([^"]+)""#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]),
              let match = regex.firstMatch(in: svg, range: NSRange(svg.startIndex..., in: svg)),
              let range = Range(match.range(at: 1), in: svg) else {
            return nil
        }
        return String(svg[range])
    }

    // MARK: - Full-Spec SVG Path `d` Parser

    private static func parsePath(_ d: String) -> [CGPoint] {
        let scanner = PathScanner(d)
        var points: [CGPoint] = []
        var current = CGPoint.zero
        var subpathStart = CGPoint.zero
        var lastCubicControl: CGPoint?
        var lastQuadControl: CGPoint?
        var command: Character?

        while !scanner.isAtEnd {
            scanner.skipSeparators()
            if scanner.isAtEnd { break }

            if let nextCmd = scanner.peekCommand() {
                command = nextCmd
                scanner.advance()
            } else if command == nil {
                break
            }

            guard let cmd = command else { break }

            switch cmd {
            case "M", "m":
                guard let x = scanner.readNumber(), let y = scanner.readNumber() else { return points }
                let target = cmd == "m" ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                current = target
                subpathStart = target
                points.append(current)
                // Subsequent coordinate pairs after M/m are treated as implicit L/l per SVG spec
                command = (cmd == "M") ? "L" : "l"
                lastCubicControl = nil
                lastQuadControl = nil

            case "L", "l":
                guard let x = scanner.readNumber(), let y = scanner.readNumber() else { return points }
                let target = cmd == "l" ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                appendLine(from: current, to: target, into: &points)
                current = target
                lastCubicControl = nil
                lastQuadControl = nil

            case "H", "h":
                guard let x = scanner.readNumber() else { return points }
                let target = CGPoint(x: cmd == "h" ? current.x + x : x, y: current.y)
                appendLine(from: current, to: target, into: &points)
                current = target
                lastCubicControl = nil
                lastQuadControl = nil

            case "V", "v":
                guard let y = scanner.readNumber() else { return points }
                let target = CGPoint(x: current.x, y: cmd == "v" ? current.y + y : y)
                appendLine(from: current, to: target, into: &points)
                current = target
                lastCubicControl = nil
                lastQuadControl = nil

            case "C", "c":
                guard let x1 = scanner.readNumber(), let y1 = scanner.readNumber(),
                      let x2 = scanner.readNumber(), let y2 = scanner.readNumber(),
                      let x = scanner.readNumber(), let y = scanner.readNumber() else { return points }
                let rel = (cmd == "c")
                let c1 = rel ? CGPoint(x: current.x + x1, y: current.y + y1) : CGPoint(x: x1, y: y1)
                let c2 = rel ? CGPoint(x: current.x + x2, y: current.y + y2) : CGPoint(x: x2, y: y2)
                let end = rel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                appendCubic(p0: current, c1: c1, c2: c2, p3: end, into: &points)
                lastCubicControl = c2
                lastQuadControl = nil
                current = end

            case "S", "s":
                guard let x2 = scanner.readNumber(), let y2 = scanner.readNumber(),
                      let x = scanner.readNumber(), let y = scanner.readNumber() else { return points }
                let rel = (cmd == "s")
                let c1: CGPoint = {
                    if let prev = lastCubicControl {
                        return CGPoint(x: 2 * current.x - prev.x, y: 2 * current.y - prev.y)
                    }
                    return current
                }()
                let c2 = rel ? CGPoint(x: current.x + x2, y: current.y + y2) : CGPoint(x: x2, y: y2)
                let end = rel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                appendCubic(p0: current, c1: c1, c2: c2, p3: end, into: &points)
                lastCubicControl = c2
                lastQuadControl = nil
                current = end

            case "Q", "q":
                guard let x1 = scanner.readNumber(), let y1 = scanner.readNumber(),
                      let x = scanner.readNumber(), let y = scanner.readNumber() else { return points }
                let rel = (cmd == "q")
                let c1 = rel ? CGPoint(x: current.x + x1, y: current.y + y1) : CGPoint(x: x1, y: y1)
                let end = rel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                appendQuad(p0: current, c1: c1, p2: end, into: &points)
                lastQuadControl = c1
                lastCubicControl = nil
                current = end

            case "T", "t":
                guard let x = scanner.readNumber(), let y = scanner.readNumber() else { return points }
                let rel = (cmd == "t")
                let c1: CGPoint = {
                    if let prev = lastQuadControl {
                        return CGPoint(x: 2 * current.x - prev.x, y: 2 * current.y - prev.y)
                    }
                    return current
                }()
                let end = rel ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                appendQuad(p0: current, c1: c1, p2: end, into: &points)
                lastQuadControl = c1
                lastCubicControl = nil
                current = end

            case "A", "a":
                guard let rx = scanner.readNumber(), let ry = scanner.readNumber(),
                      let rot = scanner.readNumber(),
                      let largeArc = scanner.readFlag(), let sweep = scanner.readFlag(),
                      let x = scanner.readNumber(), let y = scanner.readNumber() else { return points }
                let end = (cmd == "a") ? CGPoint(x: current.x + x, y: current.y + y) : CGPoint(x: x, y: y)
                appendArc(from: current, rx: abs(rx), ry: abs(ry), xAxisRotationDeg: rot, largeArc: largeArc, sweep: sweep, to: end, into: &points)
                current = end
                lastCubicControl = nil
                lastQuadControl = nil

            case "Z", "z":
                appendLine(from: current, to: subpathStart, into: &points)
                current = subpathStart
                lastCubicControl = nil
                lastQuadControl = nil

            default:
                return points
            }
        }

        return points
    }

    private static func appendLine(from a: CGPoint, to b: CGPoint, into points: inout [CGPoint]) {
        let dist = hypot(b.x - a.x, b.y - a.y)
        guard dist > 0.25 else { return }
        let steps = max(1, Int(ceil(dist / 6.0)))
        for k in 1...steps {
            let t = CGFloat(k) / CGFloat(steps)
            points.append(CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
        }
    }

    private static func appendCubic(p0: CGPoint, c1: CGPoint, c2: CGPoint, p3: CGPoint, into points: inout [CGPoint]) {
        let chord = hypot(p3.x - p0.x, p3.y - p0.y)
        let poly = hypot(c1.x - p0.x, c1.y - p0.y) + hypot(c2.x - c1.x, c2.y - c1.y) + hypot(p3.x - c2.x, p3.y - c2.y)
        let approxLen = 0.5 * (chord + poly)
        let steps = min(32, max(6, Int(ceil(approxLen / 4.5))))

        for k in 1...steps {
            let t = CGFloat(k) / CGFloat(steps)
            let mt = 1.0 - t
            let mt2 = mt * mt
            let t2 = t * t
            let x = mt2 * mt * p0.x + 3 * mt2 * t * c1.x + 3 * mt * t2 * c2.x + t2 * t * p3.x
            let y = mt2 * mt * p0.y + 3 * mt2 * t * c1.y + 3 * mt * t2 * c2.y + t2 * t * p3.y
            points.append(CGPoint(x: x, y: y))
        }
    }

    private static func appendQuad(p0: CGPoint, c1: CGPoint, p2: CGPoint, into points: inout [CGPoint]) {
        let approxLen = hypot(c1.x - p0.x, c1.y - p0.y) + hypot(p2.x - c1.x, p2.y - c1.y)
        let steps = min(24, max(5, Int(ceil(approxLen / 4.5))))

        for k in 1...steps {
            let t = CGFloat(k) / CGFloat(steps)
            let mt = 1.0 - t
            let x = mt * mt * p0.x + 2 * mt * t * c1.x + t * t * p2.x
            let y = mt * mt * p0.y + 2 * mt * t * c1.y + t * t * p2.y
            points.append(CGPoint(x: x, y: y))
        }
    }

    /// W3C SVG F.6.5/F.6.6 endpoint-to-center elliptical arc parameterization.
    private static func appendArc(
        from p0: CGPoint,
        rx initialRx: CGFloat,
        ry initialRy: CGFloat,
        xAxisRotationDeg: Double,
        largeArc: Bool,
        sweep: Bool,
        to p1: CGPoint,
        into points: inout [CGPoint]
    ) {
        if hypot(p1.x - p0.x, p1.y - p0.y) < 1e-4 { return }
        if initialRx < 1e-5 || initialRy < 1e-5 {
            appendLine(from: p0, to: p1, into: &points)
            return
        }

        var rx = Double(initialRx)
        var ry = Double(initialRy)
        let phi = xAxisRotationDeg * .pi / 180.0
        let cphi = cos(phi)
        let sphi = sin(phi)

        let dx2 = Double(p0.x - p1.x) * 0.5
        let dy2 = Double(p0.y - p1.y) * 0.5
        let x1p = cphi * dx2 + sphi * dy2
        let y1p = -sphi * dx2 + cphi * dy2

        let lambda = (x1p * x1p) / (rx * rx) + (y1p * y1p) / (ry * ry)
        if lambda > 1.0 {
            let s = sqrt(lambda)
            rx *= s
            ry *= s
        }

        let rx2 = rx * rx
        let ry2 = ry * ry
        let x1p2 = x1p * x1p
        let y1p2 = y1p * y1p

        let denom = rx2 * y1p2 + ry2 * x1p2
        let numer = max(0.0, rx2 * ry2 - rx2 * y1p2 - ry2 * x1p2)
        var factor = denom > 1e-12 ? sqrt(numer / denom) : 0.0
        if largeArc == sweep { factor = -factor }

        let cxp = factor * (rx * y1p) / ry
        let cyp = factor * -(ry * x1p) / rx

        let cx = cphi * cxp - sphi * cyp + Double(p0.x + p1.x) * 0.5
        let cy = sphi * cxp + cphi * cyp + Double(p0.y + p1.y) * 0.5

        func vecAngle(_ ux: Double, _ uy: Double, _ vx: Double, _ vy: Double) -> Double {
            let dot = ux * vx + uy * vy
            let mag = hypot(ux, uy) * hypot(vx, vy)
            let clamped = max(-1.0, min(1.0, dot / max(mag, 1e-12)))
            let ang = acos(clamped)
            return (ux * vy - uy * vx) < 0 ? -ang : ang
        }

        let vx0 = (x1p - cxp) / rx
        let vy0 = (y1p - cyp) / ry
        let vx1 = (-x1p - cxp) / rx
        let vy1 = (-y1p - cyp) / ry

        let theta1 = vecAngle(1, 0, vx0, vy0)
        var dTheta = vecAngle(vx0, vy0, vx1, vy1)
        if !sweep && dTheta > 0 { dTheta -= 2 * .pi }
        if sweep && dTheta < 0 { dTheta += 2 * .pi }

        let approxArcLen = abs(dTheta) * max(rx, ry)
        let steps = min(36, max(4, Int(ceil(max(abs(dTheta) / (.pi / 16.0), approxArcLen / 5.0)))))
        for k in 1...steps {
            let th = theta1 + dTheta * (Double(k) / Double(steps))
            let pxp = rx * cos(th)
            let pyp = ry * sin(th)
            let x = cphi * pxp - sphi * pyp + cx
            let y = sphi * pxp + cphi * pyp + cy
            points.append(CGPoint(x: x, y: y))
        }
    }

    // MARK: - Loop Cleanup & Straight Alignment

    private static func deduplicate(_ pts: [CGPoint], minDistance: CGFloat) -> [CGPoint] {
        var result: [CGPoint] = []
        result.reserveCapacity(pts.count)
        for p in pts {
            if let last = result.last {
                if hypot(p.x - last.x, p.y - last.y) >= minDistance {
                    result.append(p)
                }
            } else {
                result.append(p)
            }
        }
        if result.count > 2,
           let first = result.first,
           let last = result.last,
           hypot(first.x - last.x, first.y - last.y) < minDistance {
            result.removeLast()
        }
        return result
    }

    /// Rotates the closed loop so index `0` (start/finish & pit lane) lies on the longest straight section.
    private static func rotatedToMainStraight(_ pts: [CGPoint]) -> [CGPoint] {
        let n = pts.count
        guard n > 12 else { return pts }

        let window = max(4, min(14, n / 24))
        var bestIdx = 0
        var bestScore = -CGFloat.infinity

        for i in 0..<n {
            var spanLen: CGFloat = 0
            var totalTurn: CGFloat = 0
            for off in -window..<window {
                let a = pts[(i + off + n) % n]
                let b = pts[(i + off + 1 + n) % n]
                let c = pts[(i + off + 2 + n) % n]
                let v1 = CGPoint(x: b.x - a.x, y: b.y - a.y)
                let v2 = CGPoint(x: c.x - b.x, y: c.y - b.y)
                let l1 = hypot(v1.x, v1.y)
                let l2 = hypot(v2.x, v2.y)
                spanLen += l1
                if l1 > 1e-6 && l2 > 1e-6 {
                    let dot = max(-1.0, min(1.0, (v1.x * v2.x + v1.y * v2.y) / (l1 * l2)))
                    totalTurn += acos(dot)
                }
            }
            // Prefer straightest, longest span
            let score = spanLen / (totalTurn + 0.05)
            if score > bestScore {
                bestScore = score
                bestIdx = i
            }
        }

        guard bestIdx != 0 else { return pts }
        return Array(pts[bestIdx...] + pts[..<bestIdx])
    }

    private static func fallbackCircle() -> [CGPoint] {
        (0..<64).map { i in
            let a = Double(i) / 64.0 * 2.0 * .pi
            return CGPoint(x: 0.5 + 0.35 * cos(a), y: 0.5 + 0.35 * sin(a))
        }
    }
}

// MARK: - Lightweight SVG Path Tokenizer

private final class PathScanner {
    private let chars: [Character]
    private var idx = 0

    init(_ string: String) {
        self.chars = Array(string)
    }

    var isAtEnd: Bool { idx >= chars.count }

    func advance() {
        if idx < chars.count { idx += 1 }
    }

    func skipSeparators() {
        while idx < chars.count && (chars[idx].isWhitespace || chars[idx] == ",") {
            idx += 1
        }
    }

    func peekCommand() -> Character? {
        guard idx < chars.count else { return nil }
        let c = chars[idx]
        return c.isLetter ? c : nil
    }

    func readFlag() -> Bool? {
        skipSeparators()
        guard idx < chars.count else { return nil }
        let c = chars[idx]
        if c == "0" || c == "1" {
            idx += 1
            return c == "1"
        }
        return nil
    }

    func readNumber() -> CGFloat? {
        skipSeparators()
        guard idx < chars.count else { return nil }

        let start = idx
        if chars[idx] == "+" || chars[idx] == "-" {
            idx += 1
        }

        var hasDigits = false
        while idx < chars.count && chars[idx].isNumber {
            hasDigits = true
            idx += 1
        }

        if idx < chars.count && chars[idx] == "." {
            idx += 1
            while idx < chars.count && chars[idx].isNumber {
                hasDigits = true
                idx += 1
            }
        }

        guard hasDigits else {
            idx = start
            return nil
        }

        if idx < chars.count && (chars[idx] == "e" || chars[idx] == "E") {
            let expStart = idx
            idx += 1
            if idx < chars.count && (chars[idx] == "+" || chars[idx] == "-") {
                idx += 1
            }
            var expDigits = false
            while idx < chars.count && chars[idx].isNumber {
                expDigits = true
                idx += 1
            }
            if !expDigits {
                idx = expStart
            }
        }

        guard let val = Double(String(chars[start..<idx])) else {
            idx = start
            return nil
        }
        return CGFloat(val)
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
