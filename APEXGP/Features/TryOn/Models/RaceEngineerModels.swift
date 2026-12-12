//
//  RaceEngineerModels.swift
//  f1
//
//  Simulation-driven motorsport engineering telemetry, strategy projections,
//  and contextual race engineer radio messages derived from the live TryOn simulation.
//

import Foundation
import SwiftUI

// MARK: - Simulation Viewing Mode

enum SimulationViewMode: String, CaseIterable, Identifiable, Equatable {
    case race = "Race"
    case engineer = "Engineer"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .race:     return "car.rear.fill"
        case .engineer: return "waveform.path.ecg.rectangle"
        }
    }
}

// MARK: - Sector Timing

enum SectorStatus: Equatable {
    case pending
    case active
    case yellow   // Slower than personal best
    case green    // Personal best
    case purple   // Overall session best (faster than rival)

    var color: Color {
        switch self {
        case .pending: return .white.opacity(0.25)
        case .active:  return .white
        case .yellow:  return F1.yellow
        case .green:   return F1.green
        case .purple:  return F1.purple
        }
    }
}

struct SectorTiming: Identifiable, Equatable {
    let id: Int // 1, 2, 3
    let timeSeconds: Double?
    let status: SectorStatus

    var label: String { "S\(id)" }
}

// MARK: - Tyre Degradation History Point

struct TyreDegPoint: Identifiable, Equatable {
    let id: Int
    let lapProgress: Double
    let healthPercent: Double
    let compound: TyreCompound
}

// MARK: - Alternative Strategy Suggestion

enum AlternativeStrategyAction: Equatable {
    case shiftNextPit(toLap: Int)
    case swapNextCompound(to: TyreCompound)
    case addExtraStop(atLap: Int, compound: TyreCompound)
}

struct AlternativeStrategyOption: Identifiable, Equatable {
    let id: String
    let title: String
    let detail: String
    let deltaSeconds: Double
    let recommendedCompound: TyreCompound
    let action: AlternativeStrategyAction
<<<<<<< HEAD
    let targetLap: Int
    let sourceStrategy: RaceStrategy

    /// Exact totals can accumulate different rounding at a lap boundary.
    func matchesReviewedPlan(_ reviewed: Self) -> Bool {
        id == reviewed.id && action == reviewed.action && targetLap == reviewed.targetLap
            && sourceStrategy == reviewed.sourceStrategy
            && abs(deltaSeconds - reviewed.deltaSeconds) < 0.05
    }
}

extension RaceStrategy {
    func applying(
        _ action: AlternativeStrategyAction,
        currentLap: Int,
        totalLaps: Int
    ) -> RaceStrategy? {
        guard currentLap > 0, currentLap < totalLaps else { return nil }
        let nextIndex = pitLaps.firstIndex { $0 >= currentLap }
        var updated = self

        switch action {
        case .shiftNextPit(let lap):
            guard let index = nextIndex,
                  pitLaps[index] > currentLap,
                  lap > currentLap,
                  lap != pitLaps[index],
                  lap < totalLaps,
                  index + 1 == pitLaps.count || lap < pitLaps[index + 1] else { return nil }
            updated.pitLaps[index] = lap
        case .swapNextCompound(let compound):
            guard let index = nextIndex, index + 1 < stintCompounds.count,
                  stintCompounds[index + 1] != compound else { return nil }
            updated.stintCompounds[index + 1] = compound
        case .addExtraStop(let lap, let compound):
            guard nextIndex == nil, lap > currentLap, lap < totalLaps else { return nil }
            updated.pitStopCount += 1
            updated.pitLaps.append(lap)
            updated.stintCompounds.append(compound)
        }
        return updated
    }

    func boxingThisLap(_ lap: Int, onto compound: TyreCompound, totalLaps: Int) -> RaceStrategy? {
        guard lap > 0, lap < totalLaps else { return nil }
        var updated = self
        if let index = pitLaps.firstIndex(where: { $0 >= lap }) {
            guard index + 1 < stintCompounds.count else { return nil }
            updated.pitLaps[index] = lap
            updated.stintCompounds[index + 1] = compound
        } else {
            updated.pitStopCount += 1
            updated.pitLaps.append(lap)
            updated.stintCompounds.append(compound)
        }
        return updated
    }
=======
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
}

// MARK: - Engineer Radio Message

enum RadioUrgency: Equatable {
    case info
    case advisory
    case warning
    case critical

    var color: Color {
        switch self {
        case .info:     return F1.green
        case .advisory: return Color(hex: "38BDF8")
        case .warning:  return F1.yellow
        case .critical: return F1.racingRed
        }
    }

    var badge: String {
        switch self {
        case .info:     return "PACE"
        case .advisory: return "STRAT"
        case .warning:  return "CAUTION"
        case .critical: return "ALERT"
        }
    }
}

struct EngineerRadioMessage: Identifiable, Equatable {
    let id: String
    let lap: Int
    let clockLabel: String
    let text: String
    let urgency: RadioUrgency
}

// MARK: - Consolidated Live Race Engineer Snapshot

struct RaceEngineerSnapshot: Equatable {
    // Tyre Management
    let tyreCompound: TyreCompound
    let tyreHealthPercent: Double
    let tyreDegradationPercent: Double
    let degRateSecondsPerLap: Double
    let tyreTemperatureC: Double
    let estimatedRemainingTyreLaps: Double
    let tyreCliffLap: Int
    let tyreHistory: [TyreDegPoint]

    // Fuel Management
    let fuelRemainingKg: Double
    let fuelStartKg: Double
    let fuelPercent: Double
    let fuelConsumptionPerLapKg: Double
    let estimatedFuelLapsRemaining: Double
    let fuelMarginLaps: Double

    // Live Race Timing
    let currentLap: Int
    let totalLaps: Int
    let currentLapTime: Double
    let lastLapTime: Double?
    let bestLapTime: Double?
    let sectors: [SectorTiming]
    let gapAheadText: String
    let gapBehindText: String

