//
//  EnvironmentPropsLibrary.swift
//  f1
//
//  Reusable, clearance-validated 3D environment builders for water bodies,
//  harbours, yachts, tunnels, landmarks, and regional architecture.
//  All geometry is accumulated into merged meshes to keep draw calls low.
//

import Foundation
import RealityKit
import UIKit
import simd

@MainActor
enum EnvironmentPropsLibrary {

    // MARK: - Harbour & Marina (Monaco, Yas Marina, Miami, Singapore)

    /// Finds the best exterior direction around the circuit for a harbour/bay
    /// by testing candidate angles and picking the one with maximum clear water area.
    static func bestWaterDirection(
        spline: TrackSpline,
        clearance: TrackClearance,
        preferredFraction: Float = 0.88
    ) -> (origin: SIMD3<Float>, outward: SIMD3<Float>, tangent: SIMD3<Float>) {
        let s = spline.sample(at: preferredFraction)
        // Test both +right and -right at preferredFraction and pick whichever has more open space.
        let probeDist: Float = 38.0
        let posPlus = s.position + s.right * probeDist
        let posMinus = s.position - s.right * probeDist
        let plusClear = clearance.isCircleClear(posPlus, radius: 18, extraMargin: 6)
        let minusClear = clearance.isCircleClear(posMinus, radius: 18, extraMargin: 6)

        if plusClear || !minusClear {
            return (s.position, s.right, s.tangent)
        } else {
            return (s.position, -s.right, -s.tangent)
        }
    }

