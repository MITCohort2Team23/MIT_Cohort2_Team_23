<<<<<<< HEAD
import Foundation

enum TelemetryAnalysisEngine {
    static func analyze(matchup m: Matchup) -> [KeyMoment] {
        guard !m.isPlaceholder else { return [] }
        let speedA = m.series(.speed, 0)
        let speedB = m.series(.speed, 1)
        guard speedA.count >= 20, speedB.count >= 20 else { return [] }

        let sampleCount = min(max(speedA.count, speedB.count), 240)
        let lengthM = max(m.circuitLengthM, 1000)

        let brakeA = m.series(.brake, 0)
        let brakeB = m.series(.brake, 1)
        let hasBrake = hasSignal(brakeA) && hasSignal(brakeB)

        let throttleA = m.series(.throttle, 0)
        let throttleB = m.series(.throttle, 1)
        let hasThrottle = hasSignal(throttleA) && hasSignal(throttleB)

        let gearA = m.series(.gear, 0)
        let gearB = m.series(.gear, 1)
        let hasGear = hasSignal(gearA) && hasSignal(gearB)

        let rpmA = m.series(.rpm, 0)
        let rpmB = m.series(.rpm, 1)
        let hasRPM = hasSignal(rpmA) && hasSignal(rpmB)

        let aligned: [AlignedTelemetryPoint] = (0..<sampleCount).map { idx in
            let t = Double(idx) / Double(sampleCount - 1)
            return AlignedTelemetryPoint(
                t: t,
                distanceM: t * lengthM,
                speedA: flowValue(speedA, t),
                speedB: flowValue(speedB, t),
                brakeA: hasBrake ? flowValue(brakeA, t) : 0,
                brakeB: hasBrake ? flowValue(brakeB, t) : 0,
                throttleA: hasThrottle ? flowValue(throttleA, t) : 0,
                throttleB: hasThrottle ? flowValue(throttleB, t) : 0,
                gearA: hasGear ? flowValue(gearA, t).rounded() : 0,
                gearB: hasGear ? flowValue(gearB, t).rounded() : 0,
                rpmA: hasRPM ? flowValue(rpmA, t) : 0,
                rpmB: hasRPM ? flowValue(rpmB, t) : 0,
                timeA: m.time(0, t),
                timeB: m.time(1, t)
            )
        }

        let circuitPath = CircuitSectionAnalyzer.loadCircuitPath(svgFileName: m.circuitData.svgFileName)
        let sections = CircuitSectionAnalyzer.analyzeSections(
            samples: aligned,
            circuitLengthM: lengthM,
            circuitPath: circuitPath
        )

        var candidates: [KeyMoment] = []
        for section in sections {
            if let moment = evaluateSection(
                section,
                aligned: aligned,
                matchup: m,
                hasBrake: hasBrake,
                hasThrottle: hasThrottle
            ) {
                candidates.append(moment)
            }
        }

        return candidates.sorted { $0.significanceScore > $1.significanceScore }
    }

    // MARK: - Section Evaluation

