import SwiftUI

struct FlowResultsView: View {
    let m: Matchup
    @Binding var restoreToKeyMoments: Bool
    let onBack: () -> Void
    let onMoment: (FlowMoment) -> Void

    @State private var metric: FlowMetric = .speed
    @State private var scrub: Double = 0.62
    @State private var appeared = false
    @Namespace private var tabNS

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 24) {
                    header.reveal(appeared, 0)
                    driverComparison.reveal(appeared, 1)
                    traceCard.reveal(appeared, 2)
                    keyMoments
                        .id("keyMomentsSection")
                        .reveal(appeared, 3)
                }
                .padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 24)
            }
            .onAppear {
                appeared = true
                if restoreToKeyMoments {
                    DispatchQueue.main.async {
                        proxy.scrollTo("keyMomentsSection", anchor: .center)
                        restoreToKeyMoments = false
                    }
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button(action: onBack) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left").font(.system(size: 12, weight: .bold))
                    Text("DRIVERS").font(.system(size: 12, weight: .black)).tracking(1)
                }.foregroundStyle(F1.red)
            }.buttonStyle(.plain)

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(m.circuit.name.uppercased())  •  QUALI")
                        .font(.system(size: 10, weight: .bold)).tracking(1.5).foregroundStyle(F1.red)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Text("TELEMETRY").font(.system(size: 38, weight: .black))
                        .foregroundStyle(LinearGradient(colors: [.white, .white.opacity(0.5)],
                                                        startPoint: .top, endPoint: .bottom))
                }
                Spacer()
                Text("Q3").font(.system(size: 12, weight: .black)).foregroundStyle(.white)
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background(F1.redGradient, in: Capsule())
                    .shadow(color: F1.red.opacity(0.55), radius: 10, y: 3)
            }
        }
    }

    private var driverComparison: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionTitle("COMPARING DRIVERS")
                Spacer()
                Text("\(m.driver(m.winner).id) +\(String(format: "%.3f", m.gap))s 🏆")
                    .font(.system(size: 10, weight: .heavy, design: .monospaced)).foregroundStyle(F1.yellow)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(F1.yellow.opacity(0.12), in: Capsule())
                    .overlay(Capsule().stroke(F1.yellow.opacity(0.4), lineWidth: 1))
            }
            ZStack {
                HStack(spacing: 10) { driverCard(0); driverCard(1) }
                Text("VS").font(.system(size: 10, weight: .black)).foregroundStyle(.white)
                    .frame(width: 32, height: 32).background(F1.background, in: Circle())
                    .overlay(Circle().stroke(F1.red, lineWidth: 2)).shadow(color: F1.red.opacity(0.6), radius: 8)
            }
        }
    }

    private func driverCard(_ i: Int) -> some View {
        let d = m.driver(i), color = m.color(i), isSessionLeader = m.winner == i
        let sessionPosition = isSessionLeader ? "P1" : "P2"

        return ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: [color.opacity(0.45), F1.surfaceHi, F1.surface],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            SafePhoto(asset: d.asset)
                .frame(width: 145, height: 195)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, 8)

            LinearGradient(
                colors: [.black.opacity(0.92), .black.opacity(0.55), .clear],
                startPoint: .bottom,
                endPoint: .top
            )

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(sessionPosition)
                        .font(.system(size: 13, weight: .black, design: .monospaced))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(isSessionLeader ? color : F1.background.opacity(0.75), in: Capsule())
                        .overlay(Capsule().stroke(.white.opacity(0.22), lineWidth: 1))
                    Spacer()
                }

                Spacer(minLength: 8)

                Text(d.first)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.82))
                Text(d.last)
                    .font(.system(size: 17, weight: .black))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)

                HStack(spacing: 5) {
                    Circle().fill(color).frame(width: 6, height: 6)
                    Text(d.team)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(1)
                }

                Text(m.lapString(i))
                    .font(.system(size: 13, weight: .heavy, design: .monospaced))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(color.opacity(0.5), lineWidth: 1))
                    .padding(.top, 4)
            }
            .padding(12)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 224)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay {
            RoundedRectangle(cornerRadius: 20)
                .stroke(color.opacity(0.45), lineWidth: 1.2)
        }
    }

    private var traceCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            metricTabs

            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("\(metric.rawValue.uppercased()) TRACE").font(.system(size: 15, weight: .black)).foregroundStyle(.white)
                    Text("Drag to scrub the lap").font(.system(size: 9, weight: .medium)).foregroundStyle(F1.muted)
                }
                Spacer()
                HStack(spacing: 12) {
                    LegendDot(color: m.colorA, name: m.a.id)
                    LegendDot(color: m.colorB, name: m.b.id)
                }
            }

            FlowTraceGraph(m: m, metric: metric, scrub: $scrub).id(metric).frame(height: 250)

            Text(metric.blurb).font(.system(size: 10, weight: .medium)).foregroundStyle(F1.muted)
                .fixedSize(horizontal: false, vertical: true).padding(.top, -5)

            HStack {
                Text("0 m"); Spacer()
                Text("\(Int(m.circuit.lengthM / 2)) m"); Spacer()
                Text("\(Int(m.circuit.lengthM)) m")
            }
            .font(.system(size: 8, weight: .bold)).foregroundStyle(F1.muted)

            HStack(spacing: 8) {
                ForEach(FlowMoment.allCases) { k in
                    HButton(feedback: .selection, action: {
                        withAnimation(.spring(response: 0.55, dampingFraction: 0.8)) { scrub = k.scrubT }
                    }) {
                        HStack(spacing: 5) {
                            Image(systemName: k.icon).font(.system(size: 10, weight: .bold))
                            Text(k.title).font(.system(size: 10, weight: .bold)).lineLimit(1)
                        }
                        .foregroundStyle(k.accent).frame(maxWidth: .infinity).padding(.vertical, 8)
                        .background(k.accent.opacity(0.12), in: Capsule())
                        .overlay(Capsule().stroke(k.accent.opacity(0.35), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 8) {
                sectorChip("LAP", m.pa.lap - m.pb.lap)
                ForEach(0..<3, id: \.self) { s in
                    sectorChip("S\(s + 1)", m.sectorTime(0, s) - m.sectorTime(1, s))
                }
            }
        }
        .padding(16)
        .background(LinearGradient(colors: [F1.surfaceHi, F1.surface], startPoint: .top, endPoint: .bottom))
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay {
            RoundedRectangle(cornerRadius: 24)
                .stroke(LinearGradient(colors: [m.colorA.opacity(0.55), m.colorB.opacity(0.55)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.35), radius: 16, y: 8)
    }

    private var metricTabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(FlowMetric.allCases) { k in
                    HButton(feedback: .selection, action: {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { metric = k }
                    }) {
                        Text(k.rawValue)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(metric == k ? .white : F1.muted)
                            .fixedSize()
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .background {
                                if metric == k {
                                    Capsule().fill(F1.redGradient)
                                        .shadow(color: F1.red.opacity(0.45), radius: 6, y: 2)
                                        .matchedGeometryEffect(id: "tab", in: tabNS)
                                }
                            }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
        }
        .background(F1.background.opacity(0.75), in: Capsule())
        .overlay(Capsule().stroke(.white.opacity(0.08), lineWidth: 1))
    }

    /// delta = You − Rival. Negative = you were quicker.
    private func sectorChip(_ label: String, _ delta: Double) -> some View {
        let zero = abs(delta) < 0.0005
        let color: Color = zero ? .white : (delta < 0 ? F1.green : F1.yellow)
        let text = zero ? "0.000" : String(format: "%@%.3f", delta < 0 ? "−" : "+", abs(delta))

        return VStack(alignment: .leading, spacing: 3) {
            Text(label).font(.system(size: 8, weight: .black)).foregroundStyle(F1.muted)
            Text("Δ vs rival").font(.system(size: 7, weight: .medium)).foregroundStyle(F1.muted.opacity(0.8))
            Text(text).font(.system(size: 11, weight: .heavy, design: .monospaced)).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(10)
        .background(F1.background, in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.25), lineWidth: 1))
    }

    private var keyMoments: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                SectionTitle("KEY MOMENTS")
                Spacer()
                Text("Tap for the tea ☕").font(.system(size: 11, weight: .semibold)).foregroundStyle(F1.muted)
            }
            HStack(spacing: 10) {
                ForEach(FlowMoment.allCases) { k in
                    HButton(action: { onMoment(k) }) { momentTile(k) }.buttonStyle(PressStyle())
                }
            }
        }
    }

    private func tileDetail(_ k: FlowMoment) -> String {
        switch k {
        case .straight: "Top speed\n\(Int(max(m.pa.top, m.pb.top))) km/h"
        case .turn11:   "Apex speed\n\(Int(max(m.pa.t11Apex, m.pb.t11Apex))) km/h"
        case .turn12:   "Fastest\nacceleration"
        }
    }

    private func momentTile(_ k: FlowMoment) -> some View {
        ZStack(alignment: .bottomTrailing) {
            LinearGradient(colors: [k.accent.opacity(0.22), F1.surface], startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(k.accent).frame(width: 64, height: 64).blur(radius: 24).offset(x: 18, y: 18)

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Image(systemName: k.icon).font(.system(size: 18, weight: .semibold)).foregroundStyle(k.accent)
                        .frame(width: 36, height: 36)
                        .background(k.accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .bold)).foregroundStyle(.white.opacity(0.6))
                }
                Spacer(minLength: 14)
                Text(k.title).font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                    .lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.leading)
                Text(tileDetail(k)).font(.system(size: 11, weight: .semibold)).foregroundStyle(.white.opacity(0.9))
                    .fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading).padding(.top, 3)
            }
            .padding(12).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(height: 156)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(k.accent.opacity(0.35), lineWidth: 1))
    }
}

