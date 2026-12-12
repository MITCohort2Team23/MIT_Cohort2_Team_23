<<<<<<< HEAD
import Foundation
import CoreGraphics

struct CircuitPathData: Sendable {
    let points: [CGPoint]
    let cumulativeLengths: [CGFloat]
    let totalLength: CGFloat

    var isEmpty: Bool { points.count < 2 || totalLength <= 0 }

    func point(at normalizedT: Double) -> CGPoint {
        guard !isEmpty else { return .zero }
        let t = max(0, min(1, normalizedT))
        let target = CGFloat(t) * totalLength
        // Binary search for segment
        var low = 0
        var high = cumulativeLengths.count - 1
        while low < high - 1 {
            let mid = (low + high) / 2
            if cumulativeLengths[mid] <= target {
                low = mid
            } else {
                high = mid
            }
        }
        let l0 = cumulativeLengths[low]
        let l1 = cumulativeLengths[high]
        let segLen = max(l1 - l0, 1e-6)
        let frac = (target - l0) / segLen
        let p0 = points[low]
        let p1 = points[high]
        return CGPoint(
            x: p0.x + (p1.x - p0.x) * frac,
            y: p0.y + (p1.y - p0.y) * frac
        )
    }

    func slice(from tStart: Double, to tEnd: Double, steps: Int = 48) -> [CGPoint] {
        guard !isEmpty, steps > 1 else { return [] }
        let s = max(0, min(1, tStart))
        let e = max(s, min(1, tEnd))
        return (0..<steps).map { i in
            let frac = Double(i) / Double(steps - 1)
            return point(at: s + (e - s) * frac)
        }
    }
}

enum CircuitSectionAnalyzer {
    /// Loads and parses the circuit SVG `<path d="..."/>` into a normalized arc-length-parameterized polyline.
    static func loadCircuitPath(svgFileName: String) -> CircuitPathData {
        let url = Bundle.main.url(forResource: svgFileName, withExtension: "svg")
            ?? Bundle.main.url(forResource: svgFileName, withExtension: "svg", subdirectory: "Circuits")
        guard let url,
              let rawSVG = try? String(contentsOf: url, encoding: .utf8),
              let dString = extractFirstPathD(from: rawSVG) else {
            return CircuitPathData(points: [], cumulativeLengths: [], totalLength: 0)
        }

        let rawPoints = parseSVGPath(dString)
        guard rawPoints.count >= 2 else {
            return CircuitPathData(points: [], cumulativeLengths: [], totalLength: 0)
        }

        // Normalize to [0, 1] preserving aspect ratio
        let minX: CGFloat = rawPoints.map { $0.x }.min() ?? 0
        let maxX: CGFloat = rawPoints.map { $0.x }.max() ?? 1
        let minY: CGFloat = rawPoints.map { $0.y }.min() ?? 0
        let maxY: CGFloat = rawPoints.map { $0.y }.max() ?? 1
        let span = max(maxX - minX, maxY - minY, 1e-6)
        let offsetX = (span - (maxX - minX)) / 2
        let offsetY = (span - (maxY - minY)) / 2

        let normalized = rawPoints.map { pt in
            CGPoint(
                x: (pt.x - minX + offsetX) / span,
                y: (pt.y - minY + offsetY) / span
            )
        }

        var lengths: [CGFloat] = [0]
        var total: CGFloat = 0
        for i in 1..<normalized.count {
            let dx = normalized[i].x - normalized[i - 1].x
            let dy = normalized[i].y - normalized[i - 1].y
            total += hypot(dx, dy)
            lengths.append(total)
        }

        return CircuitPathData(points: normalized, cumulativeLengths: lengths, totalLength: total)
    }

