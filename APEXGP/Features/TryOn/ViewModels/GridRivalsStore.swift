<<<<<<< HEAD
import Foundation
import SwiftUI

@Observable
final class GridRivalsStore {
    private let circuitSelection: SharedCircuitSelection

    var step: GridRivalsStep = .roomSetup
    var playerCount: Int = 4
    var roomCode: String?
    var isHost: Bool = true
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
    var drivers: [GridRivalDriver] = []
    var userStrategy: RaceStrategy
    var cameraMode: RaceCameraMode = .chase
    var simulationViewMode: SimulationViewMode = .race
    var lightingStyle: RaceEnvironmentStyle = .day
    var paceMode: PaceMode = .balanced

    /// Live motorsport engineering telemetry for Grid Rivals multiplayer.
    var engineerSnapshot: RaceEngineerSnapshot {
        RaceEngineerCalculator.multiplayerSnapshot(
            raceClockSeconds: raceClockSeconds,
            multiState: raceState,
            timeline: timeline,
            circuit: selectedCircuit,
            strategy: userStrategy,
            spline: trackSpline,
            paceMode: paceMode
        )
    }

    // Shared reaction-event state
    var sharedLightsOutTimestamp: Date?
    var hasSubmittedReaction: Bool = false

    // Live simulation state
    var raceState: GridRivalsRaceState
    var classification: GridRivalsClassification?

    private var timeline: GridRivalsTimeline?
    private var raceClockSeconds: Double = 0
    @ObservationIgnored private var waitingForScene = false
    @ObservationIgnored private var simTask: Task<Void, Never>?

    init(circuitSelection: SharedCircuitSelection = SharedCircuitSelection()) {
        self.circuitSelection = circuitSelection
        let initialCircuit = circuitSelection.selectedCircuit
        self.cachedSplineCircuitID = initialCircuit.id
        self.cachedTrackSpline = TrackSpline.build(for: initialCircuit)
        let defaultStrat = RaceStrategy.defaultStrategy(pitStops: 2, totalLaps: initialCircuit.totalLaps)
        self.userStrategy = defaultStrat
        self.lightingStyle = RaceEnvironmentStyle(weather: initialCircuit.weather)
        let initialDrivers = GridRivalDriver.defaultRoster(playerCount: 4, circuit: initialCircuit)
        self.drivers = initialDrivers
        self.raceState = GridRivalsRaceState(
            currentLap: 1,
            totalLaps: initialCircuit.totalLaps,
            elapsedTime: 0,
            cars: [],
            userCar: nil,
            userPosition: 1,
            statusBanner: nil,
            isPaused: false,
            speedMultiplier: 1.0,
            isFinished: false
        )
    }

    // MARK: - Room Setup

    func createRoom(playerCount: Int, circuit: CircuitData) {
        self.playerCount = playerCount
        self.isHost = true
        circuitSelection.select(circuit)
        self.cachedSplineCircuitID = circuit.id
        self.cachedTrackSpline = TrackSpline.build(for: circuit)
        let suffix = Int.random(in: 100...999)
        self.roomCode = "APX\(suffix)"
        resetRosterForLobby()
    }

    func joinRoom(code: String, circuit: CircuitData) -> Bool {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard trimmed.count >= 4 else { return false }
        self.roomCode = trimmed
        self.isHost = false
        self.playerCount = 4
        circuitSelection.select(circuit)
        self.cachedSplineCircuitID = circuit.id
        self.cachedTrackSpline = TrackSpline.build(for: circuit)
        resetRosterForLobby()
        return true
    }

    private func resetRosterForLobby() {
        drivers = GridRivalDriver.defaultRoster(playerCount: playerCount, circuit: selectedCircuit)
        userStrategy = RaceStrategy.defaultStrategy(pitStops: 2, totalLaps: selectedCircuit.totalLaps)
        sharedLightsOutTimestamp = nil
        hasSubmittedReaction = false
        classification = nil
    }

    func proceedToCircuitSelect() {
        step = .circuitSelect
    }

    func selectCircuitAndProceed(_ circuit: CircuitData) {
        selectCircuit(circuit)
        step = .strategySetup
    }

