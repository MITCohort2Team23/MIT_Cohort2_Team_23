//
//  TryOnStore.swift
//  f1
//
//  Central state management for the TRY-ON feature flow.
//

import Foundation
import SwiftUI

@Observable
final class TryOnStore {
    private let circuitSelection: SharedCircuitSelection

    var step: TryOnStep = .home
    let circuits: [CircuitData] = CircuitData.all
    var selectedCircuit: CircuitData { circuitSelection.selectedCircuit }
    private var cachedSplineCircuitID: String
    private var cachedTrackSpline: TrackSpline
    var trackSpline: TrackSpline {
        if cachedSplineCircuitID != selectedCircuit.id {
            let built = TrackSpline.build(for: selectedCircuit)
            cachedSplineCircuitID = selectedCircuit.id
            cachedTrackSpline = built
        }
        return cachedTrackSpline
    }
    var strategy: RaceStrategy
    var raceState: RaceState
    var raceResult: RaceResult?
    var cameraMode: RaceCameraMode = .chase
    var simulationViewMode: SimulationViewMode = .race
    var lightingStyle: RaceEnvironmentStyle = .day
    var paceMode: PaceMode = .balanced
    var simPhase: TryOnSimPhase = .ready

    /// Live motorsport engineering telemetry derived directly from the active simulation.
    var engineerSnapshot: RaceEngineerSnapshot {
        RaceEngineerCalculator.snapshot(
            raceClockSeconds: raceClockSeconds,
            raceState: raceState,
            timeline: timeline,
            circuit: selectedCircuit,
            strategy: strategy,
            spline: trackSpline,
            userPitBonusSeconds: userPitBonusSeconds,
            paceMode: paceMode
        )
    }

    var isImmersive: Bool {
        step == .raceSimulation || (step == .gridRivals && gridRivalsStore.step == .raceSimulation)
    }

    // Reaction Rush persistence
    var reactionBestMs: Int?

    // Grid Rivals multiplayer coordinator
    var gridRivalsStore: GridRivalsStore

    // Active race simulation state
    private var timeline: SimulatedTimeline?
    private var raceClockSeconds: Double = 0
    private var userPitBonusSeconds: Double = 0
    private var acknowledgedPitLaps: Set<Int> = []
    private var simTask: Task<Void, Never>?
    private var countdownTask: Task<Void, Never>?

    private let reactionBestKey = "f1_tryon_reaction_best_ms_v1"

    init(circuitSelection: SharedCircuitSelection = SharedCircuitSelection()) {
        self.circuitSelection = circuitSelection
        let initialCircuit = circuitSelection.selectedCircuit
        let initialStrategy = RaceStrategy.defaultStrategy(pitStops: 2, totalLaps: initialCircuit.totalLaps)
        self.cachedSplineCircuitID = initialCircuit.id
        self.cachedTrackSpline = TrackSpline.build(for: initialCircuit)
        self.strategy = initialStrategy
        self.lightingStyle = RaceEnvironmentStyle(weather: initialCircuit.weather)
        self.raceState = RaceState.initial(circuit: initialCircuit, strategy: initialStrategy)
        self.gridRivalsStore = GridRivalsStore(circuitSelection: circuitSelection)

        let savedBest = UserDefaults.standard.integer(forKey: reactionBestKey)
        self.reactionBestMs = savedBest > 0 ? savedBest : nil
    }

    // MARK: - Navigation

    func backToHome() {
        stopSimulationLoop()
        cancelCountdown()
        gridRivalsStore.stopSimulationLoop()
        step = .home
    }

    func openCircuitSelect() {
        stopSimulationLoop()
        cancelCountdown()
        step = .circuitSelect
    }

    func openGridRivals() {
        step = .gridRivals
    }

    func openReactionRush() {
        step = .reactionRush
    }

    func selectCircuit(_ circuit: CircuitData) {
        circuitSelection.select(circuit)
        cachedSplineCircuitID = circuit.id
        cachedTrackSpline = TrackSpline.build(for: circuit)
        strategy = RaceStrategy.defaultStrategy(pitStops: strategy.pitStopCount, totalLaps: circuit.totalLaps)
        lightingStyle = RaceEnvironmentStyle(weather: circuit.weather)
        raceResult = nil
        step = .strategySetup
    }

