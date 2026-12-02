//
//  TrackClearance.swift
//  f1
//
//  Spatial clearance validator ensuring no grandstand, garage, building,
//  light tower, tree, rock, or landmark ever intersects the track, runoff,
//  pit lane, or pit entry/exit corridors.
//

import Foundation
import simd

struct TrackClearance {
    private struct ExclusionPoint {
        let xz: SIMD2<Float>
        let radius: Float
    }

    private let trackPoints: [SIMD2<Float>]
    private let pitPoints: [ExclusionPoint]
    private let baseTrackRadius: Float

    init(spline: TrackSpline) {
        let halfW = spline.trackWidth * 0.5
        self.baseTrackRadius = halfW

        // Subsample every 2nd point (210 points) for fast, accurate XZ distance checks.
        var tPts: [SIMD2<Float>] = []
        tPts.reserveCapacity(spline.samples.count / 2 + 1)
        for i in stride(from: 0, to: spline.samples.count, by: 2) {
            let p = spline.samples[i].position
            tPts.append(SIMD2<Float>(p.x, p.z))
        }
        self.trackPoints = tPts

        // Build pit lane + pit entry/exit + garage corridor exclusion points.
        var pPts: [ExclusionPoint] = []
        let count = spline.samples.count
        for i in stride(from: 0, to: count, by: 2) {
            let s = spline.samples[i]
            let inPitWindow = s.s >= 0.84 || s.s <= 0.14
            guard inPitWindow else { continue }

            let blend: Float
            if s.s >= 0.84 && s.s < 0.88 {
                blend = (s.s - 0.84) / 0.04
            } else if s.s > 0.10 && s.s <= 0.14 {
                blend = 1.0 - (s.s - 0.10) / 0.04
            } else {
                blend = 1.0
            }

            let pitCenter = s.position + s.right * (spline.pitOffset * blend)
            pPts.append(ExclusionPoint(xz: SIMD2<Float>(pitCenter.x, pitCenter.z), radius: 3.4))
        }
        self.pitPoints = pPts
    }

    /// Checks whether a circle at `center` (XZ) with `radius` is clear of the track and pit lane
    /// by at least `extraMargin` beyond the track half-width.
    func isCircleClear(_ center: SIMD3<Float>, radius: Float, extraMargin: Float = 2.2) -> Bool {
        let pt = SIMD2<Float>(center.x, center.z)
        let minTrackDist = baseTrackRadius + extraMargin + radius
        let minTrackSq = minTrackDist * minTrackDist

        for tp in trackPoints {
            let d = tp - pt
            if simd_length_squared(d) < minTrackSq {
                return false
            }
        }

        for pp in pitPoints {
            let r = pp.radius + radius + max(0, extraMargin - 1.0)
            if simd_length_squared(pp.xz - pt) < r * r {
                return false
            }
        }

        return true
    }

    /// Checks whether an oriented rectangle in XZ (center, halfSize = (halfWidth, halfDepth), yaw)
    /// is completely clear of the track and pit lane.
    /// Samples corners, edge midpoints, and center so long structures cannot straddle the track.
    func isOrientedBoxClear(
        center: SIMD3<Float>,
        halfWidth: Float,
        halfDepth: Float,
        yaw: Float,
        extraMargin: Float = 2.4
    ) -> Bool {
        let cosY = cos(yaw)
        let sinY = sin(yaw)

        func worldXZ(_ lx: Float, _ lz: Float) -> SIMD2<Float> {
            let wx = center.x + lx * cosY + lz * sinY
            let wz = center.z - lx * sinY + lz * cosY
            return SIMD2<Float>(wx, wz)
        }

        // Sample a grid across the footprint so even huge buildings/grandstands can't straddle a narrow track.
        let nx = max(2, Int(ceil(halfWidth / 3.5)) + 1)
        let nz = max(2, Int(ceil(halfDepth / 3.5)) + 1)

        let minTrackDist = baseTrackRadius + extraMargin
        let minTrackSq = minTrackDist * minTrackDist

        for ix in 0..<nx {
            let fx = nx == 1 ? 0 : (Float(ix) / Float(nx - 1)) * 2.0 - 1.0
            let lx = fx * halfWidth
            for iz in 0..<nz {
                let fz = nz == 1 ? 0 : (Float(iz) / Float(nz - 1)) * 2.0 - 1.0
                let lz = fz * halfDepth
                let pt = worldXZ(lx, lz)

                for tp in trackPoints {
                    if simd_length_squared(tp - pt) < minTrackSq {
                        return false
                    }
                }
                for pp in pitPoints {
                    let r = pp.radius + max(0.5, extraMargin - 0.8)
                    if simd_length_squared(pp.xz - pt) < r * r {
                        return false
                    }
                }
            }
        }
        return true
    }

    /// Returns true if normalized arc-length `s` is within the pit lane or pit entry/exit zone.
    static func isPitZone(_ s: Float) -> Bool {
        s >= 0.84 || s <= 0.14
    }
}
