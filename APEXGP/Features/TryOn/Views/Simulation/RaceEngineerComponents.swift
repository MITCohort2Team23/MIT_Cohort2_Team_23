<<<<<<< HEAD
//
//  RaceEngineerComponents.swift
//  f1
//
//  Reusable motorsport pit-wall UI panels, telemetry charts, sector timing boxes,
//  and the Race / Engineer view mode switcher.
//

import SwiftUI

// MARK: - Race / Engineer Mode Switcher

struct SimulationModeSwitcher: View {
    let selected: SimulationViewMode
    var compact: Bool = false
    let onSelect: (SimulationViewMode) -> Void

    var body: some View {
        HStack(spacing: 4) {
            ForEach(SimulationViewMode.allCases) { mode in
                let isSelected = mode == selected
                Button {
                    onSelect(mode)
                } label: {
                    Text(mode.rawValue)
                        .font(TryOnTypography.control(size: 13, relativeTo: .footnote))
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                        .foregroundStyle(isSelected ? RaceChrome.shell : .white)
                        .padding(.horizontal, compact ? 10 : 14)
                        .frame(minWidth: 44, minHeight: 44)
                        .background(isSelected ? Color.white : RaceChrome.surface, in: RoundedRectangle(cornerRadius: 9))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}

// MARK: - Pit-Wall Panel Container

struct EngineerPanelCard<Content: View, Trailing: View>: View {
    let title: String
    let icon: String
    var accent: Color = F1.racingRed
    @ViewBuilder let trailing: () -> Trailing
    @ViewBuilder let content: () -> Content

    init(
        title: String,
        icon: String,
        accent: Color = F1.racingRed,
        @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() },
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.icon = icon
        self.accent = accent
        self.trailing = trailing
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(accent)
                    .frame(width: 3, height: 13)

                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(accent)

                Text(title.uppercased())
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .tracking(1.3)
                    .foregroundStyle(.white.opacity(0.92))

                Spacer(minLength: 4)

                trailing()
            }

            Rectangle()
                .fill(.white.opacity(0.08))
                .frame(height: 1)

            content()
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(F1.hudCard.opacity(0.94))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(.white.opacity(0.10), lineWidth: 1)
        )
    }
}

// MARK: - Compact Telemetry Metric Tile

struct EngineerMetricTile: View {
    let label: String
    let value: String
    var unit: String? = nil
    var sublabel: String? = nil
    var valueColor: Color = .white

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased())
                .font(.system(size: 8.5, weight: .black, design: .monospaced))
                .tracking(0.9)
                .foregroundStyle(F1.muted)
                .lineLimit(1)

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 17, weight: .black, design: .monospaced))
                    .foregroundStyle(valueColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                if let unit {
                    Text(unit)
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(F1.muted)
                }
            }

            if let sublabel {
                Text(sublabel)
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(Color.black.opacity(0.32), in: RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(.white.opacity(0.06), lineWidth: 1))
    }
}

// MARK: - Tyre Degradation Chart

