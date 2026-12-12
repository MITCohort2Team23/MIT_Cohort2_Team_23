<<<<<<< HEAD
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
                    .fill(F1.hudCard.opacity(0.88))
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

// MARK: - Shared Race and Engineer Chrome

enum RaceChrome {
    static let shell = Color(hex: "101218")
    static let surface = Color(hex: "191D25")
    static let divider = Color(hex: "343A46")
    static let muted = Color(hex: "B0BAC8")
    static let amber = Color(hex: "FFD47E")
    static let mint = Color(hex: "77E6BF")
    static let red = Color(hex: "FF504F")
}

struct RaceControlLabel: View {
    let title: String
    var symbol: String? = nil
    var trailingSymbol: String? = nil
    var showsChevron = false
    var showsSurface = true

    var body: some View {
        HStack(spacing: 5) {
            if let symbol { Image(systemName: symbol) }
            if !title.isEmpty { Text(title) }
            if let trailingSymbol {
                Image(systemName: trailingSymbol)
                    .font(.caption2.weight(.semibold))
                    .accessibilityHidden(true)
            }
            if showsChevron {
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.semibold))
                    .accessibilityHidden(true)
            }
        }
        .font(TryOnTypography.control(size: 13, relativeTo: .footnote))
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .frame(minWidth: 44, minHeight: 44)
        .background(
            showsSurface ? RaceChrome.surface.opacity(0.96) : .clear,
            in: RoundedRectangle(cornerRadius: 9)
        )
        .contentShape(Rectangle())
    }
}

struct RaceTimingReadout: View {
    let lap: Int
    let totalLaps: Int
    let position: Int
    let gap: Double

    var body: some View {
        HStack(spacing: 10) {
            Text("LAP \(lap) / \(totalLaps)")
                .font(TryOnTypography.display(size: 23))
            Text("P\(position)")
                .font(TryOnTypography.display(size: 23))
                .foregroundStyle(RaceChrome.amber)
            if position > 1, gap.isFinite {
                Text("+\(max(0, gap), specifier: "%.2f") s")
                    .font(TryOnTypography.control(size: 13, relativeTo: .footnote))
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.65)
        .padding(.horizontal, 12)
        .frame(minHeight: 44)
        .foregroundStyle(.white)
        .background(RaceChrome.shell.opacity(0.94), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Lap \(lap) of \(totalLaps), position \(position)")
        .accessibilityValue(position > 1 && gap.isFinite ? String(format: "%.2f seconds behind the leader", max(0, gap)) : "")
    }
}

struct RaceModeHeader: View {
    let mode: SimulationViewMode
    let timing: RaceTimingReadout
    let onMode: (SimulationViewMode) -> Void
    let onExit: () -> Void

    private var modeSwitcher: some View {
        SimulationModeSwitcher(selected: mode, compact: true, onSelect: onMode)
    }

    private var exit: some View {
        Button(action: onExit) {
            RaceControlLabel(title: "Exit", symbol: "chevron.left")
        }
        .buttonStyle(.plain)
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            RaceHeaderLayout {
                modeSwitcher
                timing
                exit
            }
            VStack(spacing: 5) {
                HStack {
                    modeSwitcher
                    Spacer(minLength: 4)
                    exit
                }
                timing
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

private struct RaceHeaderLayout: Layout {
    nonisolated func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 3 else { return .zero }
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let sideWidth = max(sizes[0].width, sizes[2].width)
        let minimumWidth = 2 * sideWidth + sizes[1].width + 16
        let offeredWidth = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? 0
        return CGSize(width: max(minimumWidth, offeredWidth),
                      height: sizes.map(\.height).max() ?? 0)
    }

    nonisolated func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 3 else { return }
        subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.midY), anchor: .leading, proposal: .unspecified)
        subviews[1].place(at: CGPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: .unspecified)
        subviews[2].place(at: CGPoint(x: bounds.maxX, y: bounds.midY), anchor: .trailing, proposal: .unspecified)
    }
}

struct RaceCameraMenu: View {
    let selection: RaceCameraMode
    let onSelect: (RaceCameraMode) -> Void
    let onReset: () -> Void
    @State private var isPresented = false

    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            RaceControlLabel(title: selection.rawValue, showsChevron: true)
        }
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(RaceCameraMode.allCases) { mode in
                    Button {
                        onSelect(mode)
                        isPresented = false
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: selection == mode ? "checkmark" : mode.icon)
                                .frame(width: 18)
                            Text(mode.rawValue)
                            Spacer(minLength: 12)
                        }
                        .font(TryOnTypography.control(size: 15, relativeTo: .body))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(
                            selection == mode ? Color.white.opacity(0.14) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 8)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                if selection.isChaseStyle {
                    Divider()
                        .overlay(Color.white.opacity(0.18))
                    Button {
                        onReset()
                        isPresented = false
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "arrow.counterclockwise")
                                .frame(width: 18)
                            Text("Reset Chase camera")
                            Spacer(minLength: 12)
                        }
                        .font(TryOnTypography.control(size: 15, relativeTo: .body))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(8)
            .frame(minWidth: 200)
            .background(RaceChrome.surface)
            .presentationCompactAdaptation(.popover)
        }
        .accessibilityLabel("Camera")
        .accessibilityValue(selection.rawValue)
        .accessibilityHint(selection.isChaseStyle ? "Drag the race view to orbit or pinch to zoom." : "")
    }
}

