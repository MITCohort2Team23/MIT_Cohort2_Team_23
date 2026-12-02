//
//  TryOn3DTrackBuilder.swift
//  f1
//
//  Arc-length Catmull-Rom track spline + procedural RealityKit 3D circuit builder.
//

import Foundation
import RealityKit
import SwiftUI
import UIKit
import simd

// MARK: - Track Spline (Shared by Physics & 3D Renderer)

struct TrackSample {
    let s: Float               // Normalized arc-length [0, 1)
    let position: SIMD3<Float> // World position on track center (y = 0)
    let tangent: SIMD3<Float>  // Unit forward vector
    let right: SIMD3<Float>    // Unit right vector (perpendicular in XZ)
    let curvature: Float       // Normalized corner sharpness [0, 1]
    let speedFactor: Float     // Normalized corner/straight target speed [0.32, 1.0]
}

final class TrackSpline {
    let samples: [TrackSample]
    let totalLength: Float
    let trackWidth: Float = 8.4
    let pitOffset: Float = 10.2
    let boundsCenter: SIMD3<Float>
    let boundsRadius: Float
    let tracksideCameras: [SIMD3<Float>]

    /// Cumulative normalized distance -> normalized arc-length mapping warped by corner speed,
    /// so cars naturally brake into corners and accelerate onto straights within each lap.
    private let warpedArcTable: [Double]

    private init(
        samples: [TrackSample],
        totalLength: Float,
        boundsCenter: SIMD3<Float>,
        boundsRadius: Float,
        tracksideCameras: [SIMD3<Float>],
        warpedArcTable: [Double]
    ) {
        self.samples = samples
        self.totalLength = totalLength
        self.boundsCenter = boundsCenter
        self.boundsRadius = boundsRadius
        self.tracksideCameras = tracksideCameras
        self.warpedArcTable = warpedArcTable
    }

    static func build(for circuit: CircuitData) -> TrackSpline {
        let pts = SVGTrackGeometry.points(for: circuit.svgFileName)
        let worldScale: Float = 320.0

        // Center circuit around origin while preserving exact SVG aspect ratio
        let dense: [SIMD3<Float>] = pts.map {
            SIMD3<Float>((Float($0.x) - 0.5) * worldScale, 0, (Float($0.y) - 0.5) * worldScale)
        }
        let denseCount = dense.count

        // Compute arc length directly along the real SVG centerline
        var cumLen: [Float] = [0]
        cumLen.reserveCapacity(denseCount + 1)
        var running: Float = 0
        for i in 0..<denseCount {
            let a = dense[i]
            let b = dense[(i + 1) % denseCount]
            running += simd_length(b - a)
            cumLen.append(running)
        }
        let totalLen = max(1, running)

        // Resample into N uniform arc-length positions
        let sampleCount = 420
        var positions: [SIMD3<Float>] = []
        positions.reserveCapacity(sampleCount)

        var dIdx = 0
        for i in 0..<sampleCount {
            let targetDist = Float(i) / Float(sampleCount) * totalLen
            while dIdx < denseCount - 1 && cumLen[dIdx + 1] < targetDist {
                dIdx += 1
            }
            let d0 = cumLen[dIdx]
            let d1 = cumLen[dIdx + 1]
            let frac = d1 > d0 ? (targetDist - d0) / (d1 - d0) : 0
            let a = dense[dIdx]
            let b = dense[(dIdx + 1) % denseCount]
            positions.append(simd_mix(a, b, SIMD3<Float>(repeating: frac)))
        }

        // Optional circuit-specific elevation profile (Suzuka crossover, Spa Eau Rouge, etc.)
        applyElevationProfile(to: &positions, circuitID: circuit.id, trackWidth: 8.4)

        // Determine signed area to guarantee consistent outward "right" vector for pit lane
        var signedArea: Float = 0
        for i in 0..<sampleCount {
            let a = positions[i]
            let b = positions[(i + 1) % sampleCount]
            signedArea += (a.x * b.z - b.x * a.z)
        }
        let outwardSign: Float = signedArea >= 0 ? -1.0 : 1.0

        // Compute 3D tangents (including slope), horizontal right vectors, and smoothed curvature
        var rawCurvatures = [Float](repeating: 0, count: sampleCount)
        var tangents = [SIMD3<Float>](repeating: SIMD3<Float>(1, 0, 0), count: sampleCount)
        var rights = [SIMD3<Float>](repeating: SIMD3<Float>(0, 0, 1), count: sampleCount)

        func safeNormalize(_ v: SIMD3<Float>, fallback: SIMD3<Float>) -> SIMD3<Float> {
            let len = simd_length(v)
            return len > 1e-5 ? (v / len) : fallback
        }

        for i in 0..<sampleCount {
            let prev = positions[(i - 2 + sampleCount) % sampleCount]
            let curr = positions[i]
            let next = positions[(i + 2) % sampleCount]

            let tVec = safeNormalize(next - prev, fallback: SIMD3<Float>(1, 0, 0))
            tangents[i] = tVec
            // Horizontal right perpendicular in XZ plane oriented toward exterior
            let perp = SIMD3<Float>(-tVec.z * outwardSign, 0, tVec.x * outwardSign)
            rights[i] = safeNormalize(perp, fallback: SIMD3<Float>(0, 0, 1))

            let v1 = safeNormalize(SIMD3<Float>(curr.x - prev.x, 0, curr.z - prev.z), fallback: SIMD3<Float>(tVec.x, 0, tVec.z))
            let v2 = safeNormalize(SIMD3<Float>(next.x - curr.x, 0, next.z - curr.z), fallback: SIMD3<Float>(tVec.x, 0, tVec.z))
            let dotVal = min(1.0, max(-1.0, simd_dot(v1, v2)))
            let angle = acos(dotVal)
            rawCurvatures[i] = angle
        }

        // Smooth curvature over a local window so cars brake smoothly before apexes
        var samples: [TrackSample] = []
        samples.reserveCapacity(sampleCount)

        let maxExpectedAngle: Float = 0.24
        for i in 0..<sampleCount {
            var sumK: Float = 0
            for offset in -6...6 {
                let idx = (i + offset + sampleCount) % sampleCount
                // Weight slightly forward to simulate braking anticipation
                let weight: Float = offset >= 0 ? 1.15 : 0.85
                sumK += rawCurvatures[idx] * weight
            }
            let avgK = sumK / 13.0
            let normK = min(1.0, max(0.0, avgK / maxExpectedAngle))
            let speedFactor = max(0.36, 1.0 - normK * 0.64)

            samples.append(
                TrackSample(
                    s: Float(i) / Float(sampleCount),
                    position: positions[i],
                    tangent: tangents[i],
                    right: rights[i],
                    curvature: normK,
                    speedFactor: speedFactor
                )
            )
        }

        // Build warped arc table so time fraction maps naturally to braking/acceleration
        var timeAccum: [Double] = [0]
        timeAccum.reserveCapacity(sampleCount + 1)
        var tRunning: Double = 0
        for i in 0..<sampleCount {
            let dt = 1.0 / Double(samples[i].speedFactor)
            tRunning += dt
            timeAccum.append(tRunning)
        }
        let normalizedTimes = timeAccum.map { $0 / max(0.001, tRunning) }

        // Invert time -> arc-length for fast O(1) lookup at any linear lap fraction
        let lutCount = 256
        var lut = [Double](repeating: 0, count: lutCount + 1)
        var tIdx = 0
        for j in 0...lutCount {
            let targetTime = Double(j) / Double(lutCount)
            while tIdx < sampleCount - 1 && normalizedTimes[tIdx + 1] < targetTime {
                tIdx += 1
            }
            let t0 = normalizedTimes[tIdx]
            let t1 = normalizedTimes[tIdx + 1]
            let frac = t1 > t0 ? (targetTime - t0) / (t1 - t0) : 0
            lut[j] = (Double(tIdx) + frac) / Double(sampleCount)
        }

        // Bounds for top-down camera
        var minP = SIMD3<Float>(repeating: .greatestFiniteMagnitude)
        var maxP = SIMD3<Float>(repeating: -.greatestFiniteMagnitude)
        for p in positions {
            minP = simd_min(minP, p)
            maxP = simd_max(maxP, p)
        }
        let center = (minP + maxP) * 0.5
        let radius = max(40, simd_length(maxP - minP) * 0.5)

        // 4 elevated trackside broadcast cameras around the circuit
        let camFractions: [Float] = [0.06, 0.30, 0.56, 0.80]
        let tracksideCams: [SIMD3<Float>] = camFractions.map { f in
            let idx = Int(f * Float(sampleCount)) % sampleCount
            let s = samples[idx]
            return s.position + s.right * 20.0 + SIMD3<Float>(0, 11.0, 0)
        }

        return TrackSpline(
            samples: samples,
            totalLength: totalLen,
            boundsCenter: center,
            boundsRadius: radius,
            tracksideCameras: tracksideCams,
            warpedArcTable: lut
        )
    }