/// Grid + DRS zones + lines. Only redraws when the matchup, metric, size or draw-in progress changes.
struct TraceStaticLayer: View, Equatable {
    let m: Matchup
    let metric: FlowMetric
    let g: FGeo
    let progress: CGFloat

    var body: some View {
        ZStack(alignment: .topLeading) {
            grid
            zones
            lines
        }
        .frame(width: g.w, height: g.h)
    }

    private var grid: some View {
        Path { p in
            for i in 0..<5 {
                let yy = g.top + g.plotH * CGFloat(i) / 4
                p.move(to: CGPoint(x: 0, y: yy)); p.addLine(to: CGPoint(x: g.w, y: yy))
            }
        }
        .stroke(.white.opacity(0.07), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
    }

    @ViewBuilder
    private var zones: some View {
        if metric == .speed {
            ForEach(0..<FlowMath.drs.count, id: \.self) { i in
                let z = FlowMath.drs[i]
                Rectangle()
                    .fill(LinearGradient(colors: [F1.green.opacity(0.16), .clear], startPoint: .top, endPoint: .bottom))
                    .frame(width: g.x(z.1) - g.x(z.0), height: g.plotH)
                    .position(x: (g.x(z.0) + g.x(z.1)) / 2, y: g.top + g.plotH / 2)
                Text("DRS").font(.system(size: 7, weight: .black)).foregroundStyle(F1.green.opacity(0.9))
                    .position(x: (g.x(z.0) + g.x(z.1)) / 2, y: g.top + 9)
            }
        }
        Path { p in
            for i in 1..<3 {
                let xx = g.x(Double(i) / 3)
                p.move(to: CGPoint(x: xx, y: g.top)); p.addLine(to: CGPoint(x: xx, y: g.h))
            }
        }
        .stroke(.white.opacity(0.12), style: StrokeStyle(lineWidth: 1, dash: [2, 4]))

        ForEach(0..<3, id: \.self) { i in
            Text("S\(i + 1)").font(.system(size: 8, weight: .black)).foregroundStyle(.white.opacity(0.35))
                .position(x: g.x((Double(i) + 0.5) / 3), y: g.h - 8)
        }
    }

    private func path(_ data: [Double], closed: Bool) -> Path {
        let n = data.count, r = metric.yRange
        return Path { p in
            for i in 0..<n {
                let pt = CGPoint(x: g.x(Double(i) / Double(n - 1)), y: g.y(data[i], r))
                if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            if closed {
                p.addLine(to: CGPoint(x: g.x(1), y: g.h)); p.addLine(to: CGPoint(x: g.x(0), y: g.h)); p.closeSubpath()
            }
        }
    }

    @ViewBuilder
    private var lines: some View {
        let sa = m.series(metric, 0), sb = m.series(metric, 1)
        let style = StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)

        path(sb, closed: true)
            .fill(LinearGradient(colors: [m.colorB.opacity(0.18), .clear], startPoint: .top, endPoint: .bottom))
            .opacity(Double(progress))
        path(sa, closed: true)
            .fill(LinearGradient(colors: [m.colorA.opacity(0.30), .clear], startPoint: .top, endPoint: .bottom))
            .opacity(Double(progress))
        path(sb, closed: false).trim(from: 0, to: progress).stroke(m.colorB, style: style)
            .shadow(color: m.colorB.opacity(0.7), radius: 6)
        path(sa, closed: false).trim(from: 0, to: progress).stroke(m.colorA, style: style)
            .shadow(color: m.colorA.opacity(0.7), radius: 6)
    }
}

struct FlowTraceGraph: View {
    let m: Matchup
    let metric: FlowMetric
    @Binding var scrub: Double
    @State private var progress: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let g = FGeo(w: geo.size.width, h: geo.size.height, top: 56)
            ZStack(alignment: .topLeading) {
                TraceStaticLayer(m: m, metric: metric, g: g, progress: progress).equatable()
                scrubLayer(g)
                Color.clear.contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 0).onChanged { v in
                        scrub = Double(min(max(v.location.x / g.w, 0), 1))
                    })
            }
            .frame(width: g.w, height: g.h)
        }
        .onAppear {
            progress = 0
            withAnimation(.easeOut(duration: 1.3)) { progress = 1 }
        }
    }

    @ViewBuilder
    private func scrubLayer(_ g: FGeo) -> some View {
        let r = metric.yRange
        let va = flowValue(m.series(metric, 0), scrub)
        let vb = flowValue(m.series(metric, 1), scrub)
        let sx = g.x(scrub)
        let tx = min(max(sx, 82), max(g.w - 82, 82))

        Rectangle()
            .fill(LinearGradient(colors: [.white.opacity(0.9), .white.opacity(0.05)], startPoint: .top, endPoint: .bottom))
            .frame(width: 1.5, height: g.plotH + 4)
            .position(x: sx, y: g.top + g.plotH / 2 - 2)

        dot(m.colorB).position(x: sx, y: g.y(vb, r))
        dot(m.colorA).position(x: sx, y: g.y(va, r))
        tooltip(dist: m.circuit.lengthM * scrub, a: va, b: vb).position(x: tx, y: 24)
    }

    private func dot(_ color: Color) -> some View {
        Circle().fill(.white).frame(width: 10, height: 10)
            .overlay(Circle().stroke(color, lineWidth: 2.5)).shadow(color: color.opacity(0.9), radius: 6)
    }

    private func tooltip(dist: Double, a: Double, b: Double) -> some View {
        HStack(spacing: 14) {
            tipCol("DIST", "\(Int(dist)) m", .white)
            tipCol(m.a.id, String(format: "%.0f", a), m.colorA)
            tipCol(m.b.id, String(format: "%.0f", b), m.colorB)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.18), lineWidth: 1))
        .frame(width: 164)
    }

    private func tipCol(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(spacing: 1) {
            Text(title).font(.system(size: 7, weight: .bold)).foregroundStyle(F1.muted)
            Text(value).font(.system(size: 13, weight: .heavy, design: .monospaced)).foregroundStyle(color)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
    }
}