    private static func evaluateSection(
        _ section: CircuitSection,
        aligned: [AlignedTelemetryPoint],
        matchup m: Matchup,
        hasBrake: Bool,
        hasThrottle: Bool
    ) -> KeyMoment? {
        let slice = aligned.filter { $0.t >= section.tStart && $0.t <= section.tEnd }
        guard slice.count >= 4 else { return nil }

        let first = slice.first!
        let last = slice.last!
        let dtA = last.timeA - first.timeA
        let dtB = last.timeB - first.timeB
        let timeDelta: Double? = (dtA > 0 && dtB > 0) ? (dtB - dtA) : nil

        if section.kind == .straight {
            let maxA = slice.map(\.speedA).max() ?? 0
            let maxB = slice.map(\.speedB).max() ?? 0
            let diff = abs(maxA - maxB)
            guard diff >= 2.5 else { return nil }

            let adv = maxA >= maxB ? 0 : 1
            let score = diff * 1.4 + abs(timeDelta ?? 0) * 40.0
            let comparisons = [
                MomentMetricComparison(
                    label: "Top Speed",
                    unit: "km/h",
                    valueA: maxA,
                    valueB: maxB,
                    formattedA: "\(Int(maxA.rounded())) km/h",
                    formattedB: "\(Int(maxB.rounded())) km/h",
                    deltaText: "\(Int(diff.rounded())) km/h",
                    advantageDriverIndex: adv
                )
            ]
            let title = "\(section.name) – Top Speed"
            let shortDesc = "\(m.driver(adv).last) reaches \(Int(diff.rounded())) km/h higher peak speed."
            let explanation = AIExplanationService.generateExplanation(
                type: .straightLineSpeed,
                section: section,
                driverAName: m.driver(0).last,
                driverBName: m.driver(1).last,
                advantageDriverIndex: adv,
                comparisons: comparisons,
                timeDeltaSeconds: timeDelta
            )

            return KeyMoment(
                section: section,
                type: .straightLineSpeed,
                title: title,
                shortDescription: shortDesc,
                primaryMetricText: "+\(Int(diff.rounded())) km/h",
                advantageDriverIndex: adv,
                significanceScore: score,
                comparisons: comparisons,
                samples: slice,
                timeDeltaSeconds: timeDelta,
                explanation: explanation
            )
        }

        // Corner analysis
        let entryA = first.speedA
        let entryB = first.speedB
        let minA = slice.map(\.speedA).min() ?? 0
        let minB = slice.map(\.speedB).min() ?? 0
        let exitA = last.speedA
        let exitB = last.speedB

        let apexDiff = abs(minA - minB)
        let exitDiff = abs(exitA - exitB)

        var brakeDiffM: Double = 0
        var brakeAdv: Int?
        var brakeInitA: Double?
        var brakeInitB: Double?
        if hasBrake {
            brakeInitA = slice.first(where: { $0.brakeA > 15 })?.distanceM
            brakeInitB = slice.first(where: { $0.brakeB > 15 })?.distanceM
            if let bA = brakeInitA, let bB = brakeInitB {
                brakeDiffM = abs(bA - bB)
                if brakeDiffM >= 4.0 {
                    brakeAdv = bA > bB ? 0 : 1 // Later braking = larger distanceM
                }
            }
        }

        var throttleDiffM: Double = 0
        var throttleAdv: Int?
        if hasThrottle, let apexIdx = slice.indices.min(by: { slice[$0].speedA + slice[$0].speedB < slice[$1].speedA + slice[$1].speedB }) {
            let postApex = Array(slice[apexIdx...])
            let tA = postApex.first(where: { $0.throttleA > 25 })?.distanceM
            let tB = postApex.first(where: { $0.throttleB > 25 })?.distanceM
            if let tA, let tB {
                throttleDiffM = abs(tA - tB)
                if throttleDiffM >= 4.0 {
                    throttleAdv = tA < tB ? 0 : 1 // Earlier throttle = smaller distanceM
                }
            }
        }

        // Score each candidate aspect and pick the dominant moment type for this corner
        let brakeScore = brakeDiffM * 0.9
        let apexScore = apexDiff * 1.8
        let exitScore = exitDiff * 1.5
        let throttleScore = throttleDiffM * 0.8
        let timeScore = abs(timeDelta ?? 0) * 45.0

        let bestScore = max(brakeScore, apexScore, exitScore, throttleScore) + timeScore * 0.5
        guard bestScore >= 6.0 else { return nil }

        let momentType: KeyMomentType
        let adv: Int?
        let title: String
        let shortDesc: String
        let primaryText: String

        if brakeScore >= apexScore && brakeScore >= exitScore && brakeAdv != nil {
            momentType = .brakingAdvantage
            adv = brakeAdv
            let mDiff = Int(brakeDiffM.rounded())
            title = "\(section.name) – Braking Advantage"
            shortDesc = "\(m.driver(adv!).last) brakes \(mDiff) m later into \(section.name)."
            primaryText = "\(mDiff) m later"
        } else if apexScore >= exitScore && apexDiff >= 3.0 {
            momentType = .apexSpeed
            adv = minA >= minB ? 0 : 1
            let kDiff = Int(apexDiff.rounded())
            title = "\(section.name) – Apex Speed"
            shortDesc = "\(m.driver(adv!).last) carries \(kDiff) km/h more minimum speed."
            primaryText = "+\(kDiff) km/h apex"
        } else if throttleScore >= exitScore && throttleAdv != nil {
            momentType = .throttleApplication
            adv = throttleAdv
            let mDiff = Int(throttleDiffM.rounded())
            title = "\(section.name) – Early Throttle"
            shortDesc = "\(m.driver(adv!).last) gets on throttle \(mDiff) m earlier."
            primaryText = "\(mDiff) m earlier"
        } else {
            momentType = .cornerExit
            adv = exitA >= exitB ? 0 : 1
            let kDiff = Int(exitDiff.rounded())
            title = "\(section.name) – Corner Exit"
            shortDesc = "\(m.driver(adv!).last) exits \(kDiff) km/h faster onto the straight."
            primaryText = "+\(kDiff) km/h exit"
        }

        var comparisons: [MomentMetricComparison] = []
        if let bA = brakeInitA, let bB = brakeInitB, brakeDiffM >= 2.0 {
            comparisons.append(MomentMetricComparison(
                label: "Braking Point",
                unit: "m",
                valueA: bA,
                valueB: bB,
                formattedA: "\(Int(bA.rounded())) m",
                formattedB: "\(Int(bB.rounded())) m",
                deltaText: "\(Int(brakeDiffM.rounded())) m",
                advantageDriverIndex: bA > bB ? 0 : 1
            ))
        }
        comparisons.append(MomentMetricComparison(
            label: "Entry Speed",
            unit: "km/h",
            valueA: entryA,
            valueB: entryB,
            formattedA: "\(Int(entryA.rounded())) km/h",
            formattedB: "\(Int(entryB.rounded())) km/h",
            deltaText: "\(Int(abs(entryA - entryB).rounded())) km/h",
            advantageDriverIndex: entryA >= entryB ? 0 : 1
        ))
        comparisons.append(MomentMetricComparison(
            label: "Apex Speed",
            unit: "km/h",
            valueA: minA,
            valueB: minB,
            formattedA: "\(Int(minA.rounded())) km/h",
            formattedB: "\(Int(minB.rounded())) km/h",
            deltaText: "\(Int(apexDiff.rounded())) km/h",
            advantageDriverIndex: minA >= minB ? 0 : 1
        ))
        comparisons.append(MomentMetricComparison(
            label: "Exit Speed",
            unit: "km/h",
            valueA: exitA,
            valueB: exitB,
            formattedA: "\(Int(exitA.rounded())) km/h",
            formattedB: "\(Int(exitB.rounded())) km/h",
            deltaText: "\(Int(exitDiff.rounded())) km/h",
            advantageDriverIndex: exitA >= exitB ? 0 : 1
        ))

        let explanation = AIExplanationService.generateExplanation(
            type: momentType,
            section: section,
            driverAName: m.driver(0).last,
            driverBName: m.driver(1).last,
            advantageDriverIndex: adv,
            comparisons: comparisons,
            timeDeltaSeconds: timeDelta
        )

        return KeyMoment(
            section: section,
            type: momentType,
            title: title,
            shortDescription: shortDesc,
            primaryMetricText: primaryText,
            advantageDriverIndex: adv,
            significanceScore: bestScore,
            comparisons: comparisons,
            samples: slice,
            timeDeltaSeconds: timeDelta,
            explanation: explanation
        )
    }