    func proceedToStrategySetup() {
        step = .strategySetup
    }

    // MARK: - Strategy Setup (reuses Versus Bot strategy rules)

    func selectCircuit(_ circuit: CircuitData) {
        circuitSelection.select(circuit)
        cachedSplineCircuitID = circuit.id
        cachedTrackSpline = TrackSpline.build(for: circuit)
        userStrategy = RaceStrategy.defaultStrategy(pitStops: userStrategy.pitStopCount, totalLaps: circuit.totalLaps)
        lightingStyle = RaceEnvironmentStyle(weather: circuit.weather)
        drivers = GridRivalDriver.defaultRoster(playerCount: playerCount, circuit: circuit)
    }

    func setPitStopCount(_ count: Int) {
        let clamped = min(max(count, 1), 3)
        guard clamped != userStrategy.pitStopCount else { return }

        let newPits = RaceStrategy.evenPitLaps(count: clamped, totalLaps: selectedCircuit.totalLaps)
        let neededStints = clamped + 1
        var newCompounds = userStrategy.stintCompounds
        let fallbackDefaults: [TyreCompound] = [.soft, .medium, .hard, .soft]
        while newCompounds.count < neededStints {
            newCompounds.append(fallbackDefaults[newCompounds.count % fallbackDefaults.count])
        }
        if newCompounds.count > neededStints {
            newCompounds = Array(newCompounds.prefix(neededStints))
        }

        userStrategy = RaceStrategy(pitStopCount: clamped, pitLaps: newPits, stintCompounds: newCompounds)
    }

    func updatePitLap(at index: Int, to newLap: Int) {
        guard index >= 0 && index < userStrategy.pitLaps.count else { return }
        let range = userStrategy.validRange(forStop: index, totalLaps: selectedCircuit.totalLaps)
        let clamped = min(max(newLap, range.lowerBound), range.upperBound)
        if userStrategy.pitLaps[index] != clamped {
            userStrategy.pitLaps[index] = clamped
        }
    }

    func updateCompound(at stintIndex: Int, to compound: TyreCompound) {
        guard stintIndex >= 0 && stintIndex < userStrategy.stintCompounds.count else { return }
        userStrategy.stintCompounds[stintIndex] = compound
    }

    func lockUserStrategyAndProceed() {
        if let idx = drivers.firstIndex(where: { $0.isUser }) {
            drivers[idx].strategy = userStrategy
            drivers[idx].hasLockedStrategy = true
            drivers[idx].isReady = true
        }
        step = .gridFormation
    }

    // MARK: - Grid Formation -> Reaction Rush

    var allPlayersReady: Bool {
        !drivers.isEmpty && drivers.allSatisfy { $0.isReady && $0.hasLockedStrategy }
    }

    func startReactionRush() {
        sharedLightsOutTimestamp = nil
        hasSubmittedReaction = false
        for idx in drivers.indices {
            drivers[idx].reactionMs = nil
            drivers[idx].didJumpStart = false
        }
        step = .reactionRush
    }

    func registerSharedLightsOut(at timestamp: Date) {
        if sharedLightsOutTimestamp == nil {
            sharedLightsOutTimestamp = timestamp
        }
    }

    /// Records the user's reaction against the authoritative lights-out timestamp,
    /// prevents duplicate submissions, and computes starting grid positions.
    func submitUserReaction(at tapTime: Date, isJumpStart: Bool) {
        guard !hasSubmittedReaction else { return }
        hasSubmittedReaction = true

        if let userIdx = drivers.firstIndex(where: { $0.isUser }) {
            if isJumpStart {
                drivers[userIdx].didJumpStart = true
                drivers[userIdx].reactionMs = nil
            } else {
                let startRef = sharedLightsOutTimestamp ?? tapTime
                let ms = max(1, Int((tapTime.timeIntervalSince(startRef) * 1000.0).rounded()))
                drivers[userIdx].didJumpStart = false
                drivers[userIdx].reactionMs = ms
            }
        }

        // Local preview rivals record deterministic reaction times against the same start event
        let sampleRivalMs = [218, 301, 312]
        var rivalCounter = 0
        for idx in drivers.indices where !drivers[idx].isUser {
            let base = sampleRivalMs[rivalCounter % sampleRivalMs.count]
            let jitter = Int.random(in: -12...14)
            drivers[idx].reactionMs = max(165, base + jitter)
            drivers[idx].didJumpStart = false
            rivalCounter += 1
        }

        drivers = GridRivalsEngine.rankStartingGrid(drivers: drivers)
    }

