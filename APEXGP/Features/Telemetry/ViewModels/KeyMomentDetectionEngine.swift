import Foundation

struct KeyMomentDetectionEngine {
    let configuration: KeyMomentDetectionConfiguration

    init(configuration: KeyMomentDetectionConfiguration = .init()) {
        self.configuration = configuration
    }

    func detect(in comparison: TelemetryComparison) throws -> [KeyMoment] {
        guard comparison.hasMeasuredDistance else { throw TelemetryAnalysisError.measuredDistanceUnavailable }
        guard comparison.driverA.availableChannels.contains(.speed),
              comparison.driverB.availableChannels.contains(.speed) else {
            throw TelemetryAnalysisError.insufficientSpeedData
        }
        let a = comparison.driverA.samples.sorted { $0.distanceM < $1.distanceM }
        let b = comparison.driverB.samples.sorted { $0.distanceM < $1.distanceM }
        guard a.count >= 2, b.count >= 2 else { throw TelemetryAnalysisError.insufficientSpeedData }

        let minDistance = max(a[0].distanceM, b[0].distanceM)
        let maxDistance = min(a[a.count - 1].distanceM, b[b.count - 1].distanceM)
        guard maxDistance > minDistance else { throw TelemetryAnalysisError.noOverlappingDistance }

        let grid = a.filter { $0.distanceM >= minDistance && $0.distanceM <= maxDistance }
        guard grid.count >= 2 else { throw TelemetryAnalysisError.noOverlappingDistance }

        let corners = (comparison.geometry?.corners ?? []).filter {
            $0.distanceM >= minDistance && $0.distanceM <= maxDistance
        }
        var moments = speedEvents(grid: grid, other: b, comparison: comparison)
        moments += brakingEvents(
            corners: corners,
            a: a,
            b: b,
            comparison: comparison
        )
        moments += cornerEvents(
            corners: corners,
            a: a,
            b: b,
            comparison: comparison
        )
        moments += accelerationEvents(grid: grid, other: b, corners: corners, comparison: comparison)
        moments += topSpeedEvent(a: a, b: b, comparison: comparison)
        moments += lapTimeEvents(grid: grid, other: b, comparison: comparison)
        return moments.sorted {
            if $0.distanceStartM == $1.distanceStartM { return $0.kind.rawValue < $1.kind.rawValue }
            return $0.distanceStartM < $1.distanceStartM
        }
    }

    private func speedEvents(
        grid: [TelemetrySample],
        other: [TelemetrySample],
        comparison: TelemetryComparison
    ) -> [KeyMoment] {
        var groups: [(start: TelemetrySample, end: TelemetrySample, peak: Double, signedAtPeak: Double, peakA: Double, peakB: Double)] = []
        var active: (start: TelemetrySample, end: TelemetrySample, peak: Double, signedAtPeak: Double, peakA: Double, peakB: Double)?

        for sample in grid {
            guard let speedB = value(at: sample.distanceM, in: other, channel: \.speedKmh) else { continue }
            let signedDifference = sample.speedKmh - speedB
            if abs(signedDifference) >= configuration.minimumSpeedDifferenceKmh {
                if var current = active {
                    current.end = sample
                    if abs(signedDifference) > current.peak {
                        current.peak = abs(signedDifference)
                        current.signedAtPeak = signedDifference
                        current.peakA = sample.speedKmh
                        current.peakB = speedB
                    }
                    active = current
                } else {
                    active = (sample, sample, abs(signedDifference), signedDifference, sample.speedKmh, speedB)
                }
            } else if let current = active {
                groups.append(current)
                active = nil
            }
        }
        if let active { groups.append(active) }

        return groups.compactMap { group in
            guard group.end.distanceM - group.start.distanceM >= configuration.minimumSpeedEventDistanceM else { return nil }
            return KeyMoment(
                id: momentID(.speedAdvantage, group.start.distanceM, group.end.distanceM),
                kind: .speedAdvantage,
                sectionName: sectionName(at: group.start.distanceM, corners: comparison.geometry?.corners ?? [], fallback: "Track section"),
                distanceStartM: group.start.distanceM,
                distanceEndM: group.end.distanceM,
                driverACode: comparison.driverA.driverCode,
                driverBCode: comparison.driverB.driverCode,
                driverAValue: group.peakA,
                driverBValue: group.peakB,
                difference: group.peak,
                unit: "km/h",
                advantageDriverCode: group.signedAtPeak > 0 ? comparison.driverA.driverCode : comparison.driverB.driverCode,
                timeDeltaStartS: nil,
                timeDeltaEndS: nil
            )
        }
    }