    // MARK: - Strategy Configuration

    func setPitStopCount(_ count: Int) {
        let clamped = min(max(count, 1), 3)
        guard clamped != strategy.pitStopCount else { return }

        let newPits = RaceStrategy.evenPitLaps(count: clamped, totalLaps: selectedCircuit.totalLaps)
        let neededStints = clamped + 1
        var newCompounds = strategy.stintCompounds
        let fallbackDefaults: [TyreCompound] = [.soft, .medium, .hard, .soft]
        while newCompounds.count < neededStints {
            newCompounds.append(fallbackDefaults[newCompounds.count % fallbackDefaults.count])
        }
        if newCompounds.count > neededStints {
            newCompounds = Array(newCompounds.prefix(neededStints))
        }

        strategy = RaceStrategy(
            pitStopCount: clamped,
            pitLaps: newPits,
            stintCompounds: newCompounds
        )
    }

    func updatePitLap(at index: Int, to newLap: Int) {
        guard index >= 0 && index < strategy.pitLaps.count else { return }
        let range = strategy.validRange(forStop: index, totalLaps: selectedCircuit.totalLaps)
        let clamped = min(max(newLap, range.lowerBound), range.upperBound)
        if strategy.pitLaps[index] != clamped {
            strategy.pitLaps[index] = clamped
        }
    }

    func updateCompound(at stintIndex: Int, to compound: TyreCompound) {
        guard stintIndex >= 0 && stintIndex < strategy.stintCompounds.count else { return }
        strategy.stintCompounds[stintIndex] = compound
    }

    // MARK: - Race Simulation Lifecycle

    func quickStartSimulation() {
        startRace()
    }

    func startRace() {
        stopSimulationLoop()
        cancelCountdown()
        raceResult = nil
        raceClockSeconds = 0
        userPitBonusSeconds = 0
        acknowledgedPitLaps = []
        cameraMode = .chase
        simulationViewMode = .race
        paceMode = .balanced

        if strategy.pitLaps.contains(where: { $0 >= selectedCircuit.totalLaps }) {
            strategy = RaceStrategy(
                pitStopCount: strategy.pitStopCount,
                pitLaps: RaceStrategy.evenPitLaps(count: strategy.pitStopCount, totalLaps: selectedCircuit.totalLaps),
                stintCompounds: strategy.stintCompounds
            )
        }

        let botStrategy = selectedCircuit.defaultBotStrategy
        let simTimeline = TryOnRaceEngine.simulate(
            circuit: selectedCircuit,
            userStrategy: strategy,
            botStrategy: botStrategy
        )
        timeline = simTimeline
        var initial = RaceState.initial(circuit: selectedCircuit, strategy: strategy)
        initial.statusBanner = "ON THE GRID · Tap START to go racing"
        raceState = initial
        simPhase = .ready
        step = .raceSimulation
    }

    func beginSimulation() {
        guard simPhase == .ready else { return }
        cancelCountdown()
        countdownTask = Task { @MainActor [weak self] in
            guard let self else { return }
            for lit in 1...5 {
                if Task.isCancelled { return }
                self.simPhase = .countdown(lit: lit)
                try? await Task.sleep(for: .milliseconds(700))
                if Task.isCancelled { return }
            }
            let randomHoldMs = Int.random(in: 400...1200)
            try? await Task.sleep(for: .milliseconds(randomHoldMs))
            if Task.isCancelled { return }
            self.simPhase = .lightsOut
            self.raceState.statusBanner = "LIGHTS OUT! Away we go at \(self.selectedCircuit.grandPrixName)"
            self.startSimulationLoop()
            try? await Task.sleep(for: .milliseconds(900))
            if Task.isCancelled { return }
            if self.simPhase == .lightsOut {
                self.simPhase = .running
            }
        }
    }