// MARK: 4.5 Moment screens – shared pieces

struct MomentHeader: View {
    let title: String
    let subtitle: String
    let onBack: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            HButton(feedback: .impact(weight: .light), action: onBack) {
                Image(systemName: "chevron.left").font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 44, height: 44).background(F1.surfaceHi, in: Circle())
                    .overlay(Circle().stroke(.white.opacity(0.12), lineWidth: 1))
            }
            .buttonStyle(PressStyle())

            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 28, weight: .bold)).foregroundStyle(.white)
                Text(subtitle).font(.system(size: 11, weight: .medium)).foregroundStyle(F1.muted)
            }
            Spacer()
        }
    }
}

struct MomentEyebrow: View {
    let title: String
    var desc: String? = nil
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("RACE MOMENT BREAKDOWN").font(.system(size: 10, weight: .bold, design: .monospaced))
                .tracking(2).foregroundStyle(F1.red)
            Text(title).font(.system(size: 28, weight: .bold)).foregroundStyle(.white)
            if let desc { Text(desc).font(.system(size: 12)).foregroundStyle(F1.muted) }
        }.padding(.top, 6)
    }
}

struct InsightCard: View {
    let title: String
    let text: String
    let start: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles").font(.system(size: 11, weight: .bold)).foregroundStyle(F1.red)
                Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
            }
            TypewriterText(text: text, start: start.addingTimeInterval(0.5))
                .font(.system(size: 13)).foregroundStyle(.white.opacity(0.7)).lineSpacing(3)
        }
        .padding(16).frame(maxWidth: .infinity, alignment: .leading).flowCard()
    }
}