struct TyreDegradationChart: View {
    let points: [TyreDegPoint]
    let totalLaps: Int
    let currentCompound: TyreCompound

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("DEGRADATION TRACE")
                    .font(.system(size: 8.5, weight: .black, design: .monospaced))
                    .tracking(1.0)
                    .foregroundStyle(F1.muted)
                Spacer()
                Text("CLIFF ZONE < 35%")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .foregroundStyle(F1.racingRed.opacity(0.85))
            }

            Canvas { ctx, size in
                let padL: CGFloat = 24
                let padR: CGFloat = 8
                let padT: CGFloat = 6
                let padB: CGFloat = 14
                let w = max(1, size.width - padL - padR)
                let h = max(1, size.height - padT - padB)

                func xPos(_ lap: Double) -> CGFloat {
                    padL + CGFloat(min(1.0, max(0.0, lap / Double(max(1, totalLaps))))) * w
                }
                func yPos(_ pct: Double) -> CGFloat {
                    padT + CGFloat(1.0 - min(1.0, max(0.0, pct / 100.0))) * h
                }

                // Horizontal grid lines (100%, 70%, 35% cliff)
                for level in [100.0, 70.0, 35.0, 10.0] {
                    let y = yPos(level)
                    var grid = Path()
                    grid.move(to: CGPoint(x: padL, y: y))
                    grid.addLine(to: CGPoint(x: padL + w, y: y))
                    let isCliff = level == 35.0
                    ctx.stroke(
                        grid,
                        with: .color(isCliff ? F1.racingRed.opacity(0.45) : .white.opacity(0.08)),
                        style: StrokeStyle(lineWidth: isCliff ? 1 : 0.75, dash: isCliff ? [4, 3] : [])
                    )

                    let label = Text("\(Int(level))")
                        .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                        .foregroundColor(isCliff ? F1.racingRed.opacity(0.85) : .gray)
                    ctx.draw(label, at: CGPoint(x: 11, y: y))
                }

                // Draw compound-colored segments between consecutive points
                if points.count >= 2 {
                    for i in 1..<points.count {
                        let p0 = points[i - 1]
                        let p1 = points[i]
                        let pt0 = CGPoint(x: xPos(p0.lapProgress), y: yPos(p0.healthPercent))
                        let pt1 = CGPoint(x: xPos(p1.lapProgress), y: yPos(p1.healthPercent))

                        // Pit-stop jump (compound reset) drawn as subtle vertical dashed line
                        let isPitJump = p1.healthPercent - p0.healthPercent > 20.0
                        var seg = Path()
                        seg.move(to: pt0)
                        seg.addLine(to: pt1)
                        ctx.stroke(
                            seg,
                            with: .color(isPitJump ? .white.opacity(0.35) : p1.compound.color),
                            style: StrokeStyle(
                                lineWidth: isPitJump ? 1.0 : 2.2,
                                lineCap: .round,
                                dash: isPitJump ? [2, 2] : []
                            )
                        )
                    }
                }

                // Live marker dot
                if let last = points.last {
                    let lp = CGPoint(x: xPos(last.lapProgress), y: yPos(last.healthPercent))
                    let halo = CGRect(x: lp.x - 5.5, y: lp.y - 5.5, width: 11, height: 11)
                    ctx.fill(Path(ellipseIn: halo), with: .color(currentCompound.color.opacity(0.32)))
                    let dot = CGRect(x: lp.x - 3, y: lp.y - 3, width: 6, height: 6)
                    ctx.fill(Path(ellipseIn: dot), with: .color(currentCompound.color))
                    ctx.stroke(Path(ellipseIn: dot), with: .color(.white), lineWidth: 1)
                }

                // Lap axis ticks
                for tick in [0, totalLaps / 2, totalLaps] {
                    let tx = xPos(Double(tick))
                    let lbl = Text("L\(tick)")
                        .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                        .foregroundColor(.gray)
                    ctx.draw(lbl, at: CGPoint(x: tx, y: size.height - 6))
                }
            }
            .frame(height: 92)
            .background(Color.black.opacity(0.34), in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(.white.opacity(0.06), lineWidth: 1))
        }
    }
}

// MARK: - Sector Timing Boxes

struct SectorTimingGrid: View {
    let sectors: [SectorTiming]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(sectors) { sector in
                VStack(spacing: 3) {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(sector.status.color)
                            .frame(width: 5, height: 5)
                        Text(sector.label)
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .foregroundStyle(F1.muted)
                    }

                    Text(sectorTimeLabel(sector.timeSeconds))
                        .font(.system(size: 13, weight: .black, design: .monospaced))
                        .foregroundStyle(sector.status.color)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(
                    sector.status.color.opacity(sector.status == .pending ? 0.04 : 0.12),
                    in: RoundedRectangle(cornerRadius: 8)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(sector.status.color.opacity(sector.status == .pending ? 0.12 : 0.45), lineWidth: 1)
                )
            }
        }
    }

    private func sectorTimeLabel(_ sec: Double?) -> String {
        guard let sec else { return "--.-" }
        return String(format: "%.2f", sec)
    }
}

// MARK: - Telemetry Pedal Bars

struct PedalTelemetryBar: View {
    let label: String
    let percent: Double
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(label)
                    .font(.system(size: 8.5, weight: .black, design: .monospaced))
                    .tracking(0.9)
                    .foregroundStyle(F1.muted)
                Spacer()
                Text("\(Int(percent.rounded()))%")
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundStyle(percent > 5 ? color : F1.muted)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.10))
                    Capsule()
                        .fill(color)
                        .frame(width: geo.size.width * CGFloat(flowClamp(percent / 100.0)))
                        .animation(.linear(duration: 0.08), value: percent)
                }
            }
            .frame(height: 7)
        }
    }
}

// MARK: - Live Engineer Camera