    // MARK: - Multiplayer Race Simulation

    func launchMultiplayerRace(waitForScene: Bool = false) {
        stopSimulationLoop()
        classification = nil
        raceClockSeconds = 0
        cameraMode = .chase
        simulationViewMode = .race
        paceMode = .balanced

        let simTimeline = GridRivalsEngine.simulate(circuit: selectedCircuit, drivers: drivers)
        timeline = simTimeline
        raceState = GridRivalsEngine.state(
            at: 0,
            timeline: simTimeline,
            spline: trackSpline,
            isPaused: false,
            speedMultiplier: 1.0
        )
        waitingForScene = waitForScene
        step = .raceSimulation
        if !waitingForScene { startSimulationLoop() }
    }

    func sceneDidLoad() {
        guard step == .raceSimulation, waitingForScene else { return }
        waitingForScene = false
        if !raceState.isPaused { startSimulationLoop() }
    }

    func togglePause() {
        guard step == .raceSimulation, !raceState.isFinished else { return }
        raceState.isPaused.toggle()
        if raceState.isPaused {
            stopSimulationLoop()
        } else if !waitingForScene {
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
        let playerFinished = (raceState.userCar?.raceDistance ?? 0) >= Double(raceState.totalLaps)
        guard paceMode != mode, !playerFinished else { return }
        paceMode = mode
        respliceUserTimelineFromCurrentLap()
        // A faster final lap can cross the finish while the playback task is suspended.
        if raceState.isPaused && raceState.isFinished { skipToFinish() }
    }

    func restartSimulation() {
        let prevMode = simulationViewMode
        let prevLighting = lightingStyle
        launchMultiplayerRace()
        simulationViewMode = prevMode
        lightingStyle = prevLighting
    }

    @discardableResult
    func callPitThisLap(compound nextCompound: TyreCompound) -> Bool {
        guard step == .raceSimulation, timeline != nil, !raceState.isFinished,
              let userCar = raceState.userCar, !userCar.isInPit else { return false }
        let lap = userCar.currentLap
        guard let updated = userStrategy.boxingThisLap(lap, onto: nextCompound, totalLaps: selectedCircuit.totalLaps) else {
            return false
        }
        userStrategy = updated
        if let index = drivers.firstIndex(where: { $0.isUser }) {
            drivers[index].strategy = updated
        }
        respliceUserTimelineFromCurrentLap()
        return true
    }

    @discardableResult
    func applyAlternativeStrategy(_ option: AlternativeStrategyOption) -> Bool {
        guard step == .raceSimulation, timeline != nil, !raceState.isFinished,
              let userCar = raceState.userCar, !userCar.isInPit,
              engineerSnapshot.alternatives.contains(where: { $0.matchesReviewedPlan(option) }),
              let updated = userStrategy.applying(
                  option.action,
                  currentLap: userCar.currentLap,
                  totalLaps: selectedCircuit.totalLaps
              ) else { return false }
        userStrategy = updated
        if let index = drivers.firstIndex(where: { $0.isUser }) {
            drivers[index].strategy = updated
        }
        respliceUserTimelineFromCurrentLap()
        return true
    }

    private func respliceUserTimelineFromCurrentLap() {
        guard let existing = timeline, let userDriver = drivers.first(where: { $0.isUser }) else { return }
        let splicedLaps = TryOnRaceEngine.replannedLapTimes(
            circuit: selectedCircuit,
            strategy: userStrategy,
            seed: GridRivalsEngine.seed(circuit: selectedCircuit, driver: userDriver),
            paceMode: paceMode,
            currentLap: raceState.userCar?.currentLap ?? raceState.currentLap,
            existingLaps: existing.lapTimesByDriver[userDriver.id] ?? [],
            launchPenaltySeconds: GridRivalsEngine.launchPenalty(for: userDriver, among: existing.drivers)
        )

        var cum = [0.0]
        for l in splicedLaps {
            cum.append((cum.last ?? 0.0) + l)
        }

        var updatedLapMap = existing.lapTimesByDriver
        var updatedCumMap = existing.cumulativeByDriver
        updatedLapMap[userDriver.id] = splicedLaps
        updatedCumMap[userDriver.id] = cum

        timeline = GridRivalsTimeline(
            circuit: existing.circuit,
            drivers: drivers,
            lapTimesByDriver: updatedLapMap,
            cumulativeByDriver: updatedCumMap
        )
        refreshRaceState()
    }

    func skipToFinish() {
        guard step == .raceSimulation, let timeline else { return }
        stopSimulationLoop()
        raceClockSeconds = timeline.finishClock
        refreshRaceState()
        completeRace()
    }

    func raceAgain() {
        stopSimulationLoop()
        classification = nil
        sharedLightsOutTimestamp = nil
        hasSubmittedReaction = false
        for idx in drivers.indices {
            drivers[idx].reactionMs = nil
            drivers[idx].didJumpStart = false
        }
        step = .strategySetup
    }

    func resetToRoomSetup() {
        stopSimulationLoop()
        step = .roomSetup
    }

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
                    try? await Task.sleep(for: .milliseconds(900))
                    guard !Task.isCancelled, self.step == .raceSimulation else { return }
                    self.simTask = nil
                    self.completeRace()
                    return
                }
            }
        }
    }

    func stopSimulationLoop() {
        simTask?.cancel()
        simTask = nil
    }

    private func refreshRaceState() {
        guard let timeline else { return }
        raceState = GridRivalsEngine.state(
            at: raceClockSeconds,
            timeline: timeline,
            spline: trackSpline,
            isPaused: raceState.isPaused,
            speedMultiplier: raceState.speedMultiplier
        )
    }

    private func completeRace() {
        guard let timeline else { return }
        classification = GridRivalsEngine.buildClassification(timeline: timeline)
        step = .finalClassification
    }
}
=======
import Foundation
import SwiftUI