    private func brakingEvents(
        corners: [TrackCorner],
        a: [TelemetrySample],
        b: [TelemetrySample],
        comparison: TelemetryComparison
    ) -> [KeyMoment] {
        guard comparison.driverA.availableChannels.contains(.brake),
              comparison.driverB.availableChannels.contains(.brake) else { return [] }

        return corners.compactMap { corner in
            let aPoint = brakePoint(near: corner.distanceM, samples: a)
            let bPoint = brakePoint(near: corner.distanceM, samples: b)
            guard let aPoint, let bPoint,
                  abs(aPoint.distanceM - bPoint.distanceM) >= configuration.minimumBrakePointDifferenceM else { return nil }
            return KeyMoment(
                id: momentID(.brakingPoint, min(aPoint.distanceM, bPoint.distanceM), max(aPoint.distanceM, bPoint.distanceM)),
                kind: .brakingPoint,
                sectionName: corner.name,
                distanceStartM: min(aPoint.distanceM, bPoint.distanceM),
                distanceEndM: max(aPoint.distanceM, bPoint.distanceM),
                driverACode: comparison.driverA.driverCode,
                driverBCode: comparison.driverB.driverCode,
                driverAValue: aPoint.distanceM,
                driverBValue: bPoint.distanceM,
                difference: abs(aPoint.distanceM - bPoint.distanceM),
                unit: "m",
                advantageDriverCode: nil,
                timeDeltaStartS: nil,
                timeDeltaEndS: nil
            )
        }
    }

    private func cornerEvents(
        corners: [TrackCorner],
        a: [TelemetrySample],
        b: [TelemetrySample],
        comparison: TelemetryComparison
    ) -> [KeyMoment] {
        guard !corners.isEmpty else { return [] }
        var events: [KeyMoment] = []

        for corner in corners {
            let low = max(0, corner.distanceM - configuration.cornerWindowRadiusM)
            let high = corner.distanceM + configuration.cornerWindowRadiusM
            guard let minA = a.filter({ $0.distanceM >= low && $0.distanceM <= high }).min(by: { $0.speedKmh < $1.speedKmh }),
                  let minB = b.filter({ $0.distanceM >= low && $0.distanceM <= high }).min(by: { $0.speedKmh < $1.speedKmh }),
                  abs(minA.speedKmh - minB.speedKmh) >= configuration.minimumCornerSpeedDifferenceKmh else { continue }
            events.append(KeyMoment(
                id: momentID(.minimumCornerSpeed, corner.distanceM, corner.distanceM),
                kind: .minimumCornerSpeed,
                sectionName: corner.name,
                distanceStartM: low,
                distanceEndM: high,
                driverACode: comparison.driverA.driverCode,
                driverBCode: comparison.driverB.driverCode,
                driverAValue: minA.speedKmh,
                driverBValue: minB.speedKmh,
                difference: abs(minA.speedKmh - minB.speedKmh),
                unit: "km/h",
                advantageDriverCode: minA.speedKmh > minB.speedKmh ? comparison.driverA.driverCode : comparison.driverB.driverCode,
                timeDeltaStartS: nil,
                timeDeltaEndS: nil
            ))

            let exitDistance = corner.distanceM + configuration.cornerWindowRadiusM
            let endDistance = exitDistance + configuration.cornerExitDistanceM
            if let aEntry = value(at: exitDistance, in: a, channel: \.speedKmh),
               let aExit = value(at: endDistance, in: a, channel: \.speedKmh),
               let bEntry = value(at: exitDistance, in: b, channel: \.speedKmh),
               let bExit = value(at: endDistance, in: b, channel: \.speedKmh) {
                let accelerationA = aExit - aEntry
                let accelerationB = bExit - bEntry
                let difference = accelerationA - accelerationB
                if abs(difference) >= configuration.minimumCornerExitAccelerationDifferenceKmh {
                    events.append(KeyMoment(
                        id: momentID(.cornerExit, exitDistance, endDistance),
                        kind: .cornerExit,
                        sectionName: corner.name,
                        distanceStartM: exitDistance,
                        distanceEndM: endDistance,
                        driverACode: comparison.driverA.driverCode,
                        driverBCode: comparison.driverB.driverCode,
                        driverAValue: accelerationA,
                        driverBValue: accelerationB,
                        difference: abs(difference),
                        unit: "km/h gained",
                        advantageDriverCode: difference > 0 ? comparison.driverA.driverCode : comparison.driverB.driverCode,
                        timeDeltaStartS: nil,
                        timeDeltaEndS: nil
                    ))
                }
            }
        }
        return events
    }

