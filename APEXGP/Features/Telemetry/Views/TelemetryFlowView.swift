import SwiftUI

struct TelemetryFlowView: View {
    @Bindable var model: TelemetryModel

    var body: some View {
        ZStack {
            Backdrop()
            switch model.step {
            case .circuit:
                SelectCircuitView(
                    initialSelectionID: model.selectedCircuitData.id,
                    onBack: model.circuitReturnStep.map { returnStep in
                        {
                            model.circuitReturnStep = nil
                            model.step = returnStep
                        }
                    },
                    onSelect: { model.selectCircuit($0) }
                ).flowTransition()
            case .drivers:
                DriverSelectView(
                    model: model,
                    circuit: model.circuit,
                    you: $model.you,
                    rival: $model.rival,
                    onBack: {
                        model.cancelActiveLoads()
                        model.circuitReturnStep = nil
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

// MARK: 4.2 Driver select