    private static func hasSignal(_ series: [Double]) -> Bool {
        series.contains { abs($0) > 0.01 }
    }
}
=======
import Foundation

enum TelemetryAnalysisEngine {
    static func analyze(matchup m: Matchup) -> [KeyMoment] {
        guard !m.isPlaceholder else { return [] }
        let speedA = m.series(.speed, 0)
        let speedB = m.series(.speed, 1)
        guard speedA.count >= 20, speedB.count >= 20 else { return [] }

        let sampleCount = min(max(speedA.count, speedB.count), 240)
        let lengthM = max(m.circuitLengthM, 1000)

        let brakeA = m.series(.brake, 0)
        let brakeB = m.series(.brake, 1)
        let hasBrake = hasSignal(brakeA) && hasSignal(brakeB)

        let throttleA = m.series(.throttle, 0)
        let throttleB = m.series(.throttle, 1)
        let hasThrottle = hasSignal(throttleA) && hasSignal(throttleB)

        let gearA = m.series(.gear, 0)
        let gearB = m.series(.gear, 1)
        let hasGear = hasSignal(gearA) && hasSignal(gearB)

        let rpmA = m.series(.rpm, 0)
        let rpmB = m.series(.rpm, 1)
        let hasRPM = hasSignal(rpmA) && hasSignal(rpmB)

        let aligned: [AlignedTelemetryPoint] = (0..<sampleCount).map { idx in
            let t = Double(idx) / Double(sampleCount - 1)
            return AlignedTelemetryPoint(
                t: t,
                distanceM: t * lengthM,
                speedA: flowValue(speedA, t),
                speedB: flowValue(speedB, t),
                brakeA: hasBrake ? flowValue(brakeA, t) : 0,
                brakeB: hasBrake ? flowValue(brakeB, t) : 0,
                throttleA: hasThrottle ? flowValue(throttleA, t) : 0,
                throttleB: hasThrottle ? flowValue(throttleB, t) : 0,
                gearA: hasGear ? flowValue(gearA, t).rounded() : 0,
                gearB: hasGear ? flowValue(gearB, t).rounded() : 0,
                rpmA: hasRPM ? flowValue(rpmA, t) : 0,
                rpmB: hasRPM ? flowValue(rpmB, t) : 0,
                timeA: m.time(0, t),
                timeB: m.time(1, t)
            )
        }

        let circuitPath = CircuitSectionAnalyzer.loadCircuitPath(svgFileName: m.circuitData.svgFileName)
        let sections = CircuitSectionAnalyzer.analyzeSections(
            samples: aligned,
            circuitLengthM: lengthM,
            circuitPath: circuitPath
        )

        var candidates: [KeyMoment] = []
        for section in sections {
            if let moment = evaluateSection(
                section,
                aligned: aligned,
                matchup: m,
                hasBrake: hasBrake,
                hasThrottle: hasThrottle
            ) {
                candidates.append(moment)
            }
        }

        return candidates.sorted { $0.significanceScore > $1.significanceScore }
    }