    /// Builds a realistic multi-depth harbour basin with stone quay wall, promenade,
    /// wooden/concrete marina pontoons, and moored superyachts.
    static func addHarbourSystem(
        to root: Entity,
        detailRoot: Entity,
        spline: TrackSpline,
        clearance: TrackClearance,
        anchorFraction: Float,
        deepColor: UIColor,
        shallowColor: UIColor,
        isNight: Bool,
        yachtCount: Int,
        seed: UInt64
    ) {
        let halfW = spline.trackWidth * 0.5
        let s = spline.sample(at: anchorFraction)
        // Place harbour on the exterior side of the circuit, well clear of pit garages.
        var outward = s.right
        let testFar = s.position + outward * 48.0
        if !clearance.isCircleClear(testFar, radius: 16, extraMargin: 6) {
            outward = -s.right
        }
        let tangent = simd_normalize(SIMD3<Float>(s.tangent.x, 0, s.tangent.z))
        let yaw = atan2(tangent.x, tangent.z)

        // Offset past pit garages if on pit side, otherwise past barriers.
        let quayDist: Float = TrackClearance.isPitZone(anchorFraction) && simd_dot(outward, s.right) > 0
            ? (spline.pitOffset + 12.0)
            : (halfW + 9.5)

        let quayCenter = s.position + outward * quayDist
        let basinWidth: Float = 135.0
        let basinDepth: Float = 95.0

        var deepWater = MeshAccumulator()
        var shallowWater = MeshAccumulator()
        var quay = MeshAccumulator()
        var pontoons = MeshAccumulator()
        var yachtHulls = MeshAccumulator()
        var yachtDecks = MeshAccumulator()
        var yachtGlass = MeshAccumulator()

        // Quay wall & stone promenade along the shoreline (placed in safe chunks).
        let quaySegments = 9
        let segLen = basinWidth / Float(quaySegments)
        for i in 0..<quaySegments {
            let along = (Float(i) - Float(quaySegments - 1) * 0.5) * segLen
            let segCenter = quayCenter + tangent * along
            guard clearance.isOrientedBoxClear(
                center: segCenter,
                halfWidth: 2.6,
                halfDepth: segLen * 0.48,
                yaw: yaw,
                extraMargin: 1.5
            ) else { continue }

            quay.addBox(
                center: segCenter + SIMD3<Float>(0, 0.22, 0),
                size: SIMD3<Float>(4.4, 0.55, segLen + 0.1),
                yaw: yaw
            )
            // Bollards along the quay edge.
            quay.addCylinderY(
                center: segCenter + outward * 1.9 + SIMD3<Float>(0, 0.62, 0),
                radius: 0.14,
                height: 0.45,
                sides: 8
            )
        }

        // Subdivided water tiles so water never clips the track or pit lane.
        let cols = 10
        let rows = 7
        let tileW = basinWidth / Float(cols)
        let tileD = basinDepth / Float(rows)
        for r in 0..<rows {
            for c in 0..<cols {
                let along = (Float(c) - Float(cols - 1) * 0.5) * tileW
                let outDist = 4.2 + (Float(r) + 0.5) * tileD
                let tileCenter = quayCenter + tangent * along + outward * outDist
                guard clearance.isOrientedBoxClear(
                    center: tileCenter,
                    halfWidth: tileD * 0.48,
                    halfDepth: tileW * 0.48,
                    yaw: yaw,
                    extraMargin: 1.8
                ) else { continue }

                let p = tileCenter
                let hw = tileD * 0.51
                let hd = tileW * 0.51
                let a = p - outward * hw - tangent * hd
                let b = p - outward * hw + tangent * hd
                let cPt = p + outward * hw + tangent * hd
                let dPt = p + outward * hw - tangent * hd
                let y: Float = r <= 1 ? -0.042 : -0.056
                let uvScale: Float = 0.08
                let uvA = SIMD2<Float>(a.x * uvScale, a.z * uvScale)
                let uvB = SIMD2<Float>(b.x * uvScale, b.z * uvScale)
                let uvC = SIMD2<Float>(cPt.x * uvScale, cPt.z * uvScale)
                let uvD = SIMD2<Float>(dPt.x * uvScale, dPt.z * uvScale)

                if r <= 1 {
                    shallowWater.addQuad(
                        a + SIMD3<Float>(0, y, 0),
                        b + SIMD3<Float>(0, y, 0),
                        cPt + SIMD3<Float>(0, y, 0),
                        dPt + SIMD3<Float>(0, y, 0),
                        normal: SIMD3<Float>(0, 1, 0),
                        uvA: uvA, uvB: uvB, uvC: uvC, uvD: uvD
                    )
                } else {
                    deepWater.addQuad(
                        a + SIMD3<Float>(0, y, 0),
                        b + SIMD3<Float>(0, y, 0),
                        cPt + SIMD3<Float>(0, y, 0),
                        dPt + SIMD3<Float>(0, y, 0),
                        normal: SIMD3<Float>(0, 1, 0),
                        uvA: uvA, uvB: uvB, uvC: uvC, uvD: uvD
                    )
                }
            }
        }

        // Marina pontoons extending into the shallow/mid harbour.
        let pierCount = 4
        for pIdx in 0..<pierCount {
            let along = (Float(pIdx) - Float(pierCount - 1) * 0.5) * 26.0
            let pierLen: Float = 24.0
            let pierCenter = quayCenter + tangent * along + outward * (4.0 + pierLen * 0.5)
            guard clearance.isOrientedBoxClear(
                center: pierCenter,
                halfWidth: pierLen * 0.5,
                halfDepth: 1.4,
                yaw: yaw,
                extraMargin: 2.0
            ) else { continue }
            pontoons.addBox(
                center: pierCenter + SIMD3<Float>(0, 0.14, 0),
                size: SIMD3<Float>(pierLen, 0.18, 1.8),
                yaw: yaw
            )
        }

        // Moored yachts and anchored superyachts.
        var rng = PropRandom(seed: seed)
        var placedYachts = 0
        var attempts = 0
        while placedYachts < yachtCount && attempts < yachtCount * 10 {
            attempts += 1
            let along = (rng.unit() - 0.5) * (basinWidth * 0.82)
            let outDist = 11.0 + rng.unit() * (basinDepth * 0.72)
            let pos = quayCenter + tangent * along + outward * outDist
            let scale = 0.85 + rng.unit() * 0.75
            let yachtYaw = yaw + (rng.unit() > 0.5 ? 0 : .pi * 0.5) + (rng.unit() - 0.5) * 0.25

            guard clearance.isCircleClear(pos, radius: 6.5 * scale, extraMargin: 3.0) else { continue }
            addYacht(
                at: pos,
                yaw: yachtYaw,
                scale: scale,
                hull: &yachtHulls,
                deck: &yachtDecks,
                glass: &yachtGlass
            )
            placedYachts += 1
        }

        if let e = deepWater.makeEntity(named: "HarbourDeepWater", material: TrackSurfaceLibrary.water(tint: deepColor, isNight: isNight)) {
            root.addChild(e)
        }
        if let e = shallowWater.makeEntity(named: "HarbourShallowWater", material: TrackSurfaceLibrary.water(tint: shallowColor, isNight: isNight)) {
            root.addChild(e)
        }
        if let e = quay.makeEntity(named: "HarbourQuay", material: TrackSurfaceLibrary.concrete(tint: UIColor(red: 0.78, green: 0.75, blue: 0.70, alpha: 1))) {
            root.addChild(e)
        }
        if let e = pontoons.makeEntity(named: "MarinaPontoons", material: TrackSurfaceLibrary.yachtDeck()) {
            detailRoot.addChild(e)
        }
        if let e = yachtHulls.makeEntity(named: "YachtHulls", material: TrackSurfaceLibrary.yachtHull()) {
            root.addChild(e)
        }
        if let e = yachtDecks.makeEntity(named: "YachtDecks", material: TrackSurfaceLibrary.yachtDeck()) {
            detailRoot.addChild(e)
        }
        if let e = yachtGlass.makeEntity(named: "YachtGlass", material: TrackSurfaceLibrary.tintedGlass(emissive: isNight)) {
            detailRoot.addChild(e)
        }
    }