/// A separate hit region behind the HUD and monitor controls. Only gesture
/// baselines live in SwiftUI; camera angles stay in the scene controller.
struct RaceCameraGestureSurface: View {
    let controller: RaceSceneController

    @GestureState private var tracking = false
    @State private var lastDrag = CGSize.zero
    @State private var lastMagnification: CGFloat = 1
    @State private var pinched = false

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 6)
                    .simultaneously(with: MagnifyGesture(minimumScaleDelta: 0.035))
                    .updating($tracking) { _, active, _ in active = true }
                    .onChanged { value in
                        if let pinch = value.second {
                            pinched = true
                            controller.zoomCamera(by: Float(pinch.magnification / lastMagnification))
                            lastMagnification = pinch.magnification
                        } else if let drag = value.first, !pinched {
                            controller.orbitCamera(
                                horizontal: Float(drag.translation.width - lastDrag.width),
                                vertical: Float(drag.translation.height - lastDrag.height)
                            )
                            lastDrag = drag.translation
                        }
                    }
                    .onEnded { _ in clearBaselines() }
            )
            .onChange(of: tracking) { _, active in
                if !active { clearBaselines() }
            }
            .accessibilityHidden(true)
    }

    private func clearBaselines() {
        lastDrag = .zero
        lastMagnification = 1
        pinched = false
    }
}

/// Present a stable sheet instead of rebuilding a nested system menu as timing changes.
/// Actions that present another sheet or confirmation run only after dismissal.
struct RaceMoreControls: View {
    let paused: Bool
    let active: Bool
    let finished: Bool
    let togglePause: () -> Void
    let lighting: RaceEnvironmentStyle
    let setLighting: (RaceEnvironmentStyle) -> Void
    let details: () -> Void
    let restart: () -> Void
    let finish: () -> Void
    var pace: PaceMode? = nil
    var setPace: ((PaceMode) -> Void)? = nil

    @Environment(\.scenePhase) private var scenePhase
    @State private var open = false
    @State private var resumeAfterMenu = false
    @State private var pending: (() -> Void)?

    private func choose(_ action: @escaping () -> Void) {
        guard open else { return }
        pending = action
        open = false
    }

    private func dismissed() {
        let action = pending
        pending = nil
        if resumeAfterMenu && paused && active && !finished && scenePhase == .active {
            togglePause()
        }
        resumeAfterMenu = false
        action?()
    }

