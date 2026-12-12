<<<<<<< HEAD
import SwiftUI

struct DynamicMomentDetailView: View {
    let moment: KeyMoment
    let matchup: Matchup
    let onBack: () -> Void

    @State private var start = Date()

    private var lapLabel: String {
        let la = matchup.lapNumbers[0].map { "L\($0)" } ?? "Best"
        let lb = matchup.lapNumbers[1].map { "L\($0)" } ?? "Best"
        return "\(matchup.sessionTitle) · \(la) vs \(lb)"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                MomentHeader(title: moment.section.name, subtitle: lapLabel, onBack: onBack)

                MomentEyebrow(
                    title: moment.type.rawValue,
                    desc: "\(matchup.a.full) vs \(matchup.b.full)"
                )

                CornerAnimationView(moment: moment, matchup: matchup)

                if !moment.comparisons.isEmpty {
                    comparisonsSection
                }

                InsightCard(title: "AI Telemetry Analysis", text: moment.explanation, start: start)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 24)
        }
        .onAppear { start = Date() }
    }

    private var comparisonsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("TELEMETRY COMPARISON")
                .font(.system(size: 11, weight: .black))
                .tracking(1.1)
                .foregroundStyle(F1.muted)

            ForEach(moment.comparisons) { comp in
                comparisonRow(comp)
            }
        }
    }

    private func comparisonRow(_ comp: MomentMetricComparison) -> some View {
        let advColor: Color = comp.advantageDriverIndex == 0
            ? matchup.colorA
            : (comp.advantageDriverIndex == 1 ? matchup.colorB : F1.muted)

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(comp.label)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                Spacer()
                Text("Δ \(comp.deltaText)")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .foregroundStyle(advColor)
            }

            HStack(spacing: 10) {
                driverMetricPill(
                    code: String(matchup.a.last.prefix(3)).uppercased(),
                    value: comp.formattedA,
                    color: matchup.colorA,
                    isWinner: comp.advantageDriverIndex == 0
                )
                driverMetricPill(
                    code: String(matchup.b.last.prefix(3)).uppercased(),
                    value: comp.formattedB,
                    color: matchup.colorB,
                    isWinner: comp.advantageDriverIndex == 1
                )
            }
        }
        .padding(12)
        .background(F1.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.08), lineWidth: 1))
    }

    private func driverMetricPill(code: String, value: String, color: Color, isWinner: Bool) -> some View {
        HStack {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(code)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(F1.muted)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(isWinner ? color.opacity(0.14) : F1.background, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(isWinner ? color.opacity(0.45) : .white.opacity(0.06), lineWidth: 1))
    }
}
=======
import SwiftUI

struct DynamicMomentDetailView: View {
    let moment: KeyMoment
    let matchup: Matchup
    let onBack: () -> Void

    @State private var start = Date()

    private var lapLabel: String {
        let la = matchup.lapNumbers[0].map { "L\($0)" } ?? "Best"
        let lb = matchup.lapNumbers[1].map { "L\($0)" } ?? "Best"
        return "\(matchup.sessionTitle) · \(la) vs \(lb)"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                MomentHeader(title: moment.section.name, subtitle: lapLabel, onBack: onBack)

                MomentEyebrow(
                    title: moment.type.rawValue,
                    desc: "\(matchup.a.full) vs \(matchup.b.full)"
                )

                CornerAnimationView(moment: moment, matchup: matchup)

                if !moment.comparisons.isEmpty {
                    comparisonsSection
                }

                InsightCard(title: "AI Telemetry Analysis", text: moment.explanation, start: start)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 24)
        }
        .onAppear { start = Date() }
    }

    private var comparisonsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("TELEMETRY COMPARISON")
                .font(.system(size: 11, weight: .black))
                .tracking(1.1)
                .foregroundStyle(F1.muted)

            ForEach(moment.comparisons) { comp in
                comparisonRow(comp)
            }
        }
    }

    private func comparisonRow(_ comp: MomentMetricComparison) -> some View {
        let advColor: Color = comp.advantageDriverIndex == 0
            ? matchup.colorA
            : (comp.advantageDriverIndex == 1 ? matchup.colorB : F1.muted)

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(comp.label)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                Spacer()
                Text("Δ \(comp.deltaText)")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .foregroundStyle(advColor)
            }

            HStack(spacing: 10) {
                driverMetricPill(
                    code: String(matchup.a.last.prefix(3)).uppercased(),
                    value: comp.formattedA,
                    color: matchup.colorA,
                    isWinner: comp.advantageDriverIndex == 0
                )
                driverMetricPill(
                    code: String(matchup.b.last.prefix(3)).uppercased(),
                    value: comp.formattedB,
                    color: matchup.colorB,
                    isWinner: comp.advantageDriverIndex == 1
                )
            }
        }
        .padding(12)
        .background(F1.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.08), lineWidth: 1))
    }

    private func driverMetricPill(code: String, value: String, color: Color, isWinner: Bool) -> some View {
        HStack {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(code)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(F1.muted)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(isWinner ? color.opacity(0.14) : F1.background, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(isWinner ? color.opacity(0.45) : .white.opacity(0.06), lineWidth: 1))
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
