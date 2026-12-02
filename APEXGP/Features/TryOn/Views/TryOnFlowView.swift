//
//  TryOnFlowView.swift
//  f1
//
//  Coordinator for the TRY-ON feature module.
//

import SwiftUI

struct TryOnFlowView: View {
    @Bindable var store: TryOnStore

    var body: some View {
        ZStack {
            Backdrop()
            switch store.step {
            case .home:
                TryOnHomeView(store: store).flowTransition()
            case .circuitSelect:
                SelectCircuitView(
                    circuits: store.circuits,
                    initialSelectionID: store.selectedCircuit.id,
                    eyebrow: "TRY-ON · CIRCUIT",
                    backTitle: "TRY-ON",
                    onBack: { store.backToHome() },
                    onSelect: { store.selectCircuit($0) }
                ).flowTransition()
            case .strategySetup:
                StrategySetupView(store: store).flowTransition()
            case .raceSimulation:
                RaceSimulationView(store: store).flowTransition()
            case .raceDebrief:
                RaceDebriefView(store: store).flowTransition()
            case .gridRivals:
                GridRivalsFlowView(tryOnStore: store, store: store.gridRivalsStore).flowTransition()
            case .reactionRush:
                ReactionRushView(store: store).flowTransition()
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.88), value: store.step)
    }
}