    // MARK: - Section Evaluation

    private static func evaluateSection(
        _ section: CircuitSection,
        aligned: [AlignedTelemetryPoint],
        matchup m: Matchup,
        hasBrake: Bool,
        hasThrottle: Bool
    ) -> KeyMoment? {
        let slice = aligned.filter { $0.t >= section.tStart && $0.t <= section.tEnd }
        guard slice.count >= 4 else { return nil }

        let first = slice.first!
        let last = slice.last!
        let dtA = last.timeA - first.timeA
        let dtB = last.timeB - first.timeB
        let timeDelta: Double? = (dtA > 0 && dtB > 0) ? (dtB - dtA) : nil

        if section.kind == .straight {
            let maxA = slice.map(\.speedA).max() ?? 0
            let maxB = slice.map(\.speedB).max() ?? 0
            let diff = abs(maxA - maxB)
            guard diff >= 2.5 else { return nil }

            let adv = maxA >= maxB ? 0 : 1
            let score = diff * 1.4 + abs(timeDelta ?? 0) * 40.0
            let comparisons = [
                MomentMetricComparison(
                    label: "Top Speed",
                    unit: "km/h",
                    valueA: maxA,
                    valueB: maxB,
                    formattedA: "\(Int(maxA.rounded())) km/h",
                    formattedB: "\(Int(maxB.rounded())) km/h",
                    deltaText: "\(Int(diff.rounded())) km/h",
                    advantageDriverIndex: adv
                )
            ]
            let title = "\(section.name) – Top Speed"
            let shortDesc = "\(m.driver(adv).last) reaches \(Int(diff.rounded())) km/h higher peak speed."
            let explanation = AIExplanationService.generateExplanation(
                type: .straightLineSpeed,
                section: section,
                driverAName: m.driver(0).last,
                driverBName: m.driver(1).last,
                advantageDriverIndex: adv,
                comparisons: comparisons,
                timeDeltaSeconds: timeDelta
            )

            return KeyMoment(
                section: section,
                type: .straightLineSpeed,
                title: title,
                shortDescription: shortDesc,
                primaryMetricText: "+\(Int(diff.rounded())) km/h",
                advantageDriverIndex: adv,
                significanceScore: score,
                comparisons: comparisons,
                samples: slice,
                timeDeltaSeconds: timeDelta,
                explanation: explanation
            )
        }

        // Corner analysis
        let entryA = first.speedA
        let entryB = first.speedB
        let minA = slice.map(\.speedA).min() ?? 0
        let minB = slice.map(\.speedB).min() ?? 0
        let exitA = last.speedA
        let exitB = last.speedB

        let apexDiff = abs(minA - minB)
        let exitDiff = abs(exitA - exitB)

        var brakeDiffM: Double = 0
        var brakeAdv: Int?
        var brakeInitA: Double?
        var brakeInitB: Double?
        if hasBrake {
            brakeInitA = slice.first(where: { $0.brakeA > 15 })?.distanceM
            brakeInitB = slice.first(where: { $0.brakeB > 15 })?.distanceM
            if let bA = brakeInitA, let bB = brakeInitB {
                brakeDiffM = abs(bA - bB)
                if brakeDiffM >= 4.0 {
                    brakeAdv = bA > bB ? 0 : 1 // Later braking = larger distanceM
                }
            }
        }

        var throttleDiffM: Double = 0
        var throttleAdv: Int?
        if hasThrottle, let apexIdx = slice.indices.min(by: { slice[$0].speedA + slice[$0].speedB < slice[$1].speedA + slice[$1].speedB }) {
            let postApex = Array(slice[apexIdx...])
            let tA = postApex.first(where: { $0.throttleA > 25 })?.distanceM
            let tB = postApex.first(where: { $0.throttleB > 25 })?.distanceM
            if let tA, let tB {
                throttleDiffM = abs(tA - tB)
                if throttleDiffM >= 4.0 {
                    throttleAdv = tA < tB ? 0 : 1 // Earlier throttle = smaller distanceM
                }
            }
        }

        // Score each candidate aspect and pick the dominant moment type for this corner
        let brakeScore = brakeDiffM * 0.9
        let apexScore = apexDiff * 1.8
        let exitScore = exitDiff * 1.5
        let throttleScore = throttleDiffM * 0.8
        let timeScore = abs(timeDelta ?? 0) * 45.0

        let bestScore = max(brakeScore, apexScore, exitScore, throttleScore) + timeScore * 0.5
        guard bestScore >= 6.0 else { return nil }

        let momentType: KeyMomentType
        let adv: Int?
        let title: String
        let shortDesc: String
        let primaryText: String

        if brakeScore >= apexScore && brakeScore >= exitScore && brakeAdv != nil {
            momentType = .brakingAdvantage
            adv = brakeAdv
            let mDiff = Int(brakeDiffM.rounded())
            title = "\(section.name) – Braking Advantage"
            shortDesc = "\(m.driver(adv!).last) brakes \(mDiff) m later into \(section.name)."
            primaryText = "\(mDiff) m later"
        } else if apexScore >= exitScore && apexDiff >= 3.0 {
            momentType = .apexSpeed
            adv = minA >= minB ? 0 : 1
            let kDiff = Int(apexDiff.rounded())
            title = "\(section.name) – Apex Speed"
            shortDesc = "\(m.driver(adv!).last) carries \(kDiff) km/h more minimum speed."
            primaryText = "+\(kDiff) km/h apex"
        } else if throttleScore >= exitScore && throttleAdv != nil {
            momentType = .throttleApplication
            adv = throttleAdv
            let mDiff = Int(throttleDiffM.rounded())
            title = "\(section.name) – Early Throttle"
            shortDesc = "\(m.driver(adv!).last) gets on throttle \(mDiff) m earlier."
            primaryText = "\(mDiff) m earlier"
        } else {
            momentType = .cornerExit
            adv = exitA >= exitB ? 0 : 1
            let kDiff = Int(exitDiff.rounded())
            title = "\(section.name) – Corner Exit"
            shortDesc = "\(m.driver(adv!).last) exits \(kDiff) km/h faster onto the straight."
            primaryText = "+\(kDiff) km/h exit"
        }

        var comparisons: [MomentMetricComparison] = []
        if let bA = brakeInitA, let bB = brakeInitB, brakeDiffM >= 2.0 {
            comparisons.append(MomentMetricComparison(
                label: "Braking Point",
                unit: "m",
                valueA: bA,
                valueB: bB,
                formattedA: "\(Int(bA.rounded())) m",
                formattedB: "\(Int(bB.rounded())) m",
                deltaText: "\(Int(brakeDiffM.rounded())) m",
                advantageDriverIndex: bA > bB ? 0 : 1
            ))
        }
        comparisons.append(MomentMetricComparison(
            label: "Entry Speed",
            unit: "km/h",
            valueA: entryA,
            valueB: entryB,
            formattedA: "\(Int(entryA.rounded())) km/h",
            formattedB: "\(Int(entryB.rounded())) km/h",
            deltaText: "\(Int(abs(entryA - entryB).rounded())) km/h",
            advantageDriverIndex: entryA >= entryB ? 0 : 1
        ))
        comparisons.append(MomentMetricComparison(
            label: "Apex Speed",
            unit: "km/h",
            valueA: minA,
            valueB: minB,
            formattedA: "\(Int(minA.rounded())) km/h",
            formattedB: "\(Int(minB.rounded())) km/h",
            deltaText: "\(Int(apexDiff.rounded())) km/h",
            advantageDriverIndex: minA >= minB ? 0 : 1
        ))
        comparisons.append(MomentMetricComparison(
            label: "Exit Speed",
            unit: "km/h",
            valueA: exitA,
            valueB: exitB,
            formattedA: "\(Int(exitA.rounded())) km/h",
            formattedB: "\(Int(exitB.rounded())) km/h",
            deltaText: "\(Int(exitDiff.rounded())) km/h",
            advantageDriverIndex: exitA >= exitB ? 0 : 1
        ))

        let explanation = AIExplanationService.generateExplanation(
            type: momentType,
            section: section,
            driverAName: m.driver(0).last,
            driverBName: m.driver(1).last,
            advantageDriverIndex: adv,
            comparisons: comparisons,
            timeDeltaSeconds: timeDelta
        )

        return KeyMoment(
            section: section,
            type: momentType,
            title: title,
            shortDescription: shortDesc,
            primaryMetricText: primaryText,
            advantageDriverIndex: adv,
            significanceScore: bestScore,
            comparisons: comparisons,
            samples: slice,
            timeDeltaSeconds: timeDelta,
            explanation: explanation
        )
    }

    private static func hasSignal(_ series: [Double]) -> Bool {
        series.contains { abs($0) > 0.01 }
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
