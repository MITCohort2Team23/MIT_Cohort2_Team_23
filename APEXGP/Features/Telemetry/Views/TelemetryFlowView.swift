import SwiftUI

struct TelemetryFlowView: View {
    @Bindable var model: TelemetryModel

    var body: some View {
        ZStack {
            Backdrop()
            switch model.step {
            case .circuit:
                CircuitSelectView { model.selectCircuit($0) }.flowTransition()
            case .drivers:
                DriverSelectView(
                    model: model,
                    circuit: model.circuit,
                    you: $model.you,
                    rival: $model.rival,
                    onBack: {
                        model.cancelActiveLoads()
                        model.step = .circuit
                    },
                    onCompare: { model.startCompare() }
                ).flowTransition()
            case .versus:
                if let m = model.matchup {
                    VersusLoadingView(
                        matchup: m,
                        loadState: model.loadState,
                        isLiveSession: model.selectedSession?.isLiveAvailable ?? false,
                        onRetry: { model.retryCompare() },
                        onBack: {
                            model.cancelActiveLoads()
                            model.step = .drivers
                        },
                        onDone: { model.step = .results }
                    ).flowTransition()
                }
            case .results:
                if let m = model.matchup {
                    FlowResultsView(
                        model: model,
                        m: m,
                        restoreToKeyMoments: $model.restoreToKeyMoments,
                        onBack: {
                            model.cancelActiveLoads()
                            model.step = .drivers
                        },
                        onMoment: {
                            model.stopLivePolling()
                            model.restoreToKeyMoments = true
                            model.step = .moment($0)
                        }
                    ).flowTransition()
                }
            case .moment(let kind):
                if let m = model.matchup { momentScreen(kind, m).flowTransition() }
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.88), value: model.step)
    }

    @ViewBuilder
    private func momentScreen(_ kind: FlowMoment, _ m: Matchup) -> some View {
        switch kind {
        case .straight: StraightMomentView(m: m, onBack: { model.step = .results }, onNext: { model.step = .moment(.turn11) })
        case .turn11:   TurnElevenView(m: m, onBack: { model.step = .results }, onNext: { model.step = .moment(.turn12) })
        case .turn12:   TurnTwelveView(m: m, onBack: { model.step = .results }, onNext: { model.step = .results })
        }
    }
}

struct CircuitSelectView: View {
    let onSelect: (GPCircuit) -> Void
    @State private var query = ""
    @State private var appeared = false

    private var filtered: [GPCircuit] {
        query.isEmpty ? GPCircuit.all : GPCircuit.all.filter {
            $0.name.localizedCaseInsensitiveContains(query) || $0.place.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                ScreenTitle(eyebrow: "TELEMETRY", title: "SELECT CIRCUIT",
                            subtitle: "2026 FIA Formula One World Championship").reveal(appeared, 0)
                CapsuleSearchField(prompt: "Search circuits or Grand Prix", text: $query).reveal(appeared, 1)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(Array(filtered.enumerated()), id: \.element.id) { i, c in
                        HButton(action: { onSelect(c) }) { CircuitCard(circuit: c) }
                            .buttonStyle(PressStyle())
                            .reveal(appeared, i + 2)
                    }
                }

                if filtered.isEmpty {
                    Text("No circuits found. Try another search 🫠")
                        .font(.system(size: 13, weight: .medium)).foregroundStyle(F1.muted)
                        .frame(maxWidth: .infinity).padding(.top, 30)
                }
            }
            .padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 24)
        }
        .onAppear { appeared = true }
    }
}

struct CircuitCard: View {
    let circuit: GPCircuit

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: [F1.surfaceHi, F1.surface, Color(hex: "0B0A10")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            CircuitShape(pts: circuit.pts)
                .stroke(.white.opacity(0.92), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                .shadow(color: circuit.tint.opacity(0.45), radius: 5)
                .padding(.horizontal, 24)
                .padding(.top, 20)
                .padding(.bottom, 46)

            LinearGradient(colors: [.black.opacity(0.75), .clear], startPoint: .bottom, endPoint: .center)

            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(.white.opacity(0.14), in: Circle())
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(10)

            VStack(alignment: .leading, spacing: 2) {
                Text(circuit.name)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(circuit.place)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(F1.muted)
                    .lineLimit(1)
            }
            .padding(10)
        }
        .frame(height: 144)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(.white.opacity(0.12), lineWidth: 1))
        .drawingGroup()
    }
}

// MARK: 4.2 Driver select