    /// Dynamically segments the circuit into corners and straights using the combined speed profile.
    static func analyzeSections(
        samples: [AlignedTelemetryPoint],
        circuitLengthM: Double,
        circuitPath: CircuitPathData
    ) -> [CircuitSection] {
        guard samples.count >= 20 else { return [] }

        // Average speed profile across both drivers for robust corner/straight detection
        let avgSpeed = samples.map { ($0.speedA + $0.speedB) * 0.5 }
        let maxSpeed = avgSpeed.max() ?? 300
        let minSpeed = avgSpeed.min() ?? 60
        let speedRange = max(maxSpeed - minSpeed, 1)

        // Smooth speed slightly to avoid noise-induced false apexes
        let smoothed = smooth(avgSpeed, radius: 2)

        // 1. Find local speed minima (corner apexes)
        var apexIndices: [Int] = []
        let minSeparation = max(4, samples.count / 28)
        for i in 2..<(smoothed.count - 2) {
            let v = smoothed[i]
            if v <= smoothed[i - 1] && v <= smoothed[i + 1] &&
               v <= smoothed[i - 2] && v <= smoothed[i + 2] {
                // Must be a meaningful dip below local surroundings
                let leftPeak = smoothed[max(0, i - 8)..<i].max() ?? v
                let rightPeak = smoothed[(i + 1)..<min(smoothed.count, i + 9)].max() ?? v
                let drop = min(leftPeak - v, rightPeak - v)
                if drop > speedRange * 0.08 || v < minSpeed + speedRange * 0.45 {
                    if let last = apexIndices.last, i - last < minSeparation {
                        if v < smoothed[last] {
                            apexIndices[apexIndices.count - 1] = i
                        }
                    } else {
                        apexIndices.append(i)
                    }
                }
            }
        }

        var sections: [CircuitSection] = []
        var cornerNumber = 1

        // 2. Build corner sections around each apex
        for apexIdx in apexIndices {
            let apexT = samples[apexIdx].t
            // Expand backwards to braking/entry and forwards to exit
            var startIdx = apexIdx
            while startIdx > 0 && (apexIdx - startIdx) < samples.count / 10 {
                if smoothed[startIdx - 1] < smoothed[startIdx] && (smoothed[startIdx] - smoothed[apexIdx]) > speedRange * 0.12 {
                    break
                }
                startIdx -= 1
            }
            var endIdx = apexIdx
            while endIdx < samples.count - 1 && (endIdx - apexIdx) < samples.count / 10 {
                if smoothed[endIdx + 1] < smoothed[endIdx] && (smoothed[endIdx] - smoothed[apexIdx]) > speedRange * 0.12 {
                    break
                }
                endIdx += 1
            }

            let tStart = max(0, samples[startIdx].t - 0.01)
            let tEnd = min(1, samples[endIdx].t + 0.01)
            guard tEnd - tStart >= 0.025 else { continue }

            let coords = circuitPath.slice(from: tStart, to: tEnd)
            sections.append(CircuitSection(
                id: "turn-\(cornerNumber)",
                name: "Turn \(cornerNumber)",
                kind: .corner,
                tStart: tStart,
                tEnd: tEnd,
                apexT: apexT,
                coordinates: coords
            ))
            cornerNumber += 1
        }

        // 3. Identify major straights between corners (or at start/end of lap)
        let sortedCorners = sections.sorted { $0.tStart < $1.tStart }
        var straightCount = 1
        var cursor = 0.0
        for corner in sortedCorners {
            if corner.tStart - cursor >= 0.08 {
                let sT = cursor
                let eT = corner.tStart
                let midIdx = min(samples.count - 1, max(0, Int(((sT + eT) * 0.5) * Double(samples.count - 1))))
                if avgSpeed[midIdx] > minSpeed + speedRange * 0.65 {
                    let name = straightCount == 1 && sT < 0.15 ? "Main Straight" : "Straight \(straightCount)"
                    sections.append(CircuitSection(
                        id: "straight-\(straightCount)",
                        name: name,
                        kind: .straight,
                        tStart: sT,
                        tEnd: eT,
                        apexT: nil,
                        coordinates: circuitPath.slice(from: sT, to: eT)
                    ))
                    straightCount += 1
                }
            }
            cursor = max(cursor, corner.tEnd)
        }
        if 1.0 - cursor >= 0.08 {
            let sT = cursor
            let eT = 1.0
            let midIdx = min(samples.count - 1, max(0, Int(((sT + eT) * 0.5) * Double(samples.count - 1))))
            if avgSpeed[midIdx] > minSpeed + speedRange * 0.65 {
                let name = "Main Straight"
                sections.append(CircuitSection(
                    id: "straight-final",
                    name: name,
                    kind: .straight,
                    tStart: sT,
                    tEnd: eT,
                    apexT: nil,
                    coordinates: circuitPath.slice(from: sT, to: eT)
                ))
            }
        }

        return sections.sorted { $0.tStart < $1.tStart }
    }