    func restartSimulation() {
        stopSimulationLoop()
        cancelCountdown()
        let prevSpeed = raceState.speedMultiplier
        raceResult = nil
        raceClockSeconds = 0
        userPitBonusSeconds = 0
        acknowledgedPitLaps = []
        paceMode = .balanced

        let botStrategy = selectedCircuit.defaultBotStrategy
        let simTimeline = TryOnRaceEngine.simulate(
            circuit: selectedCircuit,
            userStrategy: strategy,
            botStrategy: botStrategy
        )
        timeline = simTimeline
        var initial = RaceState.initial(circuit: selectedCircuit, strategy: strategy)
        initial.speedMultiplier = prevSpeed
        raceState = initial
        simPhase = .ready
        beginSimulation()
    }

    func togglePause() {
        guard simPhase == .running || simPhase == .lightsOut else { return }
        raceState.isPaused.toggle()
    }

    func cycleSpeed() {
        let next: Double
        switch raceState.speedMultiplier {
        case 1.0: next = 2.0
        case 2.0: next = 4.0
        default:  next = 1.0
        }
        raceState.speedMultiplier = next
    }

    func setCameraMode(_ mode: RaceCameraMode) {
        cameraMode = mode
    }

    func setSimulationViewMode(_ mode: SimulationViewMode) {
        simulationViewMode = mode
    }

    func setLightingStyle(_ style: RaceEnvironmentStyle) {
        lightingStyle = style
    }

    func cycleLightingStyle() {
        lightingStyle = lightingStyle.next
    }

    func setPaceMode(_ mode: PaceMode) {
        guard paceMode != mode else { return }
        paceMode = mode
        respliceUserTimelineFromCurrentLap()
    }

    /// Pit-wall call: schedule/force a pit stop at the end of the current lap onto `nextCompound`.
    func callPitThisLap(compound nextCompound: TyreCompound) {
        guard !raceState.isFinished, !raceState.isPittingUser else { return }
        let targetLap = min(selectedCircuit.totalLaps - 1, max(1, raceState.currentLap))
        guard targetLap < selectedCircuit.totalLaps else { return }

        var updated = strategy
        if let existingIdx = updated.pitLaps.firstIndex(where: { $0 >= targetLap }) {
            updated.pitLaps[existingIdx] = targetLap
            let stintIdx = existingIdx + 1
            if stintIdx < updated.stintCompounds.count {
                updated.stintCompounds[stintIdx] = nextCompound
            }
        } else {
            updated.pitStopCount += 1
            updated.pitLaps.append(targetLap)
            updated.stintCompounds.append(nextCompound)
        }
        updated.pitLaps.sort()
        strategy = updated
        acknowledgedPitLaps.insert(targetLap)
        respliceUserTimelineFromCurrentLap()
    }

    /// Applies one of the live Engineer alternative strategies mid-race.
    func applyAlternativeStrategy(_ option: AlternativeStrategyOption) {
        guard !raceState.isFinished else { return }
        let currentLap = raceState.currentLap
        var updated = strategy

        switch option.action {
        case .shiftNextPit(let toLap):
            if let idx = updated.pitLaps.firstIndex(where: { $0 >= currentLap }) {
                updated.pitLaps[idx] = max(currentLap, min(selectedCircuit.totalLaps - 1, toLap))
            }
        case .swapNextCompound(let compound):
            if let idx = updated.pitLaps.firstIndex(where: { $0 >= currentLap }) {
                let stintIdx = idx + 1
                if stintIdx < updated.stintCompounds.count {
                    updated.stintCompounds[stintIdx] = compound
                }
            }
        case .addExtraStop(let atLap, let compound):
            let clamped = max(currentLap, min(selectedCircuit.totalLaps - 1, atLap))
            if !updated.pitLaps.contains(clamped) {
                updated.pitStopCount += 1
                updated.pitLaps.append(clamped)
                updated.pitLaps.sort()
                updated.stintCompounds.append(compound)
            }
        }

        strategy = updated
        respliceUserTimelineFromCurrentLap()
    }

