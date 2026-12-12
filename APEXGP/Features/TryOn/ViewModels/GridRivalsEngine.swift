<<<<<<< HEAD
import Foundation

struct GridRivalsTimeline: Equatable {
    let circuit: CircuitData
    let drivers: [GridRivalDriver]
    let lapTimesByDriver: [String: [Double]]
    let cumulativeByDriver: [String: [Double]]

    var finishClock: Double {
        cumulativeByDriver.values.compactMap(\.last).max() ?? 0
    }
}

enum GridRivalsEngine {

    /// Ranks drivers by lowest valid reaction time; jump starts go to the back of the grid.
    /// Equal reaction times break deterministically by `slotIndex`.
    static func rankStartingGrid(drivers: [GridRivalDriver]) -> [GridRivalDriver] {
        let sorted = drivers.sorted { lhs, rhs in
            if lhs.didJumpStart != rhs.didJumpStart {
                return !lhs.didJumpStart
            }
            let lMs = lhs.reactionMs ?? Int.max
            let rMs = rhs.reactionMs ?? Int.max
            if lMs != rMs {
                return lMs < rMs
            }
            return lhs.slotIndex < rhs.slotIndex
        }

        return sorted.enumerated().map { idx, driver in
            var updated = driver
            updated.startingGridPosition = idx + 1
            return updated
        }
    }

    static func simulate(circuit: CircuitData, drivers: [GridRivalDriver]) -> GridRivalsTimeline {
        var lapTimesByDriver: [String: [Double]] = [:]
        var cumulativeByDriver: [String: [Double]] = [:]

        for driver in drivers {
            let seed = Self.seed(circuit: circuit, driver: driver)
            // Slight pace spread so strategy + tyre wear decide overtakes across the stint
            let paceOffset = driver.isUser ? 0.0 : Double(driver.slotIndex) * 0.05
            var laps = TryOnRaceEngine.computeLapTimes(
                circuit: circuit,
                strategy: driver.strategy,
                seed: seed,
                paceOffset: paceOffset
            )

            // Apply starting grid + reaction launch delta to Lap 1 only
            if !laps.isEmpty {
                laps[0] += launchPenalty(for: driver, among: drivers)
            }

            var cum = [0.0]
            for lapTime in laps {
                cum.append((cum.last ?? 0.0) + lapTime)
            }

            lapTimesByDriver[driver.id] = laps
            cumulativeByDriver[driver.id] = cum
        }

        return GridRivalsTimeline(
            circuit: circuit,
            drivers: drivers,
            lapTimesByDriver: lapTimesByDriver,
            cumulativeByDriver: cumulativeByDriver
        )
    }

    static func seed(circuit: CircuitData, driver: GridRivalDriver) -> Int {
        circuit.id.unicodeScalars.reduce(0) { $0 + Int($1.value) } + 31 + driver.slotIndex * 47
    }

    static func launchPenalty(for driver: GridRivalDriver, among drivers: [GridRivalDriver]) -> Double {
        let gridSlotPenalty = Double(max(0, driver.startingGridPosition - 1)) * 0.35
        if driver.didJumpStart { return gridSlotPenalty + 1.6 }
        guard let reaction = driver.reactionMs else { return gridSlotPenalty + 0.25 }
        let fastest = drivers.filter { !$0.didJumpStart }.compactMap(\.reactionMs).min() ?? 220
        return gridSlotPenalty + max(0, Double(reaction - fastest) / 1000)
    }

