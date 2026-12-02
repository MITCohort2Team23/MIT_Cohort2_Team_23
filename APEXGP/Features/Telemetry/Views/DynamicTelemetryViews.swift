import SwiftUI

private let driverAColor = Color(hex: "FF8A24")
private let driverBColor = Color(hex: "22D3C5")

struct QualifyingTelemetryResultsView: View {
    @Bindable var model: TelemetryModel
    let matchup: Matchup
    let onBack: () -> Void
    let onMoment: (KeyMoment) -> Void

    @State private var selectedMomentID: String?
    @State private var selectedDistanceM: Double?
    @State private var selectedMetric: FlowMetric = .speed

    private let comparisonEngine = TelemetryComparisonEngine()
    private let detector = KeyMomentDetectionEngine()

    private var comparison: TelemetryComparison? {
        comparisonEngine.comparison(from: matchup)
    }

    private var moments: [KeyMoment] {
        guard let comparison else { return [] }
        return (try? detector.detect(in: comparison)) ?? []
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                header
                dataStatus
                if let comparison {
                    if comparison.driverA.availableChannels.contains(.speed),
                       comparison.driverB.availableChannels.contains(.speed) {
                        lapSummary(comparison)
                        TelemetryGraphView(
                            comparison: comparison,
                            moments: moments,
                            metric: $selectedMetric,
                            selectedDistanceM: selectedDistanceM,
                            onSelectDistance: selectDistance
                        )
                        circuitSection(comparison)
                        sessionDetails(comparison)
                        liveTelemetry
                        momentsSection(comparison)
                    } else {
                        unavailableCard(
                            title: "Speed telemetry unavailable",
                            detail: "The provider did not return valid speed channels for both selected drivers."
                        )
                    }
                } else {
                    unavailableCard(
                        title: "Qualifying telemetry unavailable",
                        detail: "No valid lap telemetry is available for this driver pair and session."
                    )
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .onDisappear { model.stopLivePolling() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(action: onBack) {
                Label("DRIVERS", systemImage: "chevron.left")
                    .font(.system(size: 12, weight: .bold))
                    .tracking(0.7)
                    .foregroundStyle(F1.red)
            }
            .buttonStyle(.plain)

            Text(matchup.circuit.name.uppercased())
                .font(.system(size: 10, weight: .bold))
                .tracking(1.1)
                .foregroundStyle(F1.red)
                .lineLimit(1)
            Text(["Q", "SQ", "SS"].contains(matchup.sessionCode.uppercased()) ? "QUALIFYING TELEMETRY" : "SESSION TELEMETRY")
                .font(.system(size: 27, weight: .black))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.75)
                .lineLimit(1)
            Text(matchup.sessionTitle)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(F1.muted)
        }
    }

    @ViewBuilder
    private var dataStatus: some View {
        if matchup.isPlaceholder {
            unavailableCard(title: "Loading telemetry", detail: "Waiting for the selected session data.")
        } else {
            HStack(spacing: 7) {
                Image(systemName: "checkmark.icloud")
                Text("\(matchup.dataStatus.rawValue) · \(matchup.provider.rawValue.uppercased())")
            }
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(F1.muted)
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(F1.surface, in: Capsule())
            .overlay(Capsule().stroke(.white.opacity(0.1), lineWidth: 1))
        }
    }

    private func lapSummary(_ comparison: TelemetryComparison) -> some View {
        HStack(spacing: 10) {
            lapChip(driver: comparison.driverA, color: driverAColor)
            lapChip(driver: comparison.driverB, color: driverBColor)
        }
    }

    private func lapChip(driver: DriverTelemetry, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(driver.driverName)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(color)
                .lineLimit(1)
            HStack {
                Text(driver.lapNumber.map { "LAP \($0)" } ?? "FASTEST VALID LAP")
                Spacer(minLength: 4)
                Text(driver.lapTimeS.map { String(format: "%d:%06.3f", Int($0) / 60, $0.truncatingRemainder(dividingBy: 60)) } ?? "--:--.---")
                    .monospacedDigit()
            }
            .font(.system(size: 9, weight: .semibold))
            .foregroundStyle(F1.muted)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(F1.surface, in: RoundedRectangle(cornerRadius: 13))
        .overlay(RoundedRectangle(cornerRadius: 13).stroke(color.opacity(0.35), lineWidth: 1))
    }