    var body: some View {
        Button {
            guard !open else { return }
            resumeAfterMenu = active && !paused && !finished
            if resumeAfterMenu { togglePause() }
            open = true
        } label: {
            RaceControlLabel(title: "More", trailingSymbol: "ellipsis")
        }
        .buttonStyle(.plain)
        .accessibilityLabel(pace == nil ? "More race controls" : "More engineer controls")
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { resumeAfterMenu = false }
        }
        .sheet(isPresented: $open, onDismiss: dismissed) {
            NavigationStack {
                List {
                    Button(pace == nil ? "Map and standings" : "Engineer radio",
                           systemImage: pace == nil ? "map" : "waveform") { choose(details) }
                    Picker("Lighting", selection: Binding(get: { lighting }, set: setLighting)) {
                        ForEach(RaceEnvironmentStyle.allCases) { style in
                            Text(style.displayName).tag(style)
                        }
                    }
                    .pickerStyle(.segmented)
                    if let pace, let setPace {
                        Picker("Pace mode", selection: Binding(get: { pace }, set: setPace)) {
                            ForEach(PaceMode.allCases) { mode in Text(mode.rawValue).tag(mode) }
                        }
                    }
                    Button("Restart", systemImage: "arrow.counterclockwise") { choose(restart) }
                    Button("Skip to results", systemImage: "flag.checkered") { choose(finish) }
                        .disabled(finished)
                }
                .navigationTitle("Race controls")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { open = false }
                    }
                }
            }
            .preferredColorScheme(.dark)
            .presentationDetents([.medium, .large])
        }
    }
}

struct RaceSpeedMenu: View {
    let speed: Double
    let onSelect: (Double) -> Void
    @State private var isPresented = false

    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            RaceControlLabel(title: "\(speed.formatted())×", showsChevron: true)
        }
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(RacePlayback.rates, id: \.self) { multiplier in
                    Button {
                        onSelect(multiplier)
                        isPresented = false
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: speed == multiplier ? "checkmark" : "forward")
                                .frame(width: 18)
                            Text("\(multiplier.formatted())×")
                            Spacer(minLength: 12)
                        }
                        .font(TryOnTypography.control(size: 15, relativeTo: .body))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 44)
                        .background(
                            speed == multiplier ? Color.white.opacity(0.14) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 8)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(8)
            .frame(minWidth: 160)
            .background(RaceChrome.surface)
            .presentationCompactAdaptation(.popover)
        }
        .accessibilityLabel("Playback speed")
        .accessibilityValue("\(speed.formatted()) times")
    }
}

struct RaceCameraSlotFrameKey: PreferenceKey {
    nonisolated static let defaultValue = CGRect.zero

    nonisolated static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let frame = nextValue()
        if !frame.isEmpty { value = frame }
    }
}

struct RaceCameraSlot: View {
    static let coordinateSpace = "TryOn.race.cameraSlot"
    let height: CGFloat?

    var body: some View {
        GeometryReader { geometry in
            Color.clear.preference(
                key: RaceCameraSlotFrameKey.self,
                value: geometry.frame(in: .named(Self.coordinateSpace))
            )
        }
        .frame(height: height)
        .background(RaceChrome.surface, in: RoundedRectangle(cornerRadius: 12))
        .accessibilityHidden(true)
    }
}

/// Evaluate tick-driven overlays inside a child body. The parent owns the
/// viewport layout and scene lifetime, which do not depend on timing updates.
struct LiveRaceOverlay<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View { content() }
}

struct RaceViewportDock: ViewModifier {
    let isDocked: Bool
    let slot: CGRect

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: isDocked ? nil : .infinity, maxHeight: isDocked ? nil : .infinity)
            .clipShape(RoundedRectangle(cornerRadius: isDocked ? 12 : 0))
            .offset(x: isDocked ? slot.minX : 0, y: isDocked ? slot.minY : 0)
            .ignoresSafeArea(isDocked ? [] : .all)
            .opacity(isDocked && slot.isEmpty ? 0 : 1)
            .allowsHitTesting(!isDocked || !slot.isEmpty)
    }
}