    static func state(
        at raceClockSeconds: Double,
        timeline: GridRivalsTimeline,
        spline: TrackSpline,
        isPaused: Bool,
        speedMultiplier: Double
    ) -> GridRivalsRaceState {
        let totalLaps = timeline.circuit.totalLaps
        let finishClock = timeline.finishClock
        let clampedClock = min(max(0, raceClockSeconds), finishClock)
        let finished = raceClockSeconds >= finishClock

        var telemetry: [GridRivalCarTelemetry] = timeline.drivers.map { driver in
            let cum = timeline.cumulativeByDriver[driver.id] ?? [0.0]
            let prog = TryOnRaceEngine.progress(
                at: clampedClock,
                cumulative: cum,
                pitLaps: driver.strategy.pitLaps,
                circuit: timeline.circuit,
                spline: spline
            )

            let carLap = finished ? totalLaps : prog.lap
            let displayCompoundLap = (prog.isInPitBox || prog.hasChangedTyres) ? min(totalLaps, carLap + 1) : carLap
            let info = driver.strategy.compound(forLap: finished ? totalLaps : displayCompoundLap, totalLaps: totalLaps)
            let pitsDone = driver.strategy.pitLaps.filter { carLap > $0 || finished }.count
            let finishTime = cum.last ?? 0
            let totalTime = min(clampedClock, finishTime)
            let carFinished = cum.count > 1 && clampedClock >= finishTime
            let raceDist = carFinished ? Double(totalLaps) : (Double(prog.lap - 1) + prog.lapFraction)

            return GridRivalCarTelemetry(
                id: driver.id,
                driver: driver,
                position: driver.startingGridPosition,
                currentLap: carLap,
                trackProgress: finished ? 0.0 : prog.lapFraction,
                pitBlend: prog.pitBlend,
                isInPit: prog.isInPit,
                isInPitBox: prog.isInPitBox,
                compound: info.compound,
                pitsCompleted: pitsDone,
                speedKmh: finished ? 0 : prog.speedKmh,
                totalTime: totalTime,
                gapToLeader: 0,
                raceDistance: raceDist
            )
        }

        // A car that has crossed the line stays ahead of cars still racing.
        telemetry.sort { lhs, rhs in
            if lhs.raceDistance != rhs.raceDistance {
                return lhs.raceDistance > rhs.raceDistance
            }
            if lhs.raceDistance >= Double(totalLaps), lhs.totalTime != rhs.totalTime {
                return lhs.totalTime < rhs.totalTime
            }
            return lhs.driver.startingGridPosition < rhs.driver.startingGridPosition
        }

        let leaderDistance = telemetry.first?.raceDistance ?? 0
        let leaderFinalTime = timeline.cumulativeByDriver[telemetry.first?.id ?? ""]?.last ?? 0

        for idx in telemetry.indices {
            telemetry[idx].position = idx + 1
            if idx == 0 {
                telemetry[idx].gapToLeader = 0
            } else if telemetry[idx].raceDistance >= Double(totalLaps) {
                let carFinal = timeline.cumulativeByDriver[telemetry[idx].id]?.last ?? 0
                telemetry[idx].gapToLeader = max(0, carFinal - leaderFinalTime)
            } else {
                telemetry[idx].gapToLeader = max(0, (leaderDistance - telemetry[idx].raceDistance) * timeline.circuit.baseLapTime)
            }
        }

        let userCar = telemetry.first { $0.driver.isUser }
        let userPos = userCar?.position ?? 1
        let leaderLap = finished ? totalLaps : (telemetry.first?.currentLap ?? 1)

        let banner: String? = {
            if finished, let leader = telemetry.first {
                return "CHEQUERED FLAG · \(leader.driver.name.uppercased()) WINS!"
            }
            if let userCar, userCar.isInPitBox {
                return "PIT BOX · Servicing \(userCar.compound.name)s"
            }
            if let userCar, userCar.isInPit {
                return "PIT LANE · Strategy stop underway"
            }
            if let leader = telemetry.first {
                return "P\(userPos) · \(leader.driver.name) leads on \(leader.compound.name)s"
            }
            return nil
        }()

        return GridRivalsRaceState(
            currentLap: leaderLap,
            totalLaps: totalLaps,
            elapsedTime: clampedClock,
            cars: telemetry,
            userCar: userCar,
            userPosition: userPos,
            statusBanner: banner,
            isPaused: isPaused,
            speedMultiplier: speedMultiplier,
            isFinished: finished
        )
    }

    static func buildClassification(timeline: GridRivalsTimeline) -> GridRivalsClassification {
        let sortedDrivers = timeline.drivers.sorted { lhs, rhs in
            let lTime = timeline.cumulativeByDriver[lhs.id]?.last ?? Double.greatestFiniteMagnitude
            let rTime = timeline.cumulativeByDriver[rhs.id]?.last ?? Double.greatestFiniteMagnitude
            if lTime != rTime { return lTime < rTime }
            return lhs.startingGridPosition < rhs.startingGridPosition
        }

        let winningTime = timeline.cumulativeByDriver[sortedDrivers.first?.id ?? ""]?.last ?? 0

        let results: [GridRivalsDriverResult] = sortedDrivers.enumerated().map { idx, driver in
            let total = timeline.cumulativeByDriver[driver.id]?.last ?? 0
            let laps = timeline.lapTimesByDriver[driver.id] ?? []
            return GridRivalsDriverResult(
                id: driver.id,
                driver: driver,
                finalPosition: idx + 1,
                startingPosition: driver.startingGridPosition,
                totalTime: total,
                gapToWinner: max(0, total - winningTime),
                lapTimes: laps
            )
        }

        let winner = results.first
        let insight: String = {
            guard let winner else { return "Race classification complete." }
            let posGain = winner.startingPosition - winner.finalPosition
            if posGain > 0 {
                return "\(winner.driver.name) started P\(winner.startingPosition) and gained \(posGain) place\(posGain == 1 ? "" : "s") using \(winner.driver.strategySummary) to take the flag."
            }
            return "\(winner.driver.name) converted a P\(winner.startingPosition) start with \(winner.driver.strategySummary) and consistent stint pace."
        }()

        return GridRivalsClassification(
            circuit: timeline.circuit,
            standings: results,
            winner: winner,
            insightSummary: insight
        )
    }
}
=======
import Foundation