struct ChequerEdge: View {
    var body: some View {
        Canvas { ctx, size in
            let cell: CGFloat = 6
            let rows = max(Int(size.height / cell), 2)
            let cw = size.width / 2, ch = size.height / CGFloat(rows)
            for r in 0..<rows { for c in 0..<2 {
                ctx.fill(Path(CGRect(x: CGFloat(c) * cw, y: CGFloat(r) * ch, width: cw, height: ch)),
                         with: .color((r + c) % 2 == 0 ? .white : .black))
            } }
        }
        .clipShape(RoundedRectangle(cornerRadius: 2))
    }
}

/// Shared "Braking / Apex / Exit" style card (Turn 11 + Turn 12).
struct CompareStatCard: View {
    let m: Matchup
    let title: String
    let a: Double
    let b: Double
    var selected = false
    let active: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
            NameDot(color: m.colorA, name: m.a.last)
            value(a, m.colorA)
            NameDot(color: m.colorB, name: m.b.last).padding(.top, 2)
            value(b, m.colorB)
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .flowCard(radius: 16, stroke: active ? F1.purple : nil)
        .overlay(alignment: .top) {
            if selected {
                Capsule().fill(F1.purple).frame(width: 34, height: 3)
                    .shadow(color: F1.purple, radius: 4).offset(y: -1)
            }
        }
        .scaleEffect(active ? 1.04 : 1)
        .shadow(color: active ? F1.purple.opacity(0.5) : .clear, radius: 10)
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: active)
    }

    private func value(_ v: Double, _ color: Color) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            CountUp(to: v, delay: 0.2).font(.system(size: 28, weight: .bold)).foregroundStyle(color)
            Text("km/h").font(.system(size: 8)).foregroundStyle(F1.muted)
        }
    }
}

struct DriverLegendRow: View {
    let m: Matchup
    var body: some View {
        HStack {
            NameDot(color: m.colorA, name: m.a.full)
            Spacer()
            NameDot(color: m.colorB, name: m.b.full)
        }
    }
}

struct SlowMoNote: View {
    let text: String
    var body: some View {
        Text(text).font(.system(size: 8, weight: .medium)).foregroundStyle(F1.muted.opacity(0.7))
    }
}

// MARK: Main straight