    /// Maps linear lap time fraction [0, 1] -> physical spline coordinate [0, 1) with corner braking & straight acceleration.
    func visualArcProgress(fromLinearFraction f: Double) -> Float {
        let clamped = min(max(f, 0.0), 0.9999)
        let scaled = clamped * Double(warpedArcTable.count - 1)
        let i = Int(scaled)
        let next = min(i + 1, warpedArcTable.count - 1)
        let r = scaled - Double(i)
        let val = warpedArcTable[i] * (1.0 - r) + warpedArcTable[next] * r
        return Float(val.truncatingRemainder(dividingBy: 1.0))
    }

    func sample(at s: Float) -> TrackSample {
        let wrapped = s - floor(s)
        let scaled = wrapped * Float(samples.count)
        let i0 = Int(scaled) % samples.count
        let i1 = (i0 + 1) % samples.count
        let frac = scaled - floor(scaled)

        let a = samples[i0]
        let b = samples[i1]
        let pos = simd_mix(a.position, b.position, SIMD3<Float>(repeating: frac))
        let tan = simd_normalize(simd_mix(a.tangent, b.tangent, SIMD3<Float>(repeating: frac)))
        let rgt = simd_normalize(simd_mix(a.right, b.right, SIMD3<Float>(repeating: frac)))
        let curv = a.curvature * (1 - frac) + b.curvature * frac
        let spd = a.speedFactor * (1 - frac) + b.speedFactor * frac
        return TrackSample(s: wrapped, position: pos, tangent: tan, right: rgt, curvature: curv, speedFactor: spd)
    }

    /// Returns world position & tangent including smooth pit-lane lateral offset.
    func carPose(at s: Float, pitBlend: Float, raceLaneOffset: Float) -> (position: SIMD3<Float>, tangent: SIMD3<Float>, speedFactor: Float) {
        let samp = sample(at: s)
        let lateral = raceLaneOffset * (1.0 - pitBlend) + pitOffset * pitBlend
        return (samp.position + samp.right * lateral, samp.tangent, samp.speedFactor)
    }

    /// Pit box world position at s = 0.97 on the pit lane.
    var pitBoxPose: (position: SIMD3<Float>, tangent: SIMD3<Float>, right: SIMD3<Float>) {
        let samp = sample(at: 0.97)
        return (samp.position + samp.right * pitOffset, samp.tangent, samp.right)
    }

    /// Applies smooth, realistic elevation profiles while keeping the start/finish & pit zone level (y = 0).
    private static func applyElevationProfile(to positions: inout [SIMD3<Float>], circuitID: String, trackWidth: Float) {
        let n = positions.count
        guard n > 40 else { return }

        var heights = [Float](repeating: 0, count: n)

        if circuitID == "japan" {
            // Detect Suzuka's figure-8 crossover and elevate the overpass cleanly to y = 4.6m.
            var bestI = -1
            var bestDistSq: Float = .greatestFiniteMagnitude
            let minGap = 40
            for i in 0..<n {
                let s = Float(i) / Float(n)
                if s >= 0.80 || s <= 0.18 { continue }
                for j in (i + minGap)..<n {
                    if n - (j - i) < minGap { continue }
                    let dx = positions[i].x - positions[j].x
                    let dz = positions[i].z - positions[j].z
                    let dSq = dx * dx + dz * dz
                    if dSq < bestDistSq {
                        bestDistSq = dSq
                        bestI = i
                    }
                }
            }
            if bestI >= 0 && bestDistSq < (trackWidth * 2.2) * (trackWidth * 2.2) {
                let halfSpan = 22
                for offset in -halfSpan...halfSpan {
                    let idx = (bestI + offset + n) % n
                    let t = Float(offset) / Float(halfSpan)
                    let bell = 0.5 * (1.0 + cos(t * .pi))
                    heights[idx] = max(heights[idx], 4.6 * bell)
                }
            }
        } else if circuitID == "belgium" {
            // Eau Rouge / Raidillon climb and Kemmel crest.
            for i in 0..<n {
                let s = Float(i) / Float(n)
                if s > 0.15 && s < 0.45 {
                    let t = (s - 0.15) / 0.30
                    let bell = sin(t * .pi)
                    heights[i] = 4.2 * pow(bell, 1.3)
                }
            }
        } else if circuitID == "austria" || circuitID == "brazil" || circuitID == "united-states" {
            // Gentle natural terrain undulation outside the pit straight.
            let peak: Float = circuitID == "austria" ? 3.2 : 2.6
            for i in 0..<n {
                let s = Float(i) / Float(n)
                if s > 0.15 && s < 0.82 {
                    let t = (s - 0.15) / 0.67
                    heights[i] = peak * sin(t * .pi) * (0.65 + 0.35 * sin(t * .pi * 2.0))
                }
            }
        }

        for i in 0..<n {
            positions[i].y = heights[i]
        }
    }
}

// MARK: - Built Environment

struct TrackEnvironmentBuild {
    let root: Entity
    let startLights: [ModelEntity]
    let pitCrew: [Entity]
    let detailRoot: Entity
}

// MARK: - Procedural 3D Track Environment Builder

enum TryOn3DTrackBuilder {