    private func topSpeedEvent(
        a: [TelemetrySample],
        b: [TelemetrySample],
        comparison: TelemetryComparison
    ) -> [KeyMoment] {
        guard let topA = a.max(by: { $0.speedKmh < $1.speedKmh }),
              let topB = b.max(by: { $0.speedKmh < $1.speedKmh }),
              abs(topA.speedKmh - topB.speedKmh) >= configuration.minimumSpeedDifferenceKmh else { return [] }
        let start = min(topA.distanceM, topB.distanceM)
        let end = max(topA.distanceM, topB.distanceM)
        let winner = topA.speedKmh > topB.speedKmh ? comparison.driverA.driverCode : comparison.driverB.driverCode
        return [KeyMoment(
            id: momentID(.topSpeed, start, end),
            kind: .topSpeed,
            sectionName: sectionName(at: start, corners: comparison.geometry?.corners ?? [], fallback: "Lap"),
            distanceStartM: start,
            distanceEndM: end,
            driverACode: comparison.driverA.driverCode,
            driverBCode: comparison.driverB.driverCode,
            driverAValue: topA.speedKmh,
            driverBValue: topB.speedKmh,
            difference: abs(topA.speedKmh - topB.speedKmh),
            unit: "km/h",
            advantageDriverCode: winner,
            timeDeltaStartS: nil,
            timeDeltaEndS: nil
        )]
    }

    private func accelerationEvents(
        grid: [TelemetrySample],
        other: [TelemetrySample],
        corners: [TrackCorner],
        comparison: TelemetryComparison
    ) -> [KeyMoment] {
        guard !corners.isEmpty else { return [] }
        let windowM = 250.0
        var nextAllowedDistance = -Double.infinity
        var events: [KeyMoment] = []

        for sample in grid where sample.distanceM >= nextAllowedDistance {
            let endDistance = sample.distanceM + windowM
            guard endDistance <= grid[grid.count - 1].distanceM,
                  !corners.contains(where: {
                      $0.distanceM >= sample.distanceM - 120 && $0.distanceM <= endDistance + 120
                  }),
                  let aEnd = value(at: endDistance, in: comparison.driverA.samples, channel: \.speedKmh),
                  let bStart = value(at: sample.distanceM, in: other, channel: \.speedKmh),
                  let bEnd = value(at: endDistance, in: other, channel: \.speedKmh) else { continue }
            let gainA = aEnd - sample.speedKmh
            let gainB = bEnd - bStart
            let difference = gainA - gainB
            guard abs(difference) >= configuration.minimumCornerExitAccelerationDifferenceKmh else { continue }

            events.append(KeyMoment(
                id: momentID(.accelerationAdvantage, sample.distanceM, endDistance),
                kind: .accelerationAdvantage,
                sectionName: "Straight section",
                distanceStartM: sample.distanceM,
                distanceEndM: endDistance,
                driverACode: comparison.driverA.driverCode,
                driverBCode: comparison.driverB.driverCode,
                driverAValue: gainA,
                driverBValue: gainB,
                difference: abs(difference),
                unit: "km/h gained",
                advantageDriverCode: difference > 0 ? comparison.driverA.driverCode : comparison.driverB.driverCode,
                timeDeltaStartS: nil,
                timeDeltaEndS: nil
            ))
            nextAllowedDistance = endDistance
        }
        return events
    }