struct StraightMomentView: View {
    let m: Matchup
    let onBack: () -> Void
    let onNext: () -> Void
    @State private var start = Date()

    private var lead: Int { m.pa.top >= m.pb.top ? 0 : 1 }
    private var diff: Double { abs(m.pa.top - m.pb.top) }

    private var insightText: String {
        if diff < 0.5 {
            return "Both drivers are nearly identical in top speed down the main straight with DRS open. Because neither car pulls away on pure straight-line speed, the battle moves to the braking marker at the end of the straight."
        }
        return "\(m.driver(lead).first) reaches \(Int(diff.rounded())) km/h higher top speed on the main straight. Full throttle and DRS reduce drag, letting \(m.driver(lead).last) build momentum before lifting and braking for Turn 1."
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                MomentHeader(title: "Main Straight", subtitle: "Lap 24 · Speed Analysis", onBack: onBack)
                MomentEyebrow(title: "Speed Showdown", desc: "Compare both drivers' speed on the main straight.")
                HStack(spacing: 12) { speedCard(0); speedCard(1) }
                stripCard
                diffCard
                InsightCard(title: "What the data shows", text: insightText, start: start)
            }
            .padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 24)
        }
        .onAppear { start = Date() }
    }

    private func speedCard(_ i: Int) -> some View {
        let color = m.color(i)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 6, height: 6)
                Text(m.driver(i).full).font(.system(size: 12, weight: .medium)).foregroundStyle(.white)
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                CountUp(to: m.profile(i).top, delay: 0.15 * Double(i))
                    .font(.system(size: 40, weight: .bold)).foregroundStyle(.white)
                Text("km/h").font(.system(size: 11)).foregroundStyle(F1.muted)
            }
            Text("Top Speed").font(.system(size: 10)).foregroundStyle(F1.muted).padding(.top, 2)
        }
        .padding(14).frame(maxWidth: .infinity, alignment: .leading)
        .background(color.opacity(0.07), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(color.opacity(0.45), lineWidth: 1))
        .overlay(alignment: .topLeading) {
            Capsule().fill(color).frame(width: 38, height: 3)
                .shadow(color: color.opacity(0.8), radius: 4).padding(.leading, 14)
        }
    }

    private var stripCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Main Straight").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                Spacer()
                ReplayButton { start = Date() }
                Text("200 m").font(.system(size: 13)).foregroundStyle(F1.muted).padding(.leading, 6)
            }
            AnimClock(start: start, cycle: 5.5) { stripCanvas($0) }.frame(height: 96)
            HStack {
                Text("Start / finish"); Spacer()
                Text("Selected section").foregroundStyle(F1.purple)
            }
            .font(.system(size: 11, weight: .medium)).foregroundStyle(F1.muted)
            SlowMoNote(text: "Slow-mo race · gap exaggerated for clarity")
        }
        .padding(16).flowCard()
    }

    private func stripCanvas(_ phase: Double) -> some View {
        let tops = [m.pa.top, m.pb.top]
        let maxTop = max(tops[0], tops[1])

        return GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let pulse = 0.5 + 0.5 * sin(phase * 4)

            ZStack(alignment: .topLeading) {
                ChequerEdge().frame(width: 8, height: h).position(x: 4, y: h / 2)
                ChequerEdge().frame(width: 8, height: h).position(x: w - 4, y: h / 2)

                RoundedRectangle(cornerRadius: 12)
                    .fill(F1.purple.opacity(0.14 + 0.12 * pulse))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(F1.purple.opacity(0.8), lineWidth: 1.2))
                    .shadow(color: F1.purple.opacity(0.5 * pulse), radius: 10)
                    .frame(width: w * 0.15, height: h * 0.82).position(x: w / 2, y: h / 2)

                ForEach(0..<2, id: \.self) { i in
                    let color = m.color(i)
                    let y = h * (i == 0 ? 0.38 : 0.64)
                    let p = flowEase(phase / (2.8 + (maxTop - tops[i]) * 0.12))
                    let x = 16 + (w - 32) * p

                    Capsule().fill(color.opacity(0.35)).frame(width: w - 32, height: 2).position(x: w / 2, y: y)
                    Capsule()
                        .fill(LinearGradient(colors: [color.opacity(0), color], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(2, x - 16), height: 4).position(x: 16 + max(2, x - 16) / 2, y: y)
                    Circle().fill(color).frame(width: 13, height: 13)
                        .overlay(Circle().stroke(.white, lineWidth: 2)).shadow(color: color, radius: 8).position(x: x, y: y)

                    if p >= 1 && i == lead {
                        Text("🏁").font(.system(size: 14)).position(x: w - 22, y: y - 16)
                    }
                }
            }
        }
    }

    private var diffCard: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 6) {
                Text("SPEED DIFFERENCE").font(.system(size: 10, weight: .bold)).tracking(1.6).foregroundStyle(F1.muted)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("+").font(.system(size: 36, weight: .bold)).foregroundStyle(.white)
                    CountUp(to: diff, delay: 0.3).font(.system(size: 36, weight: .bold)).foregroundStyle(.white)
                    Text("km/h").font(.system(size: 20, weight: .bold)).foregroundStyle(.white)
                }
            }
            Spacer()
            Text(diff < 0.5 ? "Dead heat" : "\(m.driver(lead).first) faster")
                .font(.system(size: 12, weight: .semibold)).foregroundStyle(m.color(lead))
        }
        .padding(16).flowCard()
        .overlay(alignment: .leading) {
            Capsule().fill(F1.red).frame(width: 3, height: 40).shadow(color: F1.red, radius: 4)
        }
    }
}