    private func circuitSection(_ comparison: TelemetryComparison) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("CIRCUIT", detail: comparison.geometry?.source ?? "No position data")
            if let geometry = comparison.geometry, geometry.isDrawable {
                TrackVisualizationView(
                    geometry: geometry,
                    highlightedRange: selectedMoment.map { $0.distanceStartM...$0.distanceEndM },
                    selectedDistanceM: selectedDistanceM,
                    onSelectDistance: selectDistance
                )
                .frame(height: 190)
                .padding(12)
                .background(F1.surface, in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.09), lineWidth: 1))
                HStack(spacing: 8) {
                    driverLegend(comparison.driverA.driverName, driverAColor)
                    driverLegend(comparison.driverB.driverName, driverBColor)
                }
            } else {
                unavailableCard(
                    title: "Circuit coordinates unavailable",
                    detail: "This provider response contains lap telemetry but no verified track-position data for this session."
                )
            }
        }
    }

    private func momentsSection(_ comparison: TelemetryComparison) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("KEY MOMENTS", detail: "\(moments.count) detected")
            if !comparison.hasMeasuredDistance {
                unavailableCard(
                    title: "Distance-based analysis unavailable",
                    detail: "This provider supplies telemetry but not measured lap distance. The chart uses an estimate from speed samples; no corner or time-gain events are inferred."
                )
            } else if moments.isEmpty {
                unavailableCard(
                    title: "No significant events detected",
                    detail: "The available telemetry did not meet the configured event thresholds. Missing channels are not inferred."
                )
            } else {
                ForEach(moments) { moment in
                    KeyMomentCardView(
                        moment: moment,
                        driverAName: comparison.driverA.driverName,
                        driverBName: comparison.driverB.driverName,
                        isSelected: selectedMomentID == moment.id
                    ) {
                        selectedMomentID = moment.id
                        selectedDistanceM = moment.distanceMidpointM
                        onMoment(moment)
                    }
                    .onTapGesture {
                        selectedMomentID = moment.id
                        selectedDistanceM = moment.distanceMidpointM
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func sessionDetails(_ comparison: TelemetryComparison) -> some View {
        let hasDetails = matchup.lapSummaries.contains { !$0.isEmpty } || matchup.tyreStints.contains { !$0.isEmpty }
        if hasDetails {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("SESSION DETAILS", detail: "Recorded lap and tyre data")
                ForEach(0..<2, id: \.self) { index in
                    let driver = index == 0 ? comparison.driverA : comparison.driverB
                    let selectedLap = matchup.lapSummaries[index].first { $0.lapNumber == driver.lapNumber }
                    VStack(alignment: .leading, spacing: 7) {
                        Text(driver.driverName)
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(index == 0 ? driverAColor : driverBColor)
                        if let selectedLap {
                            HStack(spacing: 8) {
                                sectorValue("S1", selectedLap.sector1S)
                                sectorValue("S2", selectedLap.sector2S)
                                sectorValue("S3", selectedLap.sector3S)
                                Spacer()
                                Text(selectedLap.compound ?? "TYRES —")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(F1.muted)
                            }
                        }
                        if let stint = matchup.tyreStints[index].last {
                            Text("\(stint.compound) · stint \(stint.stintNumber) · lap \(stint.lapStart)–\(stint.lapEnd)")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(F1.muted)
                        }
                    }
                    .padding(10)
                    .background(.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 11))
                }
            }
            .padding(12)
            .background(F1.surface, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.08), lineWidth: 1))
        }
    }

    private func sectorValue(_ title: String, _ value: Double?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 8, weight: .bold)).foregroundStyle(F1.muted)
            Text(value.map { String(format: "%.3f", $0) } ?? "--")
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white)
        }
    }

    @ViewBuilder
    private var liveTelemetry: some View {
        if matchup.isLive {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    sectionTitle("LIVE CAR DATA", detail: model.isLiveStreaming ? "Streaming" : "Paused")
                    Spacer()
                    Button(model.isLiveStreaming ? "Pause" : "Resume") { model.toggleLiveStreaming() }
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(F1.red)
                }
                liveStatusRow(model.liveStatusA, name: matchup.a.full, color: driverAColor)
                liveStatusRow(model.liveStatusB, name: matchup.b.full, color: driverBColor)
                if let error = model.liveError {
                    Text(error).font(.system(size: 9)).foregroundStyle(F1.muted)
                }
            }
            .padding(12)
            .background(F1.surface, in: RoundedRectangle(cornerRadius: 16))
        }
    }

    private func liveStatusRow(_ status: LiveCarStatus?, name: String, color: Color) -> some View {
        HStack {
            Text(name).font(.system(size: 10, weight: .bold)).foregroundStyle(color)
            Spacer()
            Text(status.map { "\(Int($0.sample.speed)) km/h · G\(Int($0.sample.gear))" } ?? "Waiting for live sample")
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .foregroundStyle(.white)
        }
    }

    private var selectedMoment: KeyMoment? {
        moments.first { $0.id == selectedMomentID }
    }

    private func selectDistance(_ distance: Double) {
        selectedDistanceM = distance
        let nearest = moments.min { abs($0.distanceMidpointM - distance) < abs($1.distanceMidpointM - distance) }
        if let nearest,
           distance >= nearest.distanceStartM - 80,
           distance <= nearest.distanceEndM + 80 {
            selectedMomentID = nearest.id
        }
    }

    private func sectionTitle(_ title: String, detail: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 12, weight: .black))
                .tracking(1)
                .foregroundStyle(.white)
            Spacer()
            Text(detail)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(F1.muted)
        }
    }

    private func driverLegend(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(title).font(.system(size: 9, weight: .semibold)).foregroundStyle(F1.muted)
        }
    }

    private func unavailableCard(title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: "exclamationmark.triangle")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white)
            Text(detail)
                .font(.system(size: 11, weight: .regular))
                .foregroundStyle(F1.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(13)
        .background(F1.surface, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(F1.yellow.opacity(0.25), lineWidth: 1))
    }
}