struct LiveCameraMonitorBezel: View {
    let cameraMode: RaceCameraMode
    let onSelectCamera: (RaceCameraMode) -> Void
    let onResetCamera: () -> Void
    let onExpandToRace: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 5) {
                Circle()
                    .fill(RaceChrome.red)
                    .frame(width: 7, height: 7)
                    .accessibilityHidden(true)
                Text("LIVE")
                    .font(TryOnTypography.control(size: 10, relativeTo: .caption2))
            }
            .padding(7)
            .background(RaceChrome.shell.opacity(0.88), in: RoundedRectangle(cornerRadius: 7))
            .accessibilityLabel("Live camera")
            .allowsHitTesting(false)
            Spacer(minLength: 0)
            HStack(spacing: 5) {
                RaceCameraMenu(selection: cameraMode, onSelect: onSelectCamera, onReset: onResetCamera)
                Button(action: onExpandToRace) {
                    RaceControlLabel(title: "Expand", trailingSymbol: "arrow.up.right")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Expand race camera")
            }
        }
        .foregroundStyle(.white)
        .padding(8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(alignment: .bottom) {
            LinearGradient(colors: [RaceChrome.shell.opacity(0.64), .clear],
                           startPoint: .bottom, endPoint: .top)
                .frame(height: 60)
                .allowsHitTesting(false)
        }
    }
}
=======
//
//  RaceEngineerComponents.swift
//  f1
//
//  Reusable motorsport pit-wall UI panels, telemetry charts, sector timing boxes,
//  and the Race / Engineer view mode switcher.
//

import SwiftUI

// MARK: - Race / Engineer Mode Switcher

struct SimulationModeSwitcher: View {
    let selected: SimulationViewMode
    var compact: Bool = false
    let onSelect: (SimulationViewMode) -> Void

    var body: some View {
        HStack(spacing: 3) {
            ForEach(SimulationViewMode.allCases) { mode in
                let isSelected = mode == selected
                HButton(feedback: .selection) {
                    onSelect(mode)
                } label: {
                    HStack(spacing: compact ? 4 : 5) {
                        Image(systemName: mode.icon)
                            .font(.system(size: compact ? 10 : 11, weight: .bold))
                        Text(mode.rawValue.uppercased())
                            .font(.system(size: compact ? 9 : 9.5, weight: .black))
                            .tracking(0.8)
                            .lineLimit(1)
                    }
                    .foregroundStyle(isSelected ? .white : .white.opacity(0.62))
                    .padding(.horizontal, compact ? 9 : 11)
                    .padding(.vertical, compact ? 6 : 7)
                    .background(
                        isSelected ? F1.racingRed : Color.clear,
                        in: Capsule()
                    )
                }
                .buttonStyle(PressStyle())
            }
        }
        .padding(3)
        .background(Capsule().fill(F1.hudCard.opacity(0.92)))
        .overlay(Capsule().stroke(.white.opacity(0.14), lineWidth: 1))
    }
}

// MARK: - Pit-Wall Panel Container

struct EngineerPanelCard<Content: View, Trailing: View>: View {
    let title: String
    let icon: String
    var accent: Color = F1.racingRed
    @ViewBuilder let trailing: () -> Trailing
    @ViewBuilder let content: () -> Content

    init(
        title: String,
        icon: String,
        accent: Color = F1.racingRed,
        @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() },
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.title = title
        self.icon = icon
        self.accent = accent
        self.trailing = trailing
        self.content = content
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 7) {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(accent)
                    .frame(width: 3, height: 13)

                Image(systemName: icon)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(accent)

                Text(title.uppercased())
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .tracking(1.3)
                    .foregroundStyle(.white.opacity(0.92))

                Spacer(minLength: 4)

                trailing()
            }

            Rectangle()
                .fill(.white.opacity(0.08))
                .frame(height: 1)

            content()
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(F1.hudCard.opacity(0.94))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(.white.opacity(0.10), lineWidth: 1)
        )
    }
}

// MARK: - Compact Telemetry Metric Tile

struct EngineerMetricTile: View {
    let label: String
    let value: String
    var unit: String? = nil
    var sublabel: String? = nil
    var valueColor: Color = .white

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased())
                .font(.system(size: 8.5, weight: .black, design: .monospaced))
                .tracking(0.9)
                .foregroundStyle(F1.muted)
                .lineLimit(1)

            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 17, weight: .black, design: .monospaced))
                    .foregroundStyle(valueColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                if let unit {
                    Text(unit)
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(F1.muted)
                }
            }

            if let sublabel {
                Text(sublabel)
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(Color.black.opacity(0.32), in: RoundedRectangle(cornerRadius: 9))
        .overlay(RoundedRectangle(cornerRadius: 9).stroke(.white.opacity(0.06), lineWidth: 1))
    }
}

// MARK: - Tyre Degradation Chart

