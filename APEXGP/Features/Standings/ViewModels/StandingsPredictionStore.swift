//
//  StandingsPredictionStore.swift
//  f1
//
//  Coordinator store bridging APEXGPApp's StandingsPredictionStore contract
//  with the Race Intelligence store (RaceIntelStore).
//

import Foundation
import SwiftUI

@Observable
final class StandingsPredictionStore {
    var mode: StandingsTabMode = .predictor
    var step: StandingsFlowStep = .makePicks {
        didSet {
            if step == .makePicks {
                raceIntel.resetToHome()
            }
        }
    }

    var raceIntel: RaceIntelStore

    init(raceIntel: RaceIntelStore = RaceIntelStore()) {
        self.raceIntel = raceIntel
    }
}