struct TelemetryGraphView: View {
    let comparison: TelemetryComparison
    let moments: [KeyMoment]
    @Binding var metric: FlowMetric
    let selectedDistanceM: Double?
    let onSelectDistance: (Double) -> Void

    private var range: ClosedRange<Double> {
        let start = max(comparison.driverA.samples.first?.distanceM ?? 0, comparison.driverB.samples.first?.distanceM ?? 0)
        let end = min(comparison.driverA.samples.last?.distanceM ?? 0, comparison.driverB.samples.last?.distanceM ?? 0)
        return start...max(start + 1, end)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("\(metric.rawValue.uppercased()) TRACE")
                    .font(.system(size: 12, weight: .black))
                    .tracking(1)
                    .foregroundStyle(.white)
                Spacer()
                Text(metric.unit)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(F1.muted)
            }
            Text(comparison.distanceSource)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(F1.muted)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(availableMetrics, id: \.self) { option in
                        Button { metric = option } label: {
                            Text(option.rawValue.uppercased())
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(metric == option ? .white : F1.muted)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 6)
                                .background(metric == option ? F1.red.opacity(0.7) : F1.surfaceHi, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            GeometryReader { proxy in
                Canvas { context, size in
                    drawGrid(in: &context, size: size)
                    drawMomentRanges(in: &context, size: size)
                    drawTrace(comparison.driverA.samples, color: driverAColor, in: &context, size: size)
                    drawTrace(comparison.driverB.samples, color: driverBColor, in: &context, size: size)
                    if let selectedDistanceM {
                        let x = xPosition(selectedDistanceM, width: size.width)
                        var selection = Path()
                        selection.move(to: CGPoint(x: x, y: 0))
                        selection.addLine(to: CGPoint(x: x, y: size.height))
                        context.stroke(selection, with: .color(.white.opacity(0.7)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                    }

                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onEnded { value in
                    let fraction = min(1, max(0, value.location.x / max(proxy.size.width, 1)))
                    onSelectDistance(range.lowerBound + (range.upperBound - range.lowerBound) * fraction)
                })
            }
            .frame(height: 170)
            HStack {
                Text("0 m")
                Spacer()
                Text("\(Int(range.upperBound.rounded())) m")
            }
            .font(.system(size: 9, weight: .medium, design: .monospaced))
            .foregroundStyle(F1.muted)
            HStack(spacing: 12) {
                legend(comparison.driverA.driverName, driverAColor)
                legend(comparison.driverB.driverName, driverBColor)
                legend("Detected event", F1.purple)
            }
        }
        .padding(13)
        .background(F1.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.09), lineWidth: 1))
    }

    private var availableMetrics: [FlowMetric] {
        FlowMetric.allCases.filter { metric in
            guard let channel = channel(for: metric) else { return false }
            return comparison.driverA.availableChannels.contains(channel)
                && comparison.driverB.availableChannels.contains(channel)
        }
    }

