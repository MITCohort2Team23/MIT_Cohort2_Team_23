// Created by Ameya Palamwar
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
    func retryTrackGeometry() {
        cachedSplineCircuitID = selectedCircuit.id
        cachedTrackSpline = TrackSpline.build(for: selectedCircuit)
    }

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
            rewardedStops: rewardedStops,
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
    private var rewardedStops: Set<Int> = []
    private var acknowledgedPitLaps: Set<Int> = []
    @ObservationIgnored private var simTask: Task<Void, Never>?
    @ObservationIgnored private var countdownTask: Task<Void, Never>?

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
        rewardedStops = []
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
        guard step == .raceSimulation, simPhase == .ready, timeline != nil else { return }
        cancelCountdown()
        // Claim the start synchronously so two taps in a single frame cannot restart the lights.
        simPhase = .countdown(lit: 1)
        countdownTask = Task { @MainActor [weak self] in
            for lit in 1...5 {
                try? await Task.sleep(for: .milliseconds(700))
                guard !Task.isCancelled, self?.step == .raceSimulation else { return }
                if lit < 5 { self?.simPhase = .countdown(lit: lit + 1) }
            }
            let randomHoldMs = Int.random(in: 400...1200)
            try? await Task.sleep(for: .milliseconds(randomHoldMs))
            guard !Task.isCancelled, let self, self.step == .raceSimulation else { return }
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
        rewardedStops = []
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

    func suspendSimulation() {
        guard step == .raceSimulation else { return }
        if case .countdown = simPhase {
            cancelCountdown()
            simPhase = .ready
        } else if !raceState.isPaused {
            togglePause()
        }
    }

    func togglePause() {
        guard step == .raceSimulation, simPhase == .running || simPhase == .lightsOut,
              !raceState.isFinished else { return }
        raceState.isPaused.toggle()
        if raceState.isPaused {
            stopSimulationLoop()
        } else {
            startSimulationLoop()
        }
    }

    func cycleSpeed() {
        setSpeed(RacePlayback.next(after: raceState.speedMultiplier))
    }

    func setSpeed(_ multiplier: Double) {
        guard RacePlayback.rates.contains(multiplier) else { return }
        raceState.speedMultiplier = multiplier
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
        guard paceMode != mode, !raceState.hasUserFinished else { return }
        paceMode = mode
        respliceUserTimelineFromCurrentLap()
        // A faster final lap can cross the finish while the playback task is suspended.
        if raceState.isPaused && raceState.isFinished { skipToFinish() }
    }

    /// Pit-wall call: schedule/force a pit stop at the end of the current lap onto `nextCompound`.
    @discardableResult
    func callPitThisLap(compound nextCompound: TyreCompound) -> Bool {
        guard (simPhase == .running || simPhase == .lightsOut), timeline != nil, !raceState.isFinished,
              !raceState.isPittingUser else { return false }
        let lap = raceState.userCurrentLap
        guard let updated = strategy.boxingThisLap(lap, onto: nextCompound, totalLaps: selectedCircuit.totalLaps) else {
            return false
        }
        strategy = updated
        acknowledgedPitLaps.insert(lap)
        respliceUserTimelineFromCurrentLap()
        return true
    }

    @discardableResult
    func applyAlternativeStrategy(_ option: AlternativeStrategyOption) -> Bool {
        guard (simPhase == .running || simPhase == .lightsOut), timeline != nil, !raceState.isFinished,
              !raceState.isPittingUser,
              engineerSnapshot.alternatives.contains(where: { $0.matchesReviewedPlan(option) }),
              let updated = strategy.applying(
                  option.action,
                  currentLap: raceState.userCurrentLap,
                  totalLaps: selectedCircuit.totalLaps
              ) else { return false }
        strategy = updated
        respliceUserTimelineFromCurrentLap()
        return true
    }

    private func respliceUserTimelineFromCurrentLap() {
        guard let existing = timeline else { return }
        let splicedLaps = TryOnRaceEngine.replannedLapTimes(
            circuit: selectedCircuit,
            strategy: strategy,
            seed: TryOnRaceEngine.userSeed(for: selectedCircuit),
            paceMode: paceMode,
            currentLap: raceState.userCurrentLap,
            existingLaps: existing.userLapTimes
        )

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
        guard step == .raceSimulation, let lap = raceState.pitPromptLap,
              let index = strategy.pitLaps.firstIndex(of: lap) else { return }
        acknowledgedPitLaps.insert(lap)
        // Small pit-crew synchronization bonus (0.45s) for reacting to BOX BOX
        if rewardedStops.count < 2 { rewardedStops.insert(index) }
        refreshRaceState()
    }

    func skipToFinish() {
        guard step == .raceSimulation, let timeline else { return }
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
            // Sample at 20 Hz. Include scheduling delays but never jump through a long stall.
            var lastTick = ProcessInfo.processInfo.systemUptime
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(50))
                guard !Task.isCancelled, let self, self.step == .raceSimulation,
                      let timeline = self.timeline, !self.raceState.isPaused else { return }
                let now = ProcessInfo.processInfo.systemUptime
                let elapsed = min(0.15, max(0, now - lastTick))
                lastTick = now
                let simRate = timeline.circuit.baseLapTime / 12.0
                self.raceClockSeconds += elapsed * simRate * self.raceState.speedMultiplier
                self.refreshRaceState()

                if self.raceState.isFinished {
                    self.simPhase = .finished
                    try? await Task.sleep(for: .milliseconds(900))
                    guard !Task.isCancelled, self.step == .raceSimulation else { return }
                    self.simTask = nil
                    self.completeRace()
                    return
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
            rewardedStops: rewardedStops,
            acknowledgedPitLaps: acknowledgedPitLaps,
            isPaused: raceState.isPaused,
            speedMultiplier: raceState.speedMultiplier
        )
    }

    private func completeRace() {
        guard let timeline else { return }
        raceResult = TryOnRaceEngine.buildResult(timeline: timeline, rewardedStops: rewardedStops)
        step = .raceDebrief
    }
}