// MARK: Turn 11

struct TurnElevenView: View {
    let m: Matchup
    let onBack: () -> Void
    let onNext: () -> Void
    @State private var start = Date()

    private let t0 = 0.555, t1 = 0.675, tBrake = 0.581, tApex = 0.620, tExit = 0.647

    // Precomputed once (previously rebuilt every animation frame)
    private let wa: [Double]
    private let wb: [Double]
    private let lo: Double
    private let hi: Double
    private let means: [Double]

    init(m: Matchup, onBack: @escaping () -> Void, onNext: @escaping () -> Void) {
        self.m = m; self.onBack = onBack; self.onNext = onNext
        func win(_ i: Int) -> [Double] {
            let s = m.series(.speed, i)
            return Array(s[Int(0.555 * Double(s.count - 1))...Int(0.675 * Double(s.count - 1))])
        }
        let a = win(0), b = win(1)
        wa = a; wb = b
        lo = min(a.min() ?? 0, b.min() ?? 0) - 12
        hi = max(a.max() ?? 1, b.max() ?? 1) + 8
        means = [a.reduce(0, +) / Double(a.count), b.reduce(0, +) / Double(b.count)]
    }

    private func fr(_ t: Double) -> Double { (t - t0) / (t1 - t0) }

    private var insightText: String {
        let bl = m.pa.t11Brake >= m.pb.t11Brake ? 0 : 1
        let al = m.pa.t11Apex >= m.pb.t11Apex ? 0 : 1
        let L = m.driver(al).last
        if bl == al {
            return "\(L) brakes slightly later and carries more speed into Turn 11 without missing the apex. Holding higher minimum speed at the middle of the corner lets him get back on throttle earlier for the exit."
        }
        return "\(m.driver(bl).last) carries more speed into the braking zone, while \(L) rotates the car cleanly to hold a higher minimum apex speed. That stronger mid-corner balance sets up better traction onto the next straight."
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                MomentHeader(title: "Turn 11", subtitle: "Minimum Speed", onBack: onBack)
                MomentEyebrow(title: "Corner Journey")
                AnimClock(start: start, cycle: 7.0) { phase in
                    VStack(alignment: .leading, spacing: 12) { curveCard(phase); statRow(phase) }
                }
                InsightCard(title: "What happened?", text: insightText, start: start)
            }
            .padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 24)
        }
        .onAppear { start = Date() }
    }

    private func curveCard(_ phase: Double) -> some View {
        let maxMean = max(means[0], means[1])

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("TURN 11 · SELECTED").font(.system(size: 10, weight: .bold, design: .monospaced))
                    .tracking(1.5).foregroundStyle(F1.purple)
                Spacer()
                ReplayButton { start = Date() }
            }

            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                let drawP = flowEase(phase / 1.4)

                ZStack(alignment: .topLeading) {
                    curvePath(wa, w, h)
                        .stroke(.white.opacity(0.06), style: StrokeStyle(lineWidth: 40, lineCap: .round, lineJoin: .round))

                    ForEach(0..<2, id: \.self) { i in
                        let arr = i == 0 ? wa : wb
                        let color = m.color(i)
                        let dur = 2.8 + (maxMean - means[i]) / maxMean * 25
                        let f = flowEase((phase - 1.2) / dur)

                        curvePath(arr, w, h).trim(from: 0, to: drawP)
                            .stroke(color, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                            .shadow(color: color.opacity(0.7), radius: 5)

                        if phase > 1.2 {
                            Circle().fill(.white).frame(width: 11, height: 11)
                                .overlay(Circle().stroke(color, lineWidth: 3)).shadow(color: color, radius: 8)
                                .position(point(arr, f, w, h))
                        }
                    }

                    let ap = point(wa, fr(tApex), w, h)
                    Circle().stroke(F1.purple.opacity(0.9), lineWidth: 1.5)
                        .frame(width: 16 + 6 * sin(phase * 4), height: 16 + 6 * sin(phase * 4)).position(ap)

                    Text("Braking").font(.system(size: 10, weight: .medium)).foregroundStyle(F1.muted)
                        .position(x: w * fr(tBrake) + 6, y: 8)
                    Text("Exit").font(.system(size: 10, weight: .medium)).foregroundStyle(F1.muted)
                        .position(x: w * fr(tExit) + 10, y: 8)
                    Text("Apex").font(.system(size: 11, weight: .semibold)).foregroundStyle(F1.purple)
                        .position(x: ap.x, y: h - 6)
                }
            }
            .frame(height: 150)

            DriverLegendRow(m: m)
            SlowMoNote(text: "Slow-mo · gap exaggerated for clarity")
        }
        .padding(16)
        .flowCard(stroke: F1.purple.opacity(0.5))
    }

    private func pos(_ arr: [Double], _ j: Int, _ w: CGFloat, _ h: CGFloat) -> CGPoint {
        let top: CGFloat = 26, bottom: CGFloat = 28
        return CGPoint(x: w * CGFloat(j) / CGFloat(arr.count - 1),
                       y: top + (h - top - bottom) * (1 - CGFloat((arr[j] - lo) / (hi - lo))))
    }

    private func curvePath(_ arr: [Double], _ w: CGFloat, _ h: CGFloat) -> Path {
        Path { p in
            for j in 0..<arr.count {
                let pt = pos(arr, j, w, h)
                if j == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
        }
    }

    private func point(_ arr: [Double], _ f: Double, _ w: CGFloat, _ h: CGFloat) -> CGPoint {
        let fl = flowClamp(f) * Double(arr.count - 1)
        let j = min(Int(fl), arr.count - 2)
        let r = CGFloat(fl - Double(j))
        let a = pos(arr, j, w, h), b = pos(arr, j + 1, w, h)
        return CGPoint(x: a.x + (b.x - a.x) * r, y: a.y + (b.y - a.y) * r)
    }

    private func statRow(_ phase: Double) -> some View {
        let leadF = flowEase((phase - 1.2) / 2.8)
        let active: Int = {
            if phase < 1.2 { return -1 }
            if leadF >= fr(tExit) - 0.03 { return 2 }
            if leadF >= fr(tApex) - 0.03 { return 1 }
            if leadF >= fr(tBrake) - 0.03 { return 0 }
            return -1
        }()
        return HStack(spacing: 8) {
            CompareStatCard(m: m, title: "Braking", a: m.pa.t11Brake, b: m.pb.t11Brake, active: active == 0)
            CompareStatCard(m: m, title: "Apex", a: m.pa.t11Apex, b: m.pb.t11Apex, selected: true, active: active == 1)
            CompareStatCard(m: m, title: "Exit", a: m.pa.t11Exit, b: m.pb.t11Exit, active: active == 2)
        }
    }
}