    private func channel(for metric: FlowMetric) -> TelemetryChannel? {
        switch metric {
        case .speed: .speed
        case .brake: .brake
        case .throttle: .throttle
        case .drs: .drs
        case .rpm: .rpm
        case .gear: .gear
        case .tyrePerformance: nil
        }
    }

    private func drawGrid(in context: inout GraphicsContext, size: CGSize) {
        for index in 0...4 {
            let y = size.height * CGFloat(index) / 4
            var line = Path()
            line.move(to: CGPoint(x: 0, y: y))
            line.addLine(to: CGPoint(x: size.width, y: y))
            context.stroke(line, with: .color(.white.opacity(0.08)), lineWidth: 1)
        }
    }

    private func drawMomentRanges(in context: inout GraphicsContext, size: CGSize) {
        for moment in moments {
            let start = xPosition(moment.distanceStartM, width: size.width)
            let end = xPosition(moment.distanceEndM, width: size.width)
            let rect = CGRect(x: min(start, end), y: 0, width: max(2, abs(end - start)), height: size.height)
            context.fill(Path(rect), with: .color(F1.purple.opacity(0.12)))
        }
    }

    private func drawTrace(
        _ samples: [TelemetrySample],
        color: Color,
        in context: inout GraphicsContext,
        size: CGSize
    ) {
        guard samples.count >= 2 else { return }
        var path = Path()
        var moved = false
        for sample in samples {
            guard sample.distanceM >= range.lowerBound && sample.distanceM <= range.upperBound,
                  let value = metricValue(sample) else {
                moved = false
                continue
            }
            let point = CGPoint(x: xPosition(sample.distanceM, width: size.width), y: yPosition(value, height: size.height))
            if moved { path.addLine(to: point) } else { path.move(to: point); moved = true }
        }
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
    }

    private func metricValue(_ sample: TelemetrySample) -> Double? {
        switch metric {
        case .speed: sample.speedKmh
        case .brake: sample.brakePercent
        case .throttle: sample.throttlePercent
        case .drs: sample.drs
        case .rpm: sample.rpm
        case .gear: sample.gear
        case .tyrePerformance: nil
        }
    }

    private func xPosition(_ distance: Double, width: CGFloat) -> CGFloat {
        let span = max(range.upperBound - range.lowerBound, 1)
        return CGFloat((distance - range.lowerBound) / span) * width
    }

    private func yPosition(_ speed: Double, height: CGFloat) -> CGFloat {
        let bounds = metric.yRange
        let clamped = min(bounds.upperBound, max(bounds.lowerBound, speed))
        return height * (1 - CGFloat((clamped - bounds.lowerBound) / (bounds.upperBound - bounds.lowerBound)))
    }

    private func legend(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            Capsule().fill(color).frame(width: 10, height: 3)
            Text(title).font(.system(size: 9, weight: .semibold)).foregroundStyle(F1.muted).lineLimit(1)
        }
    }
}

struct KeyMomentCardView: View {
    let moment: KeyMoment
    let driverAName: String
    let driverBName: String
    let isSelected: Bool
    let action: () -> Void

    private var advantageName: String? {
        if moment.advantageDriverCode == moment.driverACode { return driverAName }
        if moment.advantageDriverCode == moment.driverBCode { return driverBName }
        return nil
    }

