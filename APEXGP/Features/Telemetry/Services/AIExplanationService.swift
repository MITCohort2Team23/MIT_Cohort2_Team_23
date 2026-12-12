<<<<<<< HEAD
import Foundation

enum AIExplanationService {
    static func generateExplanation(
        type: KeyMomentType,
        section: CircuitSection,
        driverAName: String,
        driverBName: String,
        advantageDriverIndex: Int?,
        comparisons: [MomentMetricComparison],
        timeDeltaSeconds: Double?
    ) -> String {
        let advName = advantageDriverIndex == 0 ? driverAName : (advantageDriverIndex == 1 ? driverBName : nil)
        let otherName = advantageDriverIndex == 0 ? driverBName : (advantageDriverIndex == 1 ? driverAName : nil)

        var sentences: [String] = []

        switch type {
        case .brakingAdvantage:
            if let advName, let otherName, let brakeComp = comparisons.first(where: { $0.label.contains("Braking") }) {
                sentences.append("\(advName) braked \(brakeComp.deltaText) than \(otherName) entering \(section.name).")
            } else {
                sentences.append("Braking profiles diverged between \(driverAName) and \(driverBName) into \(section.name).")
            }
            if let apexComp = comparisons.first(where: { $0.label.contains("Apex") }) {
                let apexLeader = apexComp.advantageDriverIndex == 0 ? driverAName : (apexComp.advantageDriverIndex == 1 ? driverBName : "Neither driver")
                sentences.append("\(apexLeader) carried \(apexComp.deltaText) through the apex (\(apexComp.formattedA) vs \(apexComp.formattedB)).")
            }

        case .apexSpeed:
            if let advName, let otherName, let apexComp = comparisons.first(where: { $0.label.contains("Apex") || $0.label.contains("Minimum") }) {
                sentences.append("\(advName) carried \(apexComp.deltaText) more minimum speed through \(section.name) than \(otherName) (\(apexComp.formattedA) vs \(apexComp.formattedB)).")
            } else {
                sentences.append("Minimum corner speed differed through \(section.name).")
            }
            if let exitComp = comparisons.first(where: { $0.label.contains("Exit") }) {
                sentences.append("At corner exit, speeds were \(exitComp.formattedA) vs \(exitComp.formattedB).")
            }

        case .cornerExit:
            if let advName, let otherName, let exitComp = comparisons.first(where: { $0.label.contains("Exit") }) {
                sentences.append("\(advName) exited \(section.name) \(exitComp.deltaText) faster than \(otherName) (\(exitComp.formattedA) vs \(exitComp.formattedB)).")
            }
            if let throttleComp = comparisons.first(where: { $0.label.contains("Throttle") }) {
                sentences.append("Throttle application differed by \(throttleComp.deltaText), shaping acceleration out of the corner.")
            }

        case .throttleApplication:
            if let advName, let otherName, let throttleComp = comparisons.first(where: { $0.label.contains("Throttle") }) {
                sentences.append("\(advName) applied throttle \(throttleComp.deltaText) compared to \(otherName) exiting \(section.name).")
            }
            if let exitComp = comparisons.first(where: { $0.label.contains("Exit") }) {
                sentences.append("This corresponded to an exit speed of \(exitComp.formattedA) vs \(exitComp.formattedB).")
            }

        case .straightLineSpeed:
            if let advName, let otherName, let topComp = comparisons.first(where: { $0.label.contains("Top") || $0.label.contains("Max") }) {
                sentences.append("\(advName) reached \(topComp.deltaText) higher peak speed along \(section.name) than \(otherName) (\(topComp.formattedA) vs \(topComp.formattedB)).")
            }

        case .timeGainLoss:
            if let advName, let otherName {
                sentences.append("\(advName) was measurably faster through \(section.name) than \(otherName).")
            }
        }

        if let dt = timeDeltaSeconds, abs(dt) >= 0.01 {
            let faster = dt > 0 ? driverAName : driverBName
            sentences.append(String(format: "Across this section, %@ gained %.3f s.", faster, abs(dt)))
        }

        return sentences.joined(separator: " ")
    }
}
=======
import Foundation