    // Pit Strategy
    let recommendedPitWindow: String
    let plannedPitLaps: [Int]
    let nextPitLap: Int?
    let recommendedNextCompound: TyreCompound?
    let estimatedPitLossSeconds: Double
    let stints: [StintPlan]
    let alternatives: [AlternativeStrategyOption]

    // Car Telemetry
    let speedKmh: Int
    let rpm: Int
    let gear: Int
    let throttlePercent: Double
    let brakePercent: Double

    // Engineer Radio
    let activeRadio: EngineerRadioMessage
    let radioFeed: [EngineerRadioMessage]

    var gearDisplay: String {
        gear == 0 ? "N" : "\(gear)"
    }

    var tyreTempStatusColor: Color {
        if tyreTemperatureC >= 110 { return F1.racingRed }
        if tyreTemperatureC >= 103 || tyreTemperatureC < 82 { return F1.yellow }
        return F1.green
    }

    var tyreTempStatusLabel: String {
        if tyreTemperatureC >= 110 { return "OVERHEATING" }
        if tyreTemperatureC >= 103 { return "HOT" }
        if tyreTemperatureC < 82 { return "COOL" }
        return "OPTIMAL"
    }
}

// MARK: - Deterministic Simulation Telemetry Calculator

enum RaceEngineerCalculator {

