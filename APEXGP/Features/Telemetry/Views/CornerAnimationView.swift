// Created by Ameya Palamwar
import SwiftUI

enum CornerVisualizationMode: String, CaseIterable, Identifiable {
    case overview = "OVERVIEW"
    case eventCompare = "EVENT COMPARE"
    case driverFocus = "DRIVER FOCUS"

    var id: String { rawValue }
}

enum CornerCheckpoint: Int, CaseIterable, Identifiable {
    case entry = 0
    case braking = 1
    case apex = 2
    case exit = 3

    var id: Int { rawValue }

    var label: String {
        switch self {
        case .entry:   return "ENTRY"
        case .braking: return "BRAKING"
        case .apex:    return "APEX"
        case .exit:    return "EXIT"
        }
    }

    var fullTitle: String {
        switch self {
        case .entry:   return "ENTRY SPEED"
        case .braking: return "BRAKING POINT"
        case .apex:    return "APEX"
        case .exit:    return "EXIT SPEED"
        }
    }
}

struct CornerAnimationView: View {
    let moment: KeyMoment
    let matchup: Matchup

    @State private var mode: CornerVisualizationMode = .overview
    @State private var isFullLap: Bool = false
    @State private var fullLapProgress: Double = 0.0
    @State private var fullLapSpeed: Double = 1.0
    @State private var progress: Double = 0.0 // 0...1 along comparison timeline
    @State private var targetProgress: Double? = nil
    @State private var selectedEvent: CornerCheckpoint? = nil
    @State private var selectedDriverIndex: Int = 0
    @State private var showAnnotations: Bool = true
    @State private var compareBySamePosition: Bool = false
    @State private var isPlaying: Bool = false
    @State private var lastTick: Date = Date()

    private let playbackDuration: Double = 5.5

    // MARK: - Driver-Specific Dynamic Checkpoint Fractions

    private func brakeFrac(for driverIndex: Int) -> Double? {
        guard moment.section.kind == .corner else { return nil }
        let samples = moment.samples
        guard samples.count >= 2 else { return nil }
        if let idx = samples.firstIndex(where: { (driverIndex == 0 ? $0.brakeA : $0.brakeB) > 15 }) {
            return Double(idx) / Double(samples.count - 1)
        }
        return nil
    }

    private func apexFrac(for driverIndex: Int) -> Double? {
        guard moment.section.kind == .corner else { return nil }
        let samples = moment.samples
        guard samples.count >= 2 else { return nil }
        if let idx = samples.indices.min(by: {
            (driverIndex == 0 ? samples[$0].speedA : samples[$0].speedB) <
            (driverIndex == 0 ? samples[$1].speedA : samples[$1].speedB)
        }) {
            return Double(idx) / Double(samples.count - 1)
        }
        return nil
    }

    private var availableEvents: [CornerCheckpoint] {
        var events: [CornerCheckpoint] = [.entry]
        if moment.section.kind == .corner {
            if brakeFrac(for: selectedDriverIndex) != nil || brakeFrac(for: 1 - selectedDriverIndex) != nil {
                events.append(.braking)
            }
            if apexFrac(for: selectedDriverIndex) != nil {
                events.append(.apex)
            }
        }
        events.append(.exit)
        return events
    }

    private func driverEventFraction(_ cp: CornerCheckpoint, driverIndex: Int) -> Double {
        switch cp {
        case .entry:
            return 0.0
        case .braking:
            return brakeFrac(for: driverIndex) ?? brakeFrac(for: 1 - driverIndex) ?? 0.25
        case .apex:
            return apexFrac(for: driverIndex) ?? 0.5
        case .exit:
            return 1.0
        }
    }

    private func timelineProgress(forDriverFraction frac: Double, driverIndex: Int) -> Double {
        let samples = moment.samples
        guard samples.count >= 2 else { return frac }
        let t0A = samples.first!.timeA
        let t1A = samples.last!.timeA
        let t0B = samples.first!.timeB
        let t1B = samples.last!.timeB
        let durA = max(t1A - t0A, 0.01)
        let durB = max(t1B - t0B, 0.01)
        let maxDur = max(durA, durB)

        let idxFloat = max(0, min(1, frac)) * Double(samples.count - 1)
        let lo = Int(floor(idxFloat))
        let hi = min(samples.count - 1, lo + 1)
        let local = idxFloat - Double(lo)
        let times = driverIndex == 0 ? samples.map(\.timeA) : samples.map(\.timeB)
        let targetTime = times[lo] + (times[hi] - times[lo]) * local
        let t0 = driverIndex == 0 ? t0A : t0B
        return max(0, min(1, (targetTime - t0) / maxDur))
    }