@Observable
final class GridRivalsStore {
    private let circuitSelection: SharedCircuitSelection

    var step: GridRivalsStep = .roomSetup
    var playerCount: Int = 4
    var roomCode: String?
    var isHost: Bool = true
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
    var drivers: [GridRivalDriver] = []
    var userStrategy: RaceStrategy
    var cameraMode: RaceCameraMode = .chase
    var simulationViewMode: SimulationViewMode = .race
    var lightingStyle: RaceEnvironmentStyle = .day
    var paceMode: PaceMode = .balanced

    /// Live motorsport engineering telemetry for Grid Rivals multiplayer.
    var engineerSnapshot: RaceEngineerSnapshot {
        RaceEngineerCalculator.multiplayerSnapshot(
            raceClockSeconds: raceClockSeconds,
            multiState: raceState,
            timeline: timeline,
            circuit: selectedCircuit,
            strategy: userStrategy,
            spline: trackSpline,
            paceMode: paceMode
        )
    }

    // Shared reaction-event state
    var sharedLightsOutTimestamp: Date?
    var hasSubmittedReaction: Bool = false

    // Live simulation state
    var raceState: GridRivalsRaceState
    var classification: GridRivalsClassification?

    private var timeline: GridRivalsTimeline?
    private var raceClockSeconds: Double = 0
    private var simTask: Task<Void, Never>?