    private var values: String {
        switch moment.kind {
        case .speedAdvantage, .minimumCornerSpeed, .topSpeed:
            guard let a = moment.driverAValue, let b = moment.driverBValue else { return "Values unavailable" }
            return "\(driverAName) \(Int(a.rounded())) · \(driverBName) \(Int(b.rounded())) km/h"
        case .brakingPoint:
            guard let a = moment.driverAValue, let b = moment.driverBValue else { return "Brake values unavailable" }
            return "\(driverAName) \(Int(a.rounded())) m · \(driverBName) \(Int(b.rounded())) m"
        case .cornerExit, .accelerationAdvantage:
            guard let a = moment.driverAValue, let b = moment.driverBValue else { return "Exit values unavailable" }
            return "\(driverAName) \(String(format: "%+.0f", a)) · \(driverBName) \(String(format: "%+.0f", b)) km/h"
        case .lapTimeChange:
            guard let start = moment.timeDeltaStartS, let end = moment.timeDeltaEndS else { return "Elapsed time unavailable" }
            return "A − B: \(String(format: "%+.3f", start)) s → \(String(format: "%+.3f", end)) s"
        }
    }

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 8) {
                    Image(systemName: moment.kind.symbol)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(F1.purple)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(moment.kind.title)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                        Text("\(moment.sectionName) · \(Int(moment.distanceStartM.rounded()))–\(Int(moment.distanceEndM.rounded())) m")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(F1.muted)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(F1.muted)
                }
                Text(values)
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(2)
                if let advantageName {
                    Text("\(advantageName) advantage · Δ \(String(format: "%.1f", moment.difference ?? 0)) \(moment.unit)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(driverColor(for: advantageName))
                } else if moment.kind == .brakingPoint {
                    Text("Earlier/later braking point · Δ \(Int((moment.difference ?? 0).rounded())) m")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(F1.muted)
                }
            }
            .padding(13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(F1.surface, in: RoundedRectangle(cornerRadius: 15))
            .overlay(RoundedRectangle(cornerRadius: 15).stroke(isSelected ? F1.purple : .white.opacity(0.09), lineWidth: isSelected ? 1.4 : 1))
        }
        .buttonStyle(.plain)
    }

    private func driverColor(for name: String) -> Color {
        name == driverAName ? driverAColor : driverBColor
    }
}

struct TrackVisualizationView: View {
    let geometry: CircuitGeometry
    var highlightedRange: ClosedRange<Double>? = nil
    var selectedDistanceM: Double? = nil
    var driverADistanceM: Double? = nil
    var driverBDistanceM: Double? = nil
    var brakingDistanceA: Double? = nil
    var brakingDistanceB: Double? = nil
    var apexDistanceM: Double? = nil
    var exitDistanceM: Double? = nil
    var onSelectDistance: ((Double) -> Void)? = nil

    private var xBounds: ClosedRange<Double> {
        let values = geometry.coordinates.map(\.x)
        return (values.min() ?? 0)...(values.max() ?? 1)
    }
    private var yBounds: ClosedRange<Double> {
        let values = geometry.coordinates.map(\.y)
        return (values.min() ?? 0)...(values.max() ?? 1)
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Canvas { context, size in
                    let points = geometry.coordinates.map { point($0, size: size) }
                    guard points.count > 1 else { return }
                    var full = Path()
                    full.move(to: points[0])
                    for point in points.dropFirst() { full.addLine(to: point) }
                    context.stroke(full, with: .color(.white.opacity(0.28)), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
                    context.stroke(full, with: .color(.white.opacity(0.65)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))

                    if let highlightedRange {
                        let section = sectionPath(in: highlightedRange, size: size)
                        context.stroke(section, with: .color(F1.purple), style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                    }
                    for corner in geometry.corners {
                        let location = point(x: corner.x, y: corner.y, size: size)
                        let marker = Path(ellipseIn: CGRect(x: location.x - 3, y: location.y - 3, width: 6, height: 6))
                        context.fill(marker, with: .color(F1.red))
                        context.draw(
                            Text(corner.number)
                                .font(.system(size: 7, weight: .bold))
                                .foregroundColor(.white),
                            at: CGPoint(x: location.x + 7, y: location.y - 6)
                        )
                    }
                }
                if let driverADistanceM, let location = point(at: driverADistanceM, size: proxy.size) {
                    driverMarker(color: driverAColor).position(location)
                }
                if let driverBDistanceM, let location = point(at: driverBDistanceM, size: proxy.size) {
                    driverMarker(color: driverBColor).position(location)
                }
                if let selectedDistanceM, let location = point(at: selectedDistanceM, size: proxy.size) {
                    Circle()
                        .stroke(.white, lineWidth: 1.5)
                        .frame(width: 11, height: 11)
                        .position(location)
                }
                if let brakingDistanceA, let location = point(at: brakingDistanceA, size: proxy.size) {
                    pointMarker("A", color: driverAColor).position(location)
                }
                if let brakingDistanceB, let location = point(at: brakingDistanceB, size: proxy.size) {
                    pointMarker("B", color: driverBColor).position(location)
                }
                if let apexDistanceM, let location = point(at: apexDistanceM, size: proxy.size) {
                    pointMarker("A", color: F1.yellow).position(location)
                }
                if let exitDistanceM, let location = point(at: exitDistanceM, size: proxy.size) {
                    pointMarker("E", color: F1.green).position(location)
                }
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onEnded { value in
                guard onSelectDistance != nil, let nearest = nearestCoordinate(to: value.location, size: proxy.size) else { return }
                onSelectDistance?(nearest.distanceM)
            })
        }
    }