struct GridRivalsTimeline: Equatable {
    let circuit: CircuitData
    let drivers: [GridRivalDriver]
    let lapTimesByDriver: [String: [Double]]
    let cumulativeByDriver: [String: [Double]]

    var finishClock: Double {
        cumulativeByDriver.values.compactMap(\.last).max() ?? 0
    }
}

enum GridRivalsEngine {

    /// Ranks drivers by lowest valid reaction time; jump starts go to the back of the grid.
    /// Equal reaction times break deterministically by `slotIndex`.
    static func rankStartingGrid(drivers: [GridRivalDriver]) -> [GridRivalDriver] {
        let sorted = drivers.sorted { lhs, rhs in
            if lhs.didJumpStart != rhs.didJumpStart {
                return !lhs.didJumpStart
            }
            let lMs = lhs.reactionMs ?? Int.max
            let rMs = rhs.reactionMs ?? Int.max
            if lMs != rMs {
                return lMs < rMs
            }
            return lhs.slotIndex < rhs.slotIndex
        }

        return sorted.enumerated().map { idx, driver in
            var updated = driver
            updated.startingGridPosition = idx + 1
            return updated
        }
    }

    static func simulate(circuit: CircuitData, drivers: [GridRivalDriver]) -> GridRivalsTimeline {
        let baseSeed = circuit.id.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        let fastestReaction = drivers.filter { !$0.didJumpStart }.compactMap(\.reactionMs).min() ?? 220

        var lapTimesByDriver: [String: [Double]] = [:]
        var cumulativeByDriver: [String: [Double]] = [:]

        for driver in drivers {
            let seed = baseSeed + 31 + driver.slotIndex * 47
            // Slight pace spread so strategy + tyre wear decide overtakes across the stint
            let paceOffset = driver.isUser ? 0.0 : Double(driver.slotIndex) * 0.05
            var laps = TryOnRaceEngine.computeLapTimes(
                circuit: circuit,
                strategy: driver.strategy,
                seed: seed,
                paceOffset: paceOffset
            )

            // Apply starting grid + reaction launch delta to Lap 1 only
            if !laps.isEmpty {
                let gridSlotPenalty = Double(max(0, driver.startingGridPosition - 1)) * 0.35
                let reactionPenalty: Double
                if driver.didJumpStart {
                    reactionPenalty = 1.6
                } else if let ms = driver.reactionMs {
                    reactionPenalty = max(0.0, Double(ms - fastestReaction) / 1000.0)
                } else {
                    reactionPenalty = 0.25
                }
                laps[0] += gridSlotPenalty + reactionPenalty
            }

            var cum = [0.0]
            for lapTime in laps {
                cum.append((cum.last ?? 0.0) + lapTime)
            }

            lapTimesByDriver[driver.id] = laps
            cumulativeByDriver[driver.id] = cum
        }

        return GridRivalsTimeline(
            circuit: circuit,
            drivers: drivers,
            lapTimesByDriver: lapTimesByDriver,
            cumulativeByDriver: cumulativeByDriver
        )
    }