    /// Seamlessly recomputes remaining user lap times from `currentLap` forward without resetting elapsed time.
    private func respliceUserTimelineFromCurrentLap() {
        guard let existing = timeline else { return }
        let seed = selectedCircuit.id.unicodeScalars.reduce(0) { $0 + Int($1.value) } + 17
        let freshLaps = TryOnRaceEngine.computeLapTimes(
            circuit: selectedCircuit,
            strategy: strategy,
            seed: seed,
            paceOffset: paceMode.lapTimeDeltaSeconds
        )

        let keepCount = max(0, min(existing.userLapTimes.count, raceState.currentLap - 1))
        var splicedLaps = Array(existing.userLapTimes.prefix(keepCount))
        if keepCount < freshLaps.count {
            splicedLaps.append(contentsOf: freshLaps[keepCount...])
        }

        var userCum = [0.0]
        for lap in splicedLaps {
            userCum.append((userCum.last ?? 0.0) + lap)
        }

        timeline = SimulatedTimeline(
            circuit: existing.circuit,
            userStrategy: strategy,
            botStrategy: existing.botStrategy,
            userLapTimes: splicedLaps,
            botLapTimes: existing.botLapTimes,
            userCumulative: userCum,
            botCumulative: existing.botCumulative
        )
        refreshRaceState()
    }

    func triggerPitNow() {
        guard let lap = raceState.pitPromptLap else { return }
        acknowledgedPitLaps.insert(lap)
        // Small pit-crew synchronization bonus (0.45s) for reacting to BOX BOX
        userPitBonusSeconds = min(0.90, userPitBonusSeconds + 0.45)
        refreshRaceState()
    }

    func skipToFinish() {
        guard let timeline else { return }
        stopSimulationLoop()
        cancelCountdown()
        let finishClock = max(timeline.userCumulative.last ?? 0, timeline.botCumulative.last ?? 0)
        raceClockSeconds = finishClock
        refreshRaceState()
        simPhase = .finished
        completeRace()
    }

    func exitSimulationToSetup() {
        stopSimulationLoop()
        cancelCountdown()
        step = .strategySetup
    }

    func rematch() {
        stopSimulationLoop()
        cancelCountdown()
        raceResult = nil
        step = .strategySetup
    }

    // MARK: - Reaction Rush

    func recordReaction(ms: Int) {
        if let best = reactionBestMs {
            if ms < best {
                reactionBestMs = ms
                UserDefaults.standard.set(ms, forKey: reactionBestKey)
            }
        } else {
            reactionBestMs = ms
            UserDefaults.standard.set(ms, forKey: reactionBestKey)
        }
    }

    // MARK: - Simulation Loop

    private func startSimulationLoop() {
        stopSimulationLoop()
        simTask = Task { @MainActor [weak self] in
            // 20 Hz SwiftUI state updates (3x less UI layout overhead) while RealityKit interpolates smoothly at 60 FPS
            let tickNanoseconds: UInt64 = 50_000_000
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: tickNanoseconds)
                guard !Task.isCancelled, let self, self.timeline != nil else { return }

                if !self.raceState.isPaused {
                    let simRate = self.selectedCircuit.baseLapTime / 12.0
                    let effectiveMultiplier = self.raceState.speedMultiplier == 1.0 ? 0.85 : self.raceState.speedMultiplier
                    self.raceClockSeconds += (1.0 / 20.0) * simRate * effectiveMultiplier
                    self.refreshRaceState()

                    if self.raceState.isFinished {
                        self.simPhase = .finished
                        self.stopSimulationLoop()
                        try? await Task.sleep(nanoseconds: 900_000_000)
                        if !Task.isCancelled {
                            self.completeRace()
                        }
                        return
                    }
                }
            }
        }
    }

    private func cancelCountdown() {
        countdownTask?.cancel()
        countdownTask = nil
    }

    private func stopSimulationLoop() {
        simTask?.cancel()
        simTask = nil
    }

    private func refreshRaceState() {
        guard let timeline else { return }
        raceState = TryOnRaceEngine.state(
            at: raceClockSeconds,
            timeline: timeline,
            spline: trackSpline,
            userPitBonusSeconds: userPitBonusSeconds,
            acknowledgedPitLaps: acknowledgedPitLaps,
            isPaused: raceState.isPaused,
            speedMultiplier: raceState.speedMultiplier
        )
    }

    private func completeRace() {
        guard let timeline else { return }
        raceResult = TryOnRaceEngine.buildResult(timeline: timeline, userPitBonusSeconds: userPitBonusSeconds)
        step = .raceDebrief
    }
}
