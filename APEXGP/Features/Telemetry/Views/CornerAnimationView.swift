import SwiftUI

struct CornerAnimationView: View {
    let moment: KeyMoment
    let matchup: Matchup

    @State private var progress: Double = 0.0 // 0...1 along comparison timeline
    @State private var isPlaying: Bool = true
    @State private var lastTick: Date = Date()

    private let playbackDuration: Double = 5.0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(moment.section.name.uppercased())
                    .font(.system(size: 13, weight: .black))
                    .tracking(1)
                    .foregroundStyle(.white)
                Spacer()
                controls
            }

            trackCanvas
                .frame(height: 170)
                .background(F1.background, in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.08), lineWidth: 1))

            liveTelemetryRow
        }
        .padding(14)
        .background(F1.surface, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(.white.opacity(0.08), lineWidth: 1))
        .onAppear {
            lastTick = Date()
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
                let next = progress + dt / playbackDuration
                if next >= 1.0 {
                    progress = 1.0
                    isPlaying = false
                } else {
                    progress = next
                }
            }
        }
    }

    private var controls: some View {
        HStack(spacing: 8) {
            Button {
                if progress >= 1.0 { progress = 0.0 }
                isPlaying.toggle()
            } label: {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(F1.background, in: Circle())
            }
            .buttonStyle(.plain)

            Button {
                progress = 0.0
                isPlaying = true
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

    private var trackCanvas: some View {
        GeometryReader { geo in
            let coords = moment.section.coordinates
            if coords.count >= 2 {
                let mapped = mapCoordinates(coords, in: geo.size, padding: 24)
                let fracA = driverFraction(driverIndex: 0, timelineProgress: progress)
                let fracB = driverFraction(driverIndex: 1, timelineProgress: progress)
                let ptA = interpolatePoint(mapped, fraction: fracA)
                let ptB = interpolatePoint(mapped, fraction: fracB)

                ZStack {
                    Path { p in
                        p.move(to: mapped[0])
                        for pt in mapped.dropFirst() { p.addLine(to: pt) }
                    }
                    .stroke(.white.opacity(0.14), style: StrokeStyle(lineWidth: 14, lineCap: .round, lineJoin: .round))

                    Path { p in
                        p.move(to: mapped[0])
                        for pt in mapped.dropFirst() { p.addLine(to: pt) }
                    }
                    .stroke(.white.opacity(0.65), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

                    driverDot(color: matchup.colorA, label: String(matchup.a.last.prefix(3)).uppercased())
                        .position(ptA)

                    driverDot(color: matchup.colorB, label: String(matchup.b.last.prefix(3)).uppercased())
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

    private func driverDot(color: Color, label: String) -> some View {
        ZStack {
            Circle()
                .fill(color.opacity(0.35))
                .frame(width: 22, height: 22)
            Circle()
                .fill(color)
                .frame(width: 11, height: 11)
                .overlay(Circle().stroke(.white, lineWidth: 1.5))
            Text(label)
                .font(.system(size: 8, weight: .black, design: .monospaced))
                .foregroundStyle(.white)
                .offset(y: -16)
        }
    }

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
        let frac = driverFraction(driverIndex: driverIndex, timelineProgress: timelineProgress)
        let idx = min(samples.count - 1, max(0, Int((frac * Double(samples.count - 1)).rounded())))
        return samples[idx]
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