    // MARK: - Helpers

    private static func smooth(_ values: [Double], radius: Int) -> [Double] {
        guard values.count > radius * 2 else { return values }
        return values.indices.map { i in
            let lo = max(0, i - radius)
            let hi = min(values.count - 1, i + radius)
            let slice = values[lo...hi]
            return slice.reduce(0, +) / Double(slice.count)
        }
    }

    private static func extractFirstPathD(from svg: String) -> String? {
        guard let range = svg.range(of: #"d="([^"]+)""#, options: .regularExpression) else { return nil }
        let match = String(svg[range])
        return match.dropFirst(3).dropLast(1).description
    }

    private static func parseSVGPath(_ d: String) -> [CGPoint] {
        var points: [CGPoint] = []
        var current = CGPoint.zero
        var startPoint = CGPoint.zero
        var lastControl: CGPoint?

        let tokens = tokenizeSVGPath(d)
        var idx = 0
        var cmd: Character = "M"

        func nextDouble() -> Double? {
            guard idx < tokens.count, let v = Double(tokens[idx]) else { return nil }
            idx += 1
            return v
        }

        while idx < tokens.count {
            let tok = tokens[idx]
            if tok.count == 1, let ch = tok.first, ch.isLetter {
                cmd = ch
                idx += 1
                if cmd == "Z" || cmd == "z" {
                    current = startPoint
                    points.append(current)
                    lastControl = nil
                    continue
                }
            }

            switch cmd {
            case "M":
                guard let x = nextDouble(), let y = nextDouble() else { break }
                current = CGPoint(x: x, y: y)
                startPoint = current
                points.append(current)
                cmd = "L"
                lastControl = nil
            case "m":
                guard let dx = nextDouble(), let dy = nextDouble() else { break }
                current = CGPoint(x: current.x + dx, y: current.y + dy)
                startPoint = current
                points.append(current)
                cmd = "l"
                lastControl = nil
            case "L":
                guard let x = nextDouble(), let y = nextDouble() else { break }
                current = CGPoint(x: x, y: y)
                points.append(current)
                lastControl = nil
            case "l":
                guard let dx = nextDouble(), let dy = nextDouble() else { break }
                current = CGPoint(x: current.x + dx, y: current.y + dy)
                points.append(current)
                lastControl = nil
            case "H":
                guard let x = nextDouble() else { break }
                current = CGPoint(x: x, y: current.y)
                points.append(current)
                lastControl = nil
            case "h":
                guard let dx = nextDouble() else { break }
                current = CGPoint(x: current.x + dx, y: current.y)
                points.append(current)
                lastControl = nil
            case "V":
                guard let y = nextDouble() else { break }
                current = CGPoint(x: current.x, y: y)
                points.append(current)
                lastControl = nil
            case "v":
                guard let dy = nextDouble() else { break }
                current = CGPoint(x: current.x, y: current.y + dy)
                points.append(current)
                lastControl = nil
            case "C":
                guard let x1 = nextDouble(), let y1 = nextDouble(),
                      let x2 = nextDouble(), let y2 = nextDouble(),
                      let x = nextDouble(), let y = nextDouble() else { break }
                let p1 = CGPoint(x: x1, y: y1)
                let p2 = CGPoint(x: x2, y: y2)
                let p3 = CGPoint(x: x, y: y)
                appendCubicBezier(from: current, c1: p1, c2: p2, to: p3, into: &points)
                lastControl = p2
                current = p3
            case "c":
                guard let dx1 = nextDouble(), let dy1 = nextDouble(),
                      let dx2 = nextDouble(), let dy2 = nextDouble(),
                      let dx = nextDouble(), let dy = nextDouble() else { break }
                let p1 = CGPoint(x: current.x + dx1, y: current.y + dy1)
                let p2 = CGPoint(x: current.x + dx2, y: current.y + dy2)
                let p3 = CGPoint(x: current.x + dx, y: current.y + dy)
                appendCubicBezier(from: current, c1: p1, c2: p2, to: p3, into: &points)
                lastControl = p2
                current = p3
            case "S":
                guard let x2 = nextDouble(), let y2 = nextDouble(),
                      let x = nextDouble(), let y = nextDouble() else { break }
                let p1 = reflectedControl(lastControl, around: current)
                let p2 = CGPoint(x: x2, y: y2)
                let p3 = CGPoint(x: x, y: y)
                appendCubicBezier(from: current, c1: p1, c2: p2, to: p3, into: &points)
                lastControl = p2
                current = p3
            case "s":
                guard let dx2 = nextDouble(), let dy2 = nextDouble(),
                      let dx = nextDouble(), let dy = nextDouble() else { break }
                let p1 = reflectedControl(lastControl, around: current)
                let p2 = CGPoint(x: current.x + dx2, y: current.y + dy2)
                let p3 = CGPoint(x: current.x + dx, y: current.y + dy)
                appendCubicBezier(from: current, c1: p1, c2: p2, to: p3, into: &points)
                lastControl = p2
                current = p3
            case "Q":
                guard let x1 = nextDouble(), let y1 = nextDouble(),
                      let x = nextDouble(), let y = nextDouble() else { break }
                let p1 = CGPoint(x: x1, y: y1)
                let p2 = CGPoint(x: x, y: y)
                appendQuadBezier(from: current, c: p1, to: p2, into: &points)
                lastControl = p1
                current = p2
            case "q":
                guard let dx1 = nextDouble(), let dy1 = nextDouble(),
                      let dx = nextDouble(), let dy = nextDouble() else { break }
                let p1 = CGPoint(x: current.x + dx1, y: current.y + dy1)
                let p2 = CGPoint(x: current.x + dx, y: current.y + dy)
                appendQuadBezier(from: current, c: p1, to: p2, into: &points)
                lastControl = p1
                current = p2
            case "A", "a":
                // Skip arc parameters and move to endpoint
                guard let _ = nextDouble(), let _ = nextDouble(),
                      let _ = nextDouble(), let _ = nextDouble(),
                      let _ = nextDouble(),
                      let ex = nextDouble(), let ey = nextDouble() else { break }
                current = cmd == "A" ? CGPoint(x: ex, y: ey) : CGPoint(x: current.x + ex, y: current.y + ey)
                points.append(current)
                lastControl = nil
            default:
                idx += 1
            }
        }
        return points
    }

    private static func reflectedControl(_ last: CGPoint?, around current: CGPoint) -> CGPoint {
        guard let last else { return current }
        return CGPoint(x: 2 * current.x - last.x, y: 2 * current.y - last.y)
    }

    private static func appendCubicBezier(from p0: CGPoint, c1: CGPoint, c2: CGPoint, to p3: CGPoint, into points: inout [CGPoint]) {
        let steps = 8
        for i in 1...steps {
            let t = CGFloat(i) / CGFloat(steps)
            let mt = 1 - t
            let x = mt*mt*mt*p0.x + 3*mt*mt*t*c1.x + 3*mt*t*t*c2.x + t*t*t*p3.x
            let y = mt*mt*mt*p0.y + 3*mt*mt*t*c1.y + 3*mt*t*t*c2.y + t*t*t*p3.y
            points.append(CGPoint(x: x, y: y))
        }
    }

    private static func appendQuadBezier(from p0: CGPoint, c: CGPoint, to p2: CGPoint, into points: inout [CGPoint]) {
        let steps = 6
        for i in 1...steps {
            let t = CGFloat(i) / CGFloat(steps)
            let mt = 1 - t
            let x = mt*mt*p0.x + 2*mt*t*c.x + t*t*p2.x
            let y = mt*mt*p0.y + 2*mt*t*c.y + t*t*p2.y
            points.append(CGPoint(x: x, y: y))
        }
    }

    private static func tokenizeSVGPath(_ d: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        for ch in d {
            if ch.isLetter {
                if !current.isEmpty { tokens.append(current); current = "" }
                tokens.append(String(ch))
            } else if ch == "," || ch.isWhitespace {
                if !current.isEmpty { tokens.append(current); current = "" }
            } else if ch == "-" {
                if !current.isEmpty && current.last != "e" && current.last != "E" {
                    tokens.append(current)
                    current = "-"
                } else {
                    current.append(ch)
                }
            } else if ch == "." && current.contains(".") {
                tokens.append(current)
                current = "."
            } else {
                current.append(ch)
            }
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }
}
=======
import Foundation
import CoreGraphics

struct CircuitPathData: Sendable {
    let points: [CGPoint]
    let cumulativeLengths: [CGFloat]
    let totalLength: CGFloat

    var isEmpty: Bool { points.count < 2 || totalLength <= 0 }

    func point(at normalizedT: Double) -> CGPoint {
        guard !isEmpty else { return .zero }
        let t = max(0, min(1, normalizedT))
        let target = CGFloat(t) * totalLength
        // Binary search for segment
        var low = 0
        var high = cumulativeLengths.count - 1
        while low < high - 1 {
            let mid = (low + high) / 2
            if cumulativeLengths[mid] <= target {
                low = mid
            } else {
                high = mid
            }
        }
        let l0 = cumulativeLengths[low]
        let l1 = cumulativeLengths[high]
        let segLen = max(l1 - l0, 1e-6)
        let frac = (target - l0) / segLen
        let p0 = points[low]
        let p1 = points[high]
        return CGPoint(
            x: p0.x + (p1.x - p0.x) * frac,
            y: p0.y + (p1.y - p0.y) * frac
        )
    }

    func slice(from tStart: Double, to tEnd: Double, steps: Int = 48) -> [CGPoint] {
        guard !isEmpty, steps > 1 else { return [] }
        let s = max(0, min(1, tStart))
        let e = max(s, min(1, tEnd))
        return (0..<steps).map { i in
            let frac = Double(i) / Double(steps - 1)
            return point(at: s + (e - s) * frac)
        }
    }
}

enum CircuitSectionAnalyzer {
    /// Loads and parses the circuit SVG `<path d="..."/>` into a normalized arc-length-parameterized polyline.
    static func loadCircuitPath(svgFileName: String) -> CircuitPathData {
        let url = Bundle.main.url(forResource: svgFileName, withExtension: "svg")
            ?? Bundle.main.url(forResource: svgFileName, withExtension: "svg", subdirectory: "Circuits")
        guard let url,
              let rawSVG = try? String(contentsOf: url, encoding: .utf8),
              let dString = extractFirstPathD(from: rawSVG) else {
            return CircuitPathData(points: [], cumulativeLengths: [], totalLength: 0)
        }

        let rawPoints = parseSVGPath(dString)
        guard rawPoints.count >= 2 else {
            return CircuitPathData(points: [], cumulativeLengths: [], totalLength: 0)
        }

        // Normalize to [0, 1] preserving aspect ratio
        let minX: CGFloat = rawPoints.map { $0.x }.min() ?? 0
        let maxX: CGFloat = rawPoints.map { $0.x }.max() ?? 1
        let minY: CGFloat = rawPoints.map { $0.y }.min() ?? 0
        let maxY: CGFloat = rawPoints.map { $0.y }.max() ?? 1
        let span = max(maxX - minX, maxY - minY, 1e-6)
        let offsetX = (span - (maxX - minX)) / 2
        let offsetY = (span - (maxY - minY)) / 2

        let normalized = rawPoints.map { pt in
            CGPoint(
                x: (pt.x - minX + offsetX) / span,
                y: (pt.y - minY + offsetY) / span
            )
        }

        var lengths: [CGFloat] = [0]
        var total: CGFloat = 0
        for i in 1..<normalized.count {
            let dx = normalized[i].x - normalized[i - 1].x
            let dy = normalized[i].y - normalized[i - 1].y
            total += hypot(dx, dy)
            lengths.append(total)
        }

        return CircuitPathData(points: normalized, cumulativeLengths: lengths, totalLength: total)
    }

    /// Dynamically segments the circuit into corners and straights using the combined speed profile.
    static func analyzeSections(
        samples: [AlignedTelemetryPoint],
        circuitLengthM: Double,
        circuitPath: CircuitPathData
    ) -> [CircuitSection] {
        guard samples.count >= 20 else { return [] }

        // Average speed profile across both drivers for robust corner/straight detection
        let avgSpeed = samples.map { ($0.speedA + $0.speedB) * 0.5 }
        let maxSpeed = avgSpeed.max() ?? 300
        let minSpeed = avgSpeed.min() ?? 60
        let speedRange = max(maxSpeed - minSpeed, 1)

        // Smooth speed slightly to avoid noise-induced false apexes
        let smoothed = smooth(avgSpeed, radius: 2)

        // 1. Find local speed minima (corner apexes)
        var apexIndices: [Int] = []
        let minSeparation = max(4, samples.count / 28)
        for i in 2..<(smoothed.count - 2) {
            let v = smoothed[i]
            if v <= smoothed[i - 1] && v <= smoothed[i + 1] &&
               v <= smoothed[i - 2] && v <= smoothed[i + 2] {
                // Must be a meaningful dip below local surroundings
                let leftPeak = smoothed[max(0, i - 8)..<i].max() ?? v
                let rightPeak = smoothed[(i + 1)..<min(smoothed.count, i + 9)].max() ?? v
                let drop = min(leftPeak - v, rightPeak - v)
                if drop > speedRange * 0.08 || v < minSpeed + speedRange * 0.45 {
                    if let last = apexIndices.last, i - last < minSeparation {
                        if v < smoothed[last] {
                            apexIndices[apexIndices.count - 1] = i
                        }
                    } else {
                        apexIndices.append(i)
                    }
                }
            }
        }

        var sections: [CircuitSection] = []
        var cornerNumber = 1

        // 2. Build corner sections around each apex
        for apexIdx in apexIndices {
            let apexT = samples[apexIdx].t
            // Expand backwards to braking/entry and forwards to exit
            var startIdx = apexIdx
            while startIdx > 0 && (apexIdx - startIdx) < samples.count / 10 {
                if smoothed[startIdx - 1] < smoothed[startIdx] && (smoothed[startIdx] - smoothed[apexIdx]) > speedRange * 0.12 {
                    break
                }
                startIdx -= 1
            }
            var endIdx = apexIdx
            while endIdx < samples.count - 1 && (endIdx - apexIdx) < samples.count / 10 {
                if smoothed[endIdx + 1] < smoothed[endIdx] && (smoothed[endIdx] - smoothed[apexIdx]) > speedRange * 0.12 {
                    break
                }
                endIdx += 1
            }

            let tStart = max(0, samples[startIdx].t - 0.01)
            let tEnd = min(1, samples[endIdx].t + 0.01)
            guard tEnd - tStart >= 0.025 else { continue }

            let coords = circuitPath.slice(from: tStart, to: tEnd)
            sections.append(CircuitSection(
                id: "turn-\(cornerNumber)",
                name: "Turn \(cornerNumber)",
                kind: .corner,
                tStart: tStart,
                tEnd: tEnd,
                apexT: apexT,
                coordinates: coords
            ))
            cornerNumber += 1
        }

        // 3. Identify major straights between corners (or at start/end of lap)
        let sortedCorners = sections.sorted { $0.tStart < $1.tStart }
        var straightCount = 1
        var cursor = 0.0
        for corner in sortedCorners {
            if corner.tStart - cursor >= 0.08 {
                let sT = cursor
                let eT = corner.tStart
                let midIdx = min(samples.count - 1, max(0, Int(((sT + eT) * 0.5) * Double(samples.count - 1))))
                if avgSpeed[midIdx] > minSpeed + speedRange * 0.65 {
                    let name = straightCount == 1 && sT < 0.15 ? "Main Straight" : "Straight \(straightCount)"
                    sections.append(CircuitSection(
                        id: "straight-\(straightCount)",
                        name: name,
                        kind: .straight,
                        tStart: sT,
                        tEnd: eT,
                        apexT: nil,
                        coordinates: circuitPath.slice(from: sT, to: eT)
                    ))
                    straightCount += 1
                }
            }
            cursor = max(cursor, corner.tEnd)
        }
        if 1.0 - cursor >= 0.08 {
            let sT = cursor
            let eT = 1.0
            let midIdx = min(samples.count - 1, max(0, Int(((sT + eT) * 0.5) * Double(samples.count - 1))))
            if avgSpeed[midIdx] > minSpeed + speedRange * 0.65 {
                let name = "Main Straight"
                sections.append(CircuitSection(
                    id: "straight-final",
                    name: name,
                    kind: .straight,
                    tStart: sT,
                    tEnd: eT,
                    apexT: nil,
                    coordinates: circuitPath.slice(from: sT, to: eT)
                ))
            }
        }

        return sections.sorted { $0.tStart < $1.tStart }
    }

    // MARK: - Helpers

    private static func smooth(_ values: [Double], radius: Int) -> [Double] {
        guard values.count > radius * 2 else { return values }
        return values.indices.map { i in
            let lo = max(0, i - radius)
            let hi = min(values.count - 1, i + radius)
            let slice = values[lo...hi]
            return slice.reduce(0, +) / Double(slice.count)
        }
    }

    private static func extractFirstPathD(from svg: String) -> String? {
        guard let range = svg.range(of: #"d="([^"]+)""#, options: .regularExpression) else { return nil }
        let match = String(svg[range])
        return match.dropFirst(3).dropLast(1).description
    }

    private static func parseSVGPath(_ d: String) -> [CGPoint] {
        var points: [CGPoint] = []
        var current = CGPoint.zero
        var startPoint = CGPoint.zero
        var lastControl: CGPoint?

        let tokens = tokenizeSVGPath(d)
        var idx = 0
        var cmd: Character = "M"

        func nextDouble() -> Double? {
            guard idx < tokens.count, let v = Double(tokens[idx]) else { return nil }
            idx += 1
            return v
        }

        while idx < tokens.count {
            let tok = tokens[idx]
            if tok.count == 1, let ch = tok.first, ch.isLetter {
                cmd = ch
                idx += 1
                if cmd == "Z" || cmd == "z" {
                    current = startPoint
                    points.append(current)
                    lastControl = nil
                    continue
                }
            }

            switch cmd {
            case "M":
                guard let x = nextDouble(), let y = nextDouble() else { break }
                current = CGPoint(x: x, y: y)
                startPoint = current
                points.append(current)
                cmd = "L"
                lastControl = nil
            case "m":
                guard let dx = nextDouble(), let dy = nextDouble() else { break }
                current = CGPoint(x: current.x + dx, y: current.y + dy)
                startPoint = current
                points.append(current)
                cmd = "l"
                lastControl = nil
            case "L":
                guard let x = nextDouble(), let y = nextDouble() else { break }
                current = CGPoint(x: x, y: y)
                points.append(current)
                lastControl = nil
            case "l":
                guard let dx = nextDouble(), let dy = nextDouble() else { break }
                current = CGPoint(x: current.x + dx, y: current.y + dy)
                points.append(current)
                lastControl = nil
            case "H":
                guard let x = nextDouble() else { break }
                current = CGPoint(x: x, y: current.y)
                points.append(current)
                lastControl = nil
            case "h":
                guard let dx = nextDouble() else { break }
                current = CGPoint(x: current.x + dx, y: current.y)
                points.append(current)
                lastControl = nil
            case "V":
                guard let y = nextDouble() else { break }
                current = CGPoint(x: current.x, y: y)
                points.append(current)
                lastControl = nil
            case "v":
                guard let dy = nextDouble() else { break }
                current = CGPoint(x: current.x, y: current.y + dy)
                points.append(current)
                lastControl = nil
            case "C":
                guard let x1 = nextDouble(), let y1 = nextDouble(),
                      let x2 = nextDouble(), let y2 = nextDouble(),
                      let x = nextDouble(), let y = nextDouble() else { break }
                let p1 = CGPoint(x: x1, y: y1)
                let p2 = CGPoint(x: x2, y: y2)
                let p3 = CGPoint(x: x, y: y)
                appendCubicBezier(from: current, c1: p1, c2: p2, to: p3, into: &points)
                lastControl = p2
                current = p3
            case "c":
                guard let dx1 = nextDouble(), let dy1 = nextDouble(),
                      let dx2 = nextDouble(), let dy2 = nextDouble(),
                      let dx = nextDouble(), let dy = nextDouble() else { break }
                let p1 = CGPoint(x: current.x + dx1, y: current.y + dy1)
                let p2 = CGPoint(x: current.x + dx2, y: current.y + dy2)
                let p3 = CGPoint(x: current.x + dx, y: current.y + dy)
                appendCubicBezier(from: current, c1: p1, c2: p2, to: p3, into: &points)
                lastControl = p2
                current = p3
            case "S":
                guard let x2 = nextDouble(), let y2 = nextDouble(),
                      let x = nextDouble(), let y = nextDouble() else { break }
                let p1 = reflectedControl(lastControl, around: current)
                let p2 = CGPoint(x: x2, y: y2)
                let p3 = CGPoint(x: x, y: y)
                appendCubicBezier(from: current, c1: p1, c2: p2, to: p3, into: &points)
                lastControl = p2
                current = p3
            case "s":
                guard let dx2 = nextDouble(), let dy2 = nextDouble(),
                      let dx = nextDouble(), let dy = nextDouble() else { break }
                let p1 = reflectedControl(lastControl, around: current)
                let p2 = CGPoint(x: current.x + dx2, y: current.y + dy2)
                let p3 = CGPoint(x: current.x + dx, y: current.y + dy)
                appendCubicBezier(from: current, c1: p1, c2: p2, to: p3, into: &points)
                lastControl = p2
                current = p3
            case "Q":
                guard let x1 = nextDouble(), let y1 = nextDouble(),
                      let x = nextDouble(), let y = nextDouble() else { break }
                let p1 = CGPoint(x: x1, y: y1)
                let p2 = CGPoint(x: x, y: y)
                appendQuadBezier(from: current, c: p1, to: p2, into: &points)
                lastControl = p1
                current = p2
            case "q":
                guard let dx1 = nextDouble(), let dy1 = nextDouble(),
                      let dx = nextDouble(), let dy = nextDouble() else { break }
                let p1 = CGPoint(x: current.x + dx1, y: current.y + dy1)
                let p2 = CGPoint(x: current.x + dx, y: current.y + dy)
                appendQuadBezier(from: current, c: p1, to: p2, into: &points)
                lastControl = p1
                current = p2
            case "A", "a":
                // Skip arc parameters and move to endpoint
                guard let _ = nextDouble(), let _ = nextDouble(),
                      let _ = nextDouble(), let _ = nextDouble(),
                      let _ = nextDouble(),
                      let ex = nextDouble(), let ey = nextDouble() else { break }
                current = cmd == "A" ? CGPoint(x: ex, y: ey) : CGPoint(x: current.x + ex, y: current.y + ey)
                points.append(current)
                lastControl = nil
            default:
                idx += 1
            }
        }
        return points
    }

    private static func reflectedControl(_ last: CGPoint?, around current: CGPoint) -> CGPoint {
        guard let last else { return current }
        return CGPoint(x: 2 * current.x - last.x, y: 2 * current.y - last.y)
    }

    private static func appendCubicBezier(from p0: CGPoint, c1: CGPoint, c2: CGPoint, to p3: CGPoint, into points: inout [CGPoint]) {
        let steps = 8
        for i in 1...steps {
            let t = CGFloat(i) / CGFloat(steps)
            let mt = 1 - t
            let x = mt*mt*mt*p0.x + 3*mt*mt*t*c1.x + 3*mt*t*t*c2.x + t*t*t*p3.x
            let y = mt*mt*mt*p0.y + 3*mt*mt*t*c1.y + 3*mt*t*t*c2.y + t*t*t*p3.y
            points.append(CGPoint(x: x, y: y))
        }
    }

    private static func appendQuadBezier(from p0: CGPoint, c: CGPoint, to p2: CGPoint, into points: inout [CGPoint]) {
        let steps = 6
        for i in 1...steps {
            let t = CGFloat(i) / CGFloat(steps)
            let mt = 1 - t
            let x = mt*mt*p0.x + 2*mt*t*c.x + t*t*p2.x
            let y = mt*mt*p0.y + 2*mt*t*c.y + t*t*p2.y
            points.append(CGPoint(x: x, y: y))
        }
    }

    private static func tokenizeSVGPath(_ d: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        for ch in d {
            if ch.isLetter {
                if !current.isEmpty { tokens.append(current); current = "" }
                tokens.append(String(ch))
            } else if ch == "," || ch.isWhitespace {
                if !current.isEmpty { tokens.append(current); current = "" }
            } else if ch == "-" {
                if !current.isEmpty && current.last != "e" && current.last != "E" {
                    tokens.append(current)
                    current = "-"
                } else {
                    current.append(ch)
                }
            } else if ch == "." && current.contains(".") {
                tokens.append(current)
                current = "."
            } else {
                current.append(ch)
            }
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