    static func buildEnvironment(
        for circuit: CircuitData,
        spline: TrackSpline,
        quality: RenderQuality = .recommended
    ) -> TrackEnvironmentBuild {
        let profile = CircuitEnvironmentCatalog.profile(for: circuit)
        let root = Entity()
        root.name = "CircuitEnvironment-\(circuit.id)"

        let detailRoot = Entity()
        detailRoot.name = "SceneryDetail"
        root.addChild(detailRoot)

        let halfW = spline.trackWidth * 0.5
        let arc = makeArcLengths(spline)
        let totalLength = max(1, arc.last ?? spline.totalLength)
        let clearance = TrackClearance(spline: spline)

        // 1. Terrain / ground.
        var ground = MeshAccumulator()
        ground.addGround(center: SIMD3<Float>(spline.boundsCenter.x, -0.085, spline.boundsCenter.z),
                         size: spline.boundsRadius * 5.2, uvRepeat: 52)
        if let entity = ground.makeEntity(named: "Terrain", material: TrackSurfaceLibrary.ground(for: profile)) {
            entity.name = "Terrain"
            root.addChild(entity)
        }

        // 2. Location-appropriate runoff apron under and beside the circuit.
        let apronWidth = halfW + (profile.scenery == .street ? 4.2 : 9.5)
        if let runoffMesh = makeRibbon(
            spline: spline, innerOffset: -apronWidth, outerOffset: apronWidth,
            y: 0.006, closed: true, uvVRepeat: max(1, totalLength / 14)
        ) {
            let entity = ModelEntity(mesh: runoffMesh, materials: [
                TrackSurfaceLibrary.runoff(for: profile.runoff, tint: profile.runoffColor)
            ])
            entity.name = "Runoff"
            root.addChild(entity)
        }

        // 3. Asphalt surface with grain and long-wavelength wear.
        if let asphaltMesh = makeRibbon(
            spline: spline, innerOffset: -halfW, outerOffset: halfW,
            y: 0.022, closed: true, uvVRepeat: max(1, totalLength / 9)
        ) {
            let entity = ModelEntity(mesh: asphaltMesh, materials: [TrackSurfaceLibrary.asphalt()])
            entity.name = "Asphalt"
            root.addChild(entity)
        }

        // 4. Rubbered-in racing line / groove.
        if let grooveMesh = makeRibbon(
            spline: spline, innerOffset: -halfW * 0.44, outerOffset: halfW * 0.44,
            y: 0.026, closed: true, uvVRepeat: max(1, totalLength / 11)
        ) {
            let entity = ModelEntity(mesh: grooveMesh, materials: [TrackSurfaceLibrary.racingLine()])
            entity.name = "RacingLine"
            root.addChild(entity)
        }

        // 5. Painted white boundary lines.
        let lineMat = TrackSurfaceLibrary.paintedLine()
        if let leftLine = makeRibbon(spline: spline, innerOffset: -halfW + 0.06, outerOffset: -halfW + 0.30,
                                     y: 0.032, closed: true, uvVRepeat: 1),
           let entity = ribbonEntity(leftLine, name: "LeftBoundary", material: lineMat) {
            root.addChild(entity)
        }
        if let rightLine = makeRibbon(spline: spline, innerOffset: halfW - 0.30, outerOffset: halfW - 0.06,
                                      y: 0.032, closed: true, uvVRepeat: 1),
           let entity = ribbonEntity(rightLine, name: "RightBoundary", material: lineMat) {
            root.addChild(entity)
        }

        // 6. Raised red/white kerbs, one merged mesh.
        addKerbs(to: root, spline: spline, halfW: halfW)

        // 7. Braking marks into heavy corners.
        addBrakingMarks(to: root, spline: spline, halfW: halfW)

        // 8. Safety barriers / street walls.
        addBarriers(to: root, spline: spline, halfW: halfW, profile: profile)
        addBridgeSupports(to: root, spline: spline, halfW: halfW, clearance: clearance)

        // 9. Pit lane, pit box, garages.
        addPitLane(to: root, spline: spline, halfW: halfW, profile: profile, clearance: clearance)

        // 10. Start/finish chequer, grid slots and light gantry.
        let lights = addStartFinishGantry(to: root, spline: spline)

        // 11. Grandstands & crowd (clearance-checked so cars never clip stands or pit lane).
        addGrandstands(to: root, spline: spline, halfW: halfW, profile: profile, clearance: clearance)

        // 12. Circuit-specific scenery.
        addScenery(to: root, detailRoot: detailRoot, spline: spline, halfW: halfW, profile: profile, quality: quality, clearance: clearance)

        // 13. Floodlighting / broadcast towers.
        addLightingTowers(to: root, spline: spline, halfW: halfW, profile: profile, clearance: clearance)

        // 14. Animated pit crew.
        let crew = addPitCrew(to: root, spline: spline, profile: profile)

        return TrackEnvironmentBuild(root: root, startLights: lights, pitCrew: crew, detailRoot: detailRoot)
    }

    // MARK: - Arc length helper

    private static func makeArcLengths(_ spline: TrackSpline) -> [Float] {
        let count = spline.samples.count
        var result = [Float](repeating: 0, count: count + 1)
        for i in 0..<count {
            let a = spline.samples[i].position
            let b = spline.samples[(i + 1) % count].position
            result[i + 1] = result[i] + simd_distance(a, b)
        }
        return result
    }

    // MARK: - Ribbon Mesh Generator (single-sided, UV mapped)

    private static func ribbonEntity(_ mesh: MeshResource, name: String, material: PhysicallyBasedMaterial) -> ModelEntity? {
        let entity = ModelEntity(mesh: mesh, materials: [material])
        entity.name = name
        return entity
    }

    private static func makeRibbon(
        spline: TrackSpline,
        innerOffset: Float,
        outerOffset: Float,
        y: Float,
        closed: Bool,
        rangeIndices: [Int]? = nil,
        pitLane: Bool = false,
        uvVRepeat: Float = 1
    ) -> MeshResource? {
        let count = spline.samples.count
        let indices = rangeIndices ?? Array(0..<count)
        guard indices.count >= 2 else { return nil }

        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var triangles: [UInt32] = []
        positions.reserveCapacity(indices.count * 2)
        normals.reserveCapacity(indices.count * 2)
        uvs.reserveCapacity(indices.count * 2)
        triangles.reserveCapacity(indices.count * 6)

        let denominator = closed ? Float(count) : Float(max(1, indices.count - 1))
        for (order, idx) in indices.enumerated() {
            let s = spline.samples[idx % count]
            let centerOffset: Float = pitLane ? spline.pitOffset : 0
            let pInner = s.position + s.right * (centerOffset + innerOffset) + SIMD3<Float>(0, y, 0)
            let pOuter = s.position + s.right * (centerOffset + outerOffset) + SIMD3<Float>(0, y, 0)
            positions.append(pInner)
            positions.append(pOuter)
            normals.append(SIMD3<Float>(0, 1, 0))
            normals.append(SIMD3<Float>(0, 1, 0))

            let v: Float
            if closed {
                v = (Float(idx % count) / denominator) * uvVRepeat
            } else {
                v = (Float(order) / denominator) * uvVRepeat
            }
            uvs.append(SIMD2<Float>(0, v))
            uvs.append(SIMD2<Float>(1, v))
        }

        let segCount = closed ? indices.count : (indices.count - 1)
        for i in 0..<segCount {
            let i0 = UInt32(i * 2)
            let i1 = UInt32(i * 2 + 1)
            let nextBase = ((i + 1) % indices.count) * 2
            let i2 = UInt32(nextBase)
            let i3 = UInt32(nextBase + 1)
            // Upward-facing winding only.
            triangles.append(contentsOf: [i0, i2, i1])
            triangles.append(contentsOf: [i1, i3, i2])
        }

        var descriptor = MeshDescriptor(name: "TrackRibbon")
        descriptor.positions = MeshBuffer(positions)
        descriptor.normals = MeshBuffer(normals)
        descriptor.textureCoordinates = MeshBuffer(uvs)
        descriptor.primitives = .triangles(triangles)
        return try? MeshResource.generate(from: [descriptor])
    }

    // MARK: - Kerbs