    static func state(
        at raceClockSeconds: Double,
        timeline: GridRivalsTimeline,
        spline: TrackSpline,
        isPaused: Bool,
        speedMultiplier: Double
    ) -> GridRivalsRaceState {
        let totalLaps = timeline.circuit.totalLaps
        let finishClock = timeline.finishClock
        let clampedClock = min(max(0, raceClockSeconds), finishClock)
        let finished = raceClockSeconds >= finishClock

        var telemetry: [GridRivalCarTelemetry] = timeline.drivers.map { driver in
            let cum = timeline.cumulativeByDriver[driver.id] ?? [0.0]
            let prog = TryOnRaceEngine.progress(
                at: clampedClock,
                cumulative: cum,
                pitLaps: driver.strategy.pitLaps,
                circuit: timeline.circuit,
                spline: spline
            )

            let carLap = finished ? totalLaps : prog.lap
            let displayCompoundLap = (prog.isInPitBox || prog.hasChangedTyres) ? min(totalLaps, carLap + 1) : carLap
            let info = driver.strategy.compound(forLap: finished ? totalLaps : displayCompoundLap, totalLaps: totalLaps)
            let pitsDone = driver.strategy.pitLaps.filter { carLap > $0 || finished }.count
            let totalTime = min(clampedClock, cum.last ?? 0.0)
            let raceDist = finished ? Double(totalLaps) : (Double(prog.lap - 1) + prog.lapFraction)

            return GridRivalCarTelemetry(
                id: driver.id,
                driver: driver,
                position: driver.startingGridPosition,
                currentLap: carLap,
                trackProgress: finished ? 0.0 : prog.lapFraction,
                pitBlend: prog.pitBlend,
                isInPit: prog.isInPit,
                isInPitBox: prog.isInPitBox,
                compound: info.compound,
                pitsCompleted: pitsDone,
                speedKmh: finished ? 0 : prog.speedKmh,
                totalTime: totalTime,
                gapToLeader: 0,
                raceDistance: raceDist
            )
        }

        // Sort live running order: finished races rank by total finish time; live races by distance covered
        telemetry.sort { lhs, rhs in
            if finished {
                let lMax = timeline.cumulativeByDriver[lhs.id]?.last ?? 0
                let rMax = timeline.cumulativeByDriver[rhs.id]?.last ?? 0
                if lMax != rMax { return lMax < rMax }
                return lhs.driver.startingGridPosition < rhs.driver.startingGridPosition
            }
            if lhs.raceDistance != rhs.raceDistance {
                return lhs.raceDistance > rhs.raceDistance
            }
            return lhs.driver.startingGridPosition < rhs.driver.startingGridPosition
        }

        let leaderDistance = telemetry.first?.raceDistance ?? 0
        let leaderFinalTime = timeline.cumulativeByDriver[telemetry.first?.id ?? ""]?.last ?? 0

        for idx in telemetry.indices {
            telemetry[idx].position = idx + 1
            if idx == 0 {
                telemetry[idx].gapToLeader = 0
            } else if finished {
                let carFinal = timeline.cumulativeByDriver[telemetry[idx].id]?.last ?? 0
                telemetry[idx].gapToLeader = max(0, carFinal - leaderFinalTime)
            } else {
                telemetry[idx].gapToLeader = max(0, (leaderDistance - telemetry[idx].raceDistance) * timeline.circuit.baseLapTime)
            }
        }

        let userCar = telemetry.first { $0.driver.isUser }
        let userPos = userCar?.position ?? 1
        let leaderLap = finished ? totalLaps : (telemetry.first?.currentLap ?? 1)

        let banner: String? = {
            if finished, let leader = telemetry.first {
                return "CHEQUERED FLAG · \(leader.driver.name.uppercased()) WINS!"
            }
            if let userCar, userCar.isInPitBox {
                return "PIT BOX · Servicing \(userCar.compound.name)s"
            }
            if let userCar, userCar.isInPit {
                return "PIT LANE · Strategy stop underway"
            }
            if let leader = telemetry.first {
                return "P\(userPos) · \(leader.driver.name) leads on \(leader.compound.name)s"
            }
            return nil
        }()

        return GridRivalsRaceState(
            currentLap: leaderLap,
            totalLaps: totalLaps,
            elapsedTime: clampedClock,
            cars: telemetry,
            userCar: userCar,
            userPosition: userPos,
            statusBanner: banner,
            isPaused: isPaused,
            speedMultiplier: speedMultiplier,
            isFinished: finished
        )
    }

    static func buildClassification(timeline: GridRivalsTimeline) -> GridRivalsClassification {
        let sortedDrivers = timeline.drivers.sorted { lhs, rhs in
            let lTime = timeline.cumulativeByDriver[lhs.id]?.last ?? Double.greatestFiniteMagnitude
            let rTime = timeline.cumulativeByDriver[rhs.id]?.last ?? Double.greatestFiniteMagnitude
            if lTime != rTime { return lTime < rTime }
            return lhs.startingGridPosition < rhs.startingGridPosition
        }

        let winningTime = timeline.cumulativeByDriver[sortedDrivers.first?.id ?? ""]?.last ?? 0

        let results: [GridRivalsDriverResult] = sortedDrivers.enumerated().map { idx, driver in
            let total = timeline.cumulativeByDriver[driver.id]?.last ?? 0
            let laps = timeline.lapTimesByDriver[driver.id] ?? []
            return GridRivalsDriverResult(
                id: driver.id,
                driver: driver,
                finalPosition: idx + 1,
                startingPosition: driver.startingGridPosition,
                totalTime: total,
                gapToWinner: max(0, total - winningTime),
                lapTimes: laps
            )
        }

        let winner = results.first
        let insight: String = {
            guard let winner else { return "Race classification complete." }
            let posGain = winner.startingPosition - winner.finalPosition
            if posGain > 0 {
                return "\(winner.driver.name) started P\(winner.startingPosition) and gained \(posGain) place\(posGain == 1 ? "" : "s") using \(winner.driver.strategySummary) to take the flag."
            }
            return "\(winner.driver.name) converted a P\(winner.startingPosition) start with \(winner.driver.strategySummary) and consistent stint pace."
        }()

        return GridRivalsClassification(
            circuit: timeline.circuit,
            standings: results,
            winner: winner,
            insightSummary: insight
        )
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
