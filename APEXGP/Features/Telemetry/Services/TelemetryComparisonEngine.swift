import Foundation

struct TelemetryComparisonEngine {
    func comparison(from matchup: Matchup) -> TelemetryComparison? {
        guard !matchup.isPlaceholder else { return nil }
        if let analysis = matchup.analysis { return analysis }
        let speedA = matchup.series(.speed, 0)
        let speedB = matchup.series(.speed, 1)
        guard speedA.count >= 2, speedB.count >= 2, matchup.circuitLengthM > 0 else { return nil }

        func makeTelemetry(_ index: Int, speed: [Double]) -> DriverTelemetry {
            let samples = speed.enumerated().map { sampleIndex, value in
                TelemetrySample(
                    id: sampleIndex,
                    distanceM: matchup.circuitLengthM * Double(sampleIndex) / Double(speed.count - 1),
                    elapsedTimeS: nil,
                    speedKmh: value,
                    throttlePercent: nil,
                    brakePercent: nil,
                    rpm: nil,
                    gear: nil,
                    drs: nil,
                    x: nil,
                    y: nil
                )
            }
            return DriverTelemetry(
                driverCode: matchup.driver(index).id,
                driverName: matchup.driver(index).full,
                lap: QualifyingLap(
                    lapNumber: matchup.lapNumbers[index],
                    lapTimeS: matchup.profile(index).lap > 0 ? matchup.profile(index).lap : nil,
                    source: matchup.dataStatus.rawValue,
                    availableChannels: [.speed],
                    samples: samples
                )
            )
        }

        let driverA = makeTelemetry(0, speed: speedA)
        let driverB = makeTelemetry(1, speed: speedB)
        let distances = (0..<min(speedA.count, speedB.count)).map {
            matchup.circuitLengthM * Double($0) / Double(max(min(speedA.count, speedB.count) - 1, 1))
        }
        return TelemetryComparison(
            circuitName: matchup.circuit.name,
            sessionTitle: matchup.sessionTitle,
            driverA: driverA,
            driverB: driverB,
            geometry: nil,
            distanceGridM: distances,
            distanceSource: "Distance estimated from telemetry speed"
        )
    }

    func value(
        at distance: Double,
        in samples: [TelemetrySample],
        channel: KeyPath<TelemetrySample, Double?>
    ) -> Double? {
        guard let lowerIndex = samples.lastIndex(where: { $0.distanceM <= distance }),
              let upperIndex = samples.firstIndex(where: { $0.distanceM >= distance }) else { return nil }
        let lower = samples[lowerIndex]
        let upper = samples[upperIndex]
        guard let lowerValue = lower[keyPath: channel], let upperValue = upper[keyPath: channel] else { return nil }
        guard upper.distanceM > lower.distanceM else { return lowerValue }
        let fraction = (distance - lower.distanceM) / (upper.distanceM - lower.distanceM)
        return lowerValue + (upperValue - lowerValue) * fraction
    }

    func value(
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
        guard upper.distanceM > lower.distanceM else { return lowerValue }
        let fraction = (distance - lower.distanceM) / (upper.distanceM - lower.distanceM)
        return lowerValue + (upperValue - lowerValue) * fraction
    }
}