    static func addYacht(
        at position: SIMD3<Float>,
        yaw: Float,
        scale: Float,
        hull: inout MeshAccumulator,
        deck: inout MeshAccumulator,
        glass: inout MeshAccumulator
    ) {
        let orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
        func local(_ x: Float, _ y: Float, _ z: Float) -> SIMD3<Float> {
            position + orientation.act(SIMD3<Float>(x * scale, y * scale, z * scale))
        }

        // Tapered white hull (stern -> bow).
        hull.addBox(center: local(0, 0.55, -0.4), size: SIMD3<Float>(2.8 * scale, 1.15 * scale, 7.6 * scale), orientation: orientation)
        hull.addBox(center: local(0, 0.58, 4.2), size: SIMD3<Float>(1.6 * scale, 1.05 * scale, 2.4 * scale), orientation: orientation)
        hull.addBox(center: local(0, 0.62, 5.7), size: SIMD3<Float>(0.65 * scale, 0.90 * scale, 1.2 * scale), orientation: orientation)

        // Teak aft & fore deck.
        deck.addBox(center: local(0, 1.15, -0.3), size: SIMD3<Float>(2.5 * scale, 0.08 * scale, 7.2 * scale), orientation: orientation)

        // Superstructure cabin + flybridge.
        hull.addBox(center: local(0, 1.68, -0.6), size: SIMD3<Float>(2.15 * scale, 0.95 * scale, 4.5 * scale), orientation: orientation)
        hull.addBox(center: local(0, 2.42, -1.0), size: SIMD3<Float>(1.65 * scale, 0.58 * scale, 2.8 * scale), orientation: orientation)
        // Radar arch.
        hull.addBox(center: local(0, 2.95, -1.5), size: SIMD3<Float>(1.5 * scale, 0.14 * scale, 0.35 * scale), orientation: orientation)

        // Tinted wrap-around bridge windows.
        glass.addBox(center: local(0, 1.72, 1.55), size: SIMD3<Float>(2.02 * scale, 0.42 * scale, 0.38 * scale), orientation: orientation)
        glass.addBox(center: local(0, 2.42, 0.32), size: SIMD3<Float>(1.52 * scale, 0.32 * scale, 0.30 * scale), orientation: orientation)
    }

    // MARK: - Lake / River Water Body (Albert Park, Montreal, Austin, etc.)