    private func driverMarker(color: Color) -> some View {
        Image(systemName: "car.side.fill")
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(.black)
            .frame(width: 23, height: 18)
            .background(color, in: Capsule())
            .overlay(Capsule().stroke(.black.opacity(0.7), lineWidth: 1))
            .shadow(color: color.opacity(0.75), radius: 5)
    }

    private func pointMarker(_ label: String, color: Color) -> some View {
        Text(label)
            .font(.system(size: 7, weight: .black))
            .foregroundStyle(.black)
            .frame(width: 14, height: 14)
            .background(color, in: Circle())
            .overlay(Circle().stroke(.black.opacity(0.75), lineWidth: 0.8))
    }

    private func point(_ coordinate: TrackCoordinate, size: CGSize) -> CGPoint {
        point(x: coordinate.x, y: coordinate.y, size: size)
    }

    private func point(x: Double, y: Double, size: CGSize) -> CGPoint {
        let width = max(xBounds.upperBound - xBounds.lowerBound, 1)
        let height = max(yBounds.upperBound - yBounds.lowerBound, 1)
        let scale = min((size.width - 24) / width, (size.height - 24) / height)
        let drawWidth = width * scale
        let drawHeight = height * scale
        return CGPoint(
            x: (size.width - drawWidth) / 2 + CGFloat((x - xBounds.lowerBound) * scale),
            y: (size.height - drawHeight) / 2 + CGFloat((yBounds.upperBound - y) * scale)
        )
    }

    private func point(at distance: Double, size: CGSize) -> CGPoint? {
        guard let lowerIndex = geometry.coordinates.lastIndex(where: { $0.distanceM <= distance }),
              let upperIndex = geometry.coordinates.firstIndex(where: { $0.distanceM >= distance }) else { return nil }
        let lower = geometry.coordinates[lowerIndex]
        let upper = geometry.coordinates[upperIndex]
        guard upper.distanceM > lower.distanceM else { return point(lower, size: size) }
        let fraction = (distance - lower.distanceM) / (upper.distanceM - lower.distanceM)
        return point(
            x: lower.x + (upper.x - lower.x) * fraction,
            y: lower.y + (upper.y - lower.y) * fraction,
            size: size
        )
    }

    private func sectionPath(in range: ClosedRange<Double>, size: CGSize) -> Path {
        var path = Path()
        if let start = point(at: range.lowerBound, size: size) {
            path.move(to: start)
        } else {
            return path
        }
        for coordinate in geometry.coordinates where coordinate.distanceM >= range.lowerBound && coordinate.distanceM <= range.upperBound {
            let location = point(coordinate, size: size)
            path.addLine(to: location)
        }
        if let end = point(at: range.upperBound, size: size) { path.addLine(to: end) }
        return path
    }

    private func nearestCoordinate(to location: CGPoint, size: CGSize) -> TrackCoordinate? {
        geometry.coordinates.min {
            let a = point($0, size: size)
            let b = point($1, size: size)
            return hypot(a.x - location.x, a.y - location.y) < hypot(b.x - location.x, b.y - location.y)
        }
    }
}

struct KeyMomentDetailView: View {
    let moment: KeyMoment
    let comparison: TelemetryComparison
    let onBack: () -> Void

    @State private var isPlaying = false
    @State private var playStartDate = Date()
    @State private var pausedProgress = 0.0
    private let animationDuration = 4.0
    private let explanationService = AIExplanationService()
    private let comparisonEngine = TelemetryComparisonEngine()

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                Button(action: onBack) {
                    Label("KEY MOMENTS", systemImage: "chevron.left")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(F1.red)
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 5) {
                    Text("\(moment.sectionName.uppercased()) · \(moment.kind.title.uppercased())")
                        .font(.system(size: 10, weight: .black))
                        .tracking(0.9)
                        .foregroundStyle(F1.purple)
                    Text(comparison.sessionTitle)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                }