    private static func addKerbs(to root: Entity, spline: TrackSpline, halfW: Float) {
        let count = spline.samples.count
        var accumulator = MeshAccumulator()
        var ranges: [ClosedRange<Int>] = []
        var i = 0
        while i < count {
            if spline.samples[i].curvature > 0.17 {
                let start = i
                var end = i
                while end + 1 < count && spline.samples[end + 1].curvature > 0.13 {
                    end += 1
                }
                let paddedStart = max(0, start - 2)
                let paddedEnd = min(count - 1, end + 2)
                if paddedEnd - paddedStart >= 2 {
                    ranges.append(paddedStart...paddedEnd)
                }
                i = end + 1
            } else {
                i += 1
            }
        }

        for range in ranges {
            let indices = Array(range)
            guard indices.count >= 2 else { continue }

            // Actual length of this kerb run, so the red/white bands stay the
            // same physical size on every circuit.
            var arc: [Float] = [0]
            arc.reserveCapacity(indices.count)
            for k in 1..<indices.count {
                let a = spline.samples[indices[k - 1] % count].position
                let b = spline.samples[indices[k] % count].position
                arc.append(arc[arc.count - 1] + simd_distance(a, b))
            }

            for side in [-1.0 as Float, 1.0 as Float] {
                var previousNear: SIMD3<Float>?
                var previousNearBottom: SIMD3<Float>?
                var previousFar: SIMD3<Float>?
                var previousFarBottom: SIMD3<Float>?
                var previousV: Float = 0
                for (order, idx) in indices.enumerated() {
                    let s = spline.samples[idx % count]
                    let nearOffset = side * (halfW + 0.02)
                    let farOffset = side * (halfW + 0.98)
                    let near = s.position + s.right * nearOffset + SIMD3<Float>(0, 0.078, 0)
                    let nearBottom = s.position + s.right * nearOffset + SIMD3<Float>(0, 0.010, 0)
                    let far = s.position + s.right * farOffset + SIMD3<Float>(0, 0.078, 0)
                    let farBottom = s.position + s.right * farOffset + SIMD3<Float>(0, 0.010, 0)
                    let v = arc[order] / 2.4
                    if let pn = previousNear, let pnb = previousNearBottom,
                       let pf = previousFar, let pfb = previousFarBottom {
                        // Raised top surface.
                        accumulator.addQuad(
                            pn, near, far, pf,
                            normal: SIMD3<Float>(0, 1, 0),
                            uvA: SIMD2<Float>(0, previousV), uvB: SIMD2<Float>(0, v),
                            uvC: SIMD2<Float>(1, v), uvD: SIMD2<Float>(1, previousV)
                        )
                        // Outer vertical skirt (track-outside edge).
                        let outward = s.right * side
                        accumulator.addQuad(
                            pfb, pf, far, farBottom,
                            normal: outward,
                            uvA: SIMD2<Float>(0, previousV), uvB: SIMD2<Float>(1, previousV),
                            uvC: SIMD2<Float>(1, v), uvD: SIMD2<Float>(0, v)
                        )
                        // Inner skirt facing the racing surface.
                        accumulator.addQuad(
                            pnb, pn, near, nearBottom,
                            normal: -outward,
                            uvA: SIMD2<Float>(0, previousV), uvB: SIMD2<Float>(1, previousV),
                            uvC: SIMD2<Float>(1, v), uvD: SIMD2<Float>(0, v)
                        )
                    }
                    previousNear = near
                    previousNearBottom = nearBottom
                    previousFar = far
                    previousFarBottom = farBottom
                    previousV = v
                }
            }
        }

        if let entity = accumulator.makeEntity(named: "Kerbs", material: TrackSurfaceLibrary.kerb()) {
            entity.name = "Kerbs"
            root.addChild(entity)
        }
    }

    // MARK: - Braking marks

    private static func addBrakingMarks(to root: Entity, spline: TrackSpline, halfW: Float) {
        let count = spline.samples.count
        var accumulator = MeshAccumulator()
        var i = 0
        while i < count {
            guard spline.samples[i].curvature > 0.24 else {
                i += 2
                continue
            }
            // Walk backwards to the start of the braking zone.
            var start = i
            var limit = 0
            while start > 0 && limit < 18 && spline.samples[start - 1].curvature > 0.12 {
                start -= 1
                limit += 1
            }
            let markCount = 7
            for k in 0..<markCount {
                let idx = (start + k) % count
                let s = spline.samples[idx]
                for lateral in [-1.55 as Float, 1.55 as Float] {
                    let center = s.position + s.right * lateral + SIMD3<Float>(0, 0.030, 0)
                    let halfLength = 1.0 as Float
                    let halfWidth = 0.26 as Float
                    let a = center - s.tangent * halfLength - s.right * halfWidth
                    let b = center + s.tangent * halfLength - s.right * halfWidth
                    let c = center + s.tangent * halfLength + s.right * halfWidth
                    let d = center - s.tangent * halfLength + s.right * halfWidth
                    accumulator.addQuad(a, b, c, d, normal: SIMD3<Float>(0, 1, 0))
                }
            }
            i += 8
        }
        if let entity = accumulator.makeEntity(named: "BrakingMarks", material: TrackSurfaceLibrary.brakingMark()) {
            entity.name = "BrakingMarks"
            root.addChild(entity)
        }
    }

    // MARK: - Barriers & street walls

    private static func addBarriers(to root: Entity, spline: TrackSpline, halfW: Float, profile: CircuitEnvironmentProfile) {
        let count = spline.samples.count
        let isStreet = profile.scenery == .street
        let distance: Float = {
            switch profile.barrierStyle {
            case .armco:    return isStreet ? 1.15 : 1.85
            case .tecpro:   return 1.55
            case .concrete: return 1.25
            }
        }()
        let height: Float = {
            switch profile.barrierStyle {
            case .armco:    return 0.62
            case .tecpro:   return 1.02
            case .concrete: return 1.75
            }
        }()

        var base = MeshAccumulator()
        var accent = MeshAccumulator()
        var posts = MeshAccumulator()

        for idx in stride(from: 0, to: count, by: 2) {
            let s = spline.samples[idx]
            let next = spline.samples[(idx + 2) % count]
            let segmentLength = simd_distance(s.position, next.position) + 0.12
            let yaw = atan2(s.tangent.x, s.tangent.z)
            let isPitZone = TrackClearance.isPitZone(s.s)

            for side in [-1.0 as Float, 1.0 as Float] {
                if side > 0 && isPitZone { continue }
                let center = s.position + s.right * (side * (halfW + distance)) + SIMD3<Float>(0, height * 0.5, 0)
                base.addBox(center: center, size: SIMD3<Float>(0.26, height, segmentLength), yaw: yaw)
                let accentCenter = s.position + s.right * (side * (halfW + distance)) + SIMD3<Float>(0, height + 0.055, 0)
                accent.addBox(center: accentCenter, size: SIMD3<Float>(0.30, 0.11, segmentLength), yaw: yaw)
                if profile.barrierStyle == .armco {
                    let postCenter = s.position + s.right * (side * (halfW + distance)) + SIMD3<Float>(0, 0.42, 0)
                    posts.addBox(center: postCenter, size: SIMD3<Float>(0.16, 0.84, 0.16), yaw: yaw)
                }
            }
        }

        if let entity = base.makeEntity(named: "BarrierBase", material: TrackSurfaceLibrary.barrier(profile.barrierStyle, accent: profile.barrierAccent)) {
            entity.name = "BarrierBase"
            root.addChild(entity)
        }
        if let entity = accent.makeEntity(named: "BarrierAccent", material: TrackSurfaceLibrary.accent(tint: profile.barrierAccent)) {
            entity.name = "BarrierAccent"
            root.addChild(entity)
        }
        if !posts.isEmpty, let entity = posts.makeEntity(named: "BarrierPosts", material: TrackSurfaceLibrary.barrier(.armco, accent: profile.barrierAccent)) {
            entity.name = "BarrierPosts"
            root.addChild(entity)
        }
    }