// MARK: Turn 12

struct TurnTwelveView: View {
    let m: Matchup
    let onBack: () -> Void
    let onNext: () -> Void
    @State private var start = Date()

    private let fExit = 0.50, f50 = 0.76, f100 = 0.98

    // Precomputed once
    private let segs: [(Double, Double)]
    private let cycle: Double

    init(m: Matchup, onBack: @escaping () -> Void, onNext: @escaping () -> Void) {
        self.m = m; self.onBack = onBack; self.onNext = onNext

        func raw(_ i: Int) -> (Double, Double) {
            let p = m.profile(i), slow = 1.6
            return (50 / (((p.t12Exit + p.t12p50) / 2) / 3.6) * slow,
                    50 / (((p.t12p50 + p.t12p100) / 2) / 3.6) * slow)
        }
        let r0 = raw(0), r1 = raw(1)
        let minA = min(r0.0, r1.0), minB = min(r0.1, r1.1), k = 8.0
        let s = [(minA + (r0.0 - minA) * k, minB + (r0.1 - minB) * k),
                 (minA + (r1.0 - minA) * k, minB + (r1.1 - minB) * k)]
        segs = s
        cycle = 1.0 + max(s[0].0 + s[0].1, s[1].0 + s[1].1) + 2.2
    }

    private var exitLead: Int { m.pa.t12Exit >= m.pb.t12Exit ? 0 : 1 }
    private var gainLead: Int { m.pa.gain >= m.pb.gain ? 0 : 1 }

