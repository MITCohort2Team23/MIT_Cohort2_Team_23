import Foundation

struct AIExplanationService {
    func explanation(for moment: KeyMoment, comparison: TelemetryComparison) -> String {
        let driverA = comparison.driverA.driverName
        let driverB = comparison.driverB.driverName
        let location = moment.sectionName

        switch moment.kind {
        case .speedAdvantage:
            guard let speedA = moment.driverAValue, let speedB = moment.driverBValue else {
                return "A speed difference was detected between \(Int(moment.distanceStartM.rounded())) m and \(Int(moment.distanceEndM.rounded())) m."
            }
            let leader = moment.advantageDriverCode == moment.driverACode ? driverA : driverB
            return "\(leader) had the higher speed at \(location): \(Int(speedA.rounded())) km/h versus \(Int(speedB.rounded())) km/h at the largest measured gap. A speed advantage alone does not establish a lap-time gain."
        case .brakingPoint:
            guard let distanceA = moment.driverAValue, let distanceB = moment.driverBValue else {
                return "Brake-channel data identified different braking points at \(location)."
            }
            let earlier = distanceA < distanceB ? driverA : driverB
            return "\(driverA) began braking at \(Int(distanceA.rounded())) m and \(driverB) at \(Int(distanceB.rounded())) m. \(earlier) braked earlier by \(Int((moment.difference ?? 0).rounded())) m; this is a timing comparison, not a performance verdict."
        case .minimumCornerSpeed:
            guard let speedA = moment.driverAValue, let speedB = moment.driverBValue else {
                return "The minimum measured speed differed at \(location)."
            }
            let faster = moment.advantageDriverCode == moment.driverACode ? driverA : driverB
            return "\(faster) recorded the higher minimum speed at \(location): \(Int(max(speedA, speedB).rounded())) km/h versus \(Int(min(speedA, speedB).rounded())) km/h. The values come from the samples in the detected corner window."
        case .cornerExit:
            guard let gainA = moment.driverAValue, let gainB = moment.driverBValue else {
                return "Acceleration differed over the measured exit segment at \(location)."
            }
            let faster = moment.advantageDriverCode == moment.driverACode ? driverA : driverB
            return "From \(Int(moment.distanceStartM.rounded())) m to \(Int(moment.distanceEndM.rounded())) m after \(location), speed changed by \(Int(gainA.rounded())) km/h for \(driverA) and \(Int(gainB.rounded())) km/h for \(driverB). \(faster) had the greater speed change over this measured segment."
        case .accelerationAdvantage:
            guard let gainA = moment.driverAValue, let gainB = moment.driverBValue else {
                return "Acceleration differed over the measured straight section."
            }
            let faster = moment.advantageDriverCode == moment.driverACode ? driverA : driverB
            return "Across \(Int(moment.distanceStartM.rounded()))–\(Int(moment.distanceEndM.rounded())) m, speed changed by \(Int(gainA.rounded())) km/h for \(driverA) and \(Int(gainB.rounded())) km/h for \(driverB). \(faster) had the greater speed change over this section."
        case .topSpeed:
            guard let speedA = moment.driverAValue, let speedB = moment.driverBValue else {
                return "The lap's measured maximum speeds differed."
            }
            let faster = moment.advantageDriverCode == moment.driverACode ? driverA : driverB
            return "\(faster) reached \(Int(max(speedA, speedB).rounded())) km/h, compared with \(Int(min(speedA, speedB).rounded())) km/h. This is a maximum-speed comparison and does not by itself indicate a time gain."
        case .lapTimeChange:
            guard let start = moment.timeDeltaStartS, let end = moment.timeDeltaEndS else {
                return "Cumulative elapsed times differed over this section."
            }
            let gained = end < start ? driverA : driverB
            return "The \(driverA)-minus-\(driverB) elapsed-time difference changed from \(Self.signedSeconds(start)) s to \(Self.signedSeconds(end)) s over this section. \(gained) gained time relative to the other driver here."
        }
    }

    private static func signedSeconds(_ value: Double) -> String {
        String(format: "%+.3f", value)
    }
}