                if let geometry = comparison.geometry, geometry.isDrawable {
                    if canAnimate {
                        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isPlaying)) { timeline in
                            let progress = progress(at: timeline.date)
                            VStack(spacing: 10) {
                                trackView(geometry, progress: progress)
                                HStack(spacing: 6) {
                                    driverLegend(comparison.driverA.driverName, driverAColor)
                                    driverLegend(comparison.driverB.driverName, driverBColor)
                                }
                                HStack {
                                    Text("\(Int(moment.distanceStartM.rounded())) m")
                                    Spacer()
                                    Button {
                                        pausedProgress = 0
                                        playStartDate = Date()
                                        isPlaying = true
                                    } label: {
                                        Label("Restart", systemImage: "arrow.counterclockwise")
                                    }
                                    .buttonStyle(.plain)
                                    .foregroundStyle(F1.muted)
                                    Button {
                                        if progress >= 1 {
                                            pausedProgress = 0
                                            playStartDate = Date()
                                            isPlaying = true
                                        } else if isPlaying {
                                            pausedProgress = progress
                                            isPlaying = false
                                        } else {
                                            playStartDate = timeline.date.addingTimeInterval(-pausedProgress * animationDuration)
                                            isPlaying = true
                                        }
                                    } label: {
                                        Label(progress >= 1 ? "Replay" : (isPlaying ? "Pause" : "Play"),
                                              systemImage: progress >= 1 ? "arrow.counterclockwise" : (isPlaying ? "pause.fill" : "play.fill"))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(F1.redGradient, in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                    Spacer()
                                    Text("\(Int(moment.distanceEndM.rounded())) m")
                                }
                                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                                .foregroundStyle(F1.muted)
                            }
                            .onChange(of: progress) { _, value in
                                if value >= 1, isPlaying {
                                    pausedProgress = 1
                                    isPlaying = false
                                }
                            }
                        }
                    } else {
                        trackView(geometry, progress: nil)
                        Label("Animation unavailable: sample timing is incomplete for both drivers.", systemImage: "clock")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(F1.muted)
                    }
                } else {
                    unavailableGeometry
                }