    static func addLakeOrWaterPocket(
        to root: Entity,
        spline: TrackSpline,
        clearance: TrackClearance,
        center: SIMD3<Float>,
        radiusX: Float,
        radiusZ: Float,
        deepColor: UIColor,
        shallowColor: UIColor,
        isNight: Bool
    ) {
        var water = MeshAccumulator()
        var shore = MeshAccumulator()
        let cols = 8
        let rows = 8
        let dx = (radiusX * 2) / Float(cols)
        let dz = (radiusZ * 2) / Float(rows)

        for r in 0..<rows {
            for c in 0..<cols {
                let lx = (Float(c) + 0.5 - Float(cols) * 0.5) * dx
                let lz = (Float(r) + 0.5 - Float(rows) * 0.5) * dz
                let normDist = sqrt((lx / radiusX) * (lx / radiusX) + (lz / radiusZ) * (lz / radiusZ))
                guard normDist <= 1.0 else { continue }

                let p = center + SIMD3<Float>(lx, -0.048, lz)
                guard clearance.isOrientedBoxClear(
                    center: p,
                    halfWidth: dx * 0.5,
                    halfDepth: dz * 0.5,
                    yaw: 0,
                    extraMargin: 2.2
                ) else { continue }

                let hx = dx * 0.52
                let hz = dz * 0.52
                let a = p + SIMD3<Float>(-hx, 0, -hz)
                let b = p + SIMD3<Float>(-hx, 0,  hz)
                let cPt = p + SIMD3<Float>( hx, 0,  hz)
                let dPt = p + SIMD3<Float>( hx, 0, -hz)
                water.addQuad(
                    a, b, cPt, dPt,
                    normal: SIMD3<Float>(0, 1, 0),
                    uvA: SIMD2<Float>(a.x * 0.06, a.z * 0.06),
                    uvB: SIMD2<Float>(b.x * 0.06, b.z * 0.06),
                    uvC: SIMD2<Float>(cPt.x * 0.06, cPt.z * 0.06),
                    uvD: SIMD2<Float>(dPt.x * 0.06, dPt.z * 0.06)
                )

                if normDist > 0.80 {
                    shore.addBox(center: p + SIMD3<Float>(0, -0.02, 0), size: SIMD3<Float>(dx * 0.9, 0.06, dz * 0.9))
                }
            }
        }

        if let e = water.makeEntity(named: "LakeWater", material: TrackSurfaceLibrary.water(tint: deepColor, isNight: isNight)) {
            root.addChild(e)
        }
        if let e = shore.makeEntity(named: "LakeShore", material: TrackSurfaceLibrary.concrete(tint: shallowColor)) {
            root.addChild(e)
        }
    }

    // MARK: - Tunnel Builder (Monaco Tunnel, Yas Marina)

    static func addTunnel(
        to root: Entity,
        detailRoot: Entity,
        spline: TrackSpline,
        startFraction: Float,
        endFraction: Float,
        halfW: Float
    ) {
        let count = spline.samples.count
        let startIdx = Int(startFraction * Float(count)) % count
        let endIdx = Int(endFraction * Float(count)) % count
        guard endIdx > startIdx + 2 else { return }

        var walls = MeshAccumulator()
        var roof = MeshAccumulator()
        var strips = MeshAccumulator()

        let innerHalfSpan = halfW + 1.95
        let wallHeight: Float = 4.6

        for idx in stride(from: startIdx, to: endIdx, by: 2) {
            let s = spline.samples[idx]
            let next = spline.samples[(idx + 2) % count]
            let segLen = simd_distance(s.position, next.position) + 0.18
            let yaw = atan2(s.tangent.x, s.tangent.z)

            for side in [-1.0 as Float, 1.0 as Float] {
                let wallCenter = s.position + s.right * (side * innerHalfSpan) + SIMD3<Float>(0, wallHeight * 0.5, 0)
                walls.addBox(center: wallCenter, size: SIMD3<Float>(0.55, wallHeight, segLen), yaw: yaw)
            }
            // Concrete ceiling slab with ample clearance above cars.
            roof.addBox(
                center: s.position + SIMD3<Float>(0, wallHeight + 0.35, 0),
                size: SIMD3<Float>(innerHalfSpan * 2.0 + 0.8, 0.70, segLen),
                yaw: yaw
            )
            // Warm ceiling light strip.
            if idx % 4 == 0 {
                strips.addBox(
                    center: s.position + SIMD3<Float>(0, wallHeight - 0.06, 0),
                    size: SIMD3<Float>(1.6, 0.10, segLen * 0.65),
                    yaw: yaw
                )
            }
        }

        if let e = walls.makeEntity(named: "TunnelWalls", material: TrackSurfaceLibrary.concrete(tint: UIColor(white: 0.44, alpha: 1))) {
            root.addChild(e)
        }
        if let e = roof.makeEntity(named: "TunnelRoof", material: TrackSurfaceLibrary.concrete(tint: UIColor(white: 0.52, alpha: 1))) {
            root.addChild(e)
        }
        if let e = strips.makeEntity(named: "TunnelLights", material: TrackSurfaceLibrary.lampEmissive(tint: UIColor(red: 1.0, green: 0.88, blue: 0.68, alpha: 1))) {
            detailRoot.addChild(e)
        }
    }