struct TyreDegradationChart: View {
    let points: [TyreDegPoint]
    let totalLaps: Int
    let currentCompound: TyreCompound

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("DEGRADATION TRACE")
                    .font(.system(size: 8.5, weight: .black, design: .monospaced))
                    .tracking(1.0)
                    .foregroundStyle(F1.muted)
                Spacer()
                Text("CLIFF ZONE < 35%")
                    .font(.system(size: 8, weight: .bold, design: .monospaced))
                    .foregroundStyle(F1.racingRed.opacity(0.85))
            }

            Canvas { ctx, size in
                let padL: CGFloat = 24
                let padR: CGFloat = 8
                let padT: CGFloat = 6
                let padB: CGFloat = 14
                let w = max(1, size.width - padL - padR)
                let h = max(1, size.height - padT - padB)

                func xPos(_ lap: Double) -> CGFloat {
                    padL + CGFloat(min(1.0, max(0.0, lap / Double(max(1, totalLaps))))) * w
                }
                func yPos(_ pct: Double) -> CGFloat {
                    padT + CGFloat(1.0 - min(1.0, max(0.0, pct / 100.0))) * h
                }

                // Horizontal grid lines (100%, 70%, 35% cliff)
                for level in [100.0, 70.0, 35.0, 10.0] {
                    let y = yPos(level)
                    var grid = Path()
                    grid.move(to: CGPoint(x: padL, y: y))
                    grid.addLine(to: CGPoint(x: padL + w, y: y))
                    let isCliff = level == 35.0
                    ctx.stroke(
                        grid,
                        with: .color(isCliff ? F1.racingRed.opacity(0.45) : .white.opacity(0.08)),
                        style: StrokeStyle(lineWidth: isCliff ? 1 : 0.75, dash: isCliff ? [4, 3] : [])
                    )

                    let label = Text("\(Int(level))")
                        .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                        .foregroundColor(isCliff ? F1.racingRed.opacity(0.85) : .gray)
                    ctx.draw(label, at: CGPoint(x: 11, y: y))
                }

                // Draw compound-colored segments between consecutive points
                if points.count >= 2 {
                    for i in 1..<points.count {
                        let p0 = points[i - 1]
                        let p1 = points[i]
                        let pt0 = CGPoint(x: xPos(p0.lapProgress), y: yPos(p0.healthPercent))
                        let pt1 = CGPoint(x: xPos(p1.lapProgress), y: yPos(p1.healthPercent))

                        // Pit-stop jump (compound reset) drawn as subtle vertical dashed line
                        let isPitJump = p1.healthPercent - p0.healthPercent > 20.0
                        var seg = Path()
                        seg.move(to: pt0)
                        seg.addLine(to: pt1)
                        ctx.stroke(
                            seg,
                            with: .color(isPitJump ? .white.opacity(0.35) : p1.compound.color),
                            style: StrokeStyle(
                                lineWidth: isPitJump ? 1.0 : 2.2,
                                lineCap: .round,
                                dash: isPitJump ? [2, 2] : []
                            )
                        )
                    }
                }

                // Live marker dot
                if let last = points.last {
                    let lp = CGPoint(x: xPos(last.lapProgress), y: yPos(last.healthPercent))
                    let halo = CGRect(x: lp.x - 5.5, y: lp.y - 5.5, width: 11, height: 11)
                    ctx.fill(Path(ellipseIn: halo), with: .color(currentCompound.color.opacity(0.32)))
                    let dot = CGRect(x: lp.x - 3, y: lp.y - 3, width: 6, height: 6)
                    ctx.fill(Path(ellipseIn: dot), with: .color(currentCompound.color))
                    ctx.stroke(Path(ellipseIn: dot), with: .color(.white), lineWidth: 1)
                }

                // Lap axis ticks
                for tick in [0, totalLaps / 2, totalLaps] {
                    let tx = xPos(Double(tick))
                    let lbl = Text("L\(tick)")
                        .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                        .foregroundColor(.gray)
                    ctx.draw(lbl, at: CGPoint(x: tx, y: size.height - 6))
                }
            }
            .frame(height: 92)
            .background(Color.black.opacity(0.34), in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(.white.opacity(0.06), lineWidth: 1))
        }
    }
}

// MARK: - Sector Timing Boxes