    private func checkpointTimelineProgress(_ cp: CornerCheckpoint) -> Double {
        let frac = driverEventFraction(cp, driverIndex: selectedDriverIndex)
        return timelineProgress(forDriverFraction: frac, driverIndex: selectedDriverIndex)
    }

    private var activeCheckpoint: CornerCheckpoint {
        if let selected = selectedEvent { return selected }
        if progress >= 0.98 { return .exit }
        if apexFrac(for: selectedDriverIndex) != nil {
            let apexT = checkpointTimelineProgress(.apex)
            if progress >= apexT - 0.02 { return .apex }
        }
        if brakeFrac(for: selectedDriverIndex) != nil {
            let brakeT = checkpointTimelineProgress(.braking)
            if progress >= brakeT - 0.02 { return .braking }
        }
        return .entry
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(isFullLap ? "\(matchup.circuitData.name.uppercased()) · FULL LAP" : moment.section.name.uppercased())
                    .font(.system(size: 13, weight: .black))
                    .tracking(1)
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Spacer()
                fullLapToggleButton
                controls
            }

            if isFullLap {
                fullLapCanvas
                    .frame(height: 380)
                    .background(Color.black, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.08), lineWidth: 1))

                fullLapProgressBar

                minimalDriverLegend

                fullLapLiveRow
            } else {
                modeSelector

                trackCanvas
                    .frame(height: 380)
                    .background(Color.black, in: RoundedRectangle(cornerRadius: 16))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.08), lineWidth: 1))

                minimalDriverLegend

                if mode == .eventCompare {
                    eventCompareControls
                    eventButtonsRow
                    if let ev = selectedEvent {
                        eventCompareSummary(for: ev)
                    }
                } else if mode == .driverFocus {
                    driverSelector
                    eventButtonsRow
                }

                liveTelemetryRow
            }
        }
        .padding(16)
        .background(Color(red: 0.078, green: 0.078, blue: 0.086), in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(.white.opacity(0.08), lineWidth: 1))
        .onAppear {
            lastTick = Date()
            targetProgress = nil
            isPlaying = true
        }
        .task(id: isPlaying) {
            guard isPlaying else { return }
            lastTick = Date()
            while isPlaying && !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 16_000_000) // ~60 fps
                let now = Date()
                let dt = now.timeIntervalSince(lastTick)
                lastTick = now
                if isFullLap {
                    let next = fullLapProgress + (dt * fullLapSpeed) / 18.0
                    if next >= 1.0 {
                        fullLapProgress = 1.0
                        isPlaying = false
                    } else {
                        fullLapProgress = next
                    }
                } else {
                    let next = progress + dt / playbackDuration
                    if let target = targetProgress, next >= target {
                        progress = target
                        targetProgress = nil
                        isPlaying = false
                    } else if next >= 1.0 {
                        progress = 1.0
                        targetProgress = nil
                        isPlaying = false
                    } else {
                        progress = next
                    }
                }
            }
        }
    }

    // MARK: - Mode Selector

    private var modeSelector: some View {
        HStack(spacing: 4) {
            ForEach(CornerVisualizationMode.allCases) { m in
                let isSelected = mode == m
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        mode = m
                    }
                } label: {
                    Text(m.rawValue)
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundStyle(isSelected ? .white : F1.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(isSelected ? F1.red.opacity(0.9) : F1.background, in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(isSelected ? F1.red : .white.opacity(0.06), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var fullLapToggleButton: some View {
        Button {
            isPlaying = false
            isFullLap.toggle()
        } label: {
            Text(isFullLap ? "Corner View" : "Full Lap")
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .foregroundStyle(.white)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(isFullLap ? F1.red : F1.background, in: Capsule())
                .overlay(Capsule().stroke(isFullLap ? F1.red : .white.opacity(0.15), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Controls (Play/Pause, Next, Replay)

    private var controls: some View {
        HStack(spacing: 8) {
            Button {
                if isFullLap {
                    if fullLapProgress >= 1.0 { fullLapProgress = 0.0 }
                    isPlaying.toggle()
                } else {
                    if progress >= 1.0 {
                        progress = 0.0
                    }
                    selectedEvent = nil
                    targetProgress = nil
                    isPlaying.toggle()
                }
            } label: {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(F1.background, in: Circle())
            }
            .buttonStyle(.plain)

            if isFullLap {
                Button {
                    fullLapSpeed = fullLapSpeed == 1.0 ? 2.0 : (fullLapSpeed == 2.0 ? 4.0 : 1.0)
                } label: {
                    Text("\(Int(fullLapSpeed))x")
                        .font(.system(size: 10, weight: .black, design: .monospaced))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(F1.background, in: Circle())
                }
                .buttonStyle(.plain)
            } else {
                Button {
                    advanceToNextCheckpoint()
                } label: {
                    Image(systemName: "forward.frame.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(progress >= 0.99 ? F1.muted : .white)
                        .frame(width: 28, height: 28)
                        .background(F1.background, in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(progress >= 0.99)
            }

            Button {
                if isFullLap {
                    fullLapProgress = 0.0
                    isPlaying = true
                } else {
                    progress = 0.0
                    selectedEvent = nil
                    targetProgress = nil
                    isPlaying = true
                }
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(F1.background, in: Circle())
            }
            .buttonStyle(.plain)
        }
    }

    private func advanceToNextCheckpoint() {
        let ordered: [Double] = availableEvents.map { checkpointTimelineProgress($0) }
        if let nextTarget = ordered.first(where: { $0 > progress + 0.015 }) {
            selectedEvent = nil
            targetProgress = nextTarget
            isPlaying = true
        } else if progress < 1.0 {
            selectedEvent = nil
            targetProgress = 1.0
            isPlaying = true
        }
    }

    private func seek(to event: CornerCheckpoint) {
        isPlaying = false
        targetProgress = nil
        selectedEvent = event
        progress = checkpointTimelineProgress(event)
    }

    // MARK: - Full Lap Visualization

    private var fullLapCanvas: some View {
        GeometryReader { geo in
            let circuitPath = CircuitSectionAnalyzer.loadCircuitPath(svgFileName: matchup.circuitData.svgFileName)
            if !circuitPath.isEmpty {
                let mapped = mapCoordinates(circuitPath.points, in: geo.size, padding: 26)
                let tA = fullLapDriverT(driverIndex: 0, progress: fullLapProgress)
                let tB = fullLapDriverT(driverIndex: 1, progress: fullLapProgress)
                let ptA = interpolatePoint(mapped, fraction: tA)
                let ptB = interpolatePoint(mapped, fraction: tB)

                ZStack {
                    smoothTrackPath(mapped)
                        .stroke(.white.opacity(0.12), style: StrokeStyle(lineWidth: 16, lineCap: .round, lineJoin: .round))

                    smoothTrackPath(mapped)
                        .stroke(.white.opacity(0.65), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

                    driverDot(color: matchup.colorA)
                        .position(ptA)

                    driverDot(color: matchup.colorB)
                        .position(ptB)
                }
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "map")
                        .font(.system(size: 20))
                        .foregroundStyle(F1.muted)
                    Text("Full circuit layout unavailable")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(F1.muted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    private var fullLapProgressBar: some View {
        VStack(spacing: 4) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(F1.background)
                        .frame(height: 5)
                    Capsule()
                        .fill(F1.red)
                        .frame(width: max(0, geo.size.width * fullLapProgress), height: 5)
                }
            }
            .frame(height: 5)

            HStack {
                Text("LAP PROGRESS")
                    .font(.system(size: 9, weight: .black, design: .monospaced))
                    .foregroundStyle(F1.muted)
                Spacer()
                Text("\(Int((fullLapProgress * 100).rounded()))%")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
            }
        }
    }

    private var fullLapLiveRow: some View {
        let tA = fullLapDriverT(driverIndex: 0, progress: fullLapProgress)
        let tB = fullLapDriverT(driverIndex: 1, progress: fullLapProgress)
        let speedA = flowValue(matchup.series(.speed, 0), tA)
        let speedB = flowValue(matchup.series(.speed, 1), tB)
        let brakeA = flowValue(matchup.series(.brake, 0), tA)
        let brakeB = flowValue(matchup.series(.brake, 1), tB)
        let thrA = flowValue(matchup.series(.throttle, 0), tA)
        let thrB = flowValue(matchup.series(.throttle, 1), tB)
        let gearA = flowValue(matchup.series(.gear, 0), tA)
        let gearB = flowValue(matchup.series(.gear, 1), tB)

        return HStack(spacing: 10) {
            driverLiveCard(driver: matchup.a, color: matchup.colorA, speed: speedA, brake: brakeA, throttle: thrA, gear: gearA)
            driverLiveCard(driver: matchup.b, color: matchup.colorB, speed: speedB, brake: brakeB, throttle: thrB, gear: gearB)
        }
    }

    private func fullLapDriverT(driverIndex: Int, progress: Double) -> Double {
        let durA = max(matchup.time(0, 1.0), 1.0)
        let durB = max(matchup.time(1, 1.0), 1.0)
        let maxDur = max(durA, durB)
        let elapsed = max(0, min(1, progress)) * maxDur
        let dur = driverIndex == 0 ? durA : durB
        return max(0, min(1, elapsed / dur))
    }

    // MARK: - Track Canvas with Fixed Annotations

    private var trackCanvas: some View {
        GeometryReader { geo in
            let coords = moment.section.coordinates
            if coords.count >= 2 {
                let mapped = mapCoordinates(coords, in: geo.size, padding: 36)
                let samePosActive = (mode == .eventCompare && compareBySamePosition && selectedEvent != nil)
                let fracA = samePosActive
                    ? driverFraction(driverIndex: selectedDriverIndex, timelineProgress: progress)
                    : driverFraction(driverIndex: 0, timelineProgress: progress)
                let fracB = samePosActive
                    ? driverFraction(driverIndex: selectedDriverIndex, timelineProgress: progress)
                    : driverFraction(driverIndex: 1, timelineProgress: progress)
                let ptA = interpolatePoint(mapped, fraction: fracA)
                let ptB = interpolatePoint(mapped, fraction: fracB)

                ZStack {
                    // Outer track surface
                    smoothTrackPath(mapped)
                        .stroke(.white.opacity(0.08), style: StrokeStyle(lineWidth: 28, lineCap: .round, lineJoin: .round))

                    // Driver A & Driver B smooth racing lines
                    smoothTrackPath(offsetTrackPoints(mapped, offset: 2.5))
                        .stroke(matchup.colorA.opacity(0.75), style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))

                    smoothTrackPath(offsetTrackPoints(mapped, offset: -2.5))
                        .stroke(matchup.colorB.opacity(0.75), style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))

                    // Mode-specific annotations
                    if mode == .eventCompare, let ev = selectedEvent, showAnnotations {
                        eventCompareTrackMarkers(mapped: mapped, event: ev, in: geo.size)
                    } else if mode == .driverFocus {
                        driverFocusTrackMarkers(mapped: mapped, in: geo.size)
                    }

                    // Moving Driver Indicators (Orange = A, Blue = B)
                    driverDot(color: matchup.colorA)
                        .opacity(mode == .driverFocus && selectedDriverIndex != 0 ? 0.35 : 1.0)
                        .position(ptA)

                    driverDot(color: matchup.colorB)
                        .opacity(mode == .driverFocus && selectedDriverIndex != 1 ? 0.35 : 1.0)
                        .position(ptB)
                }
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "map")
                        .font(.system(size: 20))
                        .foregroundStyle(F1.muted)
                    Text("Circuit layout schematic unavailable")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(F1.muted)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }

    @ViewBuilder
    private func eventCompareTrackMarkers(mapped: [CGPoint], event: CornerCheckpoint, in size: CGSize) -> some View {
        let label = eventShortTitle(event)
        if compareBySamePosition {
            let frac = driverEventFraction(event, driverIndex: selectedDriverIndex)
            eventLineMarker(
                mapped: mapped,
                fraction: frac,
                label: label,
                color: eventColor(event),
                side: 1,
                labelOffset: 28,
                in: size
            )
        } else if event == .entry || event == .exit {
            let frac = event == .entry ? 0.0 : 1.0
            eventLineMarker(
                mapped: mapped,
                fraction: frac,
                label: label,
                color: eventColor(event),
                side: event == .entry ? 1 : -1,
                labelOffset: 28,
                in: size
            )
        } else {
            let fracA = driverEventFraction(event, driverIndex: 0)
            let fracB = driverEventFraction(event, driverIndex: 1)
            eventLineMarker(
                mapped: mapped,
                fraction: fracA,
                label: label,
                color: matchup.colorA,
                side: 1,
                labelOffset: 30,
                in: size
            )
            eventLineMarker(
                mapped: mapped,
                fraction: fracB,
                label: label,
                color: matchup.colorB,
                side: -1,
                labelOffset: 30,
                in: size
            )
        }
    }

    @ViewBuilder
    private func driverFocusTrackMarkers(mapped: [CGPoint], in size: CGSize) -> some View {
        eventLineMarker(
            mapped: mapped,
            fraction: 0.0,
            label: "ENTRY",
            color: .white.opacity(0.9),
            side: 1,
            labelOffset: 28,
            in: size
        )

        if let bFrac = brakeFrac(for: selectedDriverIndex) {
            eventLineMarker(
                mapped: mapped,
                fraction: bFrac,
                label: "BRAKE",
                color: F1.red,
                side: -1,
                labelOffset: 30,
                in: size
            )
        }

        if let aFrac = apexFrac(for: selectedDriverIndex) {
            eventLineMarker(
                mapped: mapped,
                fraction: aFrac,
                label: "APEX",
                color: F1.purple,
                side: 1,
                labelOffset: 30,
                in: size
            )
        }

        eventLineMarker(
            mapped: mapped,
            fraction: 1.0,
            label: "EXIT",
            color: F1.green,
            side: -1,
            labelOffset: 28,
            in: size
        )
    }

    private func eventShortTitle(_ event: CornerCheckpoint) -> String {
        switch event {
        case .entry:   return "ENTRY"
        case .braking: return "BRAKE"
        case .apex:    return "APEX"
        case .exit:    return "EXIT"
        }
    }

    private func eventLineMarker(
        mapped: [CGPoint],
        fraction: Double,
        label: String,
        color: Color,
        side: CGFloat,
        labelOffset: CGFloat,
        in size: CGSize
    ) -> some View {
        let pt = interpolatePoint(mapped, fraction: fraction)
        let normal = trackNormal(mapped, fraction: fraction)
        let halfLen: CGFloat = 11
        let lineStart = CGPoint(x: pt.x - normal.x * halfLen, y: pt.y - normal.y * halfLen)
        let lineEnd = CGPoint(x: pt.x + normal.x * halfLen, y: pt.y + normal.y * halfLen)

        let rawLabelPt = CGPoint(
            x: pt.x + normal.x * side * labelOffset,
            y: pt.y + normal.y * side * labelOffset
        )
        let clampedLabelPt = CGPoint(
            x: min(max(rawLabelPt.x, 32), size.width - 32),
            y: min(max(rawLabelPt.y, 14), size.height - 14)
        )
        let anchorPt = CGPoint(
            x: pt.x + normal.x * side * halfLen,
            y: pt.y + normal.y * side * halfLen
        )

        return ZStack {
            // Subtle dashed guide line
            Path { p in
                p.move(to: anchorPt)
                p.addLine(to: clampedLabelPt)
            }
            .stroke(color.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))

            // Perpendicular event line across the track
            Path { p in
                p.move(to: lineStart)
                p.addLine(to: lineEnd)
            }
            .stroke(color.opacity(0.9), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))

            // Clean minimal text label (no floating box)
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white.opacity(0.9))
                .position(clampedLabelPt)
        }
    }

    private func trackNormal(_ pts: [CGPoint], fraction: Double) -> CGPoint {
        guard pts.count >= 2 else { return CGPoint(x: 0, y: -1) }
        let f = max(0, min(1, fraction)) * Double(pts.count - 1)
        let lo = max(0, min(pts.count - 2, Int(floor(f))))
        let hi = lo + 1
        let dx = pts[hi].x - pts[lo].x
        let dy = pts[hi].y - pts[lo].y
        let len = max(hypot(dx, dy), 1e-5)
        return CGPoint(x: -dy / len, y: dx / len)
    }

    private func offsetTrackPoints(_ pts: [CGPoint], offset: CGFloat) -> [CGPoint] {
        guard pts.count >= 2 else { return pts }
        return pts.indices.map { i in
            let lo = max(0, i - 1)
            let hi = min(pts.count - 1, i + 1)
            let dx = pts[hi].x - pts[lo].x
            let dy = pts[hi].y - pts[lo].y
            let len = max(hypot(dx, dy), 1e-5)
            let nx = -dy / len
            let ny = dx / len
            return CGPoint(x: pts[i].x + nx * offset, y: pts[i].y + ny * offset)
        }
    }

    private func smoothTrackPath(_ pts: [CGPoint]) -> Path {
        Path { p in
            guard pts.count >= 2 else { return }
            p.move(to: pts[0])
            if pts.count == 2 {
                p.addLine(to: pts[1])
                return
            }
            for i in 1..<(pts.count - 1) {
                let mid = CGPoint(
                    x: (pts[i].x + pts[i + 1].x) * 0.5,
                    y: (pts[i].y + pts[i + 1].y) * 0.5
                )
                p.addQuadCurve(to: mid, control: pts[i])
            }
            p.addLine(to: pts.last!)
        }
    }

    private func driverDot(color: Color) -> some View {
        ZStack {
            Circle()
                .fill(color.opacity(0.35))
                .frame(width: 26, height: 26)
            Circle()
                .fill(color)
                .frame(width: 13, height: 13)
                .overlay(Circle().stroke(.white, lineWidth: 1.5))
        }
    }

    // MARK: - Minimal Two-Column Driver Legend

    private var minimalDriverLegend: some View {
        HStack {
            HStack(spacing: 6) {
                Circle()
                    .fill(matchup.colorA)
                    .frame(width: 8, height: 8)
                Text(matchup.a.full)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            Spacer()
            HStack(spacing: 6) {
                Circle()
                    .fill(matchup.colorB)
                    .frame(width: 8, height: 8)
                Text(matchup.b.full)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, 4)
    }

    // MARK: - Driver Selection Control

    private var driverSelector: some View {
        HStack(spacing: 8) {
            driverSelectButton(index: 0, driver: matchup.a, color: matchup.colorA)
            driverSelectButton(index: 1, driver: matchup.b, color: matchup.colorB)
        }
    }

    private func driverSelectButton(index: Int, driver: GPDriver, color: Color) -> some View {
        let isSelected = selectedDriverIndex == index
        return Button {
            selectedDriverIndex = index
            if let ev = selectedEvent {
                seek(to: ev)
            }
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(color)
                    .frame(width: 10, height: 10)
                    .overlay(Circle().stroke(.white, lineWidth: 1))
                Text(driver.last.uppercased())
                    .font(.system(size: 12, weight: .black))
                    .tracking(0.6)
                    .foregroundStyle(isSelected ? .white : F1.muted)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 10)
            .background(isSelected ? color.opacity(0.22) : F1.background, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(isSelected ? color : .white.opacity(0.08), lineWidth: isSelected ? 1.5 : 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Event Comparison Controls

    private var eventCompareControls: some View {
        HStack(spacing: 8) {
            HStack(spacing: 4) {
                compareBasisPill(title: "INDIVIDUAL EVENT", isSelected: !compareBySamePosition) {
                    compareBySamePosition = false
                }
                compareBasisPill(title: "SAME POSITION", isSelected: compareBySamePosition) {
                    compareBySamePosition = true
                }
            }

            Button {
                showAnnotations.toggle()
            } label: {
                Image(systemName: showAnnotations ? "eye.fill" : "eye.slash.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(showAnnotations ? .white : F1.muted)
                    .frame(width: 34, height: 32)
                    .background(F1.background, in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.08), lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }

    private func compareBasisPill(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .foregroundStyle(isSelected ? .white : F1.muted)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(isSelected ? F1.surface : F1.background, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(isSelected ? .white.opacity(0.35) : .white.opacity(0.06), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func eventCompareSummary(for event: CornerCheckpoint) -> some View {
        let samples = moment.samples
        let idxA = min(max(0, Int((driverEventFraction(event, driverIndex: 0) * Double(max(1, samples.count - 1))).rounded())), max(0, samples.count - 1))
        let idxB = min(max(0, Int((driverEventFraction(event, driverIndex: 1) * Double(max(1, samples.count - 1))).rounded())), max(0, samples.count - 1))

        let valA: String
        let valB: String
        let deltaText: String

        if samples.isEmpty {
            valA = "—"
            valB = "—"
            deltaText = "—"
        } else if event == .braking {
            let dA = samples[idxA].distanceM
            let dB = samples[idxB].distanceM
            valA = "\(Int(dA.rounded())) m"
            valB = "\(Int(dB.rounded())) m"
            deltaText = "\(Int(abs(dA - dB).rounded())) m"
        } else if compareBySamePosition {
            let refIdx = selectedDriverIndex == 0 ? idxA : idxB
            let sA = samples[refIdx].speedA
            let sB = samples[refIdx].speedB
            valA = "\(Int(sA.rounded())) km/h"
            valB = "\(Int(sB.rounded())) km/h"
            deltaText = "\(Int(abs(sA - sB).rounded())) km/h"
        } else {
            let sA = samples[idxA].speedA
            let sB = samples[idxB].speedB
            valA = "\(Int(sA.rounded())) km/h"
            valB = "\(Int(sB.rounded())) km/h"
            deltaText = "\(Int(abs(sA - sB).rounded())) km/h"
        }

        let codeA = String(matchup.a.last.prefix(3)).uppercased()
        let codeB = String(matchup.b.last.prefix(3)).uppercased()
        let modeNote = compareBySamePosition ? "SAME TRACK POSITION" : "INDIVIDUAL \(eventShortTitle(event))"

        return HStack(spacing: 10) {
            Text(modeNote)
                .font(.system(size: 9, weight: .black, design: .monospaced))
                .foregroundStyle(eventColor(event))
            Spacer()
            HStack(spacing: 4) {
                Circle().fill(matchup.colorA).frame(width: 6, height: 6)
                Text("\(codeA) \(valA)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
            }
            HStack(spacing: 4) {
                Circle().fill(matchup.colorB).frame(width: 6, height: 6)
                Text("\(codeB) \(valB)")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white)
            }
            Text("Δ \(deltaText)")
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .foregroundStyle(F1.muted)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(F1.background, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(eventColor(event).opacity(0.35), lineWidth: 1))
    }

    // MARK: - Live Telemetry Readout

    private var liveTelemetryRow: some View {
        let sA = sampleAt(driverIndex: 0, timelineProgress: progress)
        let sB = sampleAt(driverIndex: 1, timelineProgress: progress)
        return HStack(spacing: 10) {
            driverLiveCard(driver: matchup.a, color: matchup.colorA, speed: sA.speedA, brake: sA.brakeA, throttle: sA.throttleA, gear: sA.gearA)
            driverLiveCard(driver: matchup.b, color: matchup.colorB, speed: sB.speedB, brake: sB.brakeB, throttle: sB.throttleB, gear: sB.gearB)
        }
    }

    private func driverLiveCard(driver: GPDriver, color: Color, speed: Double, brake: Double, throttle: Double, gear: Double) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Circle().fill(color).frame(width: 6, height: 6)
                Text(String(driver.last.prefix(3)).uppercased())
                    .font(.system(size: 11, weight: .black))
                    .foregroundStyle(.white)
                Spacer()
                if gear > 0 {
                    Text("G\(Int(gear.rounded()))")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(F1.muted)
                }
            }
            Text("\(Int(speed.rounded())) km/h")
                .font(.system(size: 16, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)

            HStack(spacing: 8) {
                if throttle > 0 || moment.samples.contains(where: { $0.throttleA > 0 || $0.throttleB > 0 }) {
                    Text("THR \(Int(throttle.rounded()))%")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(F1.green)
                }
                if brake > 0 || moment.samples.contains(where: { $0.brakeA > 0 || $0.brakeB > 0 }) {
                    Text("BRK \(Int(brake.rounded()))%")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(F1.red)
                }
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(F1.background, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.35), lineWidth: 1))
    }

    // MARK: - Simple Event Navigation Buttons

    private var eventButtonsRow: some View {
        HStack(spacing: 8) {
            ForEach(availableEvents) { event in
                eventNavButton(event)
            }
        }
    }

    private func eventNavButton(_ event: CornerCheckpoint) -> some View {
        let isSelected = activeCheckpoint == event
        let accent = eventColor(event)
        let title: String = {
            switch event {
            case .entry:   return "ENTRY"
            case .braking: return "BRAKE"
            case .apex:    return "APEX"
            case .exit:    return "EXIT"
            }
        }()

        return Button {
            seek(to: event)
        } label: {
            Text(title)
                .font(.system(size: 12, weight: .black, design: .monospaced))
                .foregroundStyle(isSelected ? .white : accent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(isSelected ? accent.opacity(0.24) : F1.background, in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(isSelected ? accent : .white.opacity(0.08), lineWidth: isSelected ? 1.5 : 1))
        }
        .buttonStyle(.plain)
    }

    private func eventColor(_ event: CornerCheckpoint) -> Color {
        switch event {
        case .entry:   return .white.opacity(0.9)
        case .braking: return F1.red
        case .apex:    return F1.purple
        case .exit:    return F1.green
        }
    }

    // MARK: - Telemetry & Coordinate Interpolation

    private func driverFraction(driverIndex: Int, timelineProgress: Double) -> Double {
        let samples = moment.samples
        guard samples.count >= 2 else { return timelineProgress }
        let t0A = samples.first!.timeA
        let t1A = samples.last!.timeA
        let t0B = samples.first!.timeB
        let t1B = samples.last!.timeB
        let durA = max(t1A - t0A, 0.01)
        let durB = max(t1B - t0B, 0.01)
        let maxDur = max(durA, durB)
        let currentElapsed = timelineProgress * maxDur

        if driverIndex == 0 {
            let targetTime = t0A + min(currentElapsed, durA)
            return fractionForTime(targetTime, in: samples.map(\.timeA))
        } else {
            let targetTime = t0B + min(currentElapsed, durB)
            return fractionForTime(targetTime, in: samples.map(\.timeB))
        }
    }

    private func fractionForTime(_ target: Double, in times: [Double]) -> Double {
        guard times.count >= 2 else { return 0 }
        if target <= times.first! { return 0 }
        if target >= times.last! { return 1 }
        for i in 1..<times.count {
            if times[i] >= target {
                let dt = max(times[i] - times[i - 1], 1e-6)
                let local = (target - times[i - 1]) / dt
                return (Double(i - 1) + local) / Double(times.count - 1)
            }
        }
        return 1
    }

    private func sampleAt(driverIndex: Int, timelineProgress: Double) -> AlignedTelemetryPoint {
        let samples = moment.samples
        guard !samples.isEmpty else {
            return AlignedTelemetryPoint(t: 0, distanceM: 0, speedA: 0, speedB: 0, brakeA: 0, brakeB: 0, throttleA: 0, throttleB: 0, gearA: 0, gearB: 0, rpmA: 0, rpmB: 0, timeA: 0, timeB: 0)
        }
        guard samples.count >= 2 else { return samples[0] }
        let frac = driverFraction(driverIndex: driverIndex, timelineProgress: timelineProgress)
        let f = max(0, min(1, frac)) * Double(samples.count - 1)
        let lo = Int(floor(f))
        let hi = min(samples.count - 1, lo + 1)
        let t = f - Double(lo)
        let a = samples[lo]
        let b = samples[hi]
        return AlignedTelemetryPoint(
            t: a.t + (b.t - a.t) * t,
            distanceM: a.distanceM + (b.distanceM - a.distanceM) * t,
            speedA: a.speedA + (b.speedA - a.speedA) * t,
            speedB: a.speedB + (b.speedB - a.speedB) * t,
            brakeA: a.brakeA + (b.brakeA - a.brakeA) * t,
            brakeB: a.brakeB + (b.brakeB - a.brakeB) * t,
            throttleA: a.throttleA + (b.throttleA - a.throttleA) * t,
            throttleB: a.throttleB + (b.throttleB - a.throttleB) * t,
            gearA: (a.gearA + (b.gearA - a.gearA) * t).rounded(),
            gearB: (a.gearB + (b.gearB - a.gearB) * t).rounded(),
            rpmA: a.rpmA + (b.rpmA - a.rpmA) * t,
            rpmB: a.rpmB + (b.rpmB - a.rpmB) * t,
            timeA: a.timeA + (b.timeA - a.timeA) * t,
            timeB: a.timeB + (b.timeB - a.timeB) * t
        )
    }

    private func mapCoordinates(_ coords: [CGPoint], in size: CGSize, padding: CGFloat) -> [CGPoint] {
        let minX = coords.map(\.x).min() ?? 0
        let maxX = coords.map(\.x).max() ?? 1
        let minY = coords.map(\.y).min() ?? 0
        let maxY = coords.map(\.y).max() ?? 1
        let spanX = max(maxX - minX, 1e-5)
        let spanY = max(maxY - minY, 1e-5)
        let availW = max(size.width - padding * 2, 10)
        let availH = max(size.height - padding * 2, 10)
        let scale = min(availW / spanX, availH / spanY)
        let offsetX = (size.width - spanX * scale) * 0.5
        let offsetY = (size.height - spanY * scale) * 0.5
        return coords.map { pt in
            CGPoint(
                x: offsetX + (pt.x - minX) * scale,
                y: offsetY + (pt.y - minY) * scale
            )
        }
    }

    private func interpolatePoint(_ pts: [CGPoint], fraction: Double) -> CGPoint {
        guard pts.count >= 2 else { return pts.first ?? .zero }
        let f = max(0, min(1, fraction)) * Double(pts.count - 1)
        let lo = Int(floor(f))
        let hi = min(pts.count - 1, lo + 1)
        let t = CGFloat(f - Double(lo))
        return CGPoint(
            x: pts[lo].x + (pts[hi].x - pts[lo].x) * t,
            y: pts[lo].y + (pts[hi].y - pts[lo].y) * t
        )
    }
}