    private static func addBridgeSupports(
        to root: Entity,
        spline: TrackSpline,
        halfW: Float,
        clearance: TrackClearance
    ) {
        var deck = MeshAccumulator()
        var piers = MeshAccumulator()
        let count = spline.samples.count
        var pierCooldown = 0

        for idx in stride(from: 0, to: count, by: 2) {
            let s = spline.samples[idx]
            guard s.position.y > 0.35 else { continue }
            let next = spline.samples[(idx + 2) % count]
            let segLen = simd_distance(s.position, next.position) + 0.15
            let yaw = atan2(s.tangent.x, s.tangent.z)

            // Concrete bridge deck beneath the asphalt.
            deck.addBox(
                center: s.position - SIMD3<Float>(0, 0.32, 0),
                size: SIMD3<Float>(halfW * 2.0 + 2.4, 0.62, segLen),
                yaw: yaw
            )

            pierCooldown -= 1
            if pierCooldown <= 0 && s.position.y > 1.2 {
                pierCooldown = 6
                for side in [-1.0 as Float, 1.0 as Float] {
                    let pierPos = s.position + s.right * (side * (halfW + 0.8))
                    // Only place pier if it doesn't land on the lower crossing track!
                    var hitsLowerTrack = false
                    for other in spline.samples where other.position.y < 0.3 {
                        let dx = other.position.x - pierPos.x
                        let dz = other.position.z - pierPos.z
                        if dx * dx + dz * dz < (halfW + 1.8) * (halfW + 1.8) {
                            hitsLowerTrack = true
                            break
                        }
                    }
                    if !hitsLowerTrack {
                        let h = s.position.y - 0.3
                        piers.addCylinderY(
                            center: SIMD3<Float>(pierPos.x, h * 0.5, pierPos.z),
                            radius: 0.45,
                            height: h,
                            sides: 8
                        )
                    }
                }
            }
        }

        let concreteMat = TrackSurfaceLibrary.concrete(tint: UIColor(white: 0.52, alpha: 1))
        if let entity = deck.makeEntity(named: "BridgeDeck", material: concreteMat) {
            entity.name = "BridgeDeck"
            root.addChild(entity)
        }
        if let entity = piers.makeEntity(named: "BridgePiers", material: concreteMat) {
            entity.name = "BridgePiers"
            root.addChild(entity)
        }
    }

    // MARK: - Pit Lane & Garages

    private static func addPitLane(
        to root: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        clearance: TrackClearance
    ) {
        let count = spline.samples.count
        let startIdx = Int(0.87 * Float(count))
        let endIdx = count + Int(0.11 * Float(count))
        let pitIndices = Array(startIdx...endIdx)

        if let pitMesh = makeRibbon(
            spline: spline, innerOffset: -2.5, outerOffset: 2.5,
            y: 0.028, closed: false, rangeIndices: pitIndices, pitLane: true,
            uvVRepeat: 18
        ) {
            let entity = ModelEntity(mesh: pitMesh, materials: [TrackSurfaceLibrary.asphalt()])
            entity.name = "PitLane"
            root.addChild(entity)
        }

        // Painted pit box pad.
        let box = spline.pitBoxPose
        let yaw = atan2(box.tangent.x, box.tangent.z)
        var padAccumulator = MeshAccumulator()
        padAccumulator.addBox(center: box.position + SIMD3<Float>(0, 0.035, 0),
                              size: SIMD3<Float>(3.2, 0.04, 5.6), yaw: yaw)
        if let entity = padAccumulator.makeEntity(named: "PitBox", material: TrackSurfaceLibrary.accent(tint: profile.barrierAccent)) {
            entity.name = "PitBox"
            root.addChild(entity)
        }

        // Pit wall on the track side, and garages outside the pit lane (clearance-checked).
        var wall = MeshAccumulator()
        var garage = MeshAccumulator()
        var garageAccent = MeshAccumulator()
        var garageWindows = MeshAccumulator()
        for k in stride(from: startIdx, to: endIdx, by: 5) {
            let s = spline.samples[k % count]
            let segmentYaw = atan2(s.tangent.x, s.tangent.z)
            let wallCenter = s.position + s.right * (spline.pitOffset - 2.9) + SIMD3<Float>(0, 0.55, 0)
            wall.addBox(center: wallCenter, size: SIMD3<Float>(0.22, 1.1, 3.8), yaw: segmentYaw)

            let garageCenter = s.position + s.right * (spline.pitOffset + 6.2) + SIMD3<Float>(0, 1.55, 0)
            if clearance.isOrientedBoxClear(center: garageCenter, halfWidth: 2.2, halfDepth: 2.5, yaw: segmentYaw, extraMargin: 1.6) {
                garage.addBox(center: garageCenter, size: SIMD3<Float>(4.4, 3.1, 5.0), yaw: segmentYaw)
                let awning = garageCenter + s.right * -2.2 + SIMD3<Float>(0, 1.3, 0)
                garageAccent.addBox(center: awning, size: SIMD3<Float>(1.2, 0.18, 5.2), yaw: segmentYaw)
                let window = garageCenter + s.right * -2.23 + SIMD3<Float>(0, 0.45, 0)
                garageWindows.addBox(center: window, size: SIMD3<Float>(0.08, 1.1, 3.9), yaw: segmentYaw)
            }
        }

        if let entity = wall.makeEntity(named: "PitWall", material: TrackSurfaceLibrary.concrete(tint: UIColor(white: 0.68, alpha: 1))) {
            entity.name = "PitWall"
            root.addChild(entity)
        }
        if let entity = garage.makeEntity(named: "Garages", material: TrackSurfaceLibrary.concrete(tint: UIColor(white: 0.56, alpha: 1))) {
            entity.name = "Garages"
            root.addChild(entity)
        }
        if let entity = garageAccent.makeEntity(named: "GarageAwnings", material: TrackSurfaceLibrary.accent(tint: profile.grandstandAccent)) {
            entity.name = "GarageAwnings"
            root.addChild(entity)
        }
        if let entity = garageWindows.makeEntity(named: "GarageWindows", material: TrackSurfaceLibrary.building(emissive: profile.floodlights || profile.timeOfDay == .night)) {
            entity.name = "GarageWindows"
            root.addChild(entity)
        }
    }

    // MARK: - Start / Finish Gantry

