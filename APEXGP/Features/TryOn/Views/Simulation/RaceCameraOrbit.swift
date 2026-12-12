// Created by Ameya Palamwar
import Foundation

struct RaceCameraOrbit: Equatable {
    private(set) var yaw: Float = 0
    private(set) var lift: Float = 0
    private(set) var distanceScale: Float = 1

    var isDefault: Bool { self == Self() }

    mutating func drag(horizontal: Float, vertical: Float) {
        guard horizontal.isFinite, vertical.isFinite else { return }
        let fullTurn = 2 * Float.pi
        yaw = (yaw - horizontal * 0.016).truncatingRemainder(dividingBy: fullTurn)
        lift = min(8, max(-2.2, lift + vertical * 0.027))
    }

    mutating func zoom(by factor: Float) {
        guard factor.isFinite, factor > 0 else { return }
        distanceScale = min(1.48, max(0.72, distanceScale / factor))
    }

    // Do not lower the camera through the fence as it swings broadside or
    // climbs a hill. Preserve the precise default chase composition at reset.
    func placement(back: Float, height: Float, grade: Float) -> (radius: Float, height: Float, aimBlend: Float) {
        let radius = back * distanceScale
        let awayFromRear = 1 - cos(yaw)
        let gradeHeight = height - grade * radius * cos(yaw)
        let clearance: Float = lift < 0 ? 0.65 : (1.8 + min(1, awayFromRear) * 1.4)
        return (radius, max(clearance, gradeHeight + lift), min(1, awayFromRear * 1.7))
    }
}
