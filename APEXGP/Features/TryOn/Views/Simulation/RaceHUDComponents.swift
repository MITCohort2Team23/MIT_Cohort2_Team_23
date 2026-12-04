//
//  RaceHUDComponents.swift
//  f1
//
//  Motorsport HUD panels, realistic tyre compound badges, telemetry gauges,
//  circuit minimap, start gantry lights, pit-stop overlay, and loading/error states.
//

import SwiftUI

// MARK: - HUD Panel Style

struct HUDPanelModifier: ViewModifier {
    var cornerRadius: CGFloat = 14
    var stroke: Color = .white.opacity(0.10)

    func body(content: Content) -> some View {
        content
            .background {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .fill(F1.hudCard.opacity(0.82))
                    .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
            }
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(stroke, lineWidth: 1)
            )
    }
}

extension View {
    func hudPanel(cornerRadius: CGFloat = 14, stroke: Color = .white.opacity(0.10)) -> some View {
        modifier(HUDPanelModifier(cornerRadius: cornerRadius, stroke: stroke))
    }
}

// MARK: - Country Code Badge (replaces emoji flags in TryOn)

struct CountryCodeBadge: View {
    let code: String

    var body: some View {
        Text(code.uppercased())
            .font(.system(size: 10, weight: .black, design: .monospaced))
            .tracking(0.8)
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(F1.hudCard, in: Capsule())
            .overlay(Capsule().stroke(F1.racingRed.opacity(0.75), lineWidth: 1))
    }
}

// MARK: - Realistic Tyre Compound Badge

struct TyreCompoundBadge: View {
    let compound: TyreCompound
    var size: CGFloat = 28

    var body: some View {
        ZStack {
            // Rubber tire sidewall
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(hex: "2B2D36"),
                            Color(hex: "14151B"),
                            Color(hex: "09090D")
                        ],
                        center: .center,
                        startRadius: size * 0.12,
                        endRadius: size * 0.50
                    )
                )

            // Coloured compound ring
            Circle()
                .stroke(compound.color, lineWidth: max(2.2, size * 0.115))
                .padding(size * 0.12)

            // Inner dark metallic rim
            Circle()
                .fill(Color(hex: "13141B"))
                .padding(size * 0.24)
                .overlay(
                    Circle()
                        .stroke(.white.opacity(0.16), lineWidth: 0.75)
                        .padding(size * 0.24)
                )

            Text(compound.shortCode)
                .font(.system(size: max(8, size * 0.36), weight: .black, design: .rounded))
                .foregroundStyle(compound.color)
        }
        .frame(width: size, height: size)
        .shadow(color: compound.color.opacity(0.28), radius: 4)
    }
}

// MARK: - Race Progress Bar

struct RaceProgressBar: View {
    let fraction: Double
    let pitMarkers: [Double]

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let clamped = min(1.0, max(0.0, fraction))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(.white.opacity(0.14))

                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [F1.racingRed, F1.red],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: max(4, w * clamped))

                ForEach(Array(pitMarkers.enumerated()), id: \.offset) { _, marker in
                    let mx = w * min(0.98, max(0.02, marker))
                    Rectangle()
                        .fill(F1.yellow)
                        .frame(width: 2, height: 8)
                        .offset(x: mx - 1)
                }
            }
        }
        .frame(height: 5)
    }
}

// MARK: - Rev Lights Strip

struct RevLightsStrip: View {
    let speedKmh: Int
    var height: CGFloat = 5

    var body: some View {
        let litCount = max(0, min(15, Int((Double(speedKmh) / 340.0 * 15.0).rounded())))
        HStack(spacing: 3) {
            ForEach(0..<15, id: \.self) { idx in
                let isLit = idx < litCount
                let bulbColor: Color = {
                    if idx < 5 { return F1.green }
                    if idx < 10 { return F1.racingRed }
                    return F1.purple
                }()
                Capsule()
                    .fill(isLit ? bulbColor : .white.opacity(0.10))
                    .frame(height: height)
                    .shadow(color: isLit ? bulbColor.opacity(0.7) : .clear, radius: 3)
            }
        }
    }
}