struct RaceSessionHUD<TrackDetails: View>: View {
    let isLandscape: Bool
    let header: RaceModeHeader
    let cameraMode: RaceCameraMode
    let lightingStyle: RaceEnvironmentStyle
    let isPaused: Bool
    let canPause: Bool
    let isFinished: Bool
    let playbackRate: Double
    let carSpeed: Int
    let tyre: TyreCompound
    let tyreAge: Int
    let notice: String?
    let pitAction: (() -> Void)?
    let onCamera: (RaceCameraMode) -> Void
    let onResetCamera: () -> Void
    let onLighting: (RaceEnvironmentStyle) -> Void
    let onPause: () -> Void
    let onRate: (Double) -> Void
    let onRestart: () -> Void
    let onFinish: () -> Void
    @ViewBuilder let trackDetails: () -> TrackDetails

    @State private var showDetails = false
    @State private var confirmRestart = false
    @State private var confirmFinish = false

    var body: some View {
        VStack(spacing: 6) {
            header
            Spacer(minLength: 6)
            if let notice {
                HStack(spacing: 8) {
                    Text(notice)
                        .font(.footnote.weight(.semibold))
                        .accessibilityAddTraits(.updatesFrequently)
                    if let pitAction {
                        Button(action: pitAction) {
                            RaceControlLabel(title: "Box now")
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(8)
                .background(RaceChrome.shell.opacity(0.94), in: RoundedRectangle(cornerRadius: 9))
            }
            if isLandscape {
                ViewThatFits(in: .horizontal) {
                    HStack {
                        telemetry
                        Spacer(minLength: 8)
                        controls
                    }
                    stackedControls
                }
            } else {
                stackedControls
            }
        }
        .padding(.horizontal, isLandscape ? 14 : 12)
        .padding(.vertical, 6)
        .foregroundStyle(.white)
        .sheet(isPresented: $showDetails) {
            NavigationStack {
                ScrollView {
                    trackDetails().padding()
                }
                .background(RaceChrome.shell)
                .navigationTitle("Race details")
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showDetails = false }
                    }
                }
            }
            .preferredColorScheme(.dark)
        }
        .confirmationDialog("Restart this race?", isPresented: $confirmRestart, titleVisibility: .visible) {
            Button("Restart", role: .destructive, action: onRestart)
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Skip to results?", isPresented: $confirmFinish, titleVisibility: .visible) {
            Button("Skip to results", role: .destructive, action: onFinish)
            Button("Cancel", role: .cancel) {}
        }
    }

    private var stackedControls: some View {
        VStack(spacing: 5) {
            telemetry.frame(maxWidth: .infinity, alignment: .leading)
            controls.frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var telemetry: some View {
        HStack(spacing: 7) {
            Text(carSpeed, format: .number)
                .font(TryOnTypography.display(size: 30, relativeTo: .title2))
            Text("km/h")
                .foregroundStyle(RaceChrome.muted)
            Text("\(tyre.shortCode) · \(tyreAge) \(tyreAge == 1 ? "lap" : "laps")")
                .foregroundStyle(RaceChrome.amber)
        }
        .font(TryOnTypography.control(size: 13, relativeTo: .footnote))
        .monospacedDigit()
        .lineLimit(1)
        .padding(.horizontal, 10)
        .frame(minHeight: 44)
        .background(RaceChrome.shell.opacity(0.94), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .ignore)
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityLabel("\(carSpeed) kilometers per hour, \(tyre.name) tyres, \(tyreAge) laps old")
    }

    private var controls: some View {
        HStack(spacing: 5) {
            Button(action: onPause) { RaceControlLabel(title: isPaused ? "Resume" : "Pause") }
                .buttonStyle(.plain)
                .disabled(!canPause)
                .opacity(canPause ? 1 : 0.55)
            RaceCameraMenu(selection: cameraMode, onSelect: onCamera, onReset: onResetCamera)
            RaceSpeedMenu(speed: playbackRate, onSelect: onRate)
            RaceMoreControls(
                paused: isPaused, active: canPause, finished: isFinished,
                togglePause: onPause, lighting: lightingStyle, setLighting: onLighting,
                details: { showDetails = true }, restart: { confirmRestart = true },
                finish: { confirmFinish = true }
            )
        }
    }
}
=======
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
                    .fill(F1.hudCard.opacity(0.88))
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
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