    init(circuitSelection: SharedCircuitSelection = SharedCircuitSelection()) {
        self.circuitSelection = circuitSelection
        let initialCircuit = circuitSelection.selectedCircuit
        self.cachedSplineCircuitID = initialCircuit.id
        self.cachedTrackSpline = TrackSpline.build(for: initialCircuit)
        let defaultStrat = RaceStrategy.defaultStrategy(pitStops: 2, totalLaps: initialCircuit.totalLaps)
        self.userStrategy = defaultStrat
        self.lightingStyle = RaceEnvironmentStyle(weather: initialCircuit.weather)
        let initialDrivers = GridRivalDriver.defaultRoster(playerCount: 4, circuit: initialCircuit)
        self.drivers = initialDrivers
        self.raceState = GridRivalsRaceState(
            currentLap: 1,
            totalLaps: initialCircuit.totalLaps,
            elapsedTime: 0,
            cars: [],
            userCar: nil,
            userPosition: 1,
            statusBanner: nil,
            isPaused: false,
            speedMultiplier: 1.0,
            isFinished: false
        )
    }

    // MARK: - Room Setup

    func createRoom(playerCount: Int, circuit: CircuitData) {
        self.playerCount = playerCount
        self.isHost = true
        circuitSelection.select(circuit)
        self.cachedSplineCircuitID = circuit.id
        self.cachedTrackSpline = TrackSpline.build(for: circuit)
        let suffix = Int.random(in: 100...999)
        self.roomCode = "APX\(suffix)"
        resetRosterForLobby()
    }

    func joinRoom(code: String, circuit: CircuitData) -> Bool {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard trimmed.count >= 4 else { return false }
        self.roomCode = trimmed
        self.isHost = false
        self.playerCount = 4
        circuitSelection.select(circuit)
        self.cachedSplineCircuitID = circuit.id
        self.cachedTrackSpline = TrackSpline.build(for: circuit)
        resetRosterForLobby()
        return true
    }

    private func resetRosterForLobby() {
        drivers = GridRivalDriver.defaultRoster(playerCount: playerCount, circuit: selectedCircuit)
        userStrategy = RaceStrategy.defaultStrategy(pitStops: 2, totalLaps: selectedCircuit.totalLaps)
        sharedLightsOutTimestamp = nil
        hasSubmittedReaction = false
        classification = nil
    }

    func proceedToCircuitSelect() {
        step = .circuitSelect
    }

    func selectCircuitAndProceed(_ circuit: CircuitData) {
        selectCircuit(circuit)
        step = .strategySetup
    }

    func proceedToStrategySetup() {
        step = .strategySetup
    }

    // MARK: - Strategy Setup (reuses Versus Bot strategy rules)

    func selectCircuit(_ circuit: CircuitData) {
        circuitSelection.select(circuit)
        cachedSplineCircuitID = circuit.id
        cachedTrackSpline = TrackSpline.build(for: circuit)
        userStrategy = RaceStrategy.defaultStrategy(pitStops: userStrategy.pitStopCount, totalLaps: circuit.totalLaps)
        lightingStyle = RaceEnvironmentStyle(weather: circuit.weather)
        drivers = GridRivalDriver.defaultRoster(playerCount: playerCount, circuit: circuit)
    }

    func setPitStopCount(_ count: Int) {
        let clamped = min(max(count, 1), 3)
        guard clamped != userStrategy.pitStopCount else { return }

        let newPits = RaceStrategy.evenPitLaps(count: clamped, totalLaps: selectedCircuit.totalLaps)
        let neededStints = clamped + 1
        var newCompounds = userStrategy.stintCompounds
        let fallbackDefaults: [TyreCompound] = [.soft, .medium, .hard, .soft]
        while newCompounds.count < neededStints {
            newCompounds.append(fallbackDefaults[newCompounds.count % fallbackDefaults.count])
        }
        if newCompounds.count > neededStints {
            newCompounds = Array(newCompounds.prefix(neededStints))
        }

        userStrategy = RaceStrategy(pitStopCount: clamped, pitLaps: newPits, stintCompounds: newCompounds)
    }

    func updatePitLap(at index: Int, to newLap: Int) {
        guard index >= 0 && index < userStrategy.pitLaps.count else { return }
        let range = userStrategy.validRange(forStop: index, totalLaps: selectedCircuit.totalLaps)
        let clamped = min(max(newLap, range.lowerBound), range.upperBound)
        if userStrategy.pitLaps[index] != clamped {
            userStrategy.pitLaps[index] = clamped
        }
    }