enum AIExplanationService {
    static func generateExplanation(
        type: KeyMomentType,
        section: CircuitSection,
        driverAName: String,
        driverBName: String,
        advantageDriverIndex: Int?,
        comparisons: [MomentMetricComparison],
        timeDeltaSeconds: Double?
    ) -> String {
        let advName = advantageDriverIndex == 0 ? driverAName : (advantageDriverIndex == 1 ? driverBName : nil)
        let otherName = advantageDriverIndex == 0 ? driverBName : (advantageDriverIndex == 1 ? driverAName : nil)

        var sentences: [String] = []

        switch type {
        case .brakingAdvantage:
            if let advName, let otherName, let brakeComp = comparisons.first(where: { $0.label.contains("Braking") }) {
                sentences.append("\(advName) braked \(brakeComp.deltaText) than \(otherName) entering \(section.name).")
            } else {
                sentences.append("Braking profiles diverged between \(driverAName) and \(driverBName) into \(section.name).")
            }
            if let apexComp = comparisons.first(where: { $0.label.contains("Apex") }) {
                let apexLeader = apexComp.advantageDriverIndex == 0 ? driverAName : (apexComp.advantageDriverIndex == 1 ? driverBName : "Neither driver")
                sentences.append("\(apexLeader) carried \(apexComp.deltaText) through the apex (\(apexComp.formattedA) vs \(apexComp.formattedB)).")
            }

        case .apexSpeed:
            if let advName, let otherName, let apexComp = comparisons.first(where: { $0.label.contains("Apex") || $0.label.contains("Minimum") }) {
                sentences.append("\(advName) carried \(apexComp.deltaText) more minimum speed through \(section.name) than \(otherName) (\(apexComp.formattedA) vs \(apexComp.formattedB)).")
            } else {
                sentences.append("Minimum corner speed differed through \(section.name).")
            }
            if let exitComp = comparisons.first(where: { $0.label.contains("Exit") }) {
                sentences.append("At corner exit, speeds were \(exitComp.formattedA) vs \(exitComp.formattedB).")
            }

        case .cornerExit:
            if let advName, let otherName, let exitComp = comparisons.first(where: { $0.label.contains("Exit") }) {
                sentences.append("\(advName) exited \(section.name) \(exitComp.deltaText) faster than \(otherName) (\(exitComp.formattedA) vs \(exitComp.formattedB)).")
            }
            if let throttleComp = comparisons.first(where: { $0.label.contains("Throttle") }) {
                sentences.append("Throttle application differed by \(throttleComp.deltaText), shaping acceleration out of the corner.")
            }

        case .throttleApplication:
            if let advName, let otherName, let throttleComp = comparisons.first(where: { $0.label.contains("Throttle") }) {
                sentences.append("\(advName) applied throttle \(throttleComp.deltaText) compared to \(otherName) exiting \(section.name).")
            }
            if let exitComp = comparisons.first(where: { $0.label.contains("Exit") }) {
                sentences.append("This corresponded to an exit speed of \(exitComp.formattedA) vs \(exitComp.formattedB).")
            }

        case .straightLineSpeed:
            if let advName, let otherName, let topComp = comparisons.first(where: { $0.label.contains("Top") || $0.label.contains("Max") }) {
                sentences.append("\(advName) reached \(topComp.deltaText) higher peak speed along \(section.name) than \(otherName) (\(topComp.formattedA) vs \(topComp.formattedB)).")
            }

        case .timeGainLoss:
            if let advName, let otherName {
                sentences.append("\(advName) was measurably faster through \(section.name) than \(otherName).")
            }
        }

        if let dt = timeDeltaSeconds, abs(dt) >= 0.01 {
            let faster = dt > 0 ? driverAName : driverBName
            sentences.append(String(format: "Across this section, %@ gained %.3f s.", faster, abs(dt)))
        }

        return sentences.joined(separator: " ")
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