    private func lapTimeEvents(
        grid: [TelemetrySample],
        other: [TelemetrySample],
        comparison: TelemetryComparison
    ) -> [KeyMoment] {
        let timed = grid.compactMap { sample -> (TelemetrySample, Double)? in
            guard let aTime = sample.elapsedTimeS,
                  let bTime = value(at: sample.distanceM, in: other, channel: \.elapsedTimeS) else { return nil }
            return (sample, aTime - bTime)
        }
        guard timed.count >= 2 else { return [] }

        var result: [KeyMoment] = []
        var start: (TelemetrySample, Double)?
        var previous: (TelemetrySample, Double)?
        var sign = 0.0
        for current in timed {
            if let prev = previous {
                let deltaChange = current.1 - prev.1
                let currentSign = deltaChange == 0 ? sign : (deltaChange > 0 ? 1.0 : -1.0)
                if abs(deltaChange) >= configuration.minimumLapTimeChangeS / 4 {
                    if start == nil || (sign != 0 && currentSign != sign) {
                        if let start, let end = previous {
                            appendLapTimeEvent(start: start, end: end, comparison: comparison, to: &result)
                        }
                        start = prev
                    }
                    sign = currentSign
                }
            } else {
                start = current
            }
            previous = current
        }
        if let start, let previous { appendLapTimeEvent(start: start, end: previous, comparison: comparison, to: &result) }
        return result
    }

    private func appendLapTimeEvent(
        start: (TelemetrySample, Double),
        end: (TelemetrySample, Double),
        comparison: TelemetryComparison,
        to events: inout [KeyMoment]
    ) {
        let change = end.1 - start.1
        guard end.0.distanceM - start.0.distanceM >= configuration.minimumSpeedEventDistanceM,
              abs(change) >= configuration.minimumLapTimeChangeS else { return }
        events.append(KeyMoment(
            id: momentID(.lapTimeChange, start.0.distanceM, end.0.distanceM),
            kind: .lapTimeChange,
            sectionName: sectionName(at: start.0.distanceM, corners: comparison.geometry?.corners ?? [], fallback: "Track section"),
            distanceStartM: start.0.distanceM,
            distanceEndM: end.0.distanceM,
            driverACode: comparison.driverA.driverCode,
            driverBCode: comparison.driverB.driverCode,
            driverAValue: start.1,
            driverBValue: end.1,
            difference: abs(change),
            unit: "s",
            advantageDriverCode: change < 0 ? comparison.driverA.driverCode : comparison.driverB.driverCode,
            timeDeltaStartS: start.1,
            timeDeltaEndS: end.1
        ))
    }

    private func brakePoint(near distance: Double, samples: [TelemetrySample]) -> TelemetrySample? {
        let approachStart = max(0, distance - 350)
        return samples.first {
            $0.distanceM >= approachStart &&
            $0.distanceM < distance &&
            ($0.brakePercent ?? 0) >= configuration.brakeThresholdPercent
        }
    }

    private func value(
        at distance: Double,
        in samples: [TelemetrySample],
        channel: KeyPath<TelemetrySample, Double?>
    ) -> Double? {
        guard let lowerIndex = samples.lastIndex(where: { $0.distanceM <= distance }),
              let upperIndex = samples.firstIndex(where: { $0.distanceM >= distance }) else { return nil }
        let lower = samples[lowerIndex]
        let upper = samples[upperIndex]
        guard let lowerValue = lower[keyPath: channel], let upperValue = upper[keyPath: channel] else { return nil }
        if lower.id == upper.id || upper.distanceM == lower.distanceM { return lowerValue }
        let fraction = (distance - lower.distanceM) / (upper.distanceM - lower.distanceM)
        return lowerValue + (upperValue - lowerValue) * fraction
    }

    private func value(
        at distance: Double,
        in samples: [TelemetrySample],
        channel: KeyPath<TelemetrySample, Double>
    ) -> Double? {
        guard let lowerIndex = samples.lastIndex(where: { $0.distanceM <= distance }),
              let upperIndex = samples.firstIndex(where: { $0.distanceM >= distance }) else { return nil }
        let lower = samples[lowerIndex]
        let upper = samples[upperIndex]
        let lowerValue = lower[keyPath: channel]
        let upperValue = upper[keyPath: channel]
        if lower.id == upper.id || upper.distanceM == lower.distanceM { return lowerValue }
        let fraction = (distance - lower.distanceM) / (upper.distanceM - lower.distanceM)
        return lowerValue + (upperValue - lowerValue) * fraction
    }

    private func sectionName(at distance: Double, corners: [TrackCorner], fallback: String) -> String {
        guard let corner = corners.min(by: { abs($0.distanceM - distance) < abs($1.distanceM - distance) }),
              abs(corner.distanceM - distance) <= 250 else { return fallback }
        return corner.name
    }

    private func momentID(_ kind: KeyMomentKind, _ start: Double, _ end: Double) -> String {
        "\(kind.rawValue)-\(Int(start.rounded()))-\(Int(end.rounded()))"
    }
}