                telemetryValues
                explanation
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .onDisappear { isPlaying = false }
    }

    private var telemetryValues: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("MEASURED TELEMETRY")
                .font(.system(size: 11, weight: .black))
                .tracking(0.9)
                .foregroundStyle(.white)
            if moment.kind == .lapTimeChange {
                if let start = moment.timeDeltaStartS, let end = moment.timeDeltaEndS {
                    labeledValue("Elapsed delta (A − B)", "\(String(format: "%+.3f", start)) s → \(String(format: "%+.3f", end)) s", color: F1.purple)
                }
            } else {
                valueRow(comparison.driverA.driverName, value: moment.driverAValue, color: driverAColor)
                valueRow(comparison.driverB.driverName, value: moment.driverBValue, color: driverBColor)
            }
            if moment.kind == .cornerExit {
                let endDistance = moment.distanceEndM
                if let speedA = comparisonEngine.value(at: endDistance, in: comparison.driverA.samples, channel: \.speedKmh),
                   let speedB = comparisonEngine.value(at: endDistance, in: comparison.driverB.samples, channel: \.speedKmh) {
                    labeledValue("Speed at exit +\(Int((endDistance - moment.distanceStartM).rounded())) m",
                                 "\(Int(speedA.rounded())) · \(Int(speedB.rounded())) km/h",
                                 color: .white)
                }
            }
            if moment.kind != .lapTimeChange, let difference = moment.difference {
                Text("Difference: \(String(format: "%.2f", difference)) \(moment.unit)")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(F1.purple)
            }
        }
        .padding(13)
        .background(F1.surface, in: RoundedRectangle(cornerRadius: 15))
    }

    private var explanation: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("TELEMETRY EXPLANATION")
                .font(.system(size: 10, weight: .black))
                .tracking(0.9)
                .foregroundStyle(F1.red)
            Text(explanationService.explanation(for: moment, comparison: comparison))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)
            Text("Generated from measured event data; no external AI values are used.")
                .font(.system(size: 9, weight: .regular))
                .foregroundStyle(F1.muted)
        }
        .padding(13)
        .background(F1.surface, in: RoundedRectangle(cornerRadius: 15))
    }

    private var canAnimate: Bool {
        let start = moment.distanceStartM
        let end = moment.distanceEndM
        return comparisonEngine.value(at: start, in: comparison.driverA.samples, channel: \.elapsedTimeS) != nil
            && comparisonEngine.value(at: end, in: comparison.driverA.samples, channel: \.elapsedTimeS) != nil
            && comparisonEngine.value(at: start, in: comparison.driverB.samples, channel: \.elapsedTimeS) != nil
            && comparisonEngine.value(at: end, in: comparison.driverB.samples, channel: \.elapsedTimeS) != nil
    }

    private func trackView(_ geometry: CircuitGeometry, progress: Double?) -> some View {
        TrackVisualizationView(
            geometry: geometry,
            highlightedRange: moment.distanceStartM...moment.distanceEndM,
            driverADistanceM: progress.map { animatedDistance(for: comparison.driverA, progress: $0) },
            driverBDistanceM: progress.map { animatedDistance(for: comparison.driverB, progress: $0) },
            brakingDistanceA: moment.kind == .brakingPoint ? moment.driverAValue : nil,
            brakingDistanceB: moment.kind == .brakingPoint ? moment.driverBValue : nil,
            apexDistanceM: moment.kind == .minimumCornerSpeed
                ? geometry.corners.first(where: { $0.name == moment.sectionName })?.distanceM
                : nil,
            exitDistanceM: moment.kind == .cornerExit ? moment.distanceStartM : nil
        )
        .frame(height: 230)
        .padding(12)
        .background(F1.surface, in: RoundedRectangle(cornerRadius: 17))
        .overlay(RoundedRectangle(cornerRadius: 17).stroke(.white.opacity(0.1), lineWidth: 1))
    }

    private func driverLegend(_ title: String, _ color: Color) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(title).font(.system(size: 9, weight: .semibold)).foregroundStyle(F1.muted)
        }
    }

    private var unavailableGeometry: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Track animation unavailable", systemImage: "map")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white)
            Text("The provider did not return circuit coordinates. Telemetry values remain available, but a fabricated track is not shown.")
                .font(.system(size: 11))
                .foregroundStyle(F1.muted)
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(F1.surface, in: RoundedRectangle(cornerRadius: 15))
    }

    private func valueRow(_ driver: String, value: Double?, color: Color) -> some View {
        HStack {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(driver).font(.system(size: 11, weight: .semibold)).foregroundStyle(.white)
            Spacer()
            Text(value.map { formattedValue($0) } ?? "Not available")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(color)
        }
    }

    private func labeledValue(_ label: String, _ value: String, color: Color) -> some View {
        HStack {
            Text(label).font(.system(size: 10, weight: .medium)).foregroundStyle(F1.muted)
            Spacer()
            Text(value).font(.system(size: 10, weight: .bold, design: .monospaced)).foregroundStyle(color)
        }
    }

    private func formattedValue(_ value: Double) -> String {
        switch moment.kind {
        case .cornerExit, .accelerationAdvantage:
            return String(format: "%+.1f km/h", value)
        case .brakingPoint:
            return String(format: "%.0f m", value)
        default:
            return String(format: "%.1f %@", value, moment.unit)
        }
    }

    private func progress(at date: Date) -> Double {
        guard isPlaying else { return pausedProgress }
        return min(1, max(0, date.timeIntervalSince(playStartDate) / animationDuration))
    }

    private func animatedDistance(for driver: DriverTelemetry, progress: Double) -> Double {
        let start = moment.distanceStartM
        let end = moment.distanceEndM
        guard let startTime = value(at: start, in: driver.samples, keyPath: \.elapsedTimeS),
              let endTime = value(at: end, in: driver.samples, keyPath: \.elapsedTimeS),
              endTime > startTime,
              let timedDistance = distance(at: startTime + (endTime - startTime) * progress, for: driver.samples) else {
            return start + (end - start) * progress
        }
        return timedDistance
    }

    private func value(
        at distance: Double,
        in samples: [TelemetrySample],
        keyPath: KeyPath<TelemetrySample, Double?>
    ) -> Double? {
        TelemetryComparisonEngine().value(at: distance, in: samples, channel: keyPath)
    }

    private func distance(at elapsedTime: Double, for samples: [TelemetrySample]) -> Double? {
        let timed = samples.filter { $0.elapsedTimeS != nil }
        guard let lower = timed.last(where: { ($0.elapsedTimeS ?? .infinity) <= elapsedTime }),
              let upper = timed.first(where: { ($0.elapsedTimeS ?? -.infinity) >= elapsedTime }) else { return nil }
        guard let lowerTime = lower.elapsedTimeS, let upperTime = upper.elapsedTimeS, upperTime > lowerTime else {
            return lower.distanceM
        }
        let fraction = (elapsedTime - lowerTime) / (upperTime - lowerTime)
        return lower.distanceM + (upper.distanceM - lower.distanceM) * fraction
    }
}
