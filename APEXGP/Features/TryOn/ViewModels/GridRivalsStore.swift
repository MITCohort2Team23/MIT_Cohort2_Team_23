import Foundation
import SwiftUI

@Observable
final class GridRivalsStore {
    var step: GridRivalsStep = .roomSetup
    var playerCount: Int = 4
    var roomCode: String?
    var isHost: Bool = true
    var selectedCircuit: Circuit = Circuit.all[3] // Monza default, matches Reference Image 2
    var trackSpline: TrackSpline
    var drivers: [GridRivalDriver] = []
    var userStrategy: RaceStrategy
    var cameraMode: RaceCameraMode = .chase

    // Shared reaction-event state
    var sharedLightsOutTimestamp: Date?
    var hasSubmittedReaction: Bool = false

    // Live simulation state
    var raceState: GridRivalsRaceState
    var classification: GridRivalsClassification?

    private var timeline: GridRivalsTimeline?
    private var raceClockSeconds: Double = 0
    private var simTask: Task<Void, Never>?

    init(initialCircuit: Circuit = Circuit.all[3]) {
        self.selectedCircuit = initialCircuit
        self.trackSpline = TrackSpline.build(for: initialCircuit)
        let defaultStrat = RaceStrategy.defaultStrategy(pitStops: 2, totalLaps: initialCircuit.totalLaps)
        self.userStrategy = defaultStrat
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

    func createRoom(playerCount: Int, circuit: Circuit) {
        self.playerCount = playerCount
        self.isHost = true
        self.selectedCircuit = circuit
        self.trackSpline = TrackSpline.build(for: circuit)
        let suffix = Int.random(in: 100...999)
        self.roomCode = "APX\(suffix)"
        resetRosterForLobby()
    }

    func joinRoom(code: String, circuit: Circuit) -> Bool {
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard trimmed.count >= 4 else { return false }
        self.roomCode = trimmed
        self.isHost = false
        self.playerCount = 4
        self.selectedCircuit = circuit
        self.trackSpline = TrackSpline.build(for: circuit)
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

    func selectCircuitAndProceed(_ circuit: Circuit) {
        selectCircuit(circuit)
        step = .strategySetup
    }

    func proceedToStrategySetup() {
        step = .strategySetup
    }

    // MARK: - Strategy Setup (reuses Versus Bot strategy rules)

    func selectCircuit(_ circuit: Circuit) {
        selectedCircuit = circuit
        trackSpline = TrackSpline.build(for: circuit)
        userStrategy = RaceStrategy.defaultStrategy(pitStops: userStrategy.pitStopCount, totalLaps: circuit.totalLaps)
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
        cameraMode = selectedCircuit.id == "MON" ? .top : .chase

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
            let tickNanoseconds: UInt64 = 16_666_667
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: tickNanoseconds)
                guard !Task.isCancelled, let self, self.timeline != nil else { return }

                if !self.raceState.isPaused {
                    let simRate = self.selectedCircuit.baseLapTime / 12.0
                    self.raceClockSeconds += (1.0 / 60.0) * simRate * self.raceState.speedMultiplier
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
