import Foundation

/// Resample the 20 Hz store on the renderer clock, including the lap wrap.
/// Work in track fractions so the interpolated car still follows corners.
struct RaceMotion {
    private var lastTime: Double?
    private var lastTarget: Float = 0
    private var previousRaw: Float?
    private var origin: Float = 0
    private var elapsed: Float = 0
    private var duration: Float = 0.05
    private var velocity: Float = 0
    private var position: Float = 0
    private var wasPaused = false

    static let cockpit = SIMD3<Float>(0, 1.11, 0.36)
    static let sightLine = SIMD3<Float>(0, 0.54, 16)

    static func wrapped(_ value: Float) -> Float { value - floor(value) }

    static func delta(_ a: Float, _ b: Float) -> Float {
        let d = b - a
        return d - d.rounded()
    }

    mutating func sample(target: Float, time: Double, dt: Float, paused: Bool, rawProgress: Float? = nil) -> Float {
        let step = max(0, min(dt, 0.1))
        if lastTime == nil || time < (lastTime ?? time) || abs(Self.delta(lastTarget, target)) > 0.18 {
            origin = Self.wrapped(target)
            position = origin
            lastTarget = target
            previousRaw = rawProgress
            lastTime = time
            velocity = 0
            elapsed = 0
            duration = 0.05
            wasPaused = paused
            return position
        }
        if paused {
            wasPaused = true
            return position
        }
        if wasPaused {
            elapsed = 0
            wasPaused = false
            velocity = 0
        }
        if time != lastTime {
            // Estimate cadence from render time, independent of the selected simulation rate.
            let interval = min(0.10, max(0.035, elapsed))
            duration += (interval - duration) * 0.2
            origin = position
            var advance = Self.delta(origin, target)
            if let rawProgress, let previousRaw {
                // Resolve grid spacing gradually. Rank swaps must never teleport
                // a vehicle backwards or launch it forward by an entire car length.
                let travel = max(0, Self.delta(previousRaw, rawProgress))
                advance = max(0, min(advance, travel * 1.5 + 0.00018))
            }
            previousRaw = rawProgress
            velocity = advance / duration
            lastTime = time
            lastTarget = target
            elapsed = 0
        }
        elapsed += step
        // Do not extrapolate through the pit box or past a late snapshot.
        position = Self.wrapped(origin + velocity * min(elapsed, duration))
        return position
    }
}
