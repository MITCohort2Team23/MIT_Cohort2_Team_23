//
//  RaceIntelScoringEngine.swift
//  f1
//
//  Deterministic scoring, performance-only Race IQ calculation, and deadline
//  locking rules for the Race Intelligence Standings redesign.
//

import Foundation

enum RaceIntelScoringEngine {
    static let p1ExactPoints = 10
    static let p2ExactPoints = 8
    static let p3ExactPoints = 6
    static let partialPodiumPoints = 3
    static let minimumCalibrationSamples = 3

    static func exactPoints(for slot: PodiumSlot) -> Int {
        switch slot {
        case .p1: return p1ExactPoints
        case .p2: return p2ExactPoints
        case .p3: return p3ExactPoints
        }
    }

    // MARK: - Deadline & Locking

    static func isLocked(for event: RaceIntelEvent, at now: Date = .now) -> Bool {
        event.isDeadlinePassed(at: now)
    }

    static func countdownText(until deadline: Date, from now: Date = .now) -> String {
        let remaining = deadline.timeIntervalSince(now)
        if remaining <= 0 {
            return "Locked"
        }
        let totalSeconds = Int(remaining)
        let days = totalSeconds / 86_400
        let hours = (totalSeconds % 86_400) / 3_600
        let minutes = (totalSeconds % 3_600) / 60
        if days > 0 {
            return "\(days)d \(hours)h"
        }
        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(max(1, minutes))m"
    }

    // MARK: - Thesis Evaluation

    /// Scores a Thesis against classification without any unapproved bonuses or
    /// confidence adjustments. Confidence never modifies prediction points.
    static func evaluate(
        thesis: RaceIntelThesis,
        classification: RaceIntelOfficialClassification,
        roster: [RaceIntelEntryDriver]
    ) -> RaceIntelScoreBreakdown {
        let driverById = Dictionary(uniqueKeysWithValues: roster.map { ($0.id, $0) })
        let fallbackDriver: (String) -> RaceIntelEntryDriver = { id in
            driverById[id] ?? RaceIntelEntryDriver(
                id: id,
                firstName: id,
                lastName: "",
                fullName: id,
                team: "Constructor",
                number: "--",
                teamColorHex: "8E929E",
                source: .unavailable
            )
        }

        let podiumIds = classification.podiumDriverIds
        var rows: [RaceIntelPickRow] = []
        var exactCount = 0
        var podiumHitCount = 0

        for (index, slot) in PodiumSlot.allCases.enumerated() {
            let predId = thesis.driverId(for: slot)
            let predicted = fallbackDriver(predId)
            let actualId = podiumIds.indices.contains(index) ? podiumIds[index] : nil
            let actual = actualId.map(fallbackDriver)

            let outcome: RaceIntelPickOutcome
            if let actualId, predId == actualId {
                outcome = .exact(points: exactPoints(for: slot))
                exactCount += 1
                podiumHitCount += 1
            } else if podiumIds.contains(predId) {
                outcome = .podiumPartial(points: partialPodiumPoints)
                podiumHitCount += 1
            } else {
                outcome = .miss
            }

            rows.append(RaceIntelPickRow(
                slot: slot,
                predictedDriver: predicted,
                actualDriver: actual,
                outcome: outcome
            ))
        }

        let totalPoints = rows.reduce(0) { $0 + $1.outcome.points }

        return RaceIntelScoreBreakdown(
            id: thesis.id,
            raceId: thesis.raceId,
            raceName: thesis.raceName,
            circuitPlace: thesis.circuitPlace,
            rows: rows,
            confidence: thesis.confidence,
            totalPoints: totalPoints,
            podiumHitCount: podiumHitCount,
            exactHitCount: exactCount,
            officialSource: classification.sourceLabel,
            finalizedAt: classification.finalizedAt,
            isVerifiedOfficial: classification.isVerifiedOfficial,
            simulatedWinnerPitStops: classification.simulatedWinnerPitStops,
            simulatedWinnerTyre: classification.simulatedWinnerTyre
        )
    }

    // MARK: - Race IQ (Prediction Performance Only)

    /// Computes Race IQ strictly from scored prediction outcomes:
    /// 50% Podium Accuracy + 30% First-Place Accuracy + 20% Exact Slot Rate.
    /// Confidence calibration is computed separately for Prediction DNA display
    /// and never influences Race IQ.
    static func computeRaceIQ(
        from breakdowns: [RaceIntelScoreBreakdown],
        isSimulatedPreview: Bool = false
    ) -> RaceIntelRaceIQ {
        let count = breakdowns.count
        guard count > 0 else {
            return .empty
        }

        let totalSlots = Double(count * 3)
        let totalPodiumHits = Double(breakdowns.reduce(0) { $0 + $1.podiumHitCount })
        let totalExactHits = Double(breakdowns.reduce(0) { $0 + $1.exactHitCount })
        let firstPlaceHits = Double(breakdowns.filter { breakdown in
            guard let p1Row = breakdown.rows.first(where: { $0.slot == .p1 }) else { return false }
            if case .exact = p1Row.outcome { return true }
            return false
        }.count)

        let podiumAccuracy = (totalPodiumHits / totalSlots) * 100.0
        let exactRate = (totalExactHits / totalSlots) * 100.0
        let firstPlaceAccuracy = (firstPlaceHits / Double(count)) * 100.0
        let overallAccuracy = (podiumAccuracy * 0.6) + (exactRate * 0.4)

        // Separate DNA metric only — never added to Race IQ
        let calibrationErrorSum = breakdowns.reduce(0.0) { partial, b in
            let actual = Double(b.podiumHitCount) / 3.0
            let expected = b.confidence.expectedAccuracy
            return partial + abs(actual - expected)
        }
        let calibrationScore = max(0, min(100, (1.0 - (calibrationErrorSum / Double(count))) * 100.0))

        // Race IQ = strictly prediction performance
        let rawIndex = (podiumAccuracy * 0.50)
            + (firstPlaceAccuracy * 0.30)
            + (exactRate * 0.20)
        let clampedIndex = max(0, min(100, Int(rawIndex.rounded())))
        let isCalibrated = count >= minimumCalibrationSamples

        let tier: String
        if !isCalibrated {
            tier = "Calibrating (\(count)/\(minimumCalibrationSamples))"
        } else {
            switch clampedIndex {
            case 80...100: tier = "Chief Strategist"
            case 62..<80:  tier = "Race Engineer"
            case 42..<62:  tier = "Strategist"
            default:       tier = "Observer"
            }
        }

        let totalPoints = breakdowns.reduce(0) { $0 + $1.totalPoints }

        return RaceIntelRaceIQ(
            index: clampedIndex,
            tierTitle: tier,
            sampleSize: count,
            minimumSampleSize: minimumCalibrationSamples,
            isCalibrated: isCalibrated,
            isSimulatedPreview: isSimulatedPreview,
            overallAccuracy: overallAccuracy,
            podiumAccuracy: podiumAccuracy,
            firstPlaceAccuracy: firstPlaceAccuracy,
            exactPositionRate: exactRate,
            confidenceCalibrationScore: calibrationScore,
            totalPointsEarned: totalPoints
        )
    }
}