    func updateCompound(at stintIndex: Int, to compound: TyreCompound) {
        guard stintIndex >= 0 && stintIndex < userStrategy.stintCompounds.count else { return }
        userStrategy.stintCompounds[stintIndex] = compound
    }

    func lockUserStrategyAndProceed() {
        if let idx = drivers.firstIndex(where: { $0.isUser }) {
            drivers[idx].strategy = userStrategy
            drivers[idx].hasLockedStrategy = true
            drivers[idx].isReady = true
        }
        step = .gridFormation
    }

    // MARK: - Grid Formation -> Reaction Rush

    var allPlayersReady: Bool {
        !drivers.isEmpty && drivers.allSatisfy { $0.isReady && $0.hasLockedStrategy }
    }

    func startReactionRush() {
        sharedLightsOutTimestamp = nil
        hasSubmittedReaction = false
        for idx in drivers.indices {
            drivers[idx].reactionMs = nil
            drivers[idx].didJumpStart = false
        }
        step = .reactionRush
    }

    func registerSharedLightsOut(at timestamp: Date) {
        if sharedLightsOutTimestamp == nil {
            sharedLightsOutTimestamp = timestamp
        }
    }

    /// Records the user's reaction against the authoritative lights-out timestamp,
    /// prevents duplicate submissions, and computes starting grid positions.
    func submitUserReaction(at tapTime: Date, isJumpStart: Bool) {
        guard !hasSubmittedReaction else { return }
        hasSubmittedReaction = true

        if let userIdx = drivers.firstIndex(where: { $0.isUser }) {
            if isJumpStart {
                drivers[userIdx].didJumpStart = true
                drivers[userIdx].reactionMs = nil
            } else {
                let startRef = sharedLightsOutTimestamp ?? tapTime
                let ms = max(1, Int((tapTime.timeIntervalSince(startRef) * 1000.0).rounded()))
                drivers[userIdx].didJumpStart = false
                drivers[userIdx].reactionMs = ms
            }
        }

        // Local preview rivals record deterministic reaction times against the same start event
        let sampleRivalMs = [218, 301, 312]
        var rivalCounter = 0
        for idx in drivers.indices where !drivers[idx].isUser {
            let base = sampleRivalMs[rivalCounter % sampleRivalMs.count]
            let jitter = Int.random(in: -12...14)
            drivers[idx].reactionMs = max(165, base + jitter)
            drivers[idx].didJumpStart = false
            rivalCounter += 1
        }

        drivers = GridRivalsEngine.rankStartingGrid(drivers: drivers)
    }

    // MARK: - Multiplayer Race Simulation

    func launchMultiplayerRace() {
        stopSimulationLoop()
        classification = nil
        raceClockSeconds = 0
        cameraMode = .chase
        simulationViewMode = .race
        paceMode = .balanced

        let simTimeline = GridRivalsEngine.simulate(circuit: selectedCircuit, drivers: drivers)
        timeline = simTimeline
        raceState = GridRivalsEngine.state(
            at: 0,
            timeline: simTimeline,
            spline: trackSpline,
            isPaused: false,
            speedMultiplier: 1.0
        )
        step = .raceSimulation
        startSimulationLoop()
    }

    func togglePause() {
        raceState.isPaused.toggle()
    }