struct SectorTimingGrid: View {
    let sectors: [SectorTiming]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(sectors) { sector in
                VStack(spacing: 3) {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(sector.status.color)
                            .frame(width: 5, height: 5)
                        Text(sector.label)
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .foregroundStyle(F1.muted)
                    }

                    Text(sectorTimeLabel(sector.timeSeconds))
                        .font(.system(size: 13, weight: .black, design: .monospaced))
                        .foregroundStyle(sector.status.color)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(
                    sector.status.color.opacity(sector.status == .pending ? 0.04 : 0.12),
                    in: RoundedRectangle(cornerRadius: 8)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(sector.status.color.opacity(sector.status == .pending ? 0.12 : 0.45), lineWidth: 1)
                )
            }
        }
    }

    private func sectorTimeLabel(_ sec: Double?) -> String {
        guard let sec else { return "--.-" }
        return String(format: "%.2f", sec)
    }
}

// MARK: - Telemetry Pedal Bars

struct PedalTelemetryBar: View {
    let label: String
    let percent: Double
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack {
                Text(label)
                    .font(.system(size: 8.5, weight: .black, design: .monospaced))
                    .tracking(0.9)
                    .foregroundStyle(F1.muted)
                Spacer()
                Text("\(Int(percent.rounded()))%")
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundStyle(percent > 5 ? color : F1.muted)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.10))
                    Capsule()
                        .fill(color)
                        .frame(width: geo.size.width * CGFloat(flowClamp(percent / 100.0)))
                        .animation(.linear(duration: 0.08), value: percent)
                }
            }
            .frame(height: 7)
        }
    }
}

// MARK: - Day / Dusk / Night Lighting Pill

struct LightingTogglePill: View {
    let style: RaceEnvironmentStyle
    var compact: Bool = true
    let onTap: () -> Void

    var body: some View {
        HButton(feedback: .selection, action: onTap) {
            HStack(spacing: 4) {
                Image(systemName: style.icon)
                    .font(.system(size: compact ? 10 : 11, weight: .bold))
                Text(style.displayName.uppercased())
                    .font(.system(size: compact ? 8.5 : 9.5, weight: .black, design: .monospaced))
                    .tracking(0.7)
            }
            .foregroundStyle(style.accentColor)
            .padding(.horizontal, compact ? 8 : 10)
            .padding(.vertical, compact ? 6 : 7)
            .background(Color.black.opacity(0.65), in: Capsule())
            .overlay(Capsule().stroke(style.accentColor.opacity(0.45), lineWidth: 1))
        }
        .buttonStyle(PressStyle())
    }
}

// MARK: - Live 3D Camera Monitor Bezel (for Race Engineer Mode)

struct LiveCameraMonitorBezel: View {
    let cameraMode: RaceCameraMode
    let lightingStyle: RaceEnvironmentStyle
    let onSelectCamera: (RaceCameraMode) -> Void
    let onCycleLighting: () -> Void
    let onExpandToRace: () -> Void

    var body: some View {
        VStack {
            HStack(spacing: 6) {
                HStack(spacing: 4) {
                    Circle()
                        .fill(F1.racingRed)
                        .frame(width: 6, height: 6)
                        .pulse()
                    Text("LIVE CAM · \(cameraMode.rawValue.uppercased())")
                        .font(.system(size: 8.5, weight: .black, design: .monospaced))
                        .tracking(0.8)
                        .foregroundStyle(.white)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(Color.black.opacity(0.68), in: Capsule())

                Spacer(minLength: 4)

                LightingTogglePill(style: lightingStyle, compact: true, onTap: onCycleLighting)

                HButton(feedback: .selection, action: onExpandToRace) {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(6)
                        .background(Color.black.opacity(0.68), in: Circle())
                        .overlay(Circle().stroke(.white.opacity(0.18), lineWidth: 1))
                }
                .buttonStyle(PressStyle())
            }
            .padding(7)

            Spacer()

            HStack(spacing: 4) {
                ForEach(RaceCameraMode.allCases) { mode in
                    let active = mode == cameraMode
                    HButton(feedback: .selection) {
                        onSelectCamera(mode)
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: mode.icon)
                                .font(.system(size: 8.5, weight: .bold))
                            Text(mode == .top ? "Top" : mode.rawValue)
                                .font(.system(size: 8.5, weight: .black, design: .monospaced))
                                .lineLimit(1)
                        }
                        .foregroundStyle(active ? .white : .white.opacity(0.72))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(active ? F1.racingRed : Color.black.opacity(0.62), in: Capsule())
                        .overlay(Capsule().stroke(.white.opacity(active ? 0.25 : 0.12), lineWidth: 0.8))
                    }
                    .buttonStyle(PressStyle())
                }
                Spacer(minLength: 0)
            }
            .padding(7)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(F1.racingRed.opacity(0.45), lineWidth: 1.2)
        )
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