    // MARK: - Architectural & Landmark Primitives

    static func addFerrisWheel(
        to root: Entity,
        center: SIMD3<Float>,
        radius: Float,
        yaw: Float,
        accent: UIColor
    ) {
        var steel = MeshAccumulator()
        var rim = MeshAccumulator()
        let orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
        let hub = center + SIMD3<Float>(0, radius + 3.0, 0)

        // A-frame support legs.
        for side in [-1.0 as Float, 1.0 as Float] {
            let legStart = center + orientation.act(SIMD3<Float>(side * 2.6, 0, -4.5))
            let legMid = (legStart + hub) * 0.5
            let len = simd_distance(legStart, hub)
            let dir = simd_normalize(hub - legStart)
            let pitch = -asin(dir.y)
            steel.addBox(
                center: legMid,
                size: SIMD3<Float>(0.45, 0.45, len),
                orientation: orientation * simd_quatf(angle: pitch, axis: SIMD3<Float>(1, 0, 0))
            )
        }

        let segments = 16
        for i in 0..<segments {
            let a0 = Float(i) / Float(segments) * .pi * 2
            let a1 = Float(i + 1) / Float(segments) * .pi * 2
            let p0 = hub + orientation.act(SIMD3<Float>(0, sin(a0) * radius, cos(a0) * radius))
            let p1 = hub + orientation.act(SIMD3<Float>(0, sin(a1) * radius, cos(a1) * radius))
            let mid = (p0 + p1) * 0.5
            let segLen = simd_distance(p0, p1) + 0.1
            let angle = atan2(p1.y - p0.y, length(SIMD2<Float>(p1.x - p0.x, p1.z - p0.z)))
            rim.addBox(
                center: mid,
                size: SIMD3<Float>(1.2, 0.4, segLen),
                orientation: orientation * simd_quatf(angle: -angle, axis: SIMD3<Float>(1, 0, 0))
            )
            // Spokes every 2nd segment.
            if i % 2 == 0 {
                let spokeMid = (hub + p0) * 0.5
                steel.addBox(
                    center: spokeMid,
                    size: SIMD3<Float>(0.16, 0.16, radius),
                    orientation: orientation * simd_quatf(angle: -a0, axis: SIMD3<Float>(1, 0, 0))
                )
            }
        }

        if let e = steel.makeEntity(named: "FerrisSteel", material: TrackSurfaceLibrary.accent(tint: UIColor(white: 0.78, alpha: 1))) {
            root.addChild(e)
        }
        if let e = rim.makeEntity(named: "FerrisRim", material: TrackSurfaceLibrary.accent(tint: accent)) {
            root.addChild(e)
        }
    }
}

struct PropRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
    mutating func unit() -> Float {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Float((state >> 33) & 0xFFFF) / 65535.0
    }
}