    private static func addStartFinishGantry(to root: Entity, spline: TrackSpline) -> [ModelEntity] {
        let s0 = spline.sample(at: 0.0)
        let yaw = atan2(s0.tangent.x, s0.tangent.z)
        let rot = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
        let halfW = spline.trackWidth * 0.5

        // Chequered start/finish line as a single textured quad.
        var lineAccumulator = MeshAccumulator()
        let a = s0.position - s0.right * halfW - s0.tangent * 0.78 + SIMD3<Float>(0, 0.036, 0)
        let b = s0.position + s0.right * halfW - s0.tangent * 0.78 + SIMD3<Float>(0, 0.036, 0)
        let c = s0.position + s0.right * halfW + s0.tangent * 0.78 + SIMD3<Float>(0, 0.036, 0)
        let d = s0.position - s0.right * halfW + s0.tangent * 0.78 + SIMD3<Float>(0, 0.036, 0)
        lineAccumulator.addQuad(a, b, c, d, normal: SIMD3<Float>(0, 1, 0),
                                uvA: .init(0, 0), uvB: .init(1, 0), uvC: .init(1, 1), uvD: .init(0, 1))
        if let mesh = lineAccumulator.mesh(named: "StartLine"),
           let entity = ribbonEntity(mesh, name: "StartLine", material: TrackSurfaceLibrary.material(
            key: "chequer", texture: .chequer, tint: .white, roughness: 0.5, metallic: 0.0,
            uvScale: 1, doubleSided: true)) {
            root.addChild(entity)
        }

        // Grid slot markings.
        var grid = MeshAccumulator()
        let white = TrackSurfaceLibrary.paintedLine()
        for slot in 0..<10 {
            let row = Float(slot / 2 + 1)
            let side: Float = slot % 2 == 0 ? -1 : 1
            let centre = s0.position + s0.right * (side * 2.2) - s0.tangent * (row * 7.0) + SIMD3<Float>(0, 0.034, 0)
            let left = centre - s0.right * 1.15
            let right = centre + s0.right * 1.15
            grid.addQuad(left - s0.tangent * 0.14, right - s0.tangent * 0.14,
                         right + s0.tangent * 0.14, left + s0.tangent * 0.14,
                         normal: SIMD3<Float>(0, 1, 0))
        }
        if let entity = grid.makeEntity(named: "GridSlots", material: white) {
            entity.name = "GridSlots"
            root.addChild(entity)
        }

        // Gantry structure (merged).
        var steel = MeshAccumulator()
        var banner = MeshAccumulator()
        for side in [-1.0 as Float, 1.0 as Float] {
            let pillarCenter = s0.position + s0.right * (side * (halfW + 0.9)) + SIMD3<Float>(0, 2.8, 0)
            steel.addBox(center: pillarCenter, size: SIMD3<Float>(0.46, 5.6, 0.46), yaw: yaw)
        }
        let beamCenter = s0.position + SIMD3<Float>(0, 5.25, 0)
        steel.addBox(center: beamCenter, size: SIMD3<Float>(spline.trackWidth + 2.4, 0.9, 0.6), yaw: yaw)
        banner.addBox(center: beamCenter + s0.tangent * -0.34 + SIMD3<Float>(0, 0.12, 0),
                      size: SIMD3<Float>(spline.trackWidth + 1.2, 0.55, 0.12), yaw: yaw)
        if let entity = steel.makeEntity(named: "GantrySteel", material: TrackSurfaceLibrary.accent(tint: UIColor(white: 0.24, alpha: 1))) {
            entity.name = "GantrySteel"
            root.addChild(entity)
        }
        if let entity = banner.makeEntity(named: "GantryBanner", material: TrackSurfaceLibrary.accent(tint: UIColor(red: 0.86, green: 0.06, blue: 0.10, alpha: 1))) {
            entity.name = "GantryBanner"
            root.addChild(entity)
        }

        // Five start lights with dark housings.
        var lights: [ModelEntity] = []
        let lightMaterial = TrackSurfaceLibrary.startLight()
        let housingMaterial = TrackSurfaceLibrary.accent(tint: UIColor(white: 0.09, alpha: 1))
        for i in 0..<5 {
            let housing = ModelEntity(mesh: MeshResource.generateBox(width: 0.46, height: 0.46, depth: 0.22),
                                      materials: [housingMaterial])
            let offset = Float(i - 2) * 1.18
            housing.position = s0.position + s0.right * offset - s0.tangent * 0.34 + SIMD3<Float>(0, 4.78, 0)
            housing.orientation = rot
            root.addChild(housing)

            let light = ModelEntity(mesh: MeshResource.generateSphere(radius: 0.15), materials: [lightMaterial])
            light.position = housing.position - s0.tangent * 0.14
            light.orientation = rot
            root.addChild(light)
            lights.append(light)
        }

        return lights
    }

    // MARK: - Grandstands

    private static func addGrandstands(
        to root: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        clearance: TrackClearance
    ) {
        var concrete = MeshAccumulator()
        var roof = MeshAccumulator()
        var crowd = MeshAccumulator()

        let fractions: [Float] = [0.025, 0.29, 0.54, 0.78]
        let baseClearance = halfW + (profile.scenery == .street ? 7.2 : 9.2)
        let depth: Float = 9.0

        for (standIndex, fraction) in fractions.enumerated() {
            let length: Float = standIndex == 0 ? 32 : 22
            var placed = false

            // Try slight arc offsets if the primary spot overlaps track or pit lane.
            let shifts: [Float] = [0.0, 0.03, -0.03, 0.06, -0.06]
            for shift in shifts where !placed {
                let f = (fraction + shift).truncatingRemainder(dividingBy: 1.0)
                let normF = f < 0 ? f + 1.0 : f
                let s = spline.sample(at: normF)
                let yaw = atan2(s.tangent.x, s.tangent.z)

                // On the pit straight (0.84..0.14), prefer the non-pit side (-1.0).
                let preferredSides: [Float] = TrackClearance.isPitZone(normF) ? [-1.0, 1.0] : [1.0, -1.0]

                for side in preferredSides {
                    if side > 0 && TrackClearance.isPitZone(normF) { continue }
                    let base = s.position + s.right * (side * baseClearance)
                    let standCenter = base + s.right * (side * depth * 0.5)
                    guard clearance.isOrientedBoxClear(
                        center: standCenter,
                        halfWidth: depth * 0.55,
                        halfDepth: length * 0.52,
                        yaw: yaw,
                        extraMargin: 2.6
                    ) else { continue }

                    let steps = 6
                    for step in 0..<steps {
                        let h = 1.0 + Float(step) * 0.85
                        let inset = Float(step) * 1.25
                        let center = base + s.right * (side * inset) + SIMD3<Float>(0, h * 0.5, 0)
                        concrete.addBox(center: center, size: SIMD3<Float>(1.45, h, length), yaw: yaw)
                        if step > 0 {
                            let crowdCenter = center + s.right * (-side * 0.62) + SIMD3<Float>(0, h * 0.5 + 0.3, 0)
                            crowd.addBox(center: crowdCenter, size: SIMD3<Float>(0.22, 0.62, length - 0.8), yaw: yaw)
                        }
                    }
                    let roofCenter = base + s.right * (side * depth * 0.45) + SIMD3<Float>(0, 7.2, 0)
                    roof.addBox(center: roofCenter, size: SIMD3<Float>(depth + 3.2, 0.26, length + 2.0), yaw: yaw)
                    for end in [-0.46 as Float, 0.46 as Float] {
                        let support = base + s.tangent * (length * end) + s.right * (side * depth * 0.82) + SIMD3<Float>(0, 3.6, 0)
                        concrete.addBox(center: support, size: SIMD3<Float>(0.22, 7.2, 0.22), yaw: yaw)
                    }
                    placed = true
                    break
                }
            }
        }

        if let entity = concrete.makeEntity(named: "GrandstandStructure", material: TrackSurfaceLibrary.concrete(tint: UIColor(white: 0.58, alpha: 1))) {
            entity.name = "GrandstandStructure"
            root.addChild(entity)
        }
        if let entity = roof.makeEntity(named: "GrandstandRoof", material: TrackSurfaceLibrary.accent(tint: profile.grandstandAccent)) {
            entity.name = "GrandstandRoof"
            root.addChild(entity)
        }
        if let entity = crowd.makeEntity(named: "GrandstandCrowd", material: TrackSurfaceLibrary.crowd()) {
            entity.name = "GrandstandCrowd"
            root.addChild(entity)
        }
    }

    // MARK: - Circuit-specific scenery