// MARK: - Speed & Gear Gauge

struct SpeedGauge: View {
    let speedKmh: Int
    var inPitLane: Bool = false
    var size: CGFloat = 96

    private var gearText: String {
        if speedKmh < 5 { return "N" }
        return "\(min(8, speedKmh / 42 + 1))"
    }

    var body: some View {
        let progress = min(1.0, max(0.0, Double(speedKmh) / 340.0))
        let scale = size / 96.0
        let ringWidth = max(4.5, 7.0 * scale)

        ZStack {
            Circle()
                .trim(from: 0, to: 0.75)
                .stroke(.white.opacity(0.10), style: StrokeStyle(lineWidth: ringWidth, lineCap: .round))
                .rotationEffect(.degrees(135))

            Circle()
                .trim(from: 0, to: 0.75 * progress)
                .stroke(
                    LinearGradient(
                        colors: inPitLane ? [F1.yellow, F1.mclaren] : [F1.racingRed, F1.red, F1.yellow],
                        startPoint: .leading,
                        endPoint: .trailing
                    ),
                    style: StrokeStyle(lineWidth: ringWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(135))

            VStack(spacing: 0) {
                Text(gearText)
                    .font(.system(size: max(8.5, 11 * scale), weight: .black, design: .monospaced))
                    .foregroundStyle(inPitLane ? F1.yellow : F1.racingRed)
                    .padding(.horizontal, max(4, 6 * scale))
                    .padding(.vertical, 1)
                    .background(.white.opacity(0.08), in: Capsule())

                Text("\(speedKmh)")
                    .font(.system(size: max(15, 24 * scale), weight: .black, design: .monospaced))
                    .foregroundStyle(.white)
                    .contentTransition(.numericText())

                Text(inPitLane ? "PIT LIMITER" : "KM/H")
                    .font(.system(size: max(6, 7.5 * scale), weight: .black))
                    .tracking(0.6)
                    .foregroundStyle(inPitLane ? F1.yellow : F1.muted)
            }
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Live Track Mini-Map

struct TrackMiniMapMarker {
    let point: CGPoint
    let color: Color
    let isUser: Bool
}

@MainActor
enum TrackMiniMapCache {
    private struct Normalization {
        let minX: Float
        let minZ: Float
        let span: Float
        let offsetX: CGFloat
        let offsetY: CGFloat
        let points: [CGPoint]
    }

    private static var cache: [String: Normalization] = [:]

    private static func normalization(for circuitID: String, spline: TrackSpline) -> Normalization {
        if let existing = cache[circuitID] {
            return existing
        }
        var minX: Float = .greatestFiniteMagnitude
        var maxX: Float = -.greatestFiniteMagnitude
        var minZ: Float = .greatestFiniteMagnitude
        var maxZ: Float = -.greatestFiniteMagnitude

        for s in spline.samples {
            minX = min(minX, s.position.x)
            maxX = max(maxX, s.position.x)
            minZ = min(minZ, s.position.z)
            maxZ = max(maxZ, s.position.z)
        }

        let spanX = max(1, maxX - minX)
        let spanZ = max(1, maxZ - minZ)
        let span = max(spanX, spanZ)
        let offsetX = CGFloat((span - spanX) * 0.5 / span)
        let offsetY = CGFloat((span - spanZ) * 0.5 / span)

        let pts = spline.samples.map { s in
            CGPoint(
                x: offsetX + CGFloat((s.position.x - minX) / span),
                y: offsetY + CGFloat((s.position.z - minZ) / span)
            )
        }
        let norm = Normalization(minX: minX, minZ: minZ, span: span, offsetX: offsetX, offsetY: offsetY, points: pts)
        cache[circuitID] = norm
        return norm
    }

    static func normalizedPoints(for circuitID: String, spline: TrackSpline) -> [CGPoint] {
        normalization(for: circuitID, spline: spline).points
    }

    static func normalizedPoint(at s: Float, circuitID: String, spline: TrackSpline) -> CGPoint {
        let norm = normalization(for: circuitID, spline: spline)
        let pos = spline.sample(at: s).position
        return CGPoint(
            x: norm.offsetX + CGFloat((pos.x - norm.minX) / norm.span),
            y: norm.offsetY + CGFloat((pos.z - norm.minZ) / norm.span)
        )
    }
}

struct TrackMiniMap: View {
    let points: [CGPoint]
    let markers: [TrackMiniMapMarker]
    var size: CGFloat = 94

    var body: some View {
        Canvas { ctx, size in
            guard points.count >= 2 else { return }
            let pad: CGFloat = size.width < 80 ? 8 : 10
            let drawW = max(1, size.width - pad * 2)
            let drawH = max(1, size.height - pad * 2)

            func map(_ p: CGPoint) -> CGPoint {
                CGPoint(x: pad + p.x * drawW, y: pad + p.y * drawH)
            }

            var path = Path()
            path.move(to: map(points[0]))
            for pt in points.dropFirst() {
                path.addLine(to: map(pt))
            }
            path.closeSubpath()

            ctx.stroke(path, with: .color(.black.opacity(0.65)), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            ctx.stroke(path, with: .color(.white.opacity(0.75)), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

            // Draw rivals first, user on top
            for marker in markers where !marker.isUser {
                let p = map(marker.point)
                let rect = CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8)
                ctx.fill(Path(ellipseIn: rect), with: .color(marker.color))
            }

            for marker in markers where marker.isUser {
                let p = map(marker.point)
                let haloRect = CGRect(x: p.x - 6.5, y: p.y - 6.5, width: 13, height: 13)
                ctx.fill(Path(ellipseIn: haloRect), with: .color(marker.color.opacity(0.35)))
                let dotRect = CGRect(x: p.x - 4.5, y: p.y - 4.5, width: 9, height: 9)
                ctx.fill(Path(ellipseIn: dotRect), with: .color(marker.color))
                ctx.stroke(Path(ellipseIn: dotRect), with: .color(.white), lineWidth: 1.5)
            }
        }
        .frame(width: size, height: size)
        .hudPanel(cornerRadius: size < 80 ? 12 : 14)
    }
}

// MARK: - Start Lights Gantry Overlay

struct StartLightsOverlay: View {
    let lit: Int
    let lightsOut: Bool
    var compact: Bool = false

    var body: some View {
        VStack(spacing: compact ? 8 : 12) {
            HStack(spacing: compact ? 7 : 10) {
                ForEach(1...5, id: \.self) { idx in
                    let isRed = !lightsOut && idx <= lit
                    let color: Color = lightsOut ? F1.green : (isRed ? F1.racingRed : .white.opacity(0.12))
                    VStack(spacing: compact ? 4 : 6) {
                        Circle()
                            .fill(.white.opacity(0.06))
                            .frame(width: compact ? 10 : 14, height: compact ? 10 : 14)
                        Circle()
                            .fill(color)
                            .frame(width: compact ? 18 : 24, height: compact ? 18 : 24)
                            .shadow(color: (isRed || lightsOut) ? color.opacity(0.95) : .clear, radius: compact ? 7 : 10)
                    }
                    .padding(.vertical, compact ? 7 : 10)
                    .padding(.horizontal, compact ? 6 : 8)
                    .background(Color.black.opacity(0.82), in: RoundedRectangle(cornerRadius: compact ? 8 : 10))
                    .overlay(RoundedRectangle(cornerRadius: compact ? 8 : 10).stroke(.white.opacity(0.12), lineWidth: 1))
                }
            }

            Text(lightsOut ? "LIGHTS OUT! GO!" : "HOLD ON THE GRID...")
                .font(.system(size: compact ? 13 : 16, weight: .black, design: .monospaced))
                .tracking(1.4)
                .foregroundStyle(lightsOut ? F1.green : .white)
                .padding(.horizontal, compact ? 12 : 16)
                .padding(.vertical, compact ? 5 : 7)
                .background(Color.black.opacity(0.75), in: Capsule())
        }
        .padding(compact ? 11 : 16)
        .hudPanel(cornerRadius: compact ? 16 : 20, stroke: (lightsOut ? F1.green : F1.racingRed).opacity(0.5))
        .allowsHitTesting(false)
    }
}

// MARK: - Pit Stop Overlay

struct PitStopOverlay: View {
    let compound: TyreCompound
    let remaining: Double
    var compact: Bool = false

    var body: some View {
        let progress = max(0, min(1, 1.0 - remaining / 2.6))
        let corners = ["FL", "FR", "RL", "RR"]

        VStack(spacing: compact ? 7 : 10) {
            HStack(spacing: compact ? 8 : 10) {
                TyreCompoundBadge(compound: compound, size: compact ? 26 : 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text("PIT STOP")
                        .font(.system(size: compact ? 9 : 10, weight: .black))
                        .tracking(1.5)
                        .foregroundStyle(F1.yellow)
                    Text("Fitting \(compound.name)s")
                        .font(.system(size: compact ? 12 : 14, weight: .bold))
                        .foregroundStyle(.white)
                }
                Spacer(minLength: compact ? 10 : 16)
                Text(String(format: "%.1fs", remaining))
                    .font(.system(size: compact ? 18 : 22, weight: .black, design: .monospaced))
                    .foregroundStyle(F1.yellow)
            }

            HStack(spacing: compact ? 6 : 8) {
                ForEach(Array(corners.enumerated()), id: \.offset) { idx, label in
                    let done = progress >= Double(idx + 1) * 0.22
                    HStack(spacing: 4) {
                        Circle()
                            .fill(done ? F1.green : F1.yellow.opacity(0.35))
                            .frame(width: 7, height: 7)
                        Text(label)
                            .font(.system(size: compact ? 9 : 10, weight: .black, design: .monospaced))
                            .foregroundStyle(done ? .white : F1.muted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, compact ? 4 : 5)
                    .background(Color.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 8))
                }
            }
        }
        .padding(compact ? 10 : 14)
        .frame(maxWidth: compact ? 260 : 290)
        .hudPanel(cornerRadius: compact ? 15 : 18, stroke: F1.yellow.opacity(0.65))
        .allowsHitTesting(false)
    }
}

// MARK: - Loading & Error Overlays

struct SimLoadingOverlay: View {
    let circuitName: String

    var body: some View {
        ZStack {
            F1.hudBackground.ignoresSafeArea()
            VStack(spacing: 16) {
                ProgressView()
                    .tint(F1.racingRed)
                    .scaleEffect(1.3)
                Text("BUILDING CIRCUIT")
                    .font(.system(size: 11, weight: .black))
                    .tracking(2.0)
                    .foregroundStyle(F1.racingRed)
                Text(circuitName)
                    .font(.system(size: 20, weight: .black))
                    .foregroundStyle(.white)
                Text("Preparing 3D track, grandstands, and pit lane…")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(F1.muted)
            }
            .padding(24)
        }
    }
}

struct SimErrorOverlay: View {
    let message: String
    let onRetry: () -> Void
    let onExit: () -> Void

    var body: some View {
        ZStack {
            F1.hudBackground.ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(F1.yellow)

                Text("SIMULATION UNAVAILABLE")
                    .font(.system(size: 11, weight: .black))
                    .tracking(1.6)
                    .foregroundStyle(F1.racingRed)

                Text(message)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)

                HStack(spacing: 12) {
                    HButton(feedback: .selection, action: onExit) {
                        Text("Exit")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .hudPanel(cornerRadius: 14)
                    }
                    .buttonStyle(PressStyle())

                    HButton(feedback: .impact(weight: .medium), action: onRetry) {
                        Text("Retry")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(F1.racingRed, in: RoundedRectangle(cornerRadius: 14))
                    }
                    .buttonStyle(PressStyle())
                }
            }
            .padding(24)
            .frame(maxWidth: 320)
            .hudPanel(cornerRadius: 22, stroke: F1.racingRed.opacity(0.45))
        }
    }
}
