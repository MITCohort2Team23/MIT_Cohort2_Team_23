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
    private static var cachedSplines: [String: TrackSpline] = [:]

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

    static func build(for circuit: Circuit) -> TrackSpline {
        print("[MONACO DEBUG] TrackSpline.layoutSelection circuitID=\(circuit.id) layout=\(circuit.id == "MON" ? "MonacoTrackLayout" : "GenericCircuitPoints")")
        NSLog("[MONACO DEBUG] TrackSpline.layoutSelection id=%@ layout=%@", circuit.id, circuit.id == "MON" ? "MonacoTrackLayout" : "GenericCircuitPoints")
        print("[APEX3D] TrackSpline.build selectedCircuitID=\(circuit.id) MonacoLayout=\(circuit.id == "MON")")
        if let cached = cachedSplines[circuit.id] {
            print("[APEX3D] TrackSpline.cacheHit circuitID=\(circuit.id) samples=\(cached.samples.count)")
            return cached
        }

        let pts = circuit.pts
        let worldScaleX: Float = 210.0
        let worldScaleZ: Float = 155.0

        // Center circuit around origin
        let rawPoints: [SIMD3<Float>] = {
            if circuit.id == "MON" {
                return MonacoTrackLayout.routeControlPoints
            }
            return pts.map {
                SIMD3<Float>((Float($0.x) - 0.5) * worldScaleX, 0, (Float($0.y) - 0.5) * worldScaleZ)
            }
        }()

        // Dense Catmull-Rom evaluation
        let denseCount = 1200
        let n = rawPoints.count
        var dense: [SIMD3<Float>] = []
        dense.reserveCapacity(denseCount)

        for i in 0..<denseCount {
            let u = Float(i) / Float(denseCount) * Float(n)
            let seg = Int(floor(u)) % n
            let t = u - floor(u)

            let p0 = rawPoints[(seg - 1 + n) % n]
            let p1 = rawPoints[seg]
            let p2 = rawPoints[(seg + 1) % n]
            let p3 = rawPoints[(seg + 2) % n]

            let t2 = t * t
            let t3 = t2 * t

            let c0 = -0.5 * t3 + t2 - 0.5 * t
            let c1 = 1.5 * t3 - 2.5 * t2 + 1.0
            let c2 = -1.5 * t3 + 2.0 * t2 + 0.5 * t
            let c3 = 0.5 * t3 - 0.5 * t2

            let pos = p0 * c0 + p1 * c1 + p2 * c2 + p3 * c3
            dense.append(pos)
        }

        // Compute arc length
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
        let sampleCount = 320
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

        // Determine signed area to guarantee consistent outward "right" vector for pit lane
        var signedArea: Float = 0
        for i in 0..<sampleCount {
            let a = positions[i]
            let b = positions[(i + 1) % sampleCount]
            signedArea += (a.x * b.z - b.x * a.z)
        }
        let outwardSign: Float = signedArea >= 0 ? -1.0 : 1.0

        // Compute tangents, right vectors, and smoothed curvature
        var rawCurvatures = [Float](repeating: 0, count: sampleCount)
        var tangents = [SIMD3<Float>](repeating: SIMD3<Float>(1, 0, 0), count: sampleCount)
        var rights = [SIMD3<Float>](repeating: SIMD3<Float>(0, 0, 1), count: sampleCount)

        for i in 0..<sampleCount {
            let prev = positions[(i - 2 + sampleCount) % sampleCount]
            let curr = positions[i]
            let next = positions[(i + 2) % sampleCount]

            let tVec = simd_normalize(next - prev)
            tangents[i] = tVec
            // Right perpendicular in XZ plane oriented toward exterior
            let perp = SIMD3<Float>(-tVec.z * outwardSign, 0, tVec.x * outwardSign)
            rights[i] = simd_normalize(perp)

            let v1 = simd_normalize(curr - prev)
            let v2 = simd_normalize(next - curr)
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

        let spline = TrackSpline(
            samples: samples,
            totalLength: totalLen,
            boundsCenter: center,
            boundsRadius: radius,
            tracksideCameras: tracksideCams,
            warpedArcTable: lut
        )
        cachedSplines[circuit.id] = spline
        print("[APEX3D] TrackSpline.created circuitID=\(circuit.id) layout=\(circuit.id == "MON" ? "MonacoTrackLayout" : "GenericCircuitPoints") controlPoints=\(rawPoints.count) samples=\(spline.samples.count)")
        return spline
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
}

// MARK: - Procedural 3D Track Environment Builder

struct TrackEnvironmentBuildResult {
    let root: Entity
    let startLights: [ModelEntity]
    let pitCrew: [Entity]
    let builderName: String
    let routePointCount: Int
    let monacoRoadEntityCount: Int
    let genericRoadEntityCount: Int
}

enum TryOn3DTrackBuilder {

    private struct MonacoBoxInstance {
        let center: SIMD3<Float>
        let size: SIMD3<Float>
        let yaw: Float
    }

    private struct StaticMeshCache {
        static var monacoRoad: [String: MeshResource] = [:]
        static var boxes: [String: MeshResource] = [:]
        static var monacoBatches: [String: MeshResource] = [:]

        static func box(width: Float, height: Float, depth: Float) -> MeshResource {
            let key = "\(width)-\(height)-\(depth)"
            if let mesh = boxes[key] { return mesh }
            let mesh = MeshResource.generateBox(width: width, height: height, depth: depth)
            boxes[key] = mesh
            return mesh
        }
    }

    static func buildEnvironment(for circuit: Circuit, spline: TrackSpline) -> TrackEnvironmentBuildResult {
        if circuit.id == "MON" {
            print("[APEX3D] Environment.layoutSelection circuitID=\(circuit.id) builder=Monaco")
            let result = buildMonacoEnvironment(spline: spline)
            print("[APEX3D] Environment.monacoResult routePoints=\(result.routePointCount) monacoRoadEntities=\(result.monacoRoadEntityCount) genericRoadEntities=\(result.genericRoadEntityCount)")
            return result
        }

        let root = Entity()
        root.name = "GenericEnvironmentRoot"

        // 1. Grass surroundings terrain
        let groundSize = spline.boundsRadius * 3.8
        var groundMat = PhysicallyBasedMaterial()
        groundMat.baseColor = .init(tint: UIColor(red: 0.06, green: 0.14, blue: 0.08, alpha: 1.0))
        groundMat.roughness = 0.95
        groundMat.metallic = 0.0
        let groundMesh = MeshResource.generatePlane(width: groundSize, depth: groundSize)
        let groundEntity = ModelEntity(mesh: groundMesh, materials: [groundMat])
        groundEntity.position = SIMD3<Float>(spline.boundsCenter.x, -0.04, spline.boundsCenter.z)
        root.addChild(groundEntity)

        // 2. Gravel / runoff apron ribbon under track
        if let runoffMesh = generateRibbonMesh(spline: spline, innerOffset: -(spline.trackWidth * 0.72), outerOffset: spline.trackWidth * 0.72, y: 0.00, closed: true) {
            var runoffMat = SimpleMaterial()
            runoffMat.color = .init(tint: UIColor(red: 0.08, green: 0.09, blue: 0.11, alpha: 1.0))
            runoffMat.roughness = 0.92
            let runoff = ModelEntity(mesh: runoffMesh, materials: [runoffMat])
            runoff.name = "GenericRoadRunoff"
            root.addChild(runoff)
        }

        // 3. Main racing asphalt
        let halfW = spline.trackWidth * 0.5
        if let asphaltMesh = generateRibbonMesh(spline: spline, innerOffset: -halfW, outerOffset: halfW, y: 0.02, closed: true) {
            var asphaltMat = SimpleMaterial()
            asphaltMat.color = .init(tint: UIColor(red: 0.14, green: 0.15, blue: 0.18, alpha: 1.0))
            asphaltMat.roughness = 0.72
            let asphalt = ModelEntity(mesh: asphaltMesh, materials: [asphaltMat])
            asphalt.name = "GenericRoadAsphalt"
            root.addChild(asphalt)
        }

        // 3b. Rubbered-in racing line groove for depth & visual realism
        if let grooveMesh = generateRibbonMesh(spline: spline, innerOffset: -halfW * 0.34, outerOffset: halfW * 0.34, y: 0.024, closed: true) {
            var grooveMat = SimpleMaterial()
            grooveMat.color = .init(tint: UIColor(red: 0.09, green: 0.10, blue: 0.12, alpha: 1.0))
            grooveMat.roughness = 0.58
            let groove = ModelEntity(mesh: grooveMesh, materials: [grooveMat])
            groove.name = "GenericRoadGroove"
            root.addChild(groove)
        }

        // 4. White track boundary lines
        var whiteMat = UnlitMaterial(color: UIColor.white.withAlphaComponent(0.88))
        whiteMat.color = .init(tint: UIColor.white.withAlphaComponent(0.85))
        if let leftLine = generateRibbonMesh(spline: spline, innerOffset: -halfW + 0.05, outerOffset: -halfW + 0.28, y: 0.03, closed: true) {
            root.addChild(ModelEntity(mesh: leftLine, materials: [whiteMat]))
        }
        if let rightLine = generateRibbonMesh(spline: spline, innerOffset: halfW - 0.28, outerOffset: halfW - 0.05, y: 0.03, closed: true) {
            root.addChild(ModelEntity(mesh: rightLine, materials: [whiteMat]))
        }

        // 5. Red and white kerbs on corners
        addCornerKerbs(to: root, spline: spline, halfWidth: halfW)

        // 6. Safety barriers along track edges
        addSafetyBarriers(to: root, spline: spline)

        // 7. Pit lane asphalt & pit box markings
        addPitLane(to: root, spline: spline)

        // 8. Start/Finish chequered line & F1 lights gantry
        let lights = addStartFinishGantry(to: root, spline: spline)

        // 9. Trackside grandstands & light towers
        addTracksideDetails(to: root, spline: spline)

        // 10. Animated pit crew at pit box
        let crew = addPitCrew(to: root, spline: spline)

        let result = TrackEnvironmentBuildResult(
            root: root,
            startLights: lights,
            pitCrew: crew,
            builderName: "TryOn3DTrackBuilder.generic",
            routePointCount: spline.samples.count,
            monacoRoadEntityCount: 0,
            genericRoadEntityCount: 3
        )
        print("[APEX3D] Environment.layoutSelection circuitID=\(circuit.id) builder=Generic")
        print("[APEX3D] Environment.genericResult routePoints=\(result.routePointCount) monacoRoadEntities=0 genericRoadEntities=\(result.genericRoadEntityCount)")
        return result
    }

    // MARK: - Circuit de Monaco Dedicated Environment

    private static func buildMonacoEnvironment(spline: TrackSpline) -> TrackEnvironmentBuildResult {
        print("[MONACO DEBUG] MonacoEnvironmentBuilder.entry routeControlPoints=\(MonacoTrackLayout.routePointCount) splineSamples=\(spline.samples.count)")
        NSLog("[MONACO DEBUG] MonacoEnvironmentBuilder.entry controlPoints=%ld splineSamples=%ld", MonacoTrackLayout.routePointCount, spline.samples.count)
        let root = Entity()
        root.name = "MonacoEnvironmentRoot"

        let groundSize = spline.boundsRadius * 3.8
        var groundMat = PhysicallyBasedMaterial()
        groundMat.baseColor = .init(tint: UIColor(red: 0.29, green: 0.28, blue: 0.25, alpha: 1.0))
        groundMat.roughness = 0.94
        let ground = ModelEntity(mesh: MeshResource.generatePlane(width: groundSize, depth: groundSize), materials: [groundMat])
        ground.name = "MonacoCityGround"
        ground.position = SIMD3<Float>(spline.boundsCenter.x, -0.055, spline.boundsCenter.z)
        root.addChild(ground)

        // Harbour and marina sit outside the racing road, never as a flat route image.
        var waterMat = PhysicallyBasedMaterial()
        waterMat.baseColor = .init(tint: UIColor(red: 0.018, green: 0.22, blue: 0.36, alpha: 1.0))
        waterMat.roughness = 0.16
        waterMat.metallic = 0.48
        let water = ModelEntity(mesh: MeshResource.generatePlane(width: 54, depth: 84), materials: [waterMat])
        water.name = "MonacoHarbourWater"
        water.position = SIMD3<Float>(101, -0.035, 22)
        root.addChild(water)

        let quayMat = SimpleMaterial(color: UIColor(red: 0.55, green: 0.52, blue: 0.46, alpha: 1.0), roughness: 0.86, isMetallic: false)
        let yachtWhite = SimpleMaterial(color: UIColor(white: 0.88, alpha: 1.0), roughness: 0.32, isMetallic: false)
        let yachtAccent = SimpleMaterial(color: UIColor(red: 0.08, green: 0.12, blue: 0.17, alpha: 1.0), roughness: 0.3, isMetallic: true)
        let yachtGlass = SimpleMaterial(color: UIColor(red: 0.12, green: 0.31, blue: 0.40, alpha: 1.0), roughness: 0.22, isMetallic: true)
        let quay = ModelEntity(mesh: StaticMeshCache.box(width: 4, height: 0.65, depth: 76), materials: [quayMat])
        quay.name = "MonacoMarinaQuay"
        quay.position = SIMD3<Float>(72, 0.14, 22)
        root.addChild(quay)
        let pierMat = SimpleMaterial(color: UIColor(red: 0.45, green: 0.43, blue: 0.39, alpha: 1), roughness: 0.88, isMetallic: false)
        for (index, z) in [-8.0 as Float, 10.0, 28.0, 44.0].enumerated() {
            let pier = ModelEntity(mesh: StaticMeshCache.box(width: 1.3, height: 0.35, depth: 10.0), materials: [pierMat])
            pier.name = "MonacoMarinaPier\(index)"
            pier.position = SIMD3<Float>(80, 0.24, z)
            root.addChild(pier)
            for dz in [-4.3 as Float, 4.3] {
                let piling = ModelEntity(mesh: StaticMeshCache.box(width: 0.28, height: 1.0, depth: 0.28), materials: [pierMat])
                piling.position = SIMD3<Float>(80, -0.05, z + dz)
                root.addChild(piling)
            }
        }

        for (index, point) in [
            SIMD3<Float>(91, 0.1, 8),
            SIMD3<Float>(104, 0.1, 18),
            SIMD3<Float>(112, 0.1, 32),
            SIMD3<Float>(94, 0.1, 42),
            SIMD3<Float>(116, 0.1, 48),
            SIMD3<Float>(101, 0.1, -4)
        ].enumerated() {
            let yaw = Float(index % 2 == 0 ? 0.18 : -0.24)
            let length: Float = index == 2 ? 8.2 : (index.isMultiple(of: 3) ? 7.2 : 5.8)
            let hull = ModelEntity(mesh: StaticMeshCache.box(width: 2.4, height: 0.72, depth: length), materials: [yachtWhite])
            hull.name = "MonacoYacht\(index)"
            hull.position = point
            hull.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
            root.addChild(hull)
            let cabin = ModelEntity(mesh: StaticMeshCache.box(width: 1.55, height: 0.92, depth: 2.4), materials: [yachtGlass])
            cabin.position = point + SIMD3<Float>(0, 0.9, 0)
            cabin.orientation = hull.orientation
            root.addChild(cabin)
            let deck = ModelEntity(mesh: StaticMeshCache.box(width: 2.0, height: 0.12, depth: 2.6), materials: [yachtAccent])
            deck.position = point + SIMD3<Float>(0, 0.52, -1.65)
            deck.orientation = hull.orientation
            root.addChild(deck)
            let mast = ModelEntity(mesh: StaticMeshCache.box(width: 0.08, height: 2.4, depth: 0.08), materials: [yachtAccent])
            mast.position = point + SIMD3<Float>(0, 1.8, -0.15)
            root.addChild(mast)
        }

        let cachedKey = "MonacoRoad_\(spline.totalLength)"
        let runoffMesh = StaticMeshCache.monacoRoad[cachedKey + "_runoff"] ??
            generateRibbonMesh(spline: spline, innerOffset: -(spline.trackWidth * 0.78), outerOffset: spline.trackWidth * 0.78, y: 0.0, closed: true)
        if let runoffMesh {
            StaticMeshCache.monacoRoad[cachedKey + "_runoff"] = runoffMesh
            var runoffMat = SimpleMaterial()
            runoffMat.color = .init(tint: UIColor(red: 0.09, green: 0.10, blue: 0.11, alpha: 1.0))
            runoffMat.roughness = 0.90
            let runoff = ModelEntity(mesh: runoffMesh, materials: [runoffMat])
            runoff.name = "MonacoRoadRunoff"
            root.addChild(runoff)
        }

        let asphaltMesh = StaticMeshCache.monacoRoad[cachedKey + "_asphalt"] ??
            generateRibbonMesh(spline: spline, innerOffset: -(spline.trackWidth * 0.5), outerOffset: spline.trackWidth * 0.5, y: 0.018, closed: true)
        if let asphaltMesh {
            StaticMeshCache.monacoRoad[cachedKey + "_asphalt"] = asphaltMesh
            var asphaltMat = PhysicallyBasedMaterial()
            asphaltMat.baseColor = .init(tint: UIColor(red: 0.082, green: 0.088, blue: 0.096, alpha: 1.0))
            asphaltMat.roughness = 0.78
            asphaltMat.metallic = 0.025
            let asphalt = ModelEntity(mesh: asphaltMesh, materials: [asphaltMat])
            asphalt.name = "MonacoRoadAsphalt"
            root.addChild(asphalt)
        }

        let grooveMesh = StaticMeshCache.monacoRoad[cachedKey + "_groove"] ??
            generateRibbonMesh(spline: spline, innerOffset: -0.95, outerOffset: 0.95, y: 0.024, closed: true)
        if let grooveMesh {
            StaticMeshCache.monacoRoad[cachedKey + "_groove"] = grooveMesh
            var grooveMat = SimpleMaterial()
            grooveMat.color = .init(tint: UIColor(red: 0.066, green: 0.070, blue: 0.077, alpha: 1.0))
            grooveMat.roughness = 0.54
            let groove = ModelEntity(mesh: grooveMesh, materials: [grooveMat])
            groove.name = "MonacoRoadRacingGroove"
            root.addChild(groove)
        }
        let tyreWearMat = SimpleMaterial(color: UIColor(red: 0.075, green: 0.080, blue: 0.088, alpha: 1), roughness: 0.72, isMetallic: false)
        for side in [-1.0 as Float, 1.0] {
            let key = cachedKey + "_wear_\(Int(side))"
            let wearMesh = StaticMeshCache.monacoRoad[key] ??
                generateRibbonMesh(spline: spline, innerOffset: side * 1.35 - 0.12, outerOffset: side * 1.35 + 0.12, y: 0.027, closed: true)
            if let wearMesh {
                StaticMeshCache.monacoRoad[key] = wearMesh
                let wear = ModelEntity(mesh: wearMesh, materials: [tyreWearMat])
                wear.name = "MonacoRoadTyreWear"
                root.addChild(wear)
            }
        }

        let whiteMat = UnlitMaterial(color: .white)
        if let leftLine = generateRibbonMesh(spline: spline, innerOffset: -(spline.trackWidth * 0.5) + 0.05, outerOffset: -(spline.trackWidth * 0.5) + 0.30, y: 0.026, closed: true) {
            let line = ModelEntity(mesh: leftLine, materials: [whiteMat])
            line.name = "MonacoRoadBoundaryLine"
            root.addChild(line)
        }
        if let rightLine = generateRibbonMesh(spline: spline, innerOffset: spline.trackWidth * 0.5 - 0.30, outerOffset: spline.trackWidth * 0.5 - 0.05, y: 0.026, closed: true) {
            let line = ModelEntity(mesh: rightLine, materials: [whiteMat])
            line.name = "MonacoRoadBoundaryLine"
            root.addChild(line)
        }

        addMonacoKerbs(to: root, spline: spline)
        addMonacoArmcoAndFencing(to: root, spline: spline)
        addPitLane(to: root, spline: spline)
        addMonacoRoadMarkings(to: root, spline: spline)
        addMonacoSidewalks(to: root, spline: spline)

        let startLights = addStartFinishGantry(to: root, spline: spline)

        addMonacoArchitecture(to: root, spline: spline)

        // Enclosed Tunnel section near Portier.
        var tunnelMat = PhysicallyBasedMaterial()
        tunnelMat.baseColor = .init(tint: UIColor(red: 0.13, green: 0.14, blue: 0.16, alpha: 1.0))
        tunnelMat.metallic = 0.32
        tunnelMat.roughness = 0.64
        for i in stride(from: Int(Float(spline.samples.count) * 0.38), to: Int(Float(spline.samples.count) * 0.47), by: 5) {
            let s = spline.samples[i]
            let yaw = atan2(s.tangent.x, s.tangent.z)
            let rot = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
            for side in [-1.0 as Float, 1.0 as Float] {
                let wall = ModelEntity(mesh: MeshResource.generateBox(width: 0.7, height: 5.0, depth: 4.2), materials: [tunnelMat])
                wall.name = "MonacoTunnelWall"
                wall.position = s.position + s.right * (side * (spline.trackWidth * 0.58)) + SIMD3<Float>(0, 2.5, 0)
                wall.orientation = rot
                root.addChild(wall)
            }
            let roof = ModelEntity(mesh: StaticMeshCache.box(width: spline.trackWidth + 1.8, height: 0.6, depth: 7.0), materials: [tunnelMat])
            roof.name = "MonacoTunnelRoof"
            roof.position = s.position + SIMD3<Float>(0, 5.1, 0)
            roof.orientation = rot
            root.addChild(roof)

            let tunnelLight = ModelEntity(
                mesh: StaticMeshCache.box(width: 0.22, height: 0.12, depth: 1.1),
                materials: [UnlitMaterial(color: UIColor(red: 1.0, green: 0.78, blue: 0.48, alpha: 1.0))]
            )
            tunnelLight.name = "MonacoTunnelLight"
            tunnelLight.position = s.position + SIMD3<Float>(0, 4.65, 0)
            tunnelLight.orientation = rot
            root.addChild(tunnelLight)
        }

        addTracksideDetails(to: root, spline: spline)

        // Additional Monaco grandstands beside the harbour/main sections.
        let standMat = SimpleMaterial(color: UIColor(red: 0.20, green: 0.22, blue: 0.25, alpha: 1.0), roughness: 0.86, isMetallic: false)
        let standRoofMat = SimpleMaterial(color: UIColor(red: 0.72, green: 0.08, blue: 0.12, alpha: 1.0), roughness: 0.75, isMetallic: false)
        for (index, frac) in [0.03 as Float, 0.18 as Float, 0.21 as Float, 0.68 as Float, 0.90 as Float].enumerated() {
            let s = spline.sample(at: frac)
            let yaw = atan2(s.tangent.x, s.tangent.z)
            let rot = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
            let stand = ModelEntity(mesh: StaticMeshCache.box(width: 7.0, height: index == 1 || index == 2 ? 5.2 : 3.8, depth: 16.0), materials: [standMat])
            stand.name = index == 1 || index == 2 ? "MonacoSwimmingPoolGrandstand" : "MonacoGrandstand"
            stand.position = s.position - s.right * 18.0 + SIMD3<Float>(0, 1.9, 0)
            stand.orientation = rot
            root.addChild(stand)
            let roof = ModelEntity(mesh: StaticMeshCache.box(width: 7.8, height: 0.35, depth: 16.5), materials: [standRoofMat])
            roof.position = stand.position + SIMD3<Float>(0, 2.1, 0)
            roof.orientation = rot
            root.addChild(roof)
        }

        // Trackside lamps and occasional palms frame the street-circuit skyline.
        let lampMat = SimpleMaterial(color: UIColor(white: 0.90, alpha: 1.0), roughness: 0.42, isMetallic: true)
        let lampMesh = StaticMeshCache.box(width: 0.18, height: 6.5, depth: 0.18)
        let lampHeadMesh = StaticMeshCache.box(width: 1.05, height: 0.32, depth: 0.46)
        let lampGlow = UnlitMaterial(color: UIColor(red: 1.0, green: 0.84, blue: 0.60, alpha: 1.0))
        let treeTrunkMat = SimpleMaterial(color: UIColor(red: 0.28, green: 0.20, blue: 0.12, alpha: 1.0), roughness: 0.94, isMetallic: false)
        let foliageMat = SimpleMaterial(color: UIColor(red: 0.12, green: 0.24, blue: 0.17, alpha: 1.0), roughness: 0.91, isMetallic: false)
        for i in stride(from: 8, to: spline.samples.count, by: 20) {
            let s = spline.samples[i]
            let yaw = atan2(s.tangent.x, s.tangent.z)
            for side in [-1.0 as Float, 1.0 as Float] {
                let offset = s.position + s.right * side * 11.5
                let pole = ModelEntity(mesh: lampMesh, materials: [lampMat])
                pole.name = "MonacoStreetLamp"
                pole.position = offset + SIMD3<Float>(0, 3.25, 0)
                root.addChild(pole)
                let head = ModelEntity(mesh: lampHeadMesh, materials: [lampMat])
                head.position = offset + SIMD3<Float>(0, 6.4, 0)
                head.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
                root.addChild(head)
                let glow = ModelEntity(mesh: StaticMeshCache.box(width: 0.72, height: 0.08, depth: 0.25), materials: [lampGlow])
                glow.position = offset + SIMD3<Float>(0, 6.18, 0)
                glow.orientation = head.orientation
                root.addChild(glow)

                if side < 0 && i % 60 == 8 {
                    let trunk = ModelEntity(mesh: MeshResource.generateCylinder(height: 2.8, radius: 0.22), materials: [treeTrunkMat])
                    trunk.name = "MonacoPalmTrunk"
                    trunk.position = s.position + s.right * side * 20.0 + SIMD3<Float>(0, 1.4, 0)
                    root.addChild(trunk)
                    let crown = ModelEntity(mesh: MeshResource.generateSphere(radius: 2.1), materials: [foliageMat])
                    crown.name = "MonacoPalmCanopy"
                    crown.position = trunk.position + SIMD3<Float>(0, 2.4, 0)
                    root.addChild(crown)
                }
            }
        }

        let pitCrew = addPitCrew(to: root, spline: spline)
        let roadCount = countNamedEntities(in: root, containing: "MonacoRoad")
        let totalCount = countNamedEntities(in: root, containing: "")
        var minX = Float.greatestFiniteMagnitude
        var maxX = -Float.greatestFiniteMagnitude
        var minZ = Float.greatestFiniteMagnitude
        var maxZ = -Float.greatestFiniteMagnitude
        for sample in spline.samples {
            minX = min(minX, sample.position.x - spline.trackWidth)
            maxX = max(maxX, sample.position.x + spline.trackWidth)
            minZ = min(minZ, sample.position.z - spline.trackWidth)
            maxZ = max(maxZ, sample.position.z + spline.trackWidth)
        }
        let roadWidth = maxX - minX
        let roadDepth = maxZ - minZ
        print("[MONACO DEBUG] MonacoRoadDimensions width=\(roadWidth) depth=\(roadDepth) boundsMin=(\(minX),\(minZ)) boundsMax=(\(maxX),\(maxZ)) nonZero=\(roadWidth > 0 && roadDepth > 0)")
        NSLog("[MONACO DEBUG] MonacoRoadDimensions width=%.2f depth=%.2f nonZero=%@", roadWidth, roadDepth, roadWidth > 0 && roadDepth > 0 ? "YES" : "NO")
        print("[MONACO DEBUG] MonacoEnvironmentBuilder.generated trackEntityCount=\(totalCount) monacoRoadEntityCount=\(roadCount) genericRoadEntityCount=0")

        return TrackEnvironmentBuildResult(
            root: root,
            startLights: startLights,
            pitCrew: pitCrew,
            builderName: "TryOn3DTrackBuilder.Monaco",
            routePointCount: MonacoTrackLayout.routePointCount,
            monacoRoadEntityCount: roadCount,
            genericRoadEntityCount: 0
        )
    }

    private static func countNamedEntities(in root: Entity, containing token: String) -> Int {
        var count = 0
        var stack = [root]
        while !stack.isEmpty {
            let entity = stack.removeLast()
            if entity.name.contains(token) { count += 1 }
            stack.append(contentsOf: entity.children)
        }
        return count
    }

    private static func addMonacoKerbs(to root: Entity, spline: TrackSpline) {
        var red = PhysicallyBasedMaterial()
        red.baseColor = .init(tint: UIColor(red: 0.68, green: 0.055, blue: 0.075, alpha: 1))
        red.roughness = 0.82
        red.metallic = 0.0
        var white = PhysicallyBasedMaterial()
        white.baseColor = .init(tint: UIColor(red: 0.84, green: 0.83, blue: 0.79, alpha: 1))
        white.roughness = 0.86
        white.metallic = 0.0
        let segmentDepth = max(3.0, spline.totalLength / Float(spline.samples.count) * 5.2)
        let mesh = StaticMeshCache.box(width: 1.15, height: 0.12, depth: segmentDepth)
        for i in stride(from: 0, to: spline.samples.count, by: 5) {
            let sample = spline.samples[i]
            guard sample.curvature > 0.045 else { continue }
            let yaw = atan2(sample.tangent.x, sample.tangent.z)
            let material = (i / 5) % 2 == 0 ? red : white
            for side in [-1.0 as Float, 1.0 as Float] {
                let kerb = ModelEntity(mesh: mesh, materials: [material])
                kerb.name = "MonacoStripedKerb"
                kerb.position = sample.position + sample.right * side * (spline.trackWidth * 0.5 + 0.55) + SIMD3<Float>(0, 0.055, 0)
                kerb.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
                root.addChild(kerb)
            }
        }
    }

    private static func addMonacoSidewalks(to root: Entity, spline: TrackSpline) {
        var concrete = PhysicallyBasedMaterial()
        concrete.baseColor = .init(tint: UIColor(red: 0.39, green: 0.38, blue: 0.35, alpha: 1))
        concrete.roughness = 0.9
        let inner = spline.trackWidth * 0.5 + 2.8
        let outer = spline.trackWidth * 0.5 + 8.0
        for side in [-1.0 as Float, 1.0 as Float] {
            if let sidewalkMesh = generateRibbonMesh(spline: spline, innerOffset: side * inner, outerOffset: side * outer, y: -0.02, closed: true) {
                let sidewalk = ModelEntity(mesh: sidewalkMesh, materials: [concrete])
                sidewalk.name = "MonacoCitySidewalk"
                root.addChild(sidewalk)
            }
        }

        let tileMaterial = UnlitMaterial(color: UIColor(red: 0.52, green: 0.49, blue: 0.43, alpha: 0.72))
        var seams: [MonacoBoxInstance] = []
        for i in stride(from: 4, to: spline.samples.count, by: 12) {
            let sample = spline.samples[i]
            for side in [-1.0 as Float, 1.0 as Float] {
                seams.append(
                    MonacoBoxInstance(
                        center: sample.position + sample.right * side * (spline.trackWidth * 0.5 + 5.4) + SIMD3<Float>(0, 0.005, 0),
                        size: SIMD3<Float>(4.8, 0.018, 0.07),
                        yaw: atan2(sample.tangent.x, sample.tangent.z)
                    )
                )
            }
        }
        addMonacoBoxBatch(to: root, boxes: seams, cacheKey: "sidewalk-joints", name: "MonacoSidewalkJoints", material: tileMaterial)
    }

    private static func addMonacoArmcoAndFencing(to root: Entity, spline: TrackSpline) {
        let armco = SimpleMaterial(color: UIColor(red: 0.43, green: 0.47, blue: 0.50, alpha: 1), roughness: 0.38, isMetallic: true)
        let postMaterial = SimpleMaterial(color: UIColor(red: 0.32, green: 0.35, blue: 0.38, alpha: 1), roughness: 0.48, isMetallic: true)
        let fenceMaterial = SimpleMaterial(color: UIColor(red: 0.42, green: 0.49, blue: 0.53, alpha: 0.56), roughness: 0.62, isMetallic: true)

        for side in [-1.0 as Float, 1.0 as Float] {
            if let lowerRail = generateVerticalRibbonMesh(spline: spline, offset: side * 5.15, lowerY: 0.28, upperY: 0.55) {
                let entity = ModelEntity(mesh: lowerRail, materials: [armco])
                entity.name = "MonacoArmcoRail"
                root.addChild(entity)
            }
            if let upperRail = generateVerticalRibbonMesh(spline: spline, offset: side * 5.15, lowerY: 0.58, upperY: 0.88) {
                let entity = ModelEntity(mesh: upperRail, materials: [armco])
                entity.name = "MonacoArmcoRail"
                root.addChild(entity)
            }
            if let fenceMesh = generateVerticalRibbonMesh(spline: spline, offset: side * 6.05, lowerY: 0.86, upperY: 3.15) {
                let fence = ModelEntity(mesh: fenceMesh, materials: [fenceMaterial])
                fence.name = "MonacoSafetyFence"
                root.addChild(fence)
            }

            for i in stride(from: 0, to: spline.samples.count, by: 5) {
                let sample = spline.samples[i]
                let yaw = atan2(sample.tangent.x, sample.tangent.z)
                let post = ModelEntity(mesh: StaticMeshCache.box(width: 0.22, height: 0.92, depth: 0.24), materials: [postMaterial])
                post.name = "MonacoArmcoSupport"
                post.position = sample.position + sample.right * side * 5.15 + SIMD3<Float>(0, 0.46, 0)
                post.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
                root.addChild(post)

                let fencePost = ModelEntity(mesh: StaticMeshCache.box(width: 0.10, height: 2.35, depth: 0.12), materials: [postMaterial])
                fencePost.name = "MonacoFenceSupport"
                fencePost.position = sample.position + sample.right * side * 6.05 + SIMD3<Float>(0, 2.03, 0)
                fencePost.orientation = post.orientation
                root.addChild(fencePost)
            }
        }
    }

    private static func addMonacoRoadMarkings(to root: Entity, spline: TrackSpline) {
        let white = UnlitMaterial(color: UIColor(red: 0.84, green: 0.84, blue: 0.80, alpha: 0.92))
        let yellow = UnlitMaterial(color: UIColor(red: 0.82, green: 0.68, blue: 0.30, alpha: 0.95))
        let dashDepth = max(2.0, spline.totalLength / Float(spline.samples.count) * 2.5)
        let dashMesh = StaticMeshCache.box(width: 0.13, height: 0.025, depth: dashDepth)

        for i in stride(from: 4, to: spline.samples.count, by: 12) {
            let sample = spline.samples[i]
            guard sample.curvature < 0.19 else { continue }
            let dash = ModelEntity(mesh: dashMesh, materials: [white])
            dash.name = "MonacoRoadCenterMarking"
            dash.position = sample.position + SIMD3<Float>(0, 0.038, 0)
            dash.orientation = simd_quatf(angle: atan2(sample.tangent.x, sample.tangent.z), axis: SIMD3<Float>(0, 1, 0))
            root.addChild(dash)
        }

        let start = spline.sample(at: 0)
        for slot in 0..<6 {
            let grid = ModelEntity(mesh: StaticMeshCache.box(width: 1.75, height: 0.025, depth: 3.0), materials: [white])
            grid.name = "MonacoStartingGridMark"
            let lateral = Float(slot - 3) * 2.25
            grid.position = start.position + start.right * lateral + start.tangent * -4.0 + SIMD3<Float>(0, 0.04, 0)
            grid.orientation = simd_quatf(angle: atan2(start.tangent.x, start.tangent.z), axis: SIMD3<Float>(0, 1, 0))
            root.addChild(grid)
        }

        for i in stride(from: Int(Float(spline.samples.count) * 0.86), to: spline.samples.count, by: 10) {
            let sample = spline.samples[i % spline.samples.count]
            let pitLine = ModelEntity(mesh: dashMesh, materials: [yellow])
            pitLine.name = "MonacoPitLaneMarking"
            pitLine.position = sample.position + sample.right * (spline.pitOffset + 2.7) + SIMD3<Float>(0, 0.04, 0)
            pitLine.orientation = simd_quatf(angle: atan2(sample.tangent.x, sample.tangent.z), axis: SIMD3<Float>(0, 1, 0))
            root.addChild(pitLine)
        }
    }

    private static func addMonacoArchitecture(to root: Entity, spline: TrackSpline) {
        let facades = [
            UIColor(red: 0.70, green: 0.64, blue: 0.54, alpha: 1),
            UIColor(red: 0.80, green: 0.75, blue: 0.65, alpha: 1),
            UIColor(red: 0.66, green: 0.68, blue: 0.65, alpha: 1),
            UIColor(red: 0.75, green: 0.62, blue: 0.50, alpha: 1)
        ]
        let roofMaterial = SimpleMaterial(color: UIColor(red: 0.34, green: 0.30, blue: 0.27, alpha: 1), roughness: 0.92, isMetallic: false)
        let glass = SimpleMaterial(color: UIColor(red: 0.10, green: 0.24, blue: 0.31, alpha: 1), roughness: 0.28, isMetallic: true)
        let balcony = SimpleMaterial(color: UIColor(red: 0.79, green: 0.76, blue: 0.69, alpha: 1), roughness: 0.72, isMetallic: false)
        var facadeBatches = Array(repeating: [MonacoBoxInstance](), count: facades.count)
        var roofBatch: [MonacoBoxInstance] = []
        var glassBatch: [MonacoBoxInstance] = []
        var balconyBatch: [MonacoBoxInstance] = []
        var railingBatch: [MonacoBoxInstance] = []

        for i in stride(from: 10, to: spline.samples.count, by: 24) {
            let sample = spline.samples[i]
            var side: Float = (i / 24).isMultiple(of: 2) ? -1 : 1
            let height = 11.0 + Float((i / 24) % 4) * 2.8
            let width: Float = 11.5
            let depth: Float = 10.0
            let yaw = atan2(sample.tangent.x, sample.tangent.z)
            let offset = spline.trackWidth * 0.5 + 14.5
            var origin = sample.position + sample.right * side * offset
            let otherOrigin = sample.position - sample.right * side * offset
            if monacoBuildingClearance(otherOrigin, spline: spline) > monacoBuildingClearance(origin, spline: spline) {
                side *= -1
                origin = otherOrigin
            }
            guard monacoBuildingClearance(origin, spline: spline) > hypot(width * 0.5, depth * 0.5) + spline.trackWidth * 0.5 + 1.0 else {
                continue
            }
            let colorIndex = (i / 24) % facades.count
            facadeBatches[colorIndex].append(MonacoBoxInstance(center: origin + SIMD3<Float>(0, height * 0.5, 0), size: SIMD3<Float>(width, height, depth), yaw: yaw))
            roofBatch.append(MonacoBoxInstance(center: origin + SIMD3<Float>(0, height + 0.18, 0), size: SIMD3<Float>(width + 0.45, 0.38, depth + 0.45), yaw: yaw))

            let floors = max(2, Int(height / 3.2))
            for floor in 1...floors {
                let y = Float(floor) * height / Float(floors + 1)
                for column in -1...1 {
                    let z = Float(column) * 2.85
                    glassBatch.append(MonacoBoxInstance(center: origin + rotateMonacoPoint(SIMD3<Float>(width * 0.5 + 0.08, y, z), yaw: yaw), size: SIMD3<Float>(0.12, 1.15, 1.45), yaw: yaw))
                    balconyBatch.append(MonacoBoxInstance(center: origin + rotateMonacoPoint(SIMD3<Float>(width * 0.5 + 0.38, y - 0.72, z), yaw: yaw), size: SIMD3<Float>(0.9, 0.12, 1.8), yaw: yaw))
                    railingBatch.append(MonacoBoxInstance(center: origin + rotateMonacoPoint(SIMD3<Float>(width * 0.5 + 0.78, y - 0.42, z), yaw: yaw), size: SIMD3<Float>(0.08, 0.62, 1.8), yaw: yaw))
                }
            }
        }

        for (index, boxes) in facadeBatches.enumerated() {
            addMonacoBoxBatch(to: root, boxes: boxes, cacheKey: "residential-facade-\(index)", name: "MonacoResidentialFacades", material: SimpleMaterial(color: facades[index], roughness: 0.84, isMetallic: false))
        }
        addMonacoBoxBatch(to: root, boxes: roofBatch, cacheKey: "residential-roofs", name: "MonacoResidentialRoofs", material: roofMaterial)
        addMonacoBoxBatch(to: root, boxes: glassBatch, cacheKey: "residential-windows", name: "MonacoResidentialWindows", material: glass)
        addMonacoBoxBatch(to: root, boxes: balconyBatch, cacheKey: "residential-balconies", name: "MonacoResidentialBalconies", material: balcony)
        addMonacoBoxBatch(to: root, boxes: railingBatch, cacheKey: "residential-balcony-rails", name: "MonacoResidentialBalconyRails", material: balcony)

        addMonacoLandmark(to: root, spline: spline, fraction: 0.68, side: 1, name: "MonacoCasino", width: 19, height: 15, depth: 17, color: UIColor(red: 0.78, green: 0.72, blue: 0.60, alpha: 1))
        addMonacoLandmark(to: root, spline: spline, fraction: 0.55, side: -1, name: "FairmontHotel", width: 22, height: 19, depth: 18, color: UIColor(red: 0.80, green: 0.73, blue: 0.62, alpha: 1))
        addMonacoLandmark(to: root, spline: spline, fraction: 0.92, side: -1, name: "SainteDevoteBuildings", width: 15, height: 13, depth: 14, color: UIColor(red: 0.73, green: 0.67, blue: 0.56, alpha: 1))
    }

    private static func monacoBuildingClearance(_ point: SIMD3<Float>, spline: TrackSpline) -> Float {
        spline.samples.reduce(Float.greatestFiniteMagnitude) { distance, sample in
            min(distance, simd_distance(point, sample.position))
        }
    }

    private static func rotateMonacoPoint(_ point: SIMD3<Float>, yaw: Float) -> SIMD3<Float> {
        let rotation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
        return simd_act(rotation, point)
    }

    private static func addMonacoBoxBatch<M: RealityKit.Material>(
        to root: Entity,
        boxes: [MonacoBoxInstance],
        cacheKey: String,
        name: String,
        material: M
    ) {
        guard !boxes.isEmpty else { return }
        let mesh: MeshResource
        if let cached = StaticMeshCache.monacoBatches[cacheKey] {
            mesh = cached
        } else {
            let corners: [[Int]] = [
                [4, 5, 6, 7], [1, 0, 3, 2], [5, 1, 2, 6],
                [0, 4, 7, 3], [3, 7, 6, 2], [0, 1, 5, 4]
            ]
            let faceNormals: [SIMD3<Float>] = [
                SIMD3<Float>(0, 0, 1), SIMD3<Float>(0, 0, -1),
                SIMD3<Float>(1, 0, 0), SIMD3<Float>(-1, 0, 0),
                SIMD3<Float>(0, 1, 0), SIMD3<Float>(0, -1, 0)
            ]
            var positions: [SIMD3<Float>] = []
            var normals: [SIMD3<Float>] = []
            var indices: [UInt32] = []
            positions.reserveCapacity(boxes.count * 24)
            normals.reserveCapacity(boxes.count * 24)
            indices.reserveCapacity(boxes.count * 72)

            for box in boxes {
                let half = box.size * 0.5
                let localCorners = [
                    SIMD3<Float>(-half.x, -half.y, -half.z), SIMD3<Float>(half.x, -half.y, -half.z),
                    SIMD3<Float>(half.x, half.y, -half.z), SIMD3<Float>(-half.x, half.y, -half.z),
                    SIMD3<Float>(-half.x, -half.y, half.z), SIMD3<Float>(half.x, -half.y, half.z),
                    SIMD3<Float>(half.x, half.y, half.z), SIMD3<Float>(-half.x, half.y, half.z)
                ]
                let rotation = simd_quatf(angle: box.yaw, axis: SIMD3<Float>(0, 1, 0))
                for face in corners.indices {
                    let base = UInt32(positions.count)
                    for corner in corners[face] {
                        positions.append(box.center + simd_act(rotation, localCorners[corner]))
                        normals.append(simd_act(rotation, faceNormals[face]))
                    }
                    indices.append(contentsOf: [
                        base, base + 1, base + 2, base, base + 2, base + 3,
                        base, base + 2, base + 1, base, base + 3, base + 2
                    ])
                }
            }

            var descriptor = MeshDescriptor(name: "MonacoStaticBatch_\(cacheKey)")
            descriptor.positions = MeshBuffer(positions)
            descriptor.normals = MeshBuffer(normals)
            descriptor.primitives = .triangles(indices)
            guard let generated = try? MeshResource.generate(from: [descriptor]) else {
                NSLog("[MONACO DEBUG] StaticBatchGenerationFailed name=%@", cacheKey)
                return
            }
            StaticMeshCache.monacoBatches[cacheKey] = generated
            mesh = generated
        }

        let entity = ModelEntity(mesh: mesh, materials: [material as any RealityKit.Material])
        entity.name = name
        root.addChild(entity)
    }

    private static func addMonacoLandmark(
        to root: Entity,
        spline: TrackSpline,
        fraction: Float,
        side: Float,
        name: String,
        width: Float,
        height: Float,
        depth: Float,
        color: UIColor
    ) {
        let sample = spline.sample(at: fraction)
        let offset = spline.trackWidth * 0.5 + 19.0
        let first = sample.position + sample.right * side * offset
        let other = sample.position - sample.right * side * offset
        let landmarkPosition = monacoBuildingClearance(first, spline: spline) >= monacoBuildingClearance(other, spline: spline) ? first : other
        guard monacoBuildingClearance(landmarkPosition, spline: spline) > hypot(width * 0.5, depth * 0.5) + spline.trackWidth * 0.5 + 1.0 else {
            return
        }
        let landmark = Entity()
        landmark.name = name
        landmark.position = landmarkPosition
        landmark.orientation = simd_quatf(angle: atan2(sample.tangent.x, sample.tangent.z), axis: SIMD3<Float>(0, 1, 0))

        let facade = SimpleMaterial(color: color, roughness: 0.78, isMetallic: false)
        let roof = SimpleMaterial(color: UIColor(red: 0.38, green: 0.31, blue: 0.25, alpha: 1), roughness: 0.86, isMetallic: false)
        let body = ModelEntity(mesh: StaticMeshCache.box(width: width, height: height, depth: depth), materials: [facade])
        body.position = SIMD3<Float>(0, height * 0.5, 0)
        landmark.addChild(body)
        let roofModel = ModelEntity(mesh: StaticMeshCache.box(width: width + 0.6, height: 0.5, depth: depth + 0.6), materials: [roof])
        roofModel.position = SIMD3<Float>(0, height + 0.25, 0)
        landmark.addChild(roofModel)

        if name == "MonacoCasino" {
            let dome = ModelEntity(
                mesh: MeshResource.generateSphere(radius: 3.9),
                materials: [SimpleMaterial(color: UIColor(red: 0.52, green: 0.25, blue: 0.18, alpha: 1), roughness: 0.48, isMetallic: false)]
            )
            dome.scale = SIMD3<Float>(1.0, 0.58, 1.0)
            dome.position = SIMD3<Float>(0, height + 2.3, 0)
            landmark.addChild(dome)
            let pediment = ModelEntity(
                mesh: StaticMeshCache.box(width: width + 2.0, height: 2.0, depth: 1.4),
                materials: [SimpleMaterial(color: UIColor(red: 0.87, green: 0.82, blue: 0.69, alpha: 1), roughness: 0.72, isMetallic: false)]
            )
            pediment.position = SIMD3<Float>(0, height * 0.72, depth * 0.5 + 0.55)
            landmark.addChild(pediment)
            for z in stride(from: -6.0 as Float, through: 6.0, by: 3.0) {
                let column = ModelEntity(mesh: StaticMeshCache.box(width: 0.48, height: 6.2, depth: 0.48), materials: [roof])
                column.position = SIMD3<Float>(width * 0.5 + 0.18, 3.1, z)
                landmark.addChild(column)
            }
        } else if name == "FairmontHotel" {
            for tier in 0..<3 {
                let tierWidth = width + Float(tier) * 3.5
                let tierDepth = depth + Float(tier) * 2.5
                let terrace = ModelEntity(mesh: StaticMeshCache.box(width: tierWidth, height: 0.38, depth: tierDepth), materials: [roof])
                terrace.position = SIMD3<Float>(0, Float(tier) * 5.2 + 0.24, 0)
                landmark.addChild(terrace)
            }
            for z in stride(from: -7.0 as Float, through: 7.0, by: 3.5) {
                let window = ModelEntity(mesh: StaticMeshCache.box(width: 0.14, height: 2.2, depth: 1.6), materials: [SimpleMaterial(color: UIColor(red: 0.12, green: 0.26, blue: 0.32, alpha: 1), roughness: 0.3, isMetallic: true)])
                window.position = SIMD3<Float>(width * 0.5 + 0.1, height * 0.72, z)
                landmark.addChild(window)
            }
        } else if name == "SainteDevoteBuildings" {
            let awning = SimpleMaterial(color: UIColor(red: 0.55, green: 0.12, blue: 0.11, alpha: 1), roughness: 0.78, isMetallic: false)
            for z in stride(from: -5.0 as Float, through: 5.0, by: 2.5) {
                let canopy = ModelEntity(mesh: StaticMeshCache.box(width: 4.2, height: 0.18, depth: 1.8), materials: [awning])
                canopy.position = SIMD3<Float>(width * 0.5 + 1.2, 3.8, z)
                landmark.addChild(canopy)
            }
        }
        root.addChild(landmark)
    }

    // MARK: - Ribbon Mesh Generator

    private static func generateVerticalRibbonMesh(spline: TrackSpline, offset: Float, lowerY: Float, upperY: Float) -> MeshResource? {
        let count = spline.samples.count
        guard count > 2 else { return nil }
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var triangles: [UInt32] = []
        positions.reserveCapacity(count * 2)
        normals.reserveCapacity(count * 2)
        triangles.reserveCapacity(count * 12)

        for sample in spline.samples {
            let normal = sample.right * (offset >= 0 ? 1 : -1)
            let base = sample.position + sample.right * offset
            positions.append(base + SIMD3<Float>(0, lowerY, 0))
            positions.append(base + SIMD3<Float>(0, upperY, 0))
            normals.append(normal)
            normals.append(normal)
        }

        for i in 0..<count {
            let next = (i + 1) % count
            let low = UInt32(i * 2)
            let high = low + 1
            let nextLow = UInt32(next * 2)
            let nextHigh = nextLow + 1
            triangles.append(contentsOf: [low, high, nextLow, high, nextHigh, nextLow])
            triangles.append(contentsOf: [low, nextLow, high, high, nextLow, nextHigh])
        }

        var descriptor = MeshDescriptor(name: "MonacoVerticalRibbon")
        descriptor.positions = MeshBuffer(positions)
        descriptor.normals = MeshBuffer(normals)
        descriptor.primitives = .triangles(triangles)
        return try? MeshResource.generate(from: [descriptor])
    }

    private static func generateRibbonMesh(
        spline: TrackSpline,
        innerOffset: Float,
        outerOffset: Float,
        y: Float,
        closed: Bool,
        rangeIndices: [Int]? = nil,
        pitLane: Bool = false
    ) -> MeshResource? {
        let count = spline.samples.count
        let indices = rangeIndices ?? Array(0..<count)
        guard indices.count >= 2 else { return nil }

        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var triangles: [UInt32] = []

        for idx in indices {
            let s = spline.samples[idx % count]
            let centerOffset: Float = pitLane ? spline.pitOffset : 0
            let pInner = s.position + s.right * (centerOffset + innerOffset) + SIMD3<Float>(0, y, 0)
            let pOuter = s.position + s.right * (centerOffset + outerOffset) + SIMD3<Float>(0, y, 0)
            positions.append(pInner)
            positions.append(pOuter)
            normals.append(SIMD3<Float>(0, 1, 0))
            normals.append(SIMD3<Float>(0, 1, 0))
        }

        let segCount = closed ? indices.count : (indices.count - 1)
        for i in 0..<segCount {
            let i0 = UInt32(i * 2)
            let i1 = UInt32(i * 2 + 1)
            let nextBase = ((i + 1) % indices.count) * 2
            let i2 = UInt32(nextBase)
            let i3 = UInt32(nextBase + 1)

            // Upward-facing winding
            triangles.append(contentsOf: [i0, i2, i1])
            triangles.append(contentsOf: [i1, i2, i3])
            // Reverse winding fallback so double-sided visibility never culls
            triangles.append(contentsOf: [i0, i1, i2])
            triangles.append(contentsOf: [i1, i3, i2])
        }

        var descriptor = MeshDescriptor(name: "TrackRibbon")
        descriptor.positions = MeshBuffer(positions)
        descriptor.normals = MeshBuffer(normals)
        descriptor.primitives = .triangles(triangles)
        return try? MeshResource.generate(from: [descriptor])
    }

    // MARK: - Kerbs & Barriers

    private static func addCornerKerbs(to root: Entity, spline: TrackSpline, halfWidth: Float) {
        let kerbRed = UnlitMaterial(color: UIColor(red: 0.92, green: 0.05, blue: 0.12, alpha: 1.0))
        let kerbWhite = UnlitMaterial(color: UIColor.white)
        let kerbMesh = MeshResource.generateBox(width: 1.05, height: 0.07, depth: 1.55)

        for i in stride(from: 0, to: spline.samples.count, by: 2) {
            let s = spline.samples[i]
            guard s.curvature > 0.28 else { continue }
            let mat = (i / 2) % 2 == 0 ? kerbRed : kerbWhite
            let yaw = atan2(s.tangent.x, s.tangent.z)

            for side in [-1.0 as Float, 1.0 as Float] {
                let kerb = ModelEntity(mesh: kerbMesh, materials: [mat])
                kerb.position = s.position + s.right * (side * (halfWidth + 0.45)) + SIMD3<Float>(0, 0.035, 0)
                kerb.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
                root.addChild(kerb)
            }
        }
    }

    private static func addSafetyBarriers(to root: Entity, spline: TrackSpline) {
        var barrierMat = SimpleMaterial()
        barrierMat.color = .init(tint: UIColor(red: 0.30, green: 0.32, blue: 0.37, alpha: 1.0))
        barrierMat.metallic = 0.65
        barrierMat.roughness = 0.4

        let redRailMat = UnlitMaterial(color: UIColor(red: 0.92, green: 0.05, blue: 0.12, alpha: 1.0))

        let postMesh = MeshResource.generateBox(width: 0.45, height: 0.85, depth: 3.1)
        let railMesh = MeshResource.generateBox(width: 0.50, height: 0.14, depth: 3.1)

        // Outer barrier every 4 samples; inner barrier skipping pit-lane zone [0.87..1.0, 0..0.11]
        for i in stride(from: 0, to: spline.samples.count, by: 3) {
            let s = spline.samples[i]
            let yaw = atan2(s.tangent.x, s.tangent.z)
            let isPitZone = s.s >= 0.87 || s.s <= 0.11

            // Left / inside barrier
            let leftWall = ModelEntity(mesh: postMesh, materials: [barrierMat])
            leftWall.position = s.position - s.right * (spline.trackWidth * 0.82) + SIMD3<Float>(0, 0.42, 0)
            leftWall.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
            root.addChild(leftWall)

            // Outer barrier (pushed out around pit lane)
            let outerDist = isPitZone ? (spline.pitOffset + 3.8) : (spline.trackWidth * 0.82)
            let rightWall = ModelEntity(mesh: postMesh, materials: [barrierMat])
            rightWall.position = s.position + s.right * outerDist + SIMD3<Float>(0, 0.42, 0)
            rightWall.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
            root.addChild(rightWall)

            if s.curvature > 0.36 {
                let topRail = ModelEntity(mesh: railMesh, materials: [redRailMat])
                topRail.position = rightWall.position + SIMD3<Float>(0, 0.46, 0)
                topRail.orientation = rightWall.orientation
                root.addChild(topRail)
            }
        }
    }

    // MARK: - Pit Lane & Pit Box

    private static func addPitLane(to root: Entity, spline: TrackSpline) {
        let count = spline.samples.count
        let startIdx = Int(0.88 * Float(count))
        let endIdx = count + Int(0.10 * Float(count))
        let pitIndices = Array(startIdx...endIdx)

        if let pitMesh = generateRibbonMesh(spline: spline, innerOffset: -2.4, outerOffset: 2.4, y: 0.025, closed: false, rangeIndices: pitIndices, pitLane: true) {
            var pitMat = SimpleMaterial()
            pitMat.color = .init(tint: UIColor(red: 0.16, green: 0.17, blue: 0.21, alpha: 1.0))
            pitMat.roughness = 0.72
            root.addChild(ModelEntity(mesh: pitMesh, materials: [pitMat]))
        }

        // Pit box painted pad at s = 0.97
        let box = spline.pitBoxPose
        let yaw = atan2(box.tangent.x, box.tangent.z)
        let boxMat = UnlitMaterial(color: UIColor(red: 0.92, green: 0.05, blue: 0.12, alpha: 0.85))
        let boxPad = ModelEntity(mesh: MeshResource.generateBox(width: 3.1, height: 0.04, depth: 5.4), materials: [boxMat])
        boxPad.position = box.position + SIMD3<Float>(0, 0.03, 0)
        boxPad.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
        root.addChild(boxPad)

        // Pit garage shelter next to pit box
        var garageMat = SimpleMaterial()
        garageMat.color = .init(tint: UIColor(red: 0.10, green: 0.10, blue: 0.13, alpha: 1.0))
        let garage = ModelEntity(mesh: MeshResource.generateBox(width: 3.2, height: 2.2, depth: 8.5), materials: [garageMat])
        garage.position = box.position + box.right * 4.4 + SIMD3<Float>(0, 1.1, 0)
        garage.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
        root.addChild(garage)
    }

    // MARK: - Start / Finish Gantry

    private static func addStartFinishGantry(to root: Entity, spline: TrackSpline) -> [ModelEntity] {
        let s0 = spline.sample(at: 0.0)
        let yaw = atan2(s0.tangent.x, s0.tangent.z)
        let rot = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))

        // Chequered start/finish line across track
        let tileW = spline.trackWidth / 8.0
        let whiteMat = UnlitMaterial(color: .white)
        let blackMat = UnlitMaterial(color: UIColor(red: 0.06, green: 0.06, blue: 0.08, alpha: 1.0))
        let tileMesh = MeshResource.generateBox(width: tileW, height: 0.035, depth: 0.75)

        for row in 0..<2 {
            for col in 0..<8 {
                let isWhite = (row + col) % 2 == 0
                let tile = ModelEntity(mesh: tileMesh, materials: [isWhite ? whiteMat : blackMat])
                let lateral = -spline.trackWidth * 0.5 + tileW * (Float(col) + 0.5)
                let fore = (Float(row) - 0.5) * 0.78
                tile.position = s0.position + s0.right * lateral + s0.tangent * fore + SIMD3<Float>(0, 0.025, 0)
                tile.orientation = rot
                root.addChild(tile)
            }
        }

        // Gantry pillars & crossbar
        var gantryMat = SimpleMaterial()
        gantryMat.color = .init(tint: UIColor(red: 0.15, green: 0.16, blue: 0.20, alpha: 1.0))
        gantryMat.metallic = 0.7

        let pillarMesh = MeshResource.generateBox(width: 0.45, height: 5.2, depth: 0.45)
        for side in [-1.0 as Float, 1.0 as Float] {
            let pillar = ModelEntity(mesh: pillarMesh, materials: [gantryMat])
            pillar.position = s0.position + s0.right * (side * (spline.trackWidth * 0.5 + 0.7)) + SIMD3<Float>(0, 2.6, 0)
            pillar.orientation = rot
            root.addChild(pillar)
        }

        let beam = ModelEntity(
            mesh: MeshResource.generateBox(width: spline.trackWidth + 2.0, height: 0.85, depth: 0.55),
            materials: [gantryMat]
        )
        beam.position = s0.position + SIMD3<Float>(0, 5.0, 0)
        beam.orientation = rot
        root.addChild(beam)

        // Five overhead starting gantry lights
        var lights: [ModelEntity] = []
        let lightMat = UnlitMaterial(color: UIColor(red: 0.92, green: 0.05, blue: 0.12, alpha: 1.0))
        let lightMesh = MeshResource.generateSphere(radius: 0.22)
        for i in 0..<5 {
            let light = ModelEntity(mesh: lightMesh, materials: [lightMat])
            let offset = Float(i - 2) * 1.15
            light.position = s0.position + s0.right * offset - s0.tangent * 0.32 + SIMD3<Float>(0, 4.85, 0)
            root.addChild(light)
            lights.append(light)
        }

        return lights
    }

    // MARK: - Trackside Details

    private static func addTracksideDetails(to root: Entity, spline: TrackSpline) {
        var standMat = SimpleMaterial()
        standMat.color = .init(tint: UIColor(red: 0.16, green: 0.17, blue: 0.22, alpha: 1.0))
        let roofMat = UnlitMaterial(color: UIColor(red: 0.92, green: 0.05, blue: 0.12, alpha: 0.85))
        var towerMat = SimpleMaterial()
        towerMat.color = .init(tint: UIColor(red: 0.45, green: 0.48, blue: 0.54, alpha: 1.0))

        // Grandstands on main straight and mid-lap straight
        for frac in [0.04 as Float, 0.48 as Float] {
            let s = spline.sample(at: frac)
            let yaw = atan2(s.tangent.x, s.tangent.z)
            let rot = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))

            let stand = ModelEntity(mesh: MeshResource.generateBox(width: 5.5, height: 3.4, depth: 18.0), materials: [standMat])
            stand.position = s.position - s.right * (spline.trackWidth * 1.55) + SIMD3<Float>(0, 1.7, 0)
            stand.orientation = rot
            root.addChild(stand)

            let roof = ModelEntity(mesh: MeshResource.generateBox(width: 6.2, height: 0.3, depth: 18.4), materials: [roofMat])
            roof.position = stand.position + SIMD3<Float>(0, 1.9, 0)
            roof.orientation = rot
            root.addChild(roof)
        }

        // Floodlight towers spaced around circuit
        let poleMesh = MeshResource.generateCylinder(height: 9.0, radius: 0.2)
        let lampMesh = MeshResource.generateBox(width: 1.5, height: 0.7, depth: 0.4)
        let lampMat = UnlitMaterial(color: UIColor(white: 0.95, alpha: 1.0))

        for frac in stride(from: 0.12 as Float, to: 0.92 as Float, by: 0.20) {
            let s = spline.sample(at: frac)
            let pole = ModelEntity(mesh: poleMesh, materials: [towerMat])
            pole.position = s.position + s.right * (spline.trackWidth * 1.45) + SIMD3<Float>(0, 4.5, 0)
            root.addChild(pole)

            let lamp = ModelEntity(mesh: lampMesh, materials: [lampMat])
            lamp.position = pole.position + SIMD3<Float>(0, 4.6, 0)
            lamp.look(at: s.position, from: lamp.position, relativeTo: nil)
            root.addChild(lamp)
        }
    }

    // MARK: - Pit Crew

    private static func addPitCrew(to root: Entity, spline: TrackSpline) -> [Entity] {
        let box = spline.pitBoxPose
        let yaw = atan2(box.tangent.x, box.tangent.z)
        let rot = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))

        let suitMat = UnlitMaterial(color: UIColor(red: 0.92, green: 0.05, blue: 0.12, alpha: 1.0))
        let helmetMat = UnlitMaterial(color: .white)
        let bodyMesh = MeshResource.generateCylinder(height: 1.25, radius: 0.24)
        let headMesh = MeshResource.generateSphere(radius: 0.18)

        // 4 crew positions (front-left, front-right, rear-left, rear-right)
        let offsets: [(lateral: Float, fore: Float)] = [
            (-1.9, 1.25), (1.9, 1.25), (-1.9, -1.25), (1.9, -1.25)
        ]

        var crew: [Entity] = []
        for off in offsets {
            let member = Entity()
            let body = ModelEntity(mesh: bodyMesh, materials: [suitMat])
            body.position = SIMD3<Float>(0, 0.62, 0)
            let head = ModelEntity(mesh: headMesh, materials: [helmetMat])
            head.position = SIMD3<Float>(0, 1.40, 0)
            member.addChild(body)
            member.addChild(head)

            member.position = box.position + box.right * off.lateral + box.tangent * off.fore
            member.orientation = rot
            member.isEnabled = false
            root.addChild(member)
            crew.append(member)
        }
        return crew
    }
}