    private static func addScenery(
        to root: Entity,
        detailRoot: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        quality: RenderQuality,
        clearance: TrackClearance
    ) {
        let seed = UInt64(abs(profile.id.unicodeScalars.reduce(0) { $0 &+ Int($1.value) * 31 }))
        var rng = SceneryRandom(seed: seed)
        let multiplier = quality.sceneryMultiplier

        // Location-specific landmarks, harbours, lakes, tunnels, and architecture for all 24 circuits.
        CircuitSceneryBuilder.buildCircuitSpecificScenery(
            to: root,
            detailRoot: detailRoot,
            spline: spline,
            halfW: halfW,
            profile: profile,
            quality: quality,
            clearance: clearance
        )

        // Trees / palms.
        if profile.treeDensity > 0.01 {
            var trunks = MeshAccumulator()
            var canopies = MeshAccumulator()
            let target = Int(96 * profile.treeDensity * multiplier)
            var placed = 0
            var attempts = 0
            while placed < target && attempts < target * 12 {
                attempts += 1
                let idx = Int(rng.unit() * Float(spline.samples.count)) % spline.samples.count
                let s = spline.samples[idx]
                let side: Float = rng.unit() > 0.5 ? 1 : -1
                let distance = halfW + 13 + rng.unit() * (profile.scenery == .forest ? 34 : 26)
                let position = s.position + s.right * (side * distance)
                guard isClear(position, spline: spline, clearance: halfW + 10) else { continue }
                placed += 1

                let scale = 0.78 + rng.unit() * 0.55
                if profile.palmTrees && rng.unit() > 0.55 {
                    addPalm(at: position, scale: scale, trunks: &trunks, canopies: &canopies, rng: &rng)
                } else if profile.scenery == .alpine || profile.scenery == .forest {
                    addPine(at: position, scale: scale, trunks: &trunks, canopies: &canopies)
                } else {
                    addBroadleaf(at: position, scale: scale, trunks: &trunks, canopies: &canopies, rng: &rng)
                }
            }
            if let entity = trunks.makeEntity(named: "TreeTrunks", material: TrackSurfaceLibrary.treeTrunk(tint: UIColor(red: 0.27, green: 0.20, blue: 0.14, alpha: 1))) {
                entity.name = "TreeTrunks"
                root.addChild(entity)
            }
            if let entity = canopies.makeEntity(named: "TreeCanopies", material: TrackSurfaceLibrary.treeCanopy(tint: profile.sceneryPrimary)) {
                entity.name = "TreeCanopies"
                root.addChild(entity)
            }
        }

        // Dry rocks / dunes.
        if profile.scenery == .desert || profile.scenery == .coastal {
            var rocks = MeshAccumulator()
            let target = Int(30 * multiplier)
            for _ in 0..<target {
                let idx = Int(rng.unit() * Float(spline.samples.count)) % spline.samples.count
                let s = spline.samples[idx]
                let side: Float = rng.unit() > 0.5 ? 1 : -1
                let distance = halfW + 16 + rng.unit() * 30
                let position = s.position + s.right * (side * distance)
                guard isClear(position, spline: spline, clearance: halfW + 12) else { continue }
                let size = 1.0 + rng.unit() * 3.4
                rocks.addCone(center: position + SIMD3<Float>(0, size * 0.22, 0),
                              radius: size * 0.75, height: size, sides: 5, yaw: rng.unit() * 6.28)
            }
            if let entity = rocks.makeEntity(named: "Rocks", material: TrackSurfaceLibrary.concrete(tint: profile.scenerySecondary)) {
                entity.name = "Rocks"
                root.addChild(entity)
            }
        }

        // City skyline for street / urban venues.
        if profile.citySkyline {
            var buildings = MeshAccumulator()
            var roofLights = MeshAccumulator()
            let target = Int(58 * multiplier)
            for i in 0..<target {
                let angle = Float(i) / Float(max(1, target)) * .pi * 2
                let radius = spline.boundsRadius * (1.45 + rng.unit() * 0.95)
                let position = spline.boundsCenter + SIMD3<Float>(cos(angle) * radius, 0, sin(angle) * radius)
                guard isClear(position, spline: spline, clearance: halfW + 24) else { continue }
                let width = 7 + rng.unit() * 16
                let depth = 7 + rng.unit() * 16
                let height = 12 + rng.unit() * 44
                let yaw = rng.unit() * .pi * 2
                guard clearance.isOrientedBoxClear(
                    center: position,
                    halfWidth: width * 0.5,
                    halfDepth: depth * 0.5,
                    yaw: yaw,
                    extraMargin: 6.5
                ) else { continue }
                buildings.addBox(center: position + SIMD3<Float>(0, height * 0.5, 0),
                                 size: SIMD3<Float>(width, height, depth), yaw: yaw)
                roofLights.addBox(center: position + SIMD3<Float>(0, height + 0.35, 0),
                                  size: SIMD3<Float>(width * 0.78, 0.16, depth * 0.78), yaw: yaw)
            }
            let emissive = profile.floodlights || profile.timeOfDay == .night
            if let entity = buildings.makeEntity(named: "CityBuildings", material: TrackSurfaceLibrary.building(emissive: emissive)) {
                entity.name = "CityBuildings"
                root.addChild(entity)
            }
            if emissive, let entity = roofLights.makeEntity(named: "CityRoofLights", material: TrackSurfaceLibrary.lampEmissive(tint: profile.rimColor)) {
                entity.name = "CityRoofLights"
                detailRoot.addChild(entity)
            }
        }

        // Mountain / hill backdrop.
        if profile.mountainBackdrop {
            var hills = MeshAccumulator()
            let count = 9
            for i in 0..<count {
                let angle = Float(i) / Float(count) * .pi * 2 + rng.unit() * 0.3
                let radius = spline.boundsRadius * (1.8 + rng.unit() * 0.9)
                let position = spline.boundsCenter + SIMD3<Float>(cos(angle) * radius, 0, sin(angle) * radius)
                let height = 45 + rng.unit() * 95
                let width = 42 + rng.unit() * 70
                guard clearance.isCircleClear(position, radius: width, extraMargin: 12.0) else { continue }
                hills.addCone(center: position + SIMD3<Float>(0, height * 0.42, 0),
                              radius: width, height: height, sides: 7, yaw: rng.unit() * 6.28)
            }
            if let entity = hills.makeEntity(named: "BackdropHills", material: TrackSurfaceLibrary.concrete(tint: profile.scenerySecondary)) {
                entity.name = "BackdropHills"
                detailRoot.addChild(entity)
            }
        }

        // Marker boards / marshal posts around the lap.
        var boards = MeshAccumulator()
        let boardMat = TrackSurfaceLibrary.accent(tint: profile.barrierAccent)
        for idx in stride(from: 12, to: spline.samples.count, by: 53) {
            let s = spline.samples[idx]
            if TrackClearance.isPitZone(s.s) { continue }
            let yaw = atan2(s.tangent.x, s.tangent.z)
            let position = s.position + s.right * (halfW + 2.8) + SIMD3<Float>(0, 0.72, 0)
            guard clearance.isCircleClear(position, radius: 1.0, extraMargin: 1.4) else { continue }
            boards.addBox(center: position, size: SIMD3<Float>(0.12, 1.1, 1.4), yaw: yaw)
            let pole = position - SIMD3<Float>(0, 0.55, 0)
            boards.addBox(center: pole, size: SIMD3<Float>(0.10, 1.1, 0.10), yaw: yaw)
        }
        if let entity = boards.makeEntity(named: "MarkerBoards", material: boardMat) {
            entity.name = "MarkerBoards"
            root.addChild(entity)
        }
    }