    private var insightText: String {
        let el = m.driver(exitLead).last, gl = m.driver(gainLead).last, other = m.driver(1 - gainLead).last
        if exitLead == gainLead {
            return "\(el) crosses the Turn 12 exit kerb with higher speed and smoothly feeds in full throttle without wheelspin. That early traction carries extra speed all the way past the 100 m mark."
        }
        return "\(el) carries slightly more speed right at the exit apex, while \(gl) gets on power earlier to accelerate harder over the first 100 m onto the following straight."
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                MomentHeader(title: "Turn 12 Exit", subtitle: "Lap 24 · Acceleration Analysis", onBack: onBack)
                MomentEyebrow(title: "Acceleration Story")
                AnimClock(start: start, cycle: cycle) { phase in
                    VStack(alignment: .leading, spacing: 12) { bendCard(phase); statRow(phase) }
                }
                gainCard
                InsightCard(title: "What the data shows", text: insightText, start: start)
            }
            .padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 24)
        }
        .onAppear { start = Date() }
    }

    private func bend(_ w: CGFloat, _ h: CGFloat, dy: CGFloat) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: w * 0.05, y: h * 0.86 + dy))
        p.addCurve(to: CGPoint(x: w * 0.30, y: h * 0.32 + dy),
                   control1: CGPoint(x: w * 0.03, y: h * 0.30 + dy), control2: CGPoint(x: w * 0.15, y: h * 0.20 + dy))
        p.addCurve(to: CGPoint(x: w * 0.96, y: h * 0.60 + dy),
                   control1: CGPoint(x: w * 0.55, y: h * 0.42 + dy), control2: CGPoint(x: w * 0.78, y: h * 0.62 + dy))
        return p
    }

    private func frac(_ phase: Double, _ i: Int) -> Double {
        let s = segs[i]
        if phase < 1.0 { return fExit * flowEase(phase) }
        let q = phase - 1.0
        if q < s.0 { return fExit + (f50 - fExit) * (q / s.0) }
        if q < s.0 + s.1 { return f50 + (f100 - f50) * ((q - s.0) / s.1) }
        return f100
    }

    private func bendCard(_ phase: Double) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Illustrative · not measured").font(.system(size: 11, weight: .medium)).foregroundStyle(F1.muted)
                Spacer()
                ReplayButton { start = Date() }
            }

            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                let pathA = bend(w, h, dy: 0), pathB = bend(w, h, dy: h * 0.07)
                let markers: [(String, Double)] = [("Exit", fExit), ("+50 m", f50), ("+100 m", f100)]

                ZStack(alignment: .topLeading) {
                    pathA.stroke(.white.opacity(0.06), style: StrokeStyle(lineWidth: 46, lineCap: .round, lineJoin: .round))

                    ForEach(0..<3, id: \.self) { k in
                        let x = pathA.flowPoint(at: CGFloat(markers[k].1)).x
                        Path { p in p.move(to: CGPoint(x: x, y: 16)); p.addLine(to: CGPoint(x: x, y: h)) }
                            .stroke(.white.opacity(0.28), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
                        Text(markers[k].0).font(.system(size: 10, weight: .medium)).foregroundStyle(F1.muted)
                            .position(x: x, y: 6)
                    }

                    ForEach(0..<2, id: \.self) { i in
                        let path = i == 0 ? pathA : pathB
                        let color = m.color(i)
                        let f = frac(phase, i)

                        path.stroke(color.opacity(0.35), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        path.trimmedPath(from: 0, to: CGFloat(max(f, 0.001)))
                            .stroke(color, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                            .shadow(color: color.opacity(0.8), radius: 6)
                        Circle().fill(.white).frame(width: 11, height: 11)
                            .overlay(Circle().stroke(color, lineWidth: 3)).shadow(color: color, radius: 8)
                            .position(path.flowPoint(at: CGFloat(f)))
                    }
                }
            }
            .frame(height: 130)

            DriverLegendRow(m: m)
            SlowMoNote(text: "Slow-mo · gap exaggerated for clarity")
        }
        .padding(16).flowCard()
    }

    private func statRow(_ phase: Double) -> some View {
        let lead1 = min(segs[0].0, segs[1].0), lead2 = min(segs[0].1, segs[1].1)
        let active: Int = {
            if phase >= 1.0 + lead1 + lead2 { return 2 }
            if phase >= 1.0 + lead1 { return 1 }
            if phase >= 1.0 { return 0 }
            return -1
        }()
        return HStack(spacing: 8) {
            CompareStatCard(m: m, title: "Exit", a: m.pa.t12Exit, b: m.pb.t12Exit, active: active == 0)
            CompareStatCard(m: m, title: "+50 m", a: m.pa.t12p50, b: m.pb.t12p50, active: active == 1)
            CompareStatCard(m: m, title: "+100 m", a: m.pa.t12p100, b: m.pb.t12p100, active: active == 2)
        }
    }

    private var gainCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Speed gain").font(.system(size: 13, weight: .semibold)).foregroundStyle(.white)
                Spacer()
                Text("Exit → +100 m · same interval").font(.system(size: 9)).foregroundStyle(F1.muted)
            }
            HStack(spacing: 0) {
                gainColumn(0)
                Rectangle().fill(.white.opacity(0.12)).frame(width: 1, height: 52).padding(.horizontal, 12)
                gainColumn(1)
            }
        }
        .padding(14).flowCard(radius: 16)
    }

    private func gainColumn(_ i: Int) -> some View {
        let color = m.color(i)
        return VStack(alignment: .leading, spacing: 3) {
            NameDot(color: color, name: m.driver(i).full)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                CountUp(to: m.profile(i).gain, delay: 0.3).font(.system(size: 28, weight: .bold)).foregroundStyle(color)
                Text("km/h").font(.system(size: 14, weight: .bold)).foregroundStyle(color)
            }
            if gainLead == i {
                Text("BIGGEST GAIN 🔥").font(.system(size: 8, weight: .black)).tracking(0.8).foregroundStyle(F1.yellow)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

#Preview {
    RootTabView()
}




































































