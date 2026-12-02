import SwiftUI

struct TelemetryFlowView: View {
    @Bindable var model: TelemetryModel

    var body: some View {
        ZStack {
            Backdrop()
            switch model.step {
            case .circuit:
                CircuitSelectView(model: model) { model.selectCircuit($0) }.flowTransition()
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
                    QualifyingTelemetryResultsView(
                        model: model,
                        matchup: m,
                        onBack: {
                            model.cancelActiveLoads()
                            model.step = .drivers
                        },
                        onMoment: {
                            model.stopLivePolling()
                            model.step = .keyMoment($0)
                        }
                    ).flowTransition()
                }
            case .moment(let kind):
                if let m = model.matchup { momentScreen(kind, m).flowTransition() }
            case .keyMoment(let moment):
                if let comparison = model.matchup?.analysis {
                    KeyMomentDetailView(
                        moment: moment,
                        comparison: comparison,
                        onBack: { model.step = .results }
                    ).flowTransition()
                }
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
    @Bindable var model: TelemetryModel
    let onSelect: (GPCircuit) -> Void
    @State private var query = ""
    @State private var appeared = false

    private var filtered: [GPCircuit] {
        query.isEmpty ? model.availableCircuits : model.availableCircuits.filter {
            $0.name.localizedCaseInsensitiveContains(query) || $0.place.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                ScreenTitle(eyebrow: "TELEMETRY", title: "SELECT CIRCUIT",
                            subtitle: "\(model.selectedYear) FIA Formula One World Championship").reveal(appeared, 0)
                CapsuleSearchField(prompt: "Search circuits or Grand Prix", text: $query).reveal(appeared, 1)

                if model.circuitsLoading {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.mini).tint(F1.red)
                        Text("Loading \(model.selectedYear) circuit schedule...")
                            .font(.system(size: 11, weight: .medium)).foregroundStyle(F1.muted)
                    }
                    .padding(.vertical, 8)
                }

                if let error = model.circuitsError {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(F1.yellow)
                        Text("\(error) Showing saved circuit choices.")
                            .font(.system(size: 10, weight: .medium)).foregroundStyle(F1.muted)
                        Spacer()
                        Button("Retry") { model.loadCircuitsForCurrentYear() }
                            .font(.system(size: 10, weight: .bold)).foregroundStyle(F1.red)
                    }
                    .padding(9)
                    .background(F1.surface, in: RoundedRectangle(cornerRadius: 10))
                }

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
        .onAppear {
            appeared = true
            model.loadCircuitsForCurrentYear()
        }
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

            LinearGradient(colors: [.black.opacity(0.75), .clear], startPoint: .bottom, endPoint: .center)

            VStack(spacing: 5) {
                Image(systemName: "map")
                    .font(.system(size: 23, weight: .medium))
                    .foregroundStyle(circuit.tint)
                Text("LAYOUT FROM SESSION DATA")
                    .font(.system(size: 7, weight: .bold))
                    .tracking(0.5)
                    .foregroundStyle(F1.muted)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.bottom, 34)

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