    private static func isClear(_ point: SIMD3<Float>, spline: TrackSpline, clearance: Float) -> Bool {
        let minSq = clearance * clearance
        for idx in stride(from: 0, to: spline.samples.count, by: 3) {
            let p = spline.samples[idx].position
            let dx = p.x - point.x
            let dz = p.z - point.z
            if dx * dx + dz * dz < minSq { return false }
        }
        return true
    }

    private static func addPine(at position: SIMD3<Float>, scale: Float, trunks: inout MeshAccumulator, canopies: inout MeshAccumulator) {
        let trunkHeight = 2.1 * scale
        trunks.addCylinderY(center: position + SIMD3<Float>(0, trunkHeight * 0.5, 0),
                            radius: 0.16 * scale, height: trunkHeight, sides: 6)
        let layers = 2
        for layer in 0..<layers {
            let y = trunkHeight + Float(layer) * 1.55 * scale + 0.8 * scale
            let radius = (1.75 - Float(layer) * 0.52) * scale
            canopies.addCone(center: position + SIMD3<Float>(0, y, 0), radius: radius,
                             height: 3.0 * scale, sides: 7)
        }
    }

    private static func addBroadleaf(
        at position: SIMD3<Float>,
        scale: Float,
        trunks: inout MeshAccumulator,
        canopies: inout MeshAccumulator,
        rng: inout SceneryRandom
    ) {
        let trunkHeight = 2.5 * scale
        trunks.addCylinderY(center: position + SIMD3<Float>(0, trunkHeight * 0.5, 0),
                            radius: 0.19 * scale, height: trunkHeight, sides: 6)
        let baseY = trunkHeight + 1.3 * scale
        canopies.addCone(center: position + SIMD3<Float>(0, baseY, 0),
                         radius: 1.8 * scale, height: 3.2 * scale, sides: 7,
                         yaw: rng.unit() * 6.28)
        canopies.addCone(center: position + SIMD3<Float>(0, baseY + 1.1 * scale, 0),
                         radius: 1.15 * scale, height: 2.2 * scale, sides: 7,
                         yaw: rng.unit() * 6.28)
    }

    private static func addPalm(
        at position: SIMD3<Float>,
        scale: Float,
        trunks: inout MeshAccumulator,
        canopies: inout MeshAccumulator,
        rng: inout SceneryRandom
    ) {
        let trunkHeight = 5.6 * scale
        trunks.addCylinderY(center: position + SIMD3<Float>(0, trunkHeight * 0.5, 0),
                            radius: 0.19 * scale, height: trunkHeight, sides: 6)
        let crown = position + SIMD3<Float>(0, trunkHeight, 0)
        for i in 0..<7 {
            let yaw = Float(i) / 7 * .pi * 2 + rng.unit() * 0.3
            let orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
                * simd_quatf(angle: -0.55, axis: SIMD3<Float>(1, 0, 0))
            let leafCenter = crown + orientation.act(SIMD3<Float>(0, 0, 0.85 * scale))
            canopies.addBox(center: leafCenter,
                            size: SIMD3<Float>(0.34 * scale, 0.05 * scale, 1.9 * scale),
                            orientation: orientation)
        }
    }

    // MARK: - Lighting towers

    private static func addLightingTowers(
        to root: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        clearance: TrackClearance
    ) {
        var steel = MeshAccumulator()
        var lamps = MeshAccumulator()
        let count = 10
        for i in 0..<count {
            let fraction = Float(i) / Float(count) + 0.025
            let s = spline.sample(at: fraction)
            var side: Float = i % 2 == 0 ? 1 : -1
            if side > 0 && TrackClearance.isPitZone(s.s) {
                side = -1
            }
            let base = s.position + s.right * (side * (halfW + 5.0))
            guard clearance.isCircleClear(base, radius: 1.2, extraMargin: 2.0) else { continue }
            steel.addCylinderY(center: base + SIMD3<Float>(0, 7.8, 0), radius: 0.22, height: 15.6, sides: 7)
            let headCenter = base + SIMD3<Float>(0, 15.9, 0) - s.right * (side * 0.7)
            let orientation = simd_quatf(angle: atan2(s.tangent.x, s.tangent.z), axis: SIMD3<Float>(0, 1, 0))
            lamps.addBox(center: headCenter, size: SIMD3<Float>(2.0, 0.55, 0.55), orientation: orientation)
        }
        if let entity = steel.makeEntity(named: "LightTowerSteel", material: TrackSurfaceLibrary.accent(tint: UIColor(white: 0.42, alpha: 1))) {
            entity.name = "LightTowerSteel"
            root.addChild(entity)
        }
        if let entity = lamps.makeEntity(named: "LightTowerLamps",
                                         material: profile.floodlights
                                            ? TrackSurfaceLibrary.lampEmissive()
                                            : TrackSurfaceLibrary.accent(tint: UIColor(white: 0.82, alpha: 1))) {
            entity.name = "LightTowerLamps"
            root.addChild(entity)
        }
    }

    // MARK: - Pit Crew

    private static func addPitCrew(to root: Entity, spline: TrackSpline, profile: CircuitEnvironmentProfile) -> [Entity] {
        let box = spline.pitBoxPose
        let yaw = atan2(box.tangent.x, box.tangent.z)
        let rot = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))

        let suitMat = TrackSurfaceLibrary.pitCrewSuit(tint: profile.barrierAccent)
        let helmetMat = TrackSurfaceLibrary.material(key: "crewHelmet", tint: .white, roughness: 0.3, metallic: 0.1)
        let darkMat = TrackSurfaceLibrary.accent(tint: UIColor(white: 0.12, alpha: 1))
        let bodyMesh = MeshResource.generateCylinder(height: 1.12, radius: 0.24)
        let headMesh = MeshResource.generateSphere(radius: 0.18)
        let armMesh = MeshResource.generateBox(width: 0.14, height: 0.58, depth: 0.14)
        let legMesh = MeshResource.generateBox(width: 0.16, height: 0.60, depth: 0.16)

        let offsets: [(lateral: Float, fore: Float)] = [
            (-1.9, 1.25), (1.9, 1.25), (-1.9, -1.25), (1.9, -1.25)
        ]

        var crew: [Entity] = []
        for off in offsets {
            let member = Entity()
            let body = ModelEntity(mesh: bodyMesh, materials: [suitMat])
            body.position = SIMD3<Float>(0, 0.72, 0)
            let head = ModelEntity(mesh: headMesh, materials: [helmetMat])
            head.position = SIMD3<Float>(0, 1.44, 0)
            member.addChild(body)
            member.addChild(head)

            for side in [-1.0 as Float, 1.0 as Float] {
                let arm = ModelEntity(mesh: armMesh, materials: [suitMat])
                arm.position = SIMD3<Float>(side * 0.28, 0.82, 0)
                arm.orientation = simd_quatf(angle: side * 0.22, axis: SIMD3<Float>(0, 0, 1))
                member.addChild(arm)
                let leg = ModelEntity(mesh: legMesh, materials: [darkMat])
                leg.position = SIMD3<Float>(side * 0.11, 0.30, 0)
                member.addChild(leg)
            }

            member.position = box.position + box.right * off.lateral + box.tangent * off.fore
            member.orientation = rot
            member.isEnabled = false
            root.addChild(member)
            crew.append(member)
        }
        return crew
    }
}

// MARK: - Scenery Random

private struct SceneryRandom {
    private var state: UInt64
    init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }
    mutating func unit() -> Float {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Float((state >> 33) & 0xFFFF) / 65535.0
    }
}