    /// Computes a full motorsport engineering snapshot directly from the live TryOn simulation state.
    static func snapshot(
        raceClockSeconds: Double,
        raceState: RaceState,
        timeline: SimulatedTimeline?,
        circuit: CircuitData,
        strategy: RaceStrategy,
        spline: TrackSpline,
<<<<<<< HEAD
        rewardedStops: Set<Int>,
        paceMode: PaceMode = .balanced,
        strategySeed: Int? = nil,
        launchPenaltySeconds: Double = 0
    ) -> RaceEngineerSnapshot {
        let totalLaps = max(1, circuit.totalLaps)
        let currentLap = min(totalLaps, max(1, raceState.userCurrentLap))
        let progress = raceState.hasUserFinished ? 1.0 : flowClamp(raceState.userTrackProgress)
        let completedDistance = Double(currentLap - 1) + progress
=======
        userPitBonusSeconds: Double,
        paceMode: PaceMode = .balanced
    ) -> RaceEngineerSnapshot {
        let totalLaps = max(1, circuit.totalLaps)
        let currentLap = min(totalLaps, max(1, raceState.currentLap))
        let progress = raceState.isFinished ? 1.0 : flowClamp(raceState.userTrackProgress)
        let completedDistance = raceState.isFinished ? Double(totalLaps) : (Double(currentLap - 1) + progress)
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
        let remainingRaceLaps = max(0.0, Double(totalLaps) - completedDistance)

        // MARK: 1. Tyre Management
        let compound = raceState.userCompound
        let stintAgeContinuous = max(0.0, Double(raceState.userTyreAge - 1) + (raceState.isUserInPitBox ? 0.0 : progress))
        let maxOptimalLaps = max(3.0, compound.optimalStintFraction * Double(totalLaps) * 1.15)
        let smoothHealth = max(0.08, min(1.0, 1.0 - (stintAgeContinuous / maxOptimalLaps) * 0.72 * paceMode.tyreWearMultiplier))
        let tyreHealthPct = smoothHealth * 100.0
        let tyreDegPct = (1.0 - smoothHealth) * 100.0

        let cliffThreshold = max(3.0, compound.optimalStintFraction * Double(totalLaps))
        let cliffExcess = max(0.0, Double(raceState.userTyreAge) - cliffThreshold)
        let cliffSlope = cliffExcess > 0 ? (0.18 * 1.38 * pow(cliffExcess, 0.38) * circuit.tyreWearFactor) : 0.0
        let degRate = (compound.degRate * circuit.tyreWearFactor + cliffSlope) * paceMode.tyreWearMultiplier

        // Tyre temperature from circuit track temp, compound thermal window, spline load, pace mode, and wear
        let sample = spline.sample(at: Float(progress))
        let speedFactor = Double(sample.speedFactor)
        let compoundThermalOffset: Double = {
            switch compound {
            case .soft:   return 69.0
            case .medium: return 63.0
            case .hard:   return 57.0
            }
        }()
        let warmUpFactor = raceState.userTyreAge == 1 ? min(1.0, 0.55 + progress * 0.45) : 1.0
        let loadHeat = (1.0 - speedFactor) * 9.5 + (Double(raceState.userSpeedKmh) / 340.0) * 6.0
        let degHeat = tyreDegPct * 0.16 * circuit.tyreWearFactor
        let rawTempC: Double = {
            if raceState.isPittingUser || raceState.userSpeedKmh < 5 {
                return Double(circuit.trackTempC) + 44.0
            }
            return (Double(circuit.trackTempC) + compoundThermalOffset + loadHeat + degHeat + paceMode.tyreTempOffsetC) * warmUpFactor
        }()
        let tyreTempC = max(55.0, min(124.0, rawTempC))

        let usableHealthAboveCliff = max(0.0, smoothHealth - 0.14)
        let estRemainingTyreLaps = min(remainingRaceLaps, (usableHealthAboveCliff / (0.72 * paceMode.tyreWearMultiplier)) * maxOptimalLaps)

        let stints = strategy.stints(totalLaps: totalLaps)
        let currentStintStart = raceState.userStintIndex < stints.count ? stints[raceState.userStintIndex].startLap : 1
        let tyreCliffLap = min(totalLaps, currentStintStart + Int(cliffThreshold.rounded()))

        // Build tyre degradation history curve across completed laps + live point
        let history = buildTyreHistory(
            totalLaps: totalLaps,
            completedDistance: completedDistance,
            currentLap: currentLap,
            strategy: strategy,
            circuit: circuit,
            currentHealthPct: tyreHealthPct,
            currentCompound: compound
        )

        // MARK: 2. Fuel Management
        // Base fuel burn scales realistically with circuit length (~0.36 kg per km)
        let baseFuelPerLap = max(1.35, min(2.65, circuit.length * 0.36))
        let fuelStartKg = baseFuelPerLap * Double(totalLaps) * 1.035
<<<<<<< HEAD
        func burnFactor(for tyre: TyreCompound) -> Double {
            switch tyre {
=======
        let compoundBurnFactor: Double = {
            switch compound {
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
            case .soft:   return 1.035
            case .medium: return 1.000
            case .hard:   return 0.975
            }
<<<<<<< HEAD
        }
        let currentBurnRate: Double = {
            if raceState.isPittingUser { return baseFuelPerLap * 0.62 }
            if raceState.userSpeedKmh < 5 { return baseFuelPerLap * 0.25 }
            return baseFuelPerLap * burnFactor(for: compound) * paceMode.fuelBurnMultiplier * (0.94 + speedFactor * 0.12)
=======
        }()
        let currentBurnRate: Double = {
            if raceState.isPittingUser { return baseFuelPerLap * 0.62 }
            if raceState.userSpeedKmh < 5 { return baseFuelPerLap * 0.25 }
            return baseFuelPerLap * compoundBurnFactor * paceMode.fuelBurnMultiplier * (0.94 + speedFactor * 0.12)
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
        }()
        let fuelBurned = min(fuelStartKg * 0.985, completedDistance * baseFuelPerLap * 1.005 * paceMode.fuelBurnMultiplier)
        let fuelRemainingKg = max(0.5, fuelStartKg - fuelBurned)
        let fuelPct = flowClamp(fuelRemainingKg / max(1.0, fuelStartKg)) * 100.0
<<<<<<< HEAD
        // A pit stop or the starting grid temporarily lowers the live rate. Use the
        // remaining stint mix and selected pace for the finish-distance forecast.
        let remainingCompoundEquivalent = stints.reduce(0.0) { result, stint in
            let start = max(completedDistance, Double(stint.startLap - 1))
            let remaining = max(0, Double(stint.endLap) - start)
            return result + remaining * burnFactor(for: stint.compound)
        }
        let forecastCompoundFactor = remainingRaceLaps > 0
            ? remainingCompoundEquivalent / remainingRaceLaps
            : burnFactor(for: compound)
        let forecastBurnRate = baseFuelPerLap * forecastCompoundFactor * paceMode.fuelBurnMultiplier * 1.005
        let estFuelLaps = fuelRemainingKg / max(0.6, forecastBurnRate)
        let fuelMarginLaps = estFuelLaps - remainingRaceLaps

        // MARK: 3. Live Race Timing & Sectors
        let adjusted = timeline?.adjustedTimes(rewardedStops: rewardedStops)
        let userLaps = adjusted?.laps ?? []
        let botLaps = timeline?.botLapTimes ?? []
        let userCum = adjusted?.cumulative ?? []
=======
        let estFuelLaps = fuelRemainingKg / max(0.6, currentBurnRate)
        let fuelMarginLaps = estFuelLaps - remainingRaceLaps

        // MARK: 3. Live Race Timing & Sectors
        let userLaps = timeline?.userLapTimes ?? []
        let botLaps = timeline?.botLapTimes ?? []
        let userCum = adjustedCumulative(
            timeline?.userCumulative ?? [],
            pitLaps: strategy.pitLaps,
            bonus: userPitBonusSeconds
        )
>>>>>>> a8465e09837115a82c87016604c71738d774ef19

        let lapIndex = max(0, min(totalLaps - 1, currentLap - 1))
        let lapStartClock = lapIndex < userCum.count ? userCum[lapIndex] : 0.0
        let currentLapTime: Double = {
<<<<<<< HEAD
            if raceState.hasUserFinished, let last = userLaps.last { return last }
=======
            if raceState.isFinished, let last = userLaps.last { return last }
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
            return max(0.0, raceClockSeconds - lapStartClock)
        }()

        let completedUserLaps: [Double] = {
<<<<<<< HEAD
            let count = raceState.hasUserFinished ? userLaps.count : max(0, currentLap - 1)
=======
            let count = raceState.isFinished ? userLaps.count : max(0, currentLap - 1)
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
            return Array(userLaps.prefix(count))
        }()
        let lastLapTime = completedUserLaps.last
        let bestLapTime = completedUserLaps.min()

        let sectors = computeSectors(
            lapIndex: lapIndex,
            progress: progress,
            currentLapTime: currentLapTime,
<<<<<<< HEAD
            isFinished: raceState.hasUserFinished,
=======
            isFinished: raceState.isFinished,
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
            userLaps: userLaps,
            botLaps: botLaps,
            circuit: circuit
        )

        let gapAheadText: String
        let gapBehindText: String
        if raceState.userPosition == 1 {
            gapAheadText = "LEADER"
            gapBehindText = String(format: "+%.2fs (%@)", raceState.liveGapSeconds, Driver.bot.shortCode)
        } else {
            gapAheadText = String(format: "-%.2fs (%@)", raceState.liveGapSeconds, Driver.bot.shortCode)
            gapBehindText = "CLEAR"
        }

        // MARK: 4. Pit Strategy & Live Alternatives
        let nextPit = raceState.nextPitLap
        let recommendedPitWindow: String = {
            guard let nextPit else { return "FINAL STINT" }
            let lo = max(currentLap, nextPit - 1)
<<<<<<< HEAD
            let laterStop = strategy.pitLaps.first { $0 > nextPit } ?? totalLaps
            let hi = min(laterStop - 1, nextPit + 2)
=======
            let hi = min(totalLaps - 1, nextPit + 2)
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
            return "L\(lo) – L\(max(lo, hi))"
        }()

        let nextCompound: TyreCompound? = {
            guard let nextPit else { return nil }
            return strategy.compound(forLap: min(totalLaps, nextPit + 1), totalLaps: totalLaps).compound
        }()

<<<<<<< HEAD
        let nextStopIndex = nextPit.flatMap { strategy.pitLaps.firstIndex(of: $0) }
        let upcomingPitBonus = nextStopIndex.map { rewardedStops.contains($0) } == true ? TryOnRaceEngine.stopCredit : 0
        let effectivePitLoss = max(0, circuit.pitLossSeconds - upcomingPitBonus)
        let alternatives = raceState.hasUserFinished || raceState.isPittingUser ? [] : computeAlternativeStrategies(
            circuit: circuit,
            strategy: strategy,
            currentLap: currentLap,
            nextPit: nextPit,
            seed: strategySeed ?? TryOnRaceEngine.userSeed(for: circuit),
            paceMode: paceMode,
            userLapTimes: timeline?.userLapTimes ?? [],
            launchPenaltySeconds: launchPenaltySeconds
=======
        let effectivePitLoss = max(12.0, circuit.pitLossSeconds - userPitBonusSeconds)
        let alternatives = computeAlternativeStrategies(
            circuit: circuit,
            strategy: strategy,
            currentLap: currentLap,
            nextPit: nextPit
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
        )

        // MARK: 5. Car Telemetry (Speed, Gear, RPM, Throttle, Brake)
        let speed = raceState.isPaused ? 0 : raceState.userSpeedKmh
        let gear: Int = {
            if speed < 5 { return 0 }
            if speed < 72 { return 1 }
            if speed < 112 { return 2 }
            if speed < 152 { return 3 }
            if speed < 192 { return 4 }
            if speed < 232 { return 5 }
            if speed < 272 { return 6 }
            if speed < 306 { return 7 }
            return 8
        }()

        let rpm: Int = {
            if speed < 5 { return 4_200 }
            let gearBounds: [(Int, Int)] = [
                (0, 72), (60, 112), (98, 152), (138, 192),
                (176, 232), (216, 272), (256, 306), (290, 345)
            ]
            let (lo, hi) = gearBounds[max(0, min(7, gear - 1))]
            let frac = flowClamp(Double(speed - lo) / Double(max(1, hi - lo)))
            return Int((7_600.0 + frac * 4_950.0).rounded())
        }()

        let lookAheadProgress = Float((progress + 0.018).truncatingRemainder(dividingBy: 1.0))
        let aheadSpeedFactor = Double(spline.sample(at: lookAheadProgress).speedFactor)
        let accelDelta = aheadSpeedFactor - speedFactor

        let throttlePct: Double
        let brakePct: Double
        if speed < 5 || raceState.isUserInPitBox {
            throttlePct = 0.0
            brakePct = 100.0
        } else if raceState.isPittingUser {
            throttlePct = 28.0
            brakePct = 0.0
        } else if accelDelta < -0.045 {
            let intensity = flowClamp(abs(accelDelta) / 0.28)
            brakePct = min(100.0, max(18.0, intensity * 100.0))
            throttlePct = max(0.0, (1.0 - intensity) * 18.0)
        } else {
            let push = flowClamp(0.62 + speedFactor * 0.38 + max(0.0, accelDelta) * 0.8)
            throttlePct = min(100.0, max(25.0, push * 100.0))
            brakePct = 0.0
        }

        // MARK: 6. Contextual Engineer Radio
        let radioMessages = buildRadioMessages(
            raceState: raceState,
            currentLap: currentLap,
            clockSeconds: raceClockSeconds,
            tyreHealthPct: tyreHealthPct,
            degRate: degRate,
            tyreTempC: tyreTempC,
            estRemainingTyreLaps: estRemainingTyreLaps,
            fuelRate: currentBurnRate,
            fuelMarginLaps: fuelMarginLaps,
            nextPit: nextPit,
            nextCompound: nextCompound
        )

        return RaceEngineerSnapshot(
            tyreCompound: compound,
            tyreHealthPercent: tyreHealthPct,
            tyreDegradationPercent: tyreDegPct,
            degRateSecondsPerLap: degRate,
            tyreTemperatureC: tyreTempC,
            estimatedRemainingTyreLaps: estRemainingTyreLaps,
            tyreCliffLap: tyreCliffLap,
            tyreHistory: history,
            fuelRemainingKg: fuelRemainingKg,
            fuelStartKg: fuelStartKg,
            fuelPercent: fuelPct,
            fuelConsumptionPerLapKg: currentBurnRate,
            estimatedFuelLapsRemaining: estFuelLaps,
            fuelMarginLaps: fuelMarginLaps,
            currentLap: currentLap,
            totalLaps: totalLaps,
            currentLapTime: currentLapTime,
            lastLapTime: lastLapTime,
            bestLapTime: bestLapTime,
            sectors: sectors,
            gapAheadText: gapAheadText,
            gapBehindText: gapBehindText,
            recommendedPitWindow: recommendedPitWindow,
            plannedPitLaps: strategy.pitLaps,
            nextPitLap: nextPit,
            recommendedNextCompound: nextCompound,
            estimatedPitLossSeconds: effectivePitLoss,
            stints: stints,
            alternatives: alternatives,
            speedKmh: speed,
            rpm: rpm,
            gear: gear,
            throttlePercent: throttlePct,
            brakePercent: brakePct,
            activeRadio: radioMessages[0],
            radioFeed: radioMessages
        )
    }

    /// Computes a full motorsport engineering snapshot for Grid Rivals Multiplayer.
    static func multiplayerSnapshot(
        raceClockSeconds: Double,
        multiState: GridRivalsRaceState,
        timeline: GridRivalsTimeline?,
        circuit: CircuitData,
        strategy: RaceStrategy,
        spline: TrackSpline,
        paceMode: PaceMode
    ) -> RaceEngineerSnapshot {
        let userCar = multiState.userCar
        let totalLaps = max(1, circuit.totalLaps)
        let currentLap = min(totalLaps, max(1, userCar?.currentLap ?? multiState.currentLap))
        let compoundInfo = strategy.compound(forLap: currentLap, totalLaps: totalLaps)
        let maxOpt = max(3.0, compoundInfo.compound.optimalStintFraction * Double(totalLaps) * 1.15)
        let health = max(0.08, min(1.0, 1.0 - (Double(compoundInfo.tyreAge - 1) / maxOpt) * 0.72))
        let nextPit = strategy.pitLaps.first { $0 >= currentLap }

        // Compute real multi-car ahead & behind gaps
        let cars = multiState.cars
        let userIdx = cars.firstIndex(where: { $0.driver.isUser }) ?? 0
        let aheadCar = userIdx > 0 ? cars[userIdx - 1] : nil
        let behindCar = (userIdx + 1) < cars.count ? cars[userIdx + 1] : nil

        let gapToAhead = aheadCar.map { max(0.0, (userCar?.gapToLeader ?? 0) - $0.gapToLeader) } ?? 0.0
        let gapToBehind = behindCar.map { max(0.0, $0.gapToLeader - (userCar?.gapToLeader ?? 0)) } ?? 0.0

        let userID = userCar?.id ?? "YOU"
        let userLaps = timeline?.lapTimesByDriver[userID] ?? []
        let userCum = timeline?.cumulativeByDriver[userID] ?? [0.0]
        let rivalBestLaps: [Double] = (0..<totalLaps).map { lapIdx in
            timeline?.lapTimesByDriver
                .filter { $0.key != userID }
                .compactMap { lapIdx < $0.value.count ? $0.value[lapIdx] : nil }
                .min() ?? circuit.baseLapTime
        }

        let syntheticTimeline = SimulatedTimeline(
            circuit: circuit,
            userStrategy: strategy,
            botStrategy: circuit.defaultBotStrategy,
            userLapTimes: userLaps,
            botLapTimes: rivalBestLaps,
            userCumulative: userCum,
            botCumulative: userCum
        )

        let syntheticState = RaceState(
<<<<<<< HEAD
            currentLap: multiState.currentLap,
            userCurrentLap: currentLap,
=======
            currentLap: currentLap,
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
            totalLaps: totalLaps,
            elapsedTime: multiState.elapsedTime,
            userTotalTime: userCar?.totalTime ?? multiState.elapsedTime,
            botTotalTime: aheadCar?.totalTime ?? multiState.elapsedTime,
            liveGapSeconds: aheadCar != nil ? gapToAhead : gapToBehind,
            userPosition: multiState.userPosition,
            userCompound: userCar?.compound ?? compoundInfo.compound,
            botCompound: aheadCar?.compound ?? .medium,
            userStintIndex: compoundInfo.stintIndex,
            userTyreAge: compoundInfo.tyreAge,
            userTyreHealth: health,
            userPitsCompleted: userCar?.pitsCompleted ?? 0,
            botPitsCompleted: aheadCar?.pitsCompleted ?? 0,
            nextPitLap: multiState.isFinished ? nil : nextPit,
            isPittingUser: userCar?.isInPit ?? false,
            isPittingBot: cars.contains { !$0.driver.isUser && $0.isInPit },
            isUserInPitBox: userCar?.isInPitBox ?? false,
            isBotInPitBox: false,
            userPitBlend: userCar?.pitBlend ?? 0,
            botPitBlend: 0,
            userPitTimerRemaining: (userCar?.isInPitBox ?? false) ? 1.8 : 0,
            userSpeedKmh: userCar?.speedKmh ?? 0,
            botSpeedKmh: aheadCar?.speedKmh ?? 0,
            pitPromptLap: nil,
            userTrackProgress: userCar?.trackProgress ?? 0,
            botTrackProgress: aheadCar?.trackProgress ?? 0,
            statusBanner: multiState.statusBanner,
            isPaused: multiState.isPaused,
            speedMultiplier: multiState.speedMultiplier,
<<<<<<< HEAD
            hasUserFinished: (userCar?.raceDistance ?? 0) >= Double(totalLaps),
=======
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
            isFinished: multiState.isFinished
        )

        let base = snapshot(
            raceClockSeconds: raceClockSeconds,
            raceState: syntheticState,
            timeline: syntheticTimeline,
            circuit: circuit,
            strategy: strategy,
            spline: spline,
<<<<<<< HEAD
            rewardedStops: [],
            paceMode: paceMode,
            strategySeed: userCar.map { GridRivalsEngine.seed(circuit: circuit, driver: $0.driver) },
            launchPenaltySeconds: userCar.map {
                GridRivalsEngine.launchPenalty(for: $0.driver, among: timeline?.drivers ?? [])
            } ?? 0
=======
            userPitBonusSeconds: 0,
            paceMode: paceMode
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
        )

        let aheadText = aheadCar.map { String(format: "-%.2fs (%@)", gapToAhead, $0.driver.shortCode) } ?? "LEADER"
        let behindText = behindCar.map { String(format: "+%.2fs (%@)", gapToBehind, $0.driver.shortCode) } ?? "CLEAR"

        return RaceEngineerSnapshot(
            tyreCompound: base.tyreCompound,
            tyreHealthPercent: base.tyreHealthPercent,
            tyreDegradationPercent: base.tyreDegradationPercent,
            degRateSecondsPerLap: base.degRateSecondsPerLap,
            tyreTemperatureC: base.tyreTemperatureC,
            estimatedRemainingTyreLaps: base.estimatedRemainingTyreLaps,
            tyreCliffLap: base.tyreCliffLap,
            tyreHistory: base.tyreHistory,
            fuelRemainingKg: base.fuelRemainingKg,
            fuelStartKg: base.fuelStartKg,
            fuelPercent: base.fuelPercent,
            fuelConsumptionPerLapKg: base.fuelConsumptionPerLapKg,
            estimatedFuelLapsRemaining: base.estimatedFuelLapsRemaining,
            fuelMarginLaps: base.fuelMarginLaps,
            currentLap: base.currentLap,
            totalLaps: base.totalLaps,
            currentLapTime: base.currentLapTime,
            lastLapTime: base.lastLapTime,
            bestLapTime: base.bestLapTime,
            sectors: base.sectors,
            gapAheadText: aheadText,
            gapBehindText: behindText,
            recommendedPitWindow: base.recommendedPitWindow,
            plannedPitLaps: base.plannedPitLaps,
            nextPitLap: base.nextPitLap,
            recommendedNextCompound: base.recommendedNextCompound,
            estimatedPitLossSeconds: base.estimatedPitLossSeconds,
            stints: base.stints,
            alternatives: base.alternatives,
            speedKmh: base.speedKmh,
            rpm: base.rpm,
            gear: base.gear,
            throttlePercent: base.throttlePercent,
            brakePercent: base.brakePercent,
            activeRadio: base.activeRadio,
            radioFeed: base.radioFeed
        )
    }

    // MARK: - Private Calculation Helpers

<<<<<<< HEAD
=======
    private static func adjustedCumulative(_ cumulative: [Double], pitLaps: [Int], bonus: Double) -> [Double] {
        guard bonus > 0, let firstPit = pitLaps.first else { return cumulative }
        return cumulative.enumerated().map { idx, val in
            idx >= firstPit ? max(0, val - bonus) : val
        }
    }

>>>>>>> a8465e09837115a82c87016604c71738d774ef19
    private static func buildTyreHistory(
        totalLaps: Int,
        completedDistance: Double,
        currentLap: Int,
        strategy: RaceStrategy,
        circuit: CircuitData,
        currentHealthPct: Double,
        currentCompound: TyreCompound
    ) -> [TyreDegPoint] {
        var pts: [TyreDegPoint] = []
        let pitSet = Set(strategy.pitLaps)
        var pointID = 0

        for lap in 1..<currentLap {
            let info = strategy.compound(forLap: lap, totalLaps: totalLaps)
            let maxOpt = max(3.0, info.compound.optimalStintFraction * Double(totalLaps) * 1.15)
            let startHealth = max(0.08, min(1.0, 1.0 - (Double(info.tyreAge - 1) / maxOpt) * 0.72)) * 100.0
            let endHealth = max(0.08, min(1.0, 1.0 - (Double(info.tyreAge) / maxOpt) * 0.72)) * 100.0

            if lap == 1 || pitSet.contains(lap - 1) {
                pts.append(TyreDegPoint(id: pointID, lapProgress: Double(lap - 1), healthPercent: startHealth, compound: info.compound))
                pointID += 1
            }
            pts.append(TyreDegPoint(id: pointID, lapProgress: Double(lap), healthPercent: endHealth, compound: info.compound))
            pointID += 1
        }

        // Start of current stint if we just pitted on previous lap
        if pts.isEmpty || pitSet.contains(currentLap - 1) {
            pts.append(TyreDegPoint(id: pointID, lapProgress: Double(currentLap - 1), healthPercent: 100.0, compound: currentCompound))
            pointID += 1
        }

        pts.append(TyreDegPoint(
            id: pointID,
            lapProgress: max(0.05, completedDistance),
            healthPercent: currentHealthPct,
            compound: currentCompound
        ))
        return pts
    }

    private static func computeSectors(
        lapIndex: Int,
        progress: Double,
        currentLapTime: Double,
        isFinished: Bool,
        userLaps: [Double],
        botLaps: [Double],
        circuit: CircuitData
    ) -> [SectorTiming] {
        let weights: [Double] = [0.31, 0.36, 0.33]
        let lapTotal = lapIndex < userLaps.count ? userLaps[lapIndex] : circuit.baseLapTime

        // Best completed sector times across previous laps for color coding
        let prevUserLaps = Array(userLaps.prefix(lapIndex))
        let prevBotLaps = Array(botLaps.prefix(lapIndex + 1))

        let activeSectorIdx: Int = {
            if isFinished { return 3 }
            if progress < 1.0 / 3.0 { return 0 }
            if progress < 2.0 / 3.0 { return 1 }
            return 2
        }()

        return (0..<3).map { idx in
            let w = weights[idx]
            let targetSector = lapTotal * w

            if idx < activeSectorIdx {
                // Completed sector in current lap
                let personalBest = prevUserLaps.map { $0 * w }.min()
                let botBest = prevBotLaps.map { $0 * w }.min()
                let status: SectorStatus = {
                    if let bb = botBest, targetSector <= bb && (personalBest == nil || targetSector <= personalBest!) {
                        return .purple
                    }
                    if let pb = personalBest, targetSector <= pb {
                        return .green
                    }
                    return personalBest == nil ? .green : .yellow
                }()
                return SectorTiming(id: idx + 1, timeSeconds: targetSector, status: status)
            } else if idx == activeSectorIdx && !isFinished {
                let priorDuration = weights.prefix(idx).reduce(0, +) * lapTotal
                let liveSec = max(0.0, currentLapTime - priorDuration)
                return SectorTiming(id: idx + 1, timeSeconds: liveSec, status: .active)
            } else {
                return SectorTiming(id: idx + 1, timeSeconds: nil, status: .pending)
            }
        }
    }

<<<<<<< HEAD
    private struct AlternativeCacheKey: Equatable {
        let circuitID: String
        let strategy: RaceStrategy
        let currentLap: Int
        let nextPit: Int?
        let seed: Int
        let paceMode: PaceMode
        let userLapTimes: [Double]
        let launchPenaltySeconds: Double
    }

    private static var cachedAltKey: AlternativeCacheKey?
=======
    private static var cachedAltKey: String = ""
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
    private static var cachedAltOptions: [AlternativeStrategyOption] = []

    private static func computeAlternativeStrategies(
        circuit: CircuitData,
        strategy: RaceStrategy,
        currentLap: Int,
<<<<<<< HEAD
        nextPit: Int?,
        seed: Int,
        paceMode: PaceMode,
        userLapTimes: [Double],
        launchPenaltySeconds: Double
    ) -> [AlternativeStrategyOption] {
        let key = AlternativeCacheKey(
            circuitID: circuit.id,
            strategy: strategy,
            currentLap: currentLap,
            nextPit: nextPit,
            seed: seed,
            paceMode: paceMode,
            userLapTimes: userLapTimes,
            launchPenaltySeconds: launchPenaltySeconds
        )
        if key == cachedAltKey { return cachedAltOptions }

        let totalLaps = circuit.totalLaps
        let modeledBaseline = userLapTimes.isEmpty ? TryOnRaceEngine.replannedLapTimes(
            circuit: circuit,
            strategy: strategy,
            seed: seed,
            paceMode: paceMode,
            currentLap: currentLap,
            existingLaps: [],
            launchPenaltySeconds: launchPenaltySeconds
        ) : userLapTimes
        let baselineRemaining = modeledBaseline.dropFirst(currentLap - 1).reduce(0, +)
        var options: [AlternativeStrategyOption] = []

        func appendOption(id: String, lap: Int, compound: TyreCompound, action: AlternativeStrategyAction) {
            guard let alternative = strategy.applying(action, currentLap: currentLap, totalLaps: totalLaps) else {
                return
            }
            let replanned = TryOnRaceEngine.replannedLapTimes(
                circuit: circuit,
                strategy: alternative,
                seed: seed,
                paceMode: paceMode,
                currentLap: currentLap,
                existingLaps: userLapTimes,
                launchPenaltySeconds: launchPenaltySeconds
            )
            let remaining = replanned.dropFirst(currentLap - 1).reduce(0, +)
            options.append(AlternativeStrategyOption(
                id: id,
                title: "Box lap \(lap) · \(compound.name)",
                detail: "Estimated finish time vs current plan",
                deltaSeconds: remaining - baselineRemaining,
                recommendedCompound: compound,
                action: action,
                targetLap: lap,
                sourceStrategy: strategy
            ))
        }

        if let nextPit, let pitIndex = strategy.pitLaps.firstIndex(of: nextPit),
           pitIndex + 1 < strategy.stintCompounds.count {
            let nextCompound = strategy.stintCompounds[pitIndex + 1]
            appendOption(id: "undercut", lap: nextPit - 1, compound: nextCompound,
                         action: .shiftNextPit(toLap: nextPit - 1))
            appendOption(id: "extend", lap: nextPit + 2, compound: nextCompound,
                         action: .shiftNextPit(toLap: nextPit + 2))

            let alternative = nextCompound == .hard ? TyreCompound.medium : .hard
            appendOption(id: "compound", lap: nextPit, compound: alternative,
                         action: .swapNextCompound(to: alternative))
        } else if currentLap < totalLaps - 2 {
            appendOption(id: "soft-sprint", lap: currentLap + 1, compound: .soft,
                         action: .addExtraStop(atLap: currentLap + 1, compound: .soft))
=======
        nextPit: Int?
    ) -> [AlternativeStrategyOption] {
        let key = "\(circuit.id)_\(currentLap)_\(nextPit ?? -1)_\(strategy.pitLaps)_\(strategy.stintCompounds.map(\.rawValue))"
        if key == cachedAltKey {
            return cachedAltOptions
        }

        let totalLaps = circuit.totalLaps
        let seed = circuit.id.unicodeScalars.reduce(0) { $0 + Int($1.value) } + 17
        let baselineTotal = TryOnRaceEngine.computeLapTimes(
            circuit: circuit,
            strategy: strategy,
            seed: seed,
            paceOffset: 0.0
        ).reduce(0, +)

        var options: [AlternativeStrategyOption] = []

        if let nextPit, let pitIdx = strategy.pitLaps.firstIndex(of: nextPit) {
            let nextStintIdx = pitIdx + 1
            let plannedNextComp = nextStintIdx < strategy.stintCompounds.count ? strategy.stintCompounds[nextStintIdx] : .hard

            // Option A: Undercut (-1 lap)
            if nextPit - 1 > currentLap {
                var alt = strategy
                alt.pitLaps[pitIdx] = nextPit - 1
                let altTotal = TryOnRaceEngine.computeLapTimes(circuit: circuit, strategy: alt, seed: seed, paceOffset: 0.0).reduce(0, +)
                options.append(AlternativeStrategyOption(
                    id: "undercut",
                    title: "Undercut Lap \(nextPit - 1)",
                    detail: "Box 1 lap early onto \(plannedNextComp.name)s for clean air",
                    deltaSeconds: altTotal - baselineTotal,
                    recommendedCompound: plannedNextComp,
                    action: .shiftNextPit(toLap: nextPit - 1)
                ))
            }

            // Option B: Extend stint (+2 laps)
            if nextPit + 2 < totalLaps {
                var alt = strategy
                alt.pitLaps[pitIdx] = nextPit + 2
                let altTotal = TryOnRaceEngine.computeLapTimes(circuit: circuit, strategy: alt, seed: seed, paceOffset: 0.0).reduce(0, +)
                options.append(AlternativeStrategyOption(
                    id: "extend",
                    title: "Extend to Lap \(nextPit + 2)",
                    detail: "Stay out 2 laps longer to shorten final stint",
                    deltaSeconds: altTotal - baselineTotal,
                    recommendedCompound: plannedNextComp,
                    action: .shiftNextPit(toLap: nextPit + 2)
                ))
            }

            // Option C: Alternative compound for next stint
            let altComp: TyreCompound = plannedNextComp == .hard ? .medium : .hard
            var alt = strategy
            if nextStintIdx < alt.stintCompounds.count {
                alt.stintCompounds[nextStintIdx] = altComp
                let altTotal = TryOnRaceEngine.computeLapTimes(circuit: circuit, strategy: alt, seed: seed, paceOffset: 0.0).reduce(0, +)
                options.append(AlternativeStrategyOption(
                    id: "compound",
                    title: "Switch to \(altComp.name)s",
                    detail: "Swap next stint compound at Lap \(nextPit)",
                    deltaSeconds: altTotal - baselineTotal,
                    recommendedCompound: altComp,
                    action: .swapNextCompound(to: altComp)
                ))
            }
        } else {
            // Final stint: evaluate an opportunistic splash-and-dash onto Softs
            if currentLap < totalLaps - 2 {
                var alt = strategy
                alt.pitStopCount += 1
                alt.pitLaps.append(currentLap + 1)
                alt.stintCompounds.append(.soft)
                let altTotal = TryOnRaceEngine.computeLapTimes(circuit: circuit, strategy: alt, seed: seed, paceOffset: 0.0).reduce(0, +)
                options.append(AlternativeStrategyOption(
                    id: "soft-sprint",
                    title: "Late Soft Sprint (L\(currentLap + 1))",
                    detail: "Extra stop for fresh Softs to attack fastest lap",
                    deltaSeconds: altTotal - baselineTotal,
                    recommendedCompound: .soft,
                    action: .addExtraStop(atLap: currentLap + 1, compound: .soft)
                ))
            }
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
        }

        cachedAltKey = key
        cachedAltOptions = options
        return options
    }

    private static func buildRadioMessages(
        raceState: RaceState,
        currentLap: Int,
        clockSeconds: Double,
        tyreHealthPct: Double,
        degRate: Double,
        tyreTempC: Double,
        estRemainingTyreLaps: Double,
        fuelRate: Double,
        fuelMarginLaps: Double,
        nextPit: Int?,
        nextCompound: TyreCompound?
    ) -> [EngineerRadioMessage] {
        let clockLabel = TryOnRaceEngine.formatRaceTime(clockSeconds)
        var msgs: [EngineerRadioMessage] = []

        if raceState.isFinished {
            let finishMsg = raceState.userPosition == 1
                ? "Chequered flag — P1! Great strategy execution today."
                : "Chequered flag — P\(raceState.userPosition) finish. Bring the car home safely."
            msgs.append(EngineerRadioMessage(id: "finish", lap: currentLap, clockLabel: clockLabel, text: finishMsg, urgency: .info))
            return msgs
        }

        if raceState.isUserInPitBox {
            let compName = nextCompound?.name ?? raceState.userCompound.name
            msgs.append(EngineerRadioMessage(
                id: "pit-box",
                lap: currentLap,
                clockLabel: clockLabel,
                text: String(format: "Hold on the marks — fitting %@s (%.1fs remaining).", compName, raceState.userPitTimerRemaining),
                urgency: .critical
            ))
        } else if let promptLap = raceState.pitPromptLap {
            let compName = nextCompound?.name ?? "fresh"
            msgs.append(EngineerRadioMessage(
                id: "box-now",
                lap: currentLap,
                clockLabel: clockLabel,
                text: "BOX BOX Lap \(promptLap)! Recommended pit window is open for \(compName)s.",
                urgency: .critical
            ))
        }

        if let nextPit, nextPit > currentLap && (nextPit - currentLap) <= 2 {
            let compName = nextCompound?.name ?? "fresh"
            msgs.append(EngineerRadioMessage(
                id: "pit-approaching",
                lap: currentLap,
                clockLabel: clockLabel,
                text: "Recommended pit window is approaching (Lap \(nextPit)). Preparing \(compName) set.",
                urgency: .advisory
            ))
        }

        if tyreTempC >= 109.0 {
            msgs.append(EngineerRadioMessage(
                id: "tyre-temp",
                lap: currentLap,
                clockLabel: clockLabel,
                text: "Consider managing tyre temperature — surface at \(Int(tyreTempC))°C, ease off in traction zones.",
                urgency: .warning
            ))
        }

        if tyreHealthPct < 42.0 || degRate >= 0.26 {
            msgs.append(EngineerRadioMessage(
                id: "tyre-deg",
                lap: currentLap,
                clockLabel: clockLabel,
                text: String(format: "Tyre degradation is increasing (+%.2fs/lap, %d%% health).", degRate, Int(tyreHealthPct)),
                urgency: .warning
            ))
        }

        if fuelMarginLaps < 0.35 {
            msgs.append(EngineerRadioMessage(
                id: "fuel-high",
                lap: currentLap,
                clockLabel: clockLabel,
                text: String(format: "Fuel consumption is higher than expected (%.2f kg/lap). Lift and coast into braking.", fuelRate),
                urgency: .warning
            ))
        }

        if raceState.isPittingBot {
            msgs.append(EngineerRadioMessage(
                id: "bot-pit",
                lap: currentLap,
                clockLabel: clockLabel,
                text: "\(Driver.bot.shortCode) is in the pit lane — push now to build margin.",
                urgency: .advisory
            ))
        }

        if tyreHealthPct >= 62.0 && estRemainingTyreLaps >= 4.0 && nextPit != nil {
            msgs.append(EngineerRadioMessage(
                id: "extend-stint",
                lap: currentLap,
                clockLabel: clockLabel,
                text: "Tyres holding at \(Int(tyreHealthPct))%. You can extend this stint if track position holds.",
                urgency: .info
            ))
        }

        if raceState.liveGapSeconds < 1.25 && raceState.elapsedTime > 15.0 {
            let battleText = raceState.userPosition == 1
                ? String(format: "%@ closing within %.2fs behind — deploy clean exits.", Driver.bot.shortCode, raceState.liveGapSeconds)
                : String(format: "Within %.2fs of %@ ahead — push for undercut or overtake.", raceState.liveGapSeconds, Driver.bot.shortCode)
            msgs.append(EngineerRadioMessage(
                id: "gap-battle",
                lap: currentLap,
                clockLabel: clockLabel,
                text: battleText,
                urgency: .advisory
            ))
        }

        if msgs.isEmpty {
            msgs.append(EngineerRadioMessage(
                id: "steady",
                lap: currentLap,
                clockLabel: clockLabel,
                text: String(format: "Pace nominal on %@s. Fuel margin +%.1f laps.", raceState.userCompound.name, max(0, fuelMarginLaps)),
                urgency: .info
            ))
        }

        return msgs
    }
}