    func cycleSpeed() {
        switch raceState.speedMultiplier {
        case 1.0: raceState.speedMultiplier = 2.0
        case 2.0: raceState.speedMultiplier = 4.0
        default:  raceState.speedMultiplier = 1.0
        }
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

    func restartSimulation() {
        let prevMode = simulationViewMode
        let prevLighting = lightingStyle
        launchMultiplayerRace()
        simulationViewMode = prevMode
        lightingStyle = prevLighting
    }

    func callPitThisLap(compound nextCompound: TyreCompound) {
        guard !raceState.isFinished, !(raceState.userCar?.isInPit ?? false) else { return }
        let currentLap = raceState.userCar?.currentLap ?? raceState.currentLap
        let targetLap = min(selectedCircuit.totalLaps - 1, max(1, currentLap))
        guard targetLap < selectedCircuit.totalLaps else { return }

        var updated = userStrategy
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
        userStrategy = updated
        if let idx = drivers.firstIndex(where: { $0.isUser }) {
            drivers[idx].strategy = updated
        }
        respliceUserTimelineFromCurrentLap()
    }

    func applyAlternativeStrategy(_ option: AlternativeStrategyOption) {
        guard !raceState.isFinished else { return }
        let currentLap = raceState.userCar?.currentLap ?? raceState.currentLap
        var updated = userStrategy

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

        userStrategy = updated
        if let idx = drivers.firstIndex(where: { $0.isUser }) {
            drivers[idx].strategy = updated
        }
        respliceUserTimelineFromCurrentLap()
    }

    private func respliceUserTimelineFromCurrentLap() {
        guard let existing = timeline, let userDriver = drivers.first(where: { $0.isUser }) else { return }
        let baseSeed = selectedCircuit.id.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        let seed = baseSeed + 31 + userDriver.slotIndex * 47
        let freshLaps = TryOnRaceEngine.computeLapTimes(
            circuit: selectedCircuit,
            strategy: userStrategy,
            seed: seed,
            paceOffset: paceMode.lapTimeDeltaSeconds
        )

        let existingLaps = existing.lapTimesByDriver[userDriver.id] ?? freshLaps
        let currentLap = raceState.userCar?.currentLap ?? raceState.currentLap
        let keepCount = max(0, min(existingLaps.count, currentLap - 1))
        var splicedLaps = Array(existingLaps.prefix(keepCount))
        if keepCount < freshLaps.count {
            splicedLaps.append(contentsOf: freshLaps[keepCount...])
        }

        var cum = [0.0]
        for l in splicedLaps {
            cum.append((cum.last ?? 0.0) + l)
        }

        var updatedLapMap = existing.lapTimesByDriver
        var updatedCumMap = existing.cumulativeByDriver
        updatedLapMap[userDriver.id] = splicedLaps
        updatedCumMap[userDriver.id] = cum

        timeline = GridRivalsTimeline(
            circuit: existing.circuit,
            drivers: drivers,
            lapTimesByDriver: updatedLapMap,
            cumulativeByDriver: updatedCumMap
        )
        refreshRaceState()
    }

    func skipToFinish() {
        guard let timeline else { return }
        stopSimulationLoop()
        raceClockSeconds = timeline.finishClock
        refreshRaceState()
        completeRace()
    }

    func raceAgain() {
        stopSimulationLoop()
        classification = nil
        sharedLightsOutTimestamp = nil
        hasSubmittedReaction = false
        for idx in drivers.indices {
            drivers[idx].reactionMs = nil
            drivers[idx].didJumpStart = false
        }
        step = .strategySetup
    }

    func resetToRoomSetup() {
        stopSimulationLoop()
        step = .roomSetup
    }

    private func startSimulationLoop() {
        stopSimulationLoop()
        simTask = Task { @MainActor [weak self] in
            // 20 Hz SwiftUI state updates while RealityKit interpolates car motion smoothly at 60 FPS
            let tickNanoseconds: UInt64 = 50_000_000
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: tickNanoseconds)
                guard !Task.isCancelled, let self, self.timeline != nil else { return }

                if !self.raceState.isPaused {
                    let simRate = self.selectedCircuit.baseLapTime / 12.0
                    self.raceClockSeconds += (1.0 / 20.0) * simRate * self.raceState.speedMultiplier
                    self.refreshRaceState()

                    if self.raceState.isFinished {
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

    func stopSimulationLoop() {
        simTask?.cancel()
        simTask = nil
    }

    private func refreshRaceState() {
        guard let timeline else { return }
        raceState = GridRivalsEngine.state(
            at: raceClockSeconds,
            timeline: timeline,
            spline: trackSpline,
            isPaused: raceState.isPaused,
            speedMultiplier: raceState.speedMultiplier
        )
    }

    private func completeRace() {
        guard let timeline else { return }
        classification = GridRivalsEngine.buildClassification(timeline: timeline)
        step = .finalClassification
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
