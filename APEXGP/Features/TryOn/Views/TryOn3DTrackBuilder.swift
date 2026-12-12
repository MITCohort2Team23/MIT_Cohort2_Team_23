<<<<<<< HEAD
//
//  TryOn3DTrackBuilder.swift
//  f1
//
//  Arc-length track spline + textured procedural RealityKit 3D circuit environment builder.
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

    var isUsable: Bool {
        samples.count >= 16 && totalLength > 10
    }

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

        // Helper for 2D XZ segment-segment intersection (detects figure-8 crossovers like Suzuka)
        func segmentsIntersectXZ(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>, _ d: SIMD3<Float>) -> Bool {
            func ccw(_ p1: SIMD3<Float>, _ p2: SIMD3<Float>, _ p3: SIMD3<Float>) -> Bool {
                (p3.z - p1.z) * (p2.x - p1.x) > (p2.z - p1.z) * (p3.x - p1.x)
            }
            return ccw(a, c, d) != ccw(b, c, d) && ccw(a, b, c) != ccw(a, b, d)
        }

        func cyclicIndexDist(_ a: Int, _ b: Int) -> Int {
            let d = abs(a - b)
            return min(d, sampleCount - d)
        }

        // 1. Detect true figure-8 crossover (e.g. Japanese GP / Suzuka)
        var crossingPair: (lower: Int, upper: Int)? = nil
        outerSearch: for i in 0..<max(0, sampleCount - 35) {
            let a = positions[i]
            let b = positions[(i + 1) % sampleCount]
            let dir1 = simd_normalize(SIMD2<Float>(b.x - a.x, b.z - a.z))
            for j in (i + 35)..<sampleCount {
                if sampleCount - (j - i) < 35 { continue }
                let c = positions[j]
                let d = positions[(j + 1) % sampleCount]
                if segmentsIntersectXZ(a, b, c, d) {
                    let dir2 = simd_normalize(SIMD2<Float>(d.x - c.x, d.z - c.z))
                    // True bridge crossing has a clear angle (> 30 deg), not a parallel hairpin seam
                    if abs(simd_dot(dir1, dir2)) < 0.86 {
                        // Keep the pit-zone / start-finish side at y = 0; elevate the opposite span
                        let iDistToPit = min(i, sampleCount - i)
                        let jDistToPit = min(j, sampleCount - j)
                        crossingPair = iDistToPit <= jDistToPit ? (i, j) : (j, i)
                        break outerSearch
                    }
                }
            }
        }

        // 2. Adaptive worldScale for tight/narrow circuits so parallel straights & barriers never overlap
        var minNonCrossingDist: Float = .greatestFiniteMagnitude
        for i in stride(from: 0, to: sampleCount, by: 2) {
            for j in stride(from: i + 24, to: sampleCount, by: 2) {
                if sampleCount - (j - i) < 24 { continue }
                if let cross = crossingPair {
                    if (cyclicIndexDist(i, cross.lower) < 24 && cyclicIndexDist(j, cross.upper) < 24) ||
                       (cyclicIndexDist(i, cross.upper) < 24 && cyclicIndexDist(j, cross.lower) < 24) {
                        continue
                    }
                }
                let dist = simd_length(positions[i] - positions[j])
                if dist < minNonCrossingDist {
                    minNonCrossingDist = dist
                }
            }
        }

        let targetClearance: Float = 14.5
        let scaleBoost: Float = minNonCrossingDist < targetClearance
            ? min(2.15, max(1.0, targetClearance / max(3.8, minNonCrossingDist)))
            : 1.0
        var adjustedTotalLen = totalLen
        if scaleBoost > 1.01 {
            for i in 0..<sampleCount {
                positions[i].x *= scaleBoost
                positions[i].z *= scaleBoost
            }
            adjustedTotalLen *= scaleBoost
        }

        // 3. Apply smooth raised-cosine 3D overpass bridge elevation for figure-8 crossover
        if let cross = crossingPair {
            let bridgeHeight: Float = 5.6
            let halfSpan = 30
            for offset in -halfSpan...halfSpan {
                let idx = (cross.upper + offset + sampleCount) % sampleCount
                let ratio = Float(abs(offset)) / Float(halfSpan)
                let elev = bridgeHeight * 0.5 * (1.0 + cos(.pi * ratio))
                positions[idx].y = max(positions[idx].y, elev)
            }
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
            // Right perpendicular in XZ plane oriented toward exterior
            let perp = SIMD3<Float>(-tVec.z * outwardSign, 0, tVec.x * outwardSign)
            rights[i] = safeNormalize(perp, fallback: SIMD3<Float>(0, 0, 1))

            let v1 = safeNormalize(curr - prev, fallback: tVec)
            let v2 = safeNormalize(next - curr, fallback: tVec)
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

        // Bounds for top-down camera & sky dome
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
            totalLength: adjustedTotalLen,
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
        carPose(from: sample(at: s), pitBlend: pitBlend, raceLaneOffset: raceLaneOffset)
    }

    func carPose(from sample: TrackSample, pitBlend: Float, raceLaneOffset: Float) -> (position: SIMD3<Float>, tangent: SIMD3<Float>, speedFactor: Float) {
        let lateral = raceLaneOffset * (1.0 - pitBlend) + pitOffset * pitBlend
        return (sample.position + sample.right * lateral, sample.tangent, sample.speedFactor)
    }

    /// Pit box world position at s = 0.97 on the pit lane.
    var pitBoxPose: (position: SIMD3<Float>, tangent: SIMD3<Float>, right: SIMD3<Float>) {
        let samp = sample(at: 0.97)
        return (samp.position + samp.right * pitOffset, samp.tangent, samp.right)
    }

    /// Checks whether a world XZ point stays at least `minDistance` away from all track & pit-lane segments.
    func isPointClearOfTrack(_ point: SIMD3<Float>, minDistance: Float) -> Bool {
        let minSq = minDistance * minDistance
        let pitMinSq = (minDistance * 0.85) * (minDistance * 0.85)
        for sample in samples {
            let dx = point.x - sample.position.x
            let dz = point.z - sample.position.z
            if (dx * dx + dz * dz) < minSq {
                return false
            }
            if sample.s >= 0.85 || sample.s <= 0.12 {
                let pitPos = sample.position + sample.right * pitOffset
                let pdx = point.x - pitPos.x
                let pdz = point.z - pitPos.z
                if (pdx * pdx + pdz * pdz) < pitMinSq {
                    return false
                }
            }
        }
        return true
    }

    /// Checks whether an oriented rectangular footprint (center + 4 corners + 4 edge midpoints) is clear of all track segments.
    func isFootprintClear(
        center: SIMD3<Float>,
        right: SIMD3<Float>,
        forward: SIMD3<Float>,
        halfWidth: Float,
        halfDepth: Float,
        minClearance: Float
    ) -> Bool {
        let testPoints: [SIMD3<Float>] = [
            center,
            center + right * halfWidth + forward * halfDepth,
            center - right * halfWidth + forward * halfDepth,
            center + right * halfWidth - forward * halfDepth,
            center - right * halfWidth - forward * halfDepth,
            center + right * halfWidth,
            center - right * halfWidth,
            center + forward * halfDepth,
            center - forward * halfDepth
        ]
        for pt in testPoints {
            if !isPointClearOfTrack(pt, minDistance: minClearance) {
                return false
            }
        }
        return true
    }
}

// MARK: - Procedural 3D Track Environment Builder

@MainActor
enum TryOn3DTrackBuilder {
    private enum Scenery {
        case park, permanent, street, dry

        init(circuitID: String) {
            switch circuitID {
            case "australia", "canada": self = .park
            case "monaco", "azerbaijan", "singapore", "las-vegas", "miami", "madrid": self = .street
            case "bahrain", "saudi-arabia", "qatar", "abu-dhabi": self = .dry
            default: self = .permanent
            }
        }

        var treeCount: Int {
            switch self {
            case .park: 45
            case .permanent: 34
            case .street: 12
            case .dry: 6
            }
        }
    }

    static func buildEnvironment(
        for circuit: CircuitData,
        spline: TrackSpline,
        style: RaceEnvironmentStyle
    ) -> (root: Entity, startLights: [ModelEntity], pitCrew: [Entity], spareTyres: [Entity], skyDome: ModelEntity, nightLights: FloodlightRig) {
        let root = Entity()
        let halfW = spline.trackWidth * 0.5
        let scenery = Scenery(circuitID: circuit.id)

        // 0. Sky dome
        let skyDome = addSkyDome(to: root, spline: spline, style: style)

        // 1. Textured grass ground plane
        addGroundPlane(to: root, spline: spline, scenery: scenery)

        // 2. Runoff apron ribbon under track
        if let runoffMesh = generateRibbonMesh(
            spline: spline,
            innerOffset: -(spline.trackWidth * 0.72),
            outerOffset: spline.trackWidth * 0.72,
            y: 0.004,
            closed: true,
            metersPerRepeat: 12.0
        ) {
            let runoffMat = RaceTextureLibrary.pbr(
                color: UIColor(red: 0.09, green: 0.10, blue: 0.12, alpha: 1.0),
                roughness: 0.92,
                doubleSided: true
            )
            root.addChild(ModelEntity(mesh: runoffMesh, materials: [runoffMat]))
        }

        // 3. Textured main racing asphalt
        if let asphaltMesh = generateRibbonMesh(
            spline: spline,
            innerOffset: -halfW,
            outerOffset: halfW,
            y: 0.02,
            closed: true,
            metersPerRepeat: 4.0
        ) {
            let asphaltEntity = ModelEntity(mesh: asphaltMesh, materials: [RaceTextureLibrary.roadMaterial(wet: style == .rain)])
            asphaltEntity.name = "RacingAsphalt"
            root.addChild(asphaltEntity)
        }

        // Shortened, irregular rubber marks near braking entries and exits.
        if let rubberMask = RaceTextureLibrary.racingRubber(),
           let rubberMesh = generateRibbonMesh(
            spline: spline,
            innerOffset: -halfW * 0.36,
            outerOffset: halfW * 0.36,
            y: 0.029,
            closed: true,
            metersPerRepeat: halfW * 0.72,
            segmentFilter: { index in
                let s = spline.samples[index]
                let approaching = spline.sample(at: s.s + 7 / spline.totalLength)
                let exiting = spline.sample(at: s.s - 4 / spline.totalLength)
                return s.curvature > 0.30 || approaching.curvature > 0.39 || exiting.curvature > 0.45
            }
        ) {
            var rubberMaterial = RaceTextureLibrary.pbr(
                color: UIColor(white: 0.04, alpha: 1),
                roughness: 0.94,
                doubleSided: true
            )
            rubberMaterial.blending = .transparent(opacity: .init(texture: RaceTextureLibrary.opacityMap(rubberMask)))
            let rubber = ModelEntity(mesh: rubberMesh, materials: [rubberMaterial])
            rubber.components.set(DynamicLightShadowComponent(castsShadow: false))
            root.addChild(rubber)
        }

        // 4. White track boundary lines
        var whiteLineMat = UnlitMaterial(color: UIColor.white.withAlphaComponent(0.9))
        whiteLineMat.faceCulling = .none
        if let leftLine = generateRibbonMesh(spline: spline, innerOffset: -halfW + 0.05, outerOffset: -halfW + 0.28, y: 0.03, closed: true) {
            root.addChild(ModelEntity(mesh: leftLine, materials: [whiteLineMat]))
        }
        if let rightLine = generateRibbonMesh(spline: spline, innerOffset: halfW - 0.28, outerOffset: halfW - 0.05, y: 0.03, closed: true) {
            root.addChild(ModelEntity(mesh: rightLine, materials: [whiteLineMat]))
        }

        // 5. Merged red & white corner kerbs
        addCornerKerbs(to: root, spline: spline, halfWidth: halfW)

        // 6. Gravel traps on outside of tight corners
        addGravelTraps(to: root, spline: spline, halfWidth: halfW)

        // 7. Continuous Armco barriers & tyre walls + 3D overpass bridge deck/pillars (Suzuka)
        addSafetyBarriers(to: root, spline: spline)
        addCatchFence(to: root, spline: spline)
        addOverpassBridge(to: root, spline: spline, halfWidth: halfW)

        // 8. Pit complex (pit lane, pit wall, speed line, garages, doors, pit box)
        addPitComplex(to: root, spline: spline)

        // 9. Start/Finish chequered line & APEX GP gantry
        let lights = addStartFinishGantry(to: root, spline: spline)

        // 10. Tiered grandstands with crowd texture + sponsor boards
        addGrandstands(to: root, spline: spline)
        addSponsorBoards(to: root, spline: spline)
        addBrakingBoards(to: root, spline: spline)

        // 11. Circuit-appropriate vegetation and night lighting.
        addTrees(to: root, circuit: circuit, spline: spline, scenery: scenery)
        if scenery == .street {
            addStreetBackdrop(to: root, circuit: circuit, spline: spline)
        }
        let nightLights = addFloodlights(to: root, spline: spline, style: style)

        // 12. Animated 8-member pit crew & 4 spare tyres
        let crew = addPitCrew(to: root, spline: spline)
        let spareTyres = addSpareTyres(to: root, spline: spline)

        return (root, lights, crew, spareTyres, skyDome, nightLights)
    }

    static func applySkyMaterial(to skyDome: ModelEntity, style: RaceEnvironmentStyle) {
        var skyMat = UnlitMaterial(color: .white)
        if let tex = RaceTextureLibrary.sky(style: style) {
            skyMat.color = .init(tint: .white, texture: .init(tex))
        } else {
            skyMat.color = .init(tint: UIColor(red: 0.14, green: 0.22, blue: 0.36, alpha: 1.0))
        }
        skyMat.faceCulling = .none
        skyDome.model?.materials = [skyMat]
    }

    // MARK: - Sky Dome & Ground

    // Both race modes and all presets use the same camera-centred dome.
    private static var domeMesh: (radius: Float, mesh: MeshResource)?

    private static func skyMesh(radius: Float) -> MeshResource {
        if let cached = domeMesh, cached.radius == radius { return cached.mesh }
        let mesh = buildDomeMesh(radius: radius)
        domeMesh = (radius, mesh)
        return mesh
    }

    // Inside view. The middle column faces -Z, the upper pole is +Y.
    // Separate seam vertices keep interpolation local to each side of the photo.
    private static func buildDomeMesh(radius: Float) -> MeshResource {
        let columns = 96, rows = 48
        var positions: [SIMD3<Float>] = []
        var uv: [SIMD2<Float>] = []
        var indices: [UInt32] = []
        for row in 0...rows {
            let v = Float(row) / Float(rows)
            let elevation = (v - 0.5) * Float.pi
            for column in 0...columns {
                let u = Float(column) / Float(columns)
                let angle = (u - 0.5) * 2 * Float.pi
                let radial = radius * cos(elevation)
                positions.append(SIMD3(radial * sin(angle), radius * sin(elevation), -radial * cos(angle)))
                uv.append(SIMD2(u, v))
                if row < rows && column < columns {
                    let a = UInt32(row * (columns + 1) + column)
                    let b = a + UInt32(columns + 1)
                    if row > 0 { indices.append(contentsOf: [a, a + 1, b]) }
                    if row < rows - 1 { indices.append(contentsOf: [b, a + 1, b + 1]) }
                }
            }
        }
        var desc = MeshDescriptor(name: "TryOnSkyDome")
        desc.positions = MeshBuffer(positions)
        desc.textureCoordinates = MeshBuffers.TextureCoordinates(uv)
        desc.primitives = .triangles(indices)
        return (try? MeshResource.generate(from: [desc])) ?? .generateSphere(radius: radius)
    }

    private static func addSkyDome(to root: Entity, spline: TrackSpline, style: RaceEnvironmentStyle) -> ModelEntity {
        let skyRadius = spline.boundsRadius * 4.0
        let skyMesh = Self.skyMesh(radius: skyRadius)
        let skyEntity = ModelEntity(mesh: skyMesh, materials: [])
        skyEntity.components.set(DynamicLightShadowComponent(castsShadow: false))
        applySkyMaterial(to: skyEntity, style: style)
        skyEntity.position = spline.boundsCenter
        root.addChild(skyEntity)
        return skyEntity
    }

    private static func addGroundPlane(to root: Entity, spline: TrackSpline, scenery: Scenery) {
        let groundSize = spline.boundsRadius * 8.0
        let half = groundSize * 0.5
        let uvRepeats = max(16.0, groundSize / 5.0)

        let positions: [SIMD3<Float>] = [
            SIMD3<Float>(-half, -0.05, -half),
            SIMD3<Float>( half, -0.05, -half),
            SIMD3<Float>( half, -0.05,  half),
            SIMD3<Float>(-half, -0.05,  half)
        ]
        let normals = [SIMD3<Float>](repeating: SIMD3<Float>(0, 1, 0), count: 4)
        let uvs: [SIMD2<Float>] = [
            SIMD2<Float>(0, 0),
            SIMD2<Float>(uvRepeats, 0),
            SIMD2<Float>(uvRepeats, uvRepeats),
            SIMD2<Float>(0, uvRepeats)
        ]
        let indices: [UInt32] = [0, 3, 2, 0, 2, 1]

        var desc = MeshDescriptor(name: "GrassGround")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        desc.primitives = .triangles(indices)

        guard let mesh = try? MeshResource.generate(from: [desc]) else { return }
        let groundMaterial: PhysicallyBasedMaterial
        switch scenery {
        case .street:
            groundMaterial = RaceTextureLibrary.pbr(
                color: UIColor(white: 0.71, alpha: 1), texture: RaceTextureLibrary.asphalt(), roughness: 0.96
            )
        case .dry:
            groundMaterial = RaceTextureLibrary.pbr(
                color: UIColor(red: 0.95, green: 0.87, blue: 0.74, alpha: 1),
                texture: RaceTextureLibrary.gravel(), roughness: 0.96
            )
        case .park, .permanent:
            groundMaterial = RaceTextureLibrary.pbr(
                color: UIColor(red: 0.82, green: 1.0, blue: 0.76, alpha: 1.0),
                texture: RaceTextureLibrary.grass(),
                roughness: 0.90
            )
        }
        let ground = ModelEntity(mesh: mesh, materials: [groundMaterial])
        ground.position = SIMD3<Float>(spline.boundsCenter.x, 0, spline.boundsCenter.z)
        root.addChild(ground)
    }

    // MARK: - Ribbon & Wall Mesh Generators

    private static func appendQuad(
        to triangles: inout [UInt32],
        base: UInt32,
        vertices: [SIMD3<Float>],
        facing direction: SIMD3<Float>
    ) {
        let p0 = vertices[Int(base)]
        let p1 = vertices[Int(base) + 1]
        let p2 = vertices[Int(base) + 2]
        if simd_dot(simd_cross(p1 - p0, p2 - p0), direction) >= 0 {
            triangles.append(contentsOf: [base, base + 1, base + 2, base + 1, base + 3, base + 2])
        } else {
            triangles.append(contentsOf: [base, base + 2, base + 1, base + 1, base + 2, base + 3])
        }
    }

    private static func generateRibbonMesh(
        spline: TrackSpline,
        innerOffset: Float,
        outerOffset: Float,
        y: Float,
        closed: Bool,
        rangeIndices: [Int]? = nil,
        pitLane: Bool = false,
        metersPerRepeat: Float = 10.0,
        segmentFilter: ((Int) -> Bool)? = nil
    ) -> MeshResource? {
        let count = spline.samples.count
        guard count > 1 else { return nil }
        var indices = rangeIndices ?? Array(0..<count)
        guard indices.count >= 2 else { return nil }

        // Close loop by appending start sample so UVs do not snap back at the seam
        if closed, let first = indices.first {
            indices.append(first)
        }

        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var triangles: [UInt32] = []

        positions.reserveCapacity(indices.count * 2)
        normals.reserveCapacity(indices.count * 2)
        uvs.reserveCapacity(indices.count * 2)

        var accumDist: Float = 0
        var prevCenter: SIMD3<Float>?
        let repeatLength = max(0.5, metersPerRepeat)
        let acrossRepeats = (outerOffset - innerOffset) / repeatLength
        let upwardWinding = simd_cross(spline.samples[0].tangent, spline.samples[0].right).y >= 0

        for idx in indices {
            let s = spline.samples[idx % count]
            let centerOffset: Float = pitLane ? spline.pitOffset : 0
            let centerPos = s.position + s.right * centerOffset
            if let prev = prevCenter {
                accumDist += simd_length(centerPos - prev)
            }
            prevCenter = centerPos

            let pInner = s.position + s.right * (centerOffset + innerOffset) + SIMD3<Float>(0, y, 0)
            let pOuter = s.position + s.right * (centerOffset + outerOffset) + SIMD3<Float>(0, y, 0)
            let vCoord = accumDist / repeatLength
            let normal = simd_normalize(simd_cross(s.tangent, s.right)) * (upwardWinding ? 1 : -1)

            positions.append(pInner)
            positions.append(pOuter)
            normals.append(normal)
            normals.append(normal)
            uvs.append(SIMD2<Float>(0, vCoord))
            uvs.append(SIMD2<Float>(acrossRepeats, vCoord))
        }

        for i in 0..<(indices.count - 1) {
            if let segmentFilter, !segmentFilter(indices[i] % count) { continue }
            let i0 = UInt32(i * 2)
            let i1 = UInt32(i * 2 + 1)
            let i2 = UInt32((i + 1) * 2)
            let i3 = UInt32((i + 1) * 2 + 1)

            if upwardWinding {
                triangles.append(contentsOf: [i0, i2, i1, i1, i2, i3])
            } else {
                triangles.append(contentsOf: [i0, i1, i2, i1, i3, i2])
            }
        }

        guard !triangles.isEmpty else { return nil }
        var descriptor = MeshDescriptor(name: "TrackRibbon")
        descriptor.positions = MeshBuffer(positions)
        descriptor.normals = MeshBuffer(normals)
        descriptor.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        descriptor.primitives = .triangles(triangles)
        return try? MeshResource.generate(from: [descriptor])
    }

    private static func generateWallMesh(
        spline: TrackSpline,
        lateral: (TrackSample) -> Float,
        height: Float,
        baseY: Float = 0,
        thickness: Float = 0.28,
        metersPerRepeat: Float = 4.0,
        filter: ((TrackSample) -> Bool)? = nil
    ) -> MeshResource? {
        let count = spline.samples.count
        guard count >= 4 else { return nil }

        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var triangles: [UInt32] = []

        var vCoord: Float = 0

        for i in 0..<count {
            let sA = spline.samples[i]
            let sB = spline.samples[(i + 1) % count]
            if let filter, (!filter(sA) || !filter(sB)) {
                continue
            }

            let latA = lateral(sA)
            let latB = lateral(sB)
            let signA: Float = latA >= 0 ? 1 : -1
            let signB: Float = latB >= 0 ? 1 : -1

            let pA = sA.position + sA.right * latA
            let pB = sB.position + sB.right * latB

            // Guard: skip any barrier segment that would slice across another track section at the same elevation
            let mid = (pA + pB) * 0.5
            let minWallTrackClearSq = (spline.trackWidth * 0.62) * (spline.trackWidth * 0.62)
            var clipsOtherTrack = false
            for k in 0..<count {
                let dIdx = abs(k - i)
                let cyc = min(dIdx, count - dIdx)
                if cyc < 14 { continue }
                let other = spline.samples[k].position
                if abs(mid.y - other.y) > 3.2 { continue }
                let dx = mid.x - other.x
                let dz = mid.z - other.z
                if (dx * dx + dz * dz) < minWallTrackClearSq {
                    clipsOtherTrack = true
                    break
                }
            }
            if clipsOtherTrack { continue }
            let pAOut = pA + sA.right * (signA * thickness)
            let pBOut = pB + sB.right * (signB * thickness)

            let segLen = simd_length(pB - pA)
            let vNext = vCoord + segLen / max(0.5, metersPerRepeat)

            // Front vertical face
            let b0 = UInt32(positions.count)
            positions.append(pA + SIMD3<Float>(0, baseY, 0))
            positions.append(pB + SIMD3<Float>(0, baseY, 0))
            positions.append(pA + SIMD3<Float>(0, baseY + height, 0))
            positions.append(pB + SIMD3<Float>(0, baseY + height, 0))
            let faceNorm = simd_normalize(-sA.right * signA)
            normals.append(contentsOf: [faceNorm, faceNorm, faceNorm, faceNorm])
            uvs.append(contentsOf: [
                SIMD2<Float>(vCoord, 1),
                SIMD2<Float>(vNext, 1),
                SIMD2<Float>(vCoord, 0),
                SIMD2<Float>(vNext, 0)
            ])
            appendQuad(to: &triangles, base: b0, vertices: positions, facing: faceNorm)

            // Top cap
            guard thickness > 0 else {
                vCoord = vNext
                continue
            }
            let b1 = UInt32(positions.count)
            positions.append(pA + SIMD3<Float>(0, baseY + height, 0))
            positions.append(pB + SIMD3<Float>(0, baseY + height, 0))
            positions.append(pAOut + SIMD3<Float>(0, baseY + height, 0))
            positions.append(pBOut + SIMD3<Float>(0, baseY + height, 0))
            let surface = simd_normalize(simd_cross(sA.tangent, sA.right))
            let up = surface.y >= 0 ? surface : -surface
            normals.append(contentsOf: [up, up, up, up])
            uvs.append(contentsOf: [
                SIMD2<Float>(vCoord, 0),
                SIMD2<Float>(vNext, 0),
                SIMD2<Float>(vCoord, 0.25),
                SIMD2<Float>(vNext, 0.25)
            ])
            appendQuad(to: &triangles, base: b1, vertices: positions, facing: up)
            vCoord = vNext
        }

        guard !triangles.isEmpty else { return nil }
        var desc = MeshDescriptor(name: "WallMesh")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        desc.primitives = .triangles(triangles)
        return try? MeshResource.generate(from: [desc])
    }

    // MARK: - Merged Kerbs, Gravel Traps & Barriers

    private static func addCornerKerbs(to root: Entity, spline: TrackSpline, halfWidth: Float) {
        let count = spline.samples.count
        var redPos: [SIMD3<Float>] = []
        var redNorm: [SIMD3<Float>] = []
        var redTris: [UInt32] = []

        var whitePos: [SIMD3<Float>] = []
        var whiteNorm: [SIMD3<Float>] = []
        var whiteTris: [UInt32] = []

        let kerbWidth: Float = 1.1
        let kerbY: Float = 0.05
        let segDist = spline.totalLength / Float(count)

        for i in 0..<count {
            let sA = spline.samples[i]
            let sB = spline.samples[(i + 1) % count]
            guard sA.curvature > 0.28 || sB.curvature > 0.28 else { continue }
            let surface = simd_normalize(simd_cross(sA.tangent, sA.right))
            let up = surface.y >= 0 ? surface : -surface

            let bandIndex = Int((Float(i) * segDist) / 1.6)
            let isRed = bandIndex % 2 == 0

            for side in [-1.0 as Float, 1.0 as Float] {
                let innerLat = side * halfWidth
                let outerLat = side * (halfWidth + kerbWidth)

                let p0 = sA.position + sA.right * innerLat + SIMD3<Float>(0, kerbY, 0)
                let p1 = sA.position + sA.right * outerLat + SIMD3<Float>(0, kerbY, 0)
                let p2 = sB.position + sB.right * innerLat + SIMD3<Float>(0, kerbY, 0)
                let p3 = sB.position + sB.right * outerLat + SIMD3<Float>(0, kerbY, 0)

                if isRed {
                    let base = UInt32(redPos.count)
                    redPos.append(contentsOf: [p0, p1, p2, p3])
                    redNorm.append(contentsOf: [up, up, up, up])
                    appendQuad(to: &redTris, base: base, vertices: redPos, facing: up)
                } else {
                    let base = UInt32(whitePos.count)
                    whitePos.append(contentsOf: [p0, p1, p2, p3])
                    whiteNorm.append(contentsOf: [up, up, up, up])
                    appendQuad(to: &whiteTris, base: base, vertices: whitePos, facing: up)
                }
            }
        }

        if !redTris.isEmpty {
            var desc = MeshDescriptor(name: "RedKerbs")
            desc.positions = MeshBuffer(redPos)
            desc.normals = MeshBuffer(redNorm)
            desc.primitives = .triangles(redTris)
            if let mesh = try? MeshResource.generate(from: [desc]) {
                let mat = RaceTextureLibrary.pbr(
                    color: UIColor(red: 0.88, green: 0.02, blue: 0.0, alpha: 1.0),
                    roughness: 0.65,
                    doubleSided: true
                )
                root.addChild(ModelEntity(mesh: mesh, materials: [mat]))
            }
        }

        if !whiteTris.isEmpty {
            var desc = MeshDescriptor(name: "WhiteKerbs")
            desc.positions = MeshBuffer(whitePos)
            desc.normals = MeshBuffer(whiteNorm)
            desc.primitives = .triangles(whiteTris)
            if let mesh = try? MeshResource.generate(from: [desc]) {
                let mat = RaceTextureLibrary.pbr(
                    color: UIColor(white: 0.94, alpha: 1.0),
                    roughness: 0.65,
                    doubleSided: true
                )
                root.addChild(ModelEntity(mesh: mesh, materials: [mat]))
            }
        }
    }

    private static func addGravelTraps(to root: Entity, spline: TrackSpline, halfWidth: Float) {
        let count = spline.samples.count
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var triangles: [UInt32] = []

        let segDist = spline.totalLength / Float(count)
        let repeatM: Float = 6.0

        for i in 0..<count {
            let sA = spline.samples[i]
            let sB = spline.samples[(i + 1) % count]
            guard sA.curvature > 0.45 else { continue }
            guard sA.position.y < 0.25 && sB.position.y < 0.25 else { continue }
            if sA.s >= 0.87 || sA.s <= 0.11 { continue }

            let tPrev = spline.samples[(i - 3 + count) % count].tangent
            let tNext = spline.samples[(i + 3) % count].tangent
            let d = simd_dot(tNext - tPrev, sA.right)
            let outside: Float = d > 0 ? -1.0 : 1.0

            let p0 = sA.position + sA.right * (outside * (halfWidth + 1.2)) + SIMD3<Float>(0, 0.014, 0)
            let p1 = sA.position + sA.right * (outside * (halfWidth + 7.0)) + SIMD3<Float>(0, 0.014, 0)
            let p2 = sB.position + sB.right * (outside * (halfWidth + 1.2)) + SIMD3<Float>(0, 0.014, 0)
            let p3 = sB.position + sB.right * (outside * (halfWidth + 7.0)) + SIMD3<Float>(0, 0.014, 0)

            let v0 = (Float(i) * segDist) / repeatM
            let v1 = (Float(i + 1) * segDist) / repeatM

            let base = UInt32(positions.count)
            positions.append(contentsOf: [p0, p1, p2, p3])
            normals.append(contentsOf: Array(repeating: SIMD3<Float>(0, 1, 0), count: 4))
            uvs.append(contentsOf: [
                SIMD2<Float>(0, v0),
                SIMD2<Float>(1, v0),
                SIMD2<Float>(0, v1),
                SIMD2<Float>(1, v1)
            ])
            appendQuad(to: &triangles, base: base, vertices: positions, facing: SIMD3<Float>(0, 1, 0))
        }

        guard !triangles.isEmpty else { return }
        var desc = MeshDescriptor(name: "GravelTraps")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        desc.primitives = .triangles(triangles)

        if let mesh = try? MeshResource.generate(from: [desc]) {
            let gravelMat = RaceTextureLibrary.pbr(
                color: .white,
                texture: RaceTextureLibrary.gravel(),
                roughness: 0.96,
                doubleSided: true
            )
            root.addChild(ModelEntity(mesh: mesh, materials: [gravelMat]))
        }
    }

    private static func addSafetyBarriers(to root: Entity, spline: TrackSpline) {
        let armcoMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.56, green: 0.59, blue: 0.64, alpha: 1.0),
            roughness: 0.35,
            metallic: 0.80,
            doubleSided: true
        )

        // Inner Armco wall
        if let innerMesh = generateWallMesh(
            spline: spline,
            lateral: { _ in -(spline.trackWidth * 0.82) },
            height: 0.95
        ) {
            root.addChild(ModelEntity(mesh: innerMesh, materials: [armcoMat]))
        }

        // Outer Armco wall (pushed out around pit lane)
        if let outerMesh = generateWallMesh(
            spline: spline,
            lateral: { s in
                let isPitZone = s.s >= 0.87 || s.s <= 0.11
                return isPitZone ? (spline.pitOffset + 4.0) : (spline.trackWidth * 0.82)
            },
            height: 0.95
        ) {
            root.addChild(ModelEntity(mesh: outerMesh, materials: [armcoMat]))
        }

        // Red/white tyre-wall barriers in front of outer barriers at sharp corners
        if let tyreWallMesh = generateWallMesh(
            spline: spline,
            lateral: { _ in spline.trackWidth * 0.78 },
            height: 1.05,
            thickness: 0.55,
            metersPerRepeat: 3.2,
            filter: { s in
                s.curvature > 0.36 && !(s.s >= 0.87 || s.s <= 0.11)
            }
        ) {
            let tyreWallMat = RaceTextureLibrary.pbr(
                color: .white,
                texture: RaceTextureLibrary.tyreWall(),
                roughness: 0.85,
                metallic: 0.05,
                doubleSided: true
            )
            root.addChild(ModelEntity(mesh: tyreWallMesh, materials: [tyreWallMat]))
        }
    }

    private static func addCatchFence(to root: Entity, spline: TrackSpline) {
        guard let mask = RaceTextureLibrary.fenceMask(),
              let mesh = generateWallMesh(
                spline: spline,
                lateral: { _ in spline.trackWidth * 0.845 },
                height: 1.85,
                baseY: 0.93,
                thickness: 0,
                metersPerRepeat: 3.0,
                filter: { $0.s > 0.13 && $0.s < 0.85 }
              ) else { return }
        var material = RaceTextureLibrary.pbr(
            color: UIColor(white: 0.36, alpha: 1), roughness: 0.82, doubleSided: true
        )
        material.blending = .transparent(opacity: .init(texture: RaceTextureLibrary.opacityMap(mask)))
        material.opacityThreshold = 0.40
        let fence = ModelEntity(mesh: mesh, materials: [material])
        fence.name = "Catch fence"
        root.addChild(fence)
    }

    // MARK: - 3D Overpass Bridge Deck & Support Pillars (Figure-8 Circuits like Suzuka)

    private static func addOverpassBridge(to root: Entity, spline: TrackSpline, halfWidth: Float) {
        let count = spline.samples.count
        let elevatedIndices = (0..<count).filter { spline.samples[$0].position.y > 0.35 }
        guard elevatedIndices.count >= 4 else { return }

        let concreteMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.24, green: 0.25, blue: 0.29, alpha: 1.0),
            roughness: 0.82,
            metallic: 0.10,
            doubleSided: true
        )

        // Bridge underside soffit beneath the elevated asphalt
        if let soffit = generateRibbonMesh(
            spline: spline,
            innerOffset: -(halfWidth + 0.8),
            outerOffset: halfWidth + 0.8,
            y: -0.36,
            closed: false,
            rangeIndices: elevatedIndices,
            metersPerRepeat: 8.0
        ) {
            root.addChild(ModelEntity(mesh: soffit, materials: [concreteMat]))
        }

        // Solid bridge parapet walls along both edges of the elevated span
        for side in [-1.0 as Float, 1.0 as Float] {
            if let parapet = generateWallMesh(
                spline: spline,
                lateral: { _ in side * (halfWidth + 0.55) },
                height: 0.95,
                baseY: -0.36,
                thickness: 0.35,
                filter: { $0.position.y > 0.35 }
            ) {
                root.addChild(ModelEntity(mesh: parapet, materials: [concreteMat]))
            }
        }

        // Concrete support columns under the bridge (validated to stay clear of the underpass road)
        let pillarMinClear = spline.trackWidth * 0.68
        for idx in stride(from: 0, to: elevatedIndices.count, by: 6) {
            let sampleIdx = elevatedIndices[idx]
            let s = spline.samples[sampleIdx]
            let h = s.position.y - 0.32
            guard h > 1.2 else { continue }

            for side in [-1.0 as Float, 1.0 as Float] {
                let colBase = SIMD3<Float>(
                    s.position.x + s.right.x * (side * (halfWidth + 0.45)),
                    0,
                    s.position.z + s.right.z * (side * (halfWidth + 0.45))
                )
                // Make sure column doesn't land on the lower crossing road
                var clearOfLowerRoad = true
                for k in 0..<count {
                    let cyc = min(abs(k - sampleIdx), count - abs(k - sampleIdx))
                    if cyc < 18 { continue }
                    let other = spline.samples[k].position
                    let dx = colBase.x - other.x
                    let dz = colBase.z - other.z
                    if (dx * dx + dz * dz) < (pillarMinClear * pillarMinClear) {
                        clearOfLowerRoad = false
                        break
                    }
                }
                guard clearOfLowerRoad else { continue }

                let col = ModelEntity(
                    mesh: MeshResource.generateBox(width: 0.95, height: h, depth: 1.15, cornerRadius: 0.08),
                    materials: [concreteMat]
                )
                col.position = SIMD3<Float>(colBase.x, h * 0.5, colBase.z)
                col.orientation = simd_quatf(angle: atan2(s.tangent.x, s.tangent.z), axis: SIMD3<Float>(0, 1, 0))
                root.addChild(col)
            }
        }
    }

    // MARK: - Pit Complex

    private static func addPitComplex(to root: Entity, spline: TrackSpline) {
        let count = spline.samples.count
        let startIdx = Int(0.88 * Float(count))
        let endIdx = count + Int(0.10 * Float(count))
        let pitIndices = Array(startIdx...endIdx)

        // Pit lane asphalt
        if let pitMesh = generateRibbonMesh(
            spline: spline,
            innerOffset: -2.4,
            outerOffset: 2.4,
            y: 0.025,
            closed: false,
            rangeIndices: pitIndices,
            pitLane: true,
            metersPerRepeat: 8.0
        ) {
            let pitMat = RaceTextureLibrary.roadMaterial(
                tint: UIColor(red: 0.88, green: 0.90, blue: 0.95, alpha: 1.0)
            )
            root.addChild(ModelEntity(mesh: pitMesh, materials: [pitMat]))
        }

        // White pit-lane speed limit line
        if let speedLineMesh = generateRibbonMesh(
            spline: spline,
            innerOffset: -2.35,
            outerOffset: -2.12,
            y: 0.032,
            closed: false,
            rangeIndices: pitIndices,
            pitLane: true
        ) {
            var lineMat = UnlitMaterial(color: UIColor(red: 0.95, green: 0.95, blue: 0.98, alpha: 0.9))
            lineMat.faceCulling = .none
            root.addChild(ModelEntity(mesh: speedLineMesh, materials: [lineMat]))
        }

        // Low concrete pit wall separating main track from pit lane
        let pitWallMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.34, green: 0.36, blue: 0.40, alpha: 1.0),
            roughness: 0.75,
            metallic: 0.20,
            doubleSided: true
        )
        if let pitWallMesh = generateWallMesh(
            spline: spline,
            lateral: { _ in spline.pitOffset - 3.0 },
            height: 0.85,
            thickness: 0.32,
            filter: { s in s.s >= 0.89 || s.s <= 0.08 }
        ) {
            root.addChild(ModelEntity(mesh: pitWallMesh, materials: [pitWallMat]))
        }

        // Pit box painted pad at s = 0.97
        let box = spline.pitBoxPose
        let boxYaw = atan2(box.tangent.x, box.tangent.z)
        let boxMat = UnlitMaterial(color: UIColor(red: 0.88, green: 0.02, blue: 0.0, alpha: 0.88))
        let boxPad = ModelEntity(mesh: MeshResource.generateBox(width: 3.1, height: 0.04, depth: 5.4), materials: [boxMat])
        boxPad.position = box.position + SIMD3<Float>(0, 0.03, 0)
        boxPad.orientation = simd_quatf(angle: boxYaw, axis: SIMD3<Float>(0, 1, 0))
        root.addChild(boxPad)

        // Pit garage bays along s 0.90 .. 0.04
        let garageBodyMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.11, green: 0.12, blue: 0.15, alpha: 1.0),
            roughness: 0.65,
            metallic: 0.25
        )
        let roofLipMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.20, green: 0.21, blue: 0.26, alpha: 1.0),
            roughness: 0.5,
            metallic: 0.5
        )
        let teamDoorColors: [UIColor] = [
            UIColor(red: 0.88, green: 0.02, blue: 0.0, alpha: 1.0),
            UIColor(red: 0.15, green: 0.95, blue: 0.82, alpha: 1.0),
            UIColor(red: 1.00, green: 0.48, blue: 0.0, alpha: 1.0),
            UIColor(red: 0.22, green: 0.48, blue: 0.90, alpha: 1.0),
            UIColor(red: 0.62, green: 0.30, blue: 0.95, alpha: 1.0),
            UIColor(red: 0.14, green: 0.65, blue: 0.45, alpha: 1.0)
        ]

        let bayMesh = MeshResource.generateBox(width: 4.2, height: 2.9, depth: 6.4)
        let roofMesh = MeshResource.generateBox(width: 4.9, height: 0.24, depth: 6.6)
        let doorMesh = MeshResource.generatePlane(width: 4.2, height: 2.2)

        var bays: [Transform] = []
        var roofs: [Transform] = []
        let garageFractions: [Float] = [0.91, 0.935, 0.96, 0.985, 0.01, 0.035]
        for (idx, frac) in garageFractions.enumerated() {
            let s = spline.sample(at: frac)
            let yaw = atan2(s.tangent.x, s.tangent.z)
            let rot = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
            let centerPos = s.position + s.right * (spline.pitOffset + 5.2)

            bays.append(Transform(rotation: rot, translation: centerPos + SIMD3<Float>(0, 1.45, 0)))
            let roofPosition = centerPos + SIMD3<Float>(0, 3.02, 0) - s.right * 0.2
            roofs.append(Transform(rotation: rot, translation: roofPosition))

            let doorColor = teamDoorColors[idx % teamDoorColors.count]
            let doorMat = RaceTextureLibrary.pbr(
                color: .white,
                texture: RaceTextureLibrary.garageDoor(color: doorColor),
                repeatUV: false,
                roughness: 0.5,
                metallic: 0.3,
                doubleSided: true
            )
            let door = ModelEntity(mesh: doorMesh, materials: [doorMat])
            // Rotate plane so it faces toward the pit lane (-s.right)
            door.position = centerPos - s.right * 2.12 + SIMD3<Float>(0, 1.15, 0)
            door.orientation = rot * simd_quatf(angle: -.pi * 0.5, axis: SIMD3<Float>(0, 1, 0)) * simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
            root.addChild(door)
        }
        addRepeatedMesh(bayMesh, material: garageBodyMat, placements: bays, to: root)
        addRepeatedMesh(roofMesh, material: roofLipMat, placements: roofs, to: root)
    }

    /// Bake repeated opaque geometry into one draw per material and local group.
    /// Keep the native primitive's vertices, face normals and per-face texture coordinates.
    private static func addRepeatedMesh(
        _ source: MeshResource, material: any RealityKit.Material, placements: [Transform], to parent: Entity
    ) {
        guard !placements.isEmpty else { return }

        if placements.count > 1, let merged = batchMesh(source, placements: placements) {
            parent.addChild(ModelEntity(mesh: merged, materials: [material]))
        } else {
            for placement in placements {
                let entity = ModelEntity(mesh: source, materials: [material])
                entity.transform = placement
                parent.addChild(entity)
            }
        }
    }

    private static func batchMesh(_ source: MeshResource, placements: [Transform]) -> MeshResource? {
        let contents = source.contents
        // The primitives we batch use one identity instance and one material part.
        // Fall back to ordinary entities if RealityKit returns a different layout.
        guard contents.instances.count == 1, let instance = contents.instances.first,
              contents.models.count == 1, let model = contents.models.first,
              model.id == instance.model, model.parts.count == 1, let part = model.parts.first,
              part.materialIndex == 0 else { return nil }
        let matrix = instance.transform
        let identity = matrix_identity_float4x4
        guard matrix.columns.0 == identity.columns.0, matrix.columns.1 == identity.columns.1,
              matrix.columns.2 == identity.columns.2, matrix.columns.3 == identity.columns.3 else { return nil }

        let sourcePositions = part.positions.elements
        guard let sourceNormals = part.normals?.elements,
              let sourceUVs = part.textureCoordinates?.elements,
              let sourceIndices = part.triangleIndices?.elements,
              sourceNormals.count == sourcePositions.count, sourceUVs.count == sourcePositions.count,
              !sourceIndices.isEmpty, placements.allSatisfy({ $0.scale == SIMD3<Float>(repeating: 1) }) else {
            return nil
        }

        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var indices: [UInt32] = []
        positions.reserveCapacity(sourcePositions.count * placements.count)
        normals.reserveCapacity(sourceNormals.count * placements.count)
        uvs.reserveCapacity(sourceUVs.count * placements.count)
        indices.reserveCapacity(sourceIndices.count * placements.count)

        for placement in placements {
            let baseIndex = UInt32(positions.count)
            for position in sourcePositions {
                positions.append(placement.rotation.act(position) + placement.translation)
            }
            for normal in sourceNormals {
                normals.append(placement.rotation.act(normal))
            }
            uvs.append(contentsOf: sourceUVs)
            for index in sourceIndices { indices.append(baseIndex + index) }
        }

        var descriptor = MeshDescriptor(name: "Repeated trackside geometry")
        descriptor.positions = MeshBuffer(positions)
        descriptor.normals = MeshBuffer(normals)
        descriptor.textureCoordinates = MeshBuffer(uvs)
        descriptor.primitives = .triangles(indices)
        return try? MeshResource.generate(from: [descriptor])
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

        var whiteTiles: [Transform] = []
        var blackTiles: [Transform] = []
        for row in 0..<2 {
            for col in 0..<8 {
                let lateral = -spline.trackWidth * 0.5 + tileW * (Float(col) + 0.5)
                let fore = (Float(row) - 0.5) * 0.78
                let position = s0.position + s0.right * lateral + s0.tangent * fore + SIMD3<Float>(0, 0.025, 0)
                let placement = Transform(rotation: rot, translation: position)
                if (row + col).isMultiple(of: 2) {
                    whiteTiles.append(placement)
                } else {
                    blackTiles.append(placement)
                }
            }
        }
        addRepeatedMesh(tileMesh, material: whiteMat, placements: whiteTiles, to: root)
        addRepeatedMesh(tileMesh, material: blackMat, placements: blackTiles, to: root)

        // Gantry pillars & crossbar
        let gantryMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.16, green: 0.17, blue: 0.22, alpha: 1.0),
            roughness: 0.35,
            metallic: 0.75
        )
        let pillarMesh = MeshResource.generateBox(width: 0.48, height: 5.5, depth: 0.48)
        for side in [-1.0 as Float, 1.0 as Float] {
            let pillar = ModelEntity(mesh: pillarMesh, materials: [gantryMat])
            pillar.position = s0.position + s0.right * (side * (spline.trackWidth * 0.5 + 0.75)) + SIMD3<Float>(0, 2.75, 0)
            pillar.orientation = rot
            root.addChild(pillar)
        }

        let beam = ModelEntity(
            mesh: MeshResource.generateBox(width: spline.trackWidth + 2.2, height: 1.05, depth: 0.60),
            materials: [gantryMat]
        )
        beam.position = s0.position + SIMD3<Float>(0, 5.2, 0)
        beam.orientation = rot
        root.addChild(beam)

        // Overhead "APEX GP" banner on gantry
        let bannerMat = RaceTextureLibrary.pbr(
            color: .white,
            texture: RaceTextureLibrary.sponsor(
                text: "APEX GP",
                bg: UIColor(red: 0.88, green: 0.02, blue: 0.0, alpha: 1.0),
                fg: .white
            ),
            repeatUV: false,
            roughness: 0.4,
            doubleSided: true
        )
        let banner = ModelEntity(
            mesh: MeshResource.generateBox(width: spline.trackWidth * 0.78, height: 0.92, depth: 0.66),
            materials: [bannerMat]
        )
        banner.position = s0.position + SIMD3<Float>(0, 5.95, 0)
        banner.orientation = rot
        root.addChild(banner)

        // Five overhead starting gantry lights
        var lights: [ModelEntity] = []
        let lightMat = UnlitMaterial(color: UIColor(red: 0.95, green: 0.05, blue: 0.10, alpha: 1.0))
        let lightMesh = MeshResource.generateSphere(radius: 0.22)
        for i in 0..<5 {
            let light = ModelEntity(mesh: lightMesh, materials: [lightMat])
            let offset = Float(i - 2) * 1.15
            light.position = s0.position + s0.right * offset - s0.tangent * 0.36 + SIMD3<Float>(0, 4.95, 0)
            root.addChild(light)
            lights.append(light)
        }

        return lights
    }

    // MARK: - Grandstands & Sponsor Boards

    private static func addGrandstands(to root: Entity, spline: TrackSpline) {
        let concreteMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.18, green: 0.19, blue: 0.24, alpha: 1.0),
            roughness: 0.85,
            metallic: 0.1
        )
        let crowdMat = RaceTextureLibrary.pbr(
            color: .white,
            texture: RaceTextureLibrary.crowd(),
            repeatUV: true,
            roughness: 0.78,
            doubleSided: true
        )
        let roofMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.22, green: 0.23, blue: 0.28, alpha: 1.0),
            roughness: 0.4,
            metallic: 0.6
        )
        let fasciaMat = UnlitMaterial(color: UIColor(red: 0.88, green: 0.02, blue: 0.0, alpha: 1.0))

        // Shared meshes for 4 tiers, roof, fascia, pillars
        let tierMesh = MeshResource.generateBox(width: 1.4, height: 0.85, depth: 19.0)
        let roofMesh = MeshResource.generateBox(width: 6.4, height: 0.28, depth: 19.6)
        let fasciaMesh = MeshResource.generateBox(width: 0.22, height: 0.45, depth: 19.6)
        let pillarMesh = MeshResource.generateBox(width: 0.35, height: 5.2, depth: 0.35)

        for frac in [0.03 as Float, 0.30 as Float, 0.52 as Float, 0.78 as Float] {
            let s = spline.sample(at: frac)
            let yaw = atan2(s.tangent.x, s.tangent.z)
            let rot = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
            let minClear = spline.trackWidth * 0.72

            // Try default side (-right), then opposite side (+right), ensuring zero overlap with any track section
            let sideOptions: [Float] = [-1.0, 1.0]
            var chosenSide: Float? = nil
            for side in sideOptions {
                let candidateBase = s.position + s.right * (side * spline.trackWidth * 1.85)
                let footprintCenter = candidateBase + s.right * (side * 2.0)
                if spline.isFootprintClear(
                    center: footprintCenter,
                    right: s.right,
                    forward: s.tangent,
                    halfWidth: 3.4,
                    halfDepth: 9.8,
                    minClearance: minClear
                ) {
                    chosenSide = side
                    break
                }
            }
            guard let side = chosenSide else { continue }
            let baseCenter = s.position + s.right * (side * spline.trackWidth * 1.85)

            // Keep each stand within its own small culling bounds.
            var tiers: [Transform] = []
            for tier in 0..<4 {
                let stepOut = Float(tier) * 1.25
                let stepUp = Float(tier) * 0.78 + 0.45
                let position = baseCenter + s.right * (side * stepOut) + SIMD3<Float>(0, stepUp, 0)
                tiers.append(Transform(rotation: rot, translation: position))
            }
            addRepeatedMesh(tierMesh, material: crowdMat, placements: tiers, to: root)

            var pillars: [Transform] = []
            for zOff in [-8.5 as Float, 0.0 as Float, 8.5 as Float] {
                let position = baseCenter + s.right * (side * 4.3) + s.tangent * zOff + SIMD3<Float>(0, 2.6, 0)
                pillars.append(Transform(rotation: rot, translation: position))
            }
            addRepeatedMesh(pillarMesh, material: concreteMat, placements: pillars, to: root)

            // Cantilever roof & E10600 fascia
            let roof = ModelEntity(mesh: roofMesh, materials: [roofMat])
            roof.position = baseCenter + s.right * (side * 1.9) + SIMD3<Float>(0, 5.25, 0)
            roof.orientation = rot
            root.addChild(roof)

            let fascia = ModelEntity(mesh: fasciaMesh, materials: [fasciaMat])
            fascia.position = baseCenter - s.right * (side * 1.25) + SIMD3<Float>(0, 5.15, 0)
            fascia.orientation = rot
            root.addChild(fascia)
        }
    }

    private static func addSponsorBoards(to root: Entity, spline: TrackSpline) {
        let sponsors: [(text: String, bg: UIColor, fg: UIColor)] = [
            ("APEX GP",    UIColor(red: 0.88, green: 0.02, blue: 0.0, alpha: 1.0),  .white),
            ("VELOCITY",   UIColor(red: 0.08, green: 0.09, blue: 0.13, alpha: 1.0), UIColor(red: 0.15, green: 0.95, blue: 0.82, alpha: 1.0)),
            ("TORQUE",     UIColor(red: 0.10, green: 0.11, blue: 0.16, alpha: 1.0), UIColor(red: 1.00, green: 0.80, blue: 0.12, alpha: 1.0)),
            ("NITRO CELL", UIColor(red: 0.94, green: 0.95, blue: 0.97, alpha: 1.0), UIColor(red: 0.88, green: 0.02, blue: 0.0, alpha: 1.0)),
            ("TEAM 23",    UIColor(red: 0.12, green: 0.12, blue: 0.18, alpha: 1.0), .white)
        ]

        let boardMesh = MeshResource.generateBox(width: 0.18, height: 1.05, depth: 5.2)
        let mats: [PhysicallyBasedMaterial] = sponsors.map { sp in
            RaceTextureLibrary.pbr(
                color: .white,
                texture: RaceTextureLibrary.sponsor(text: sp.text, bg: sp.bg, fg: sp.fg),
                repeatUV: false,
                roughness: 0.45
            )
        }

        var placed = 0
        var lastIdx = -25
        let minBoardClear = spline.trackWidth * 0.66
        for i in stride(from: 6, to: spline.samples.count - 6, by: 4) {
            guard placed < 14 else { break }
            let s = spline.samples[i]
            guard s.curvature < 0.22 else { continue }
            guard i - lastIdx >= 18 else { continue }
            let isPitZone = s.s >= 0.86 || s.s <= 0.12
            if isPitZone { continue }

            let preferredSide: Float = placed % 2 == 0 ? 1.0 : -1.0
            let sides: [Float] = [preferredSide, -preferredSide]
            var validPos: SIMD3<Float>? = nil
            for side in sides {
                let candidate = s.position + s.right * (side * (spline.trackWidth * 0.86))
                if spline.isFootprintClear(
                    center: candidate,
                    right: s.right,
                    forward: s.tangent,
                    halfWidth: 0.35,
                    halfDepth: 2.7,
                    minClearance: minBoardClear
                ) {
                    validPos = candidate
                    break
                }
            }
            guard let pos = validPos else { continue }

            lastIdx = i
            let yaw = atan2(s.tangent.x, s.tangent.z)
            let board = ModelEntity(mesh: boardMesh, materials: [mats[placed % mats.count]])
            board.position = pos + SIMD3<Float>(0, 1.38, 0)
            board.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
            root.addChild(board)
            placed += 1
        }
    }

    private static func addBrakingBoards(to root: Entity, spline: TrackSpline) {
        let boardMesh = MeshResource.generateBox(width: 1.12, height: 0.65, depth: 0.08)
        let postMesh = MeshResource.generateBox(width: 0.085, height: 1.25, depth: 0.085)
        let sign = RaceTextureLibrary.pbr(
            texture: RaceTextureLibrary.sponsor(text: "///", bg: .white, fg: .black),
            repeatUV: false, roughness: 0.83
        )
        let metal = RaceTextureLibrary.pbr(color: UIColor(white: 0.46, alpha: 1), roughness: 0.79)
        var lastProgress: Float = 0
        var placed = 0
        for sample in spline.samples where sample.s > 0.14 && sample.s < 0.84 {
            guard placed < 10 else { break }
            let ahead = spline.sample(at: sample.s + 12 / spline.totalLength)
            guard sample.curvature < 0.24, ahead.curvature > 0.39,
                  (sample.s - lastProgress) * spline.totalLength > 30 else { continue }
            let center = sample.position + sample.right * (spline.trackWidth * 0.76)
            guard spline.isFootprintClear(center: center, right: sample.right, forward: sample.tangent,
                                          halfWidth: 0.65, halfDepth: 0.20,
                                          minClearance: spline.trackWidth * 0.63) else { continue }
            let post = ModelEntity(mesh: postMesh, materials: [metal])
            post.position = center + SIMD3<Float>(0, 0.625, 0)
            let board = ModelEntity(mesh: boardMesh, materials: [sign])
            board.position = center + SIMD3<Float>(0, 1.4, 0)
            board.orientation = simd_quatf(angle: atan2(sample.tangent.x, sample.tangent.z),
                                           axis: SIMD3<Float>(0, 1, 0))
            root.addChild(post)
            root.addChild(board)
            placed += 1
            lastProgress = sample.s
        }
    }

    // MARK: - Trees & Floodlights

    private static func addTrees(to root: Entity, circuit: CircuitData, spline: TrackSpline, scenery: Scenery) {
        let seed = circuit.id.unicodeScalars.reduce(UInt64(1337)) { $0 &* 31 &+ UInt64($1.value) }
        var rng = SeededGenerator(seed: seed)

        // Batch by spatial cell and material, leaving distant cells independently cullable.
        var trees: [SIMD2<Int>: Grove] = [:]
        let trunkMat = RaceTextureLibrary.pbr(color: UIColor(red: 0.24, green: 0.16, blue: 0.10, alpha: 1.0), roughness: 0.92)
        let foliageMat = RaceTextureLibrary.pbr(color: UIColor(red: 0.06, green: 0.25, blue: 0.11, alpha: 1.0), roughness: 0.88)
        let warmFoliageMat = RaceTextureLibrary.pbr(color: UIColor(red: 0.18, green: 0.29, blue: 0.105, alpha: 1), roughness: 0.95)

        let minClearance: Float = 15.5
        var placed = 0
        var attempts = 0

        while placed < scenery.treeCount && attempts < 300 {
            attempts += 1
            let sampleIdx = Int.random(in: 0..<spline.samples.count, using: &rng)
            let s = spline.samples[sampleIdx]
            let side: Float = Bool.random(using: &rng) ? 1.0 : -1.0
            let dist = Float.random(in: 20.0...64.0, using: &rng)
            let candidate = s.position + s.right * (side * dist)

            // Reject if within 15.5 m of ANY track or pit-lane sample
            if !spline.isPointClearOfTrack(candidate, minDistance: minClearance) {
                continue
            }

            let scale = Float.random(in: 0.87...1.7, using: &rng)
            let cell = SIMD2(Int(floor(candidate.x / 120)), Int(floor(candidate.z / 120)))
            let base = SIMD3<Float>(candidate.x, -0.05, candidate.z)
            let phase = Float.random(in: 0...(2 * .pi), using: &rng)
            let broad = scenery == .park || (scenery == .permanent && placed % 3 != 0)
            trees[cell, default: Grove()].add(base: base, scale: scale, phase: phase, broad: broad)
            placed += 1
        }
        for grove in trees.values {
            grove.trunks.install(on: root, material: trunkMat)
            grove.leaves.install(on: root, material: foliageMat)
            grove.tips.install(on: root, material: warmFoliageMat)
        }
    }

    private struct Grove {
        var trunks = TreeMesh()
        var leaves = TreeMesh()
        var tips = TreeMesh()

        mutating func add(base: SIMD3<Float>, scale: Float, phase: Float, broad: Bool) {
            trunks.append(base: base, scale: scale, phase: phase, kind: 0)
            leaves.append(base: base, scale: scale, phase: phase, kind: broad ? 1 : 2)
            tips.append(base: base, scale: scale, phase: phase, kind: broad ? 3 : 4)
        }
    }

    private struct TreeMesh {
        var points: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var triangles: [UInt32] = []

        mutating func append(base: SIMD3<Float>, scale: Float, phase: Float, kind: Int) {
            let trunk = kind == 0
            let broad = kind == 1 || kind == 3
            let upper = kind >= 3
            let slices = trunk ? 7 : 14
            let rings = trunk ? 1 : 7
            let first = UInt32(points.count)
            let spread: Float = broad ? 1.75 : 1.28
            let height: Float = upper ? 4.1 : 2.85
            let shift: Float = upper ? (broad ? 0.53 : 0.12) : 0
            for ring in 0...rings {
                let t = Float(ring) / Float(rings)
                let polar = t * Float.pi
                for slice in 0..<slices {
                    let angle = Float(slice) * 2 * Float.pi / Float(slices)
                    let radial = SIMD3<Float>(cos(angle), 0, sin(angle))
                    var point: SIMD3<Float>
                    var normal: SIMD3<Float>
                    if trunk {
                        point = radial * (0.13 + t * 0.09)
                        point.y = (1 - t) * 2.65
                        normal = radial
                    } else {
                        let ripple = sin(5 * angle + phase + 4 * polar) * 0.15 + cos(3 * angle - phase) * 0.12
                        let taper: Float = broad ? 1 : 0.5 + t
                        let radius = spread * (upper ? 0.72 : 1) * taper * sin(polar)
                        point = radial * (radius * (1 + ripple))
                        point.x += shift * cos(phase)
                        point.z += shift * sin(phase)
                        point.y = height + cos(polar) * (upper ? 1.22 : 1.56) + ripple * sin(polar)
                        normal = radial * sin(polar)
                        normal.y = cos(polar)
                    }
                    points.append(base + point * scale)
                    normals.append(normal)
                    guard ring < rings else { continue }
                    let a = first + UInt32(ring * slices + slice)
                    let b = first + UInt32(ring * slices + (slice + 1) % slices)
                    let stride = UInt32(slices)
                    if trunk || ring > 0 { triangles.append(contentsOf: [a, b, a + stride]) }
                    if trunk || ring < rings - 1 { triangles.append(contentsOf: [b, b + stride, a + stride]) }
                }
            }
        }

        func install(on root: Entity, material: PhysicallyBasedMaterial) {
            var descriptor = MeshDescriptor(name: "Trackside grove")
            descriptor.positions = MeshBuffer(points)
            descriptor.normals = MeshBuffer(normals)
            descriptor.primitives = .triangles(triangles)
            guard let mesh = try? MeshResource.generate(from: [descriptor]) else { return }
            root.addChild(ModelEntity(mesh: mesh, materials: [material]))
        }
    }

    private static func addStreetBackdrop(to root: Entity, circuit: CircuitData, spline: TrackSpline) {
        let seed = circuit.id.unicodeScalars.reduce(UInt64(951)) { $0 &* 31 &+ UInt64($1.value) }
        var rng = SeededGenerator(seed: seed)
        let buildingMesh = MeshResource.generateBox(size: 1)
        let colors = [
            UIColor(red: 0.36, green: 0.38, blue: 0.39, alpha: 1),
            UIColor(red: 0.49, green: 0.45, blue: 0.39, alpha: 1),
            UIColor(red: 0.25, green: 0.29, blue: 0.33, alpha: 1)
        ]
        let materials = colors.map { RaceTextureLibrary.pbr(color: $0, roughness: 0.86) }
        var centers: [SIMD3<Float>] = []
        for attempt in 0..<36 {
            guard centers.count < 14 else { break }
            let sample = spline.sample(at: Float(attempt) / 36)
            let width = Float.random(in: 5...12, using: &rng)
            let height = Float.random(in: 6...18, using: &rng)
            let depth = Float.random(in: 5...12, using: &rng)
            let point = sample.position + sample.right * Float.random(in: 31...58, using: &rng)
            let center = SIMD3<Float>(point.x, -0.05, point.z)
            guard centers.allSatisfy({ simd_distance_squared(center, $0) > 14 * 14 }),
                  spline.isFootprintClear(center: center, right: sample.right, forward: sample.tangent,
                                          halfWidth: width * 0.5, halfDepth: depth * 0.5,
                                          minClearance: spline.trackWidth * 1.6) else { continue }
            let tower = ModelEntity(mesh: buildingMesh, materials: [materials[attempt % materials.count]])
            tower.position = center + SIMD3<Float>(0, height * 0.5, 0)
            tower.scale = SIMD3<Float>(width, height, depth)
            tower.orientation = simd_quatf(angle: atan2(sample.tangent.x, sample.tangent.z),
                                           axis: SIMD3<Float>(0, 1, 0))
            root.addChild(tower)
            centers.append(center)
        }
    }

    @MainActor
    final class FloodlightRig {
        let fixtures = Entity()
        var anchors: [SIMD3<Float>] = []
        var lights: [PointLight] = []
        private var lastFocus: SIMD3<Float>?

        func setNight(_ enabled: Bool) {
            fixtures.isEnabled = enabled
            lastFocus = nil
            for light in lights { light.isEnabled = false }
        }

        func update(near focus: SIMD3<Float>) {
            guard fixtures.isEnabled else { return }
            if let lastFocus, simd_distance_squared(lastFocus, focus) < 9 { return }
            lastFocus = focus
            // Fixed-size nearest-three selection, no sorted array per refresh.
            var best = SIMD3<Float>(repeating: .greatestFiniteMagnitude)
            var indices = SIMD3<Int>(repeating: -1)
            for (index, anchor) in anchors.enumerated() {
                let distance = simd_distance_squared(anchor, focus)
                guard distance < best.z else { continue }
                if distance < best.y {
                    best.z = best.y
                    indices.z = indices.y
                    if distance < best.x {
                        best.y = best.x
                        indices.y = indices.x
                        best.x = distance
                        indices.x = index
                    } else {
                        best.y = distance
                        indices.y = index
                    }
                } else {
                    best.z = distance
                    indices.z = index
                }
            }
            for (slot, light) in lights.prefix(3).enumerated() {
                guard indices[slot] >= 0 else { continue }
                let anchor = anchors[indices[slot]]
                if light.position != anchor { light.position = anchor }
                if !light.isEnabled { light.isEnabled = true }
            }
        }
    }

    private static func addFloodlights(to root: Entity, spline: TrackSpline, style: RaceEnvironmentStyle) -> FloodlightRig {
        let rig = FloodlightRig()
        root.addChild(rig.fixtures)
        let towerMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.42, green: 0.45, blue: 0.52, alpha: 1),
            roughness: 0.35, metallic: 0.75
        )
        let poleMesh = MeshResource.generateCylinder(height: 10, radius: 0.22)
        let lampMesh = MeshResource.generateBox(width: 1.7, height: 0.75, depth: 0.4)
        let lampMat = UnlitMaterial(color: UIColor(white: 0.92, alpha: 1))
        let glow = RaceTextureLibrary.glow(color: .white, width: 4.8, height: 2.8)
        let count = min(48, max(12, Int((spline.totalLength / 32).rounded())))
        let original: [Float] = [0.02, 0.18, 0.35, 0.52, 0.69, 0.86]
        let extra = (0..<count).map { Float($0) / Float(count) }.filter { t in
            !original.contains { min(abs(t - $0), 1 - abs(t - $0)) * spline.totalLength < 16 }
        }
        struct TowerGroup {
            var poles: [Transform] = []
            var lamps: [Transform] = []
        }
        var daytime: [SIMD2<Int>: TowerGroup] = [:]
        var nighttime: [SIMD2<Int>: TowerGroup] = [:]
        // Reuse a temporary entity to compute the existing look-at rotation.
        let aiming = Entity()
        for (index, fraction) in (original + extra).enumerated() {
            let sample = spline.sample(at: fraction)
            let offset = sample.right * (spline.trackWidth * 1.55)
            let candidates = [sample.position + offset, sample.position - offset]
            guard let base = candidates.first(where: {
                spline.isPointClearOfTrack($0, minDistance: spline.trackWidth * 0.78)
            }) else { continue }
            let cell = SIMD2(Int(floor(base.x / 72)), Int(floor(base.z / 72)))
            let pole = Transform(translation: base + SIMD3<Float>(0, 5, 0))
            let position = base + SIMD3<Float>(0, 10.1, 0)
            aiming.look(at: sample.position, from: position, relativeTo: nil)
            if index < original.count {
                daytime[cell, default: TowerGroup()].poles.append(pole)
                daytime[cell, default: TowerGroup()].lamps.append(aiming.transform)
            } else {
                nighttime[cell, default: TowerGroup()].poles.append(pole)
                nighttime[cell, default: TowerGroup()].lamps.append(aiming.transform)
            }
            if let halo = glow?.clone(recursive: false) {
                halo.look(at: sample.position, from: position, relativeTo: nil)
                halo.position += simd_normalize(sample.position - position) * 0.24
                rig.fixtures.addChild(halo)
            }
            rig.anchors.append(position - SIMD3<Float>(0, 0.6, 0))
        }
        for group in daytime.values {
            addRepeatedMesh(poleMesh, material: towerMat, placements: group.poles, to: root)
            addRepeatedMesh(lampMesh, material: lampMat, placements: group.lamps, to: root)
        }
        for group in nighttime.values {
            addRepeatedMesh(poleMesh, material: towerMat, placements: group.poles, to: rig.fixtures)
            addRepeatedMesh(lampMesh, material: lampMat, placements: group.lamps, to: rig.fixtures)
        }
        for _ in 0..<min(3, rig.anchors.count) {
            let light = PointLight()
            light.light.color = UIColor(red: 0.93, green: 0.96, blue: 1, alpha: 1)
            light.light.attenuationRadius = 42
            light.light.intensity = 116000
            rig.fixtures.addChild(light)
            rig.lights.append(light)
        }
        rig.setNight(style == .night)
        return rig
    }

    // MARK: - Pit Crew & Spare Tyres

    private static func addPitCrew(to root: Entity, spline: TrackSpline) -> [Entity] {
        let box = spline.pitBoxPose
        let yaw = atan2(box.tangent.x, box.tangent.z)
        let rot = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))

        let suitMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.88, green: 0.02, blue: 0.0, alpha: 1.0),
            roughness: 0.6
        )
        let helmetMat = RaceTextureLibrary.pbr(color: .white, roughness: 0.25, metallic: 0.2)
        let gunMat = RaceTextureLibrary.pbr(color: UIColor(white: 0.10, alpha: 1.0), roughness: 0.4, metallic: 0.7)

        let bodyMesh = MeshResource.generateCylinder(height: 1.25, radius: 0.23)
        let headMesh = MeshResource.generateSphere(radius: 0.17)
        let gunMesh = MeshResource.generateBox(width: 0.14, height: 0.16, depth: 0.34)

        // 8 crew positions: 4 tyre gunners, 2 wheel carriers, front jack, rear jack
        let offsets: [(lateral: Float, fore: Float)] = [
            (-1.9,  1.45), (1.9,  1.45), // Front gunners
            (-1.9, -1.35), (1.9, -1.35), // Rear gunners
            (-2.6,  0.40), (2.6,  0.40), // Tyre carriers
            ( 0.0,  2.75), (0.0, -2.55)  // Front & rear jacks
        ]

        var crew: [Entity] = []
        for off in offsets {
            let member = Entity()
            let body = ModelEntity(mesh: bodyMesh, materials: [suitMat])
            body.position = SIMD3<Float>(0, 0.62, 0)
            let head = ModelEntity(mesh: headMesh, materials: [helmetMat])
            head.position = SIMD3<Float>(0, 1.40, 0)
            let gun = ModelEntity(mesh: gunMesh, materials: [gunMat])
            gun.position = SIMD3<Float>(off.lateral > 0 ? -0.22 : 0.22, 0.82, 0.18)

            member.addChild(body)
            member.addChild(head)
            member.addChild(gun)

            member.position = box.position + box.right * off.lateral + box.tangent * off.fore
            member.orientation = rot
            member.isEnabled = false
            root.addChild(member)
            crew.append(member)
        }
        return crew
    }

    private static func addSpareTyres(to root: Entity, spline: TrackSpline) -> [Entity] {
        let box = spline.pitBoxPose
        let yaw = atan2(box.tangent.x, box.tangent.z)
        let rot = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
        let alignAxle = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(0, 0, 1))

        let rubberMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.07, green: 0.07, blue: 0.08, alpha: 1.0),
            roughness: 0.90
        )
        let ringMat = UnlitMaterial(color: UIColor(red: 0.95, green: 0.80, blue: 0.12, alpha: 1.0))

        let tyreMesh = MeshResource.generateCylinder(height: 0.36, radius: 0.34)
        let ringMesh = MeshResource.generateCylinder(height: 0.38, radius: 0.24)

        let sideOffsets: [(lateral: Float, fore: Float)] = [
            (-2.8,  1.55), (2.8,  1.55),
            (-2.8, -1.42), (2.8, -1.42)
        ]

        var spares: [Entity] = []
        for off in sideOffsets {
            let wheel = Entity()
            let tyre = ModelEntity(mesh: tyreMesh, materials: [rubberMat])
            tyre.orientation = alignAxle
            let ring = ModelEntity(mesh: ringMesh, materials: [ringMat])
            ring.orientation = alignAxle
            wheel.addChild(tyre)
            wheel.addChild(ring)

            wheel.position = box.position + box.right * off.lateral + box.tangent * off.fore + SIMD3<Float>(0, 0.34, 0)
            wheel.orientation = rot
            wheel.isEnabled = false
            root.addChild(wheel)
            spares.append(wheel)
        }
        return spares
    }
}
=======
//
//  TryOn3DTrackBuilder.swift
//  f1
//
//  Arc-length track spline + textured procedural RealityKit 3D circuit environment builder.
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

    var isUsable: Bool {
        samples.count >= 16 && totalLength > 10
    }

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

        // Helper for 2D XZ segment-segment intersection (detects figure-8 crossovers like Suzuka)
        func segmentsIntersectXZ(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>, _ d: SIMD3<Float>) -> Bool {
            func ccw(_ p1: SIMD3<Float>, _ p2: SIMD3<Float>, _ p3: SIMD3<Float>) -> Bool {
                (p3.z - p1.z) * (p2.x - p1.x) > (p2.z - p1.z) * (p3.x - p1.x)
            }
            return ccw(a, c, d) != ccw(b, c, d) && ccw(a, b, c) != ccw(a, b, d)
        }

        func cyclicIndexDist(_ a: Int, _ b: Int) -> Int {
            let d = abs(a - b)
            return min(d, sampleCount - d)
        }

        // 1. Detect true figure-8 crossover (e.g. Japanese GP / Suzuka)
        var crossingPair: (lower: Int, upper: Int)? = nil
        outerSearch: for i in 0..<max(0, sampleCount - 35) {
            let a = positions[i]
            let b = positions[(i + 1) % sampleCount]
            let dir1 = simd_normalize(SIMD2<Float>(b.x - a.x, b.z - a.z))
            for j in (i + 35)..<sampleCount {
                if sampleCount - (j - i) < 35 { continue }
                let c = positions[j]
                let d = positions[(j + 1) % sampleCount]
                if segmentsIntersectXZ(a, b, c, d) {
                    let dir2 = simd_normalize(SIMD2<Float>(d.x - c.x, d.z - c.z))
                    // True bridge crossing has a clear angle (> 30 deg), not a parallel hairpin seam
                    if abs(simd_dot(dir1, dir2)) < 0.86 {
                        // Keep the pit-zone / start-finish side at y = 0; elevate the opposite span
                        let iDistToPit = min(i, sampleCount - i)
                        let jDistToPit = min(j, sampleCount - j)
                        crossingPair = iDistToPit <= jDistToPit ? (i, j) : (j, i)
                        break outerSearch
                    }
                }
            }
        }

        // 2. Adaptive worldScale for tight/narrow circuits so parallel straights & barriers never overlap
        var minNonCrossingDist: Float = .greatestFiniteMagnitude
        for i in stride(from: 0, to: sampleCount, by: 2) {
            for j in stride(from: i + 24, to: sampleCount, by: 2) {
                if sampleCount - (j - i) < 24 { continue }
                if let cross = crossingPair {
                    if (cyclicIndexDist(i, cross.lower) < 24 && cyclicIndexDist(j, cross.upper) < 24) ||
                       (cyclicIndexDist(i, cross.upper) < 24 && cyclicIndexDist(j, cross.lower) < 24) {
                        continue
                    }
                }
                let dist = simd_length(positions[i] - positions[j])
                if dist < minNonCrossingDist {
                    minNonCrossingDist = dist
                }
            }
        }

        let targetClearance: Float = 14.5
        let scaleBoost: Float = minNonCrossingDist < targetClearance
            ? min(2.15, max(1.0, targetClearance / max(3.8, minNonCrossingDist)))
            : 1.0
        var adjustedTotalLen = totalLen
        if scaleBoost > 1.01 {
            for i in 0..<sampleCount {
                positions[i].x *= scaleBoost
                positions[i].z *= scaleBoost
            }
            adjustedTotalLen *= scaleBoost
        }

        // 3. Apply smooth raised-cosine 3D overpass bridge elevation for figure-8 crossover
        if let cross = crossingPair {
            let bridgeHeight: Float = 5.6
            let halfSpan = 30
            for offset in -halfSpan...halfSpan {
                let idx = (cross.upper + offset + sampleCount) % sampleCount
                let ratio = Float(abs(offset)) / Float(halfSpan)
                let elev = bridgeHeight * 0.5 * (1.0 + cos(.pi * ratio))
                positions[idx].y = max(positions[idx].y, elev)
            }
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
            // Right perpendicular in XZ plane oriented toward exterior
            let perp = SIMD3<Float>(-tVec.z * outwardSign, 0, tVec.x * outwardSign)
            rights[i] = safeNormalize(perp, fallback: SIMD3<Float>(0, 0, 1))

            let v1 = safeNormalize(curr - prev, fallback: tVec)
            let v2 = safeNormalize(next - curr, fallback: tVec)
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

        // Bounds for top-down camera & sky dome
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
            totalLength: adjustedTotalLen,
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

    /// Checks whether a world XZ point stays at least `minDistance` away from all track & pit-lane segments.
    func isPointClearOfTrack(_ point: SIMD3<Float>, minDistance: Float) -> Bool {
        let minSq = minDistance * minDistance
        let pitMinSq = (minDistance * 0.85) * (minDistance * 0.85)
        for sample in samples {
            let dx = point.x - sample.position.x
            let dz = point.z - sample.position.z
            if (dx * dx + dz * dz) < minSq {
                return false
            }
            if sample.s >= 0.85 || sample.s <= 0.12 {
                let pitPos = sample.position + sample.right * pitOffset
                let pdx = point.x - pitPos.x
                let pdz = point.z - pitPos.z
                if (pdx * pdx + pdz * pdz) < pitMinSq {
                    return false
                }
            }
        }
        return true
    }

    /// Checks whether an oriented rectangular footprint (center + 4 corners + 4 edge midpoints) is clear of all track segments.
    func isFootprintClear(
        center: SIMD3<Float>,
        right: SIMD3<Float>,
        forward: SIMD3<Float>,
        halfWidth: Float,
        halfDepth: Float,
        minClearance: Float
    ) -> Bool {
        let testPoints: [SIMD3<Float>] = [
            center,
            center + right * halfWidth + forward * halfDepth,
            center - right * halfWidth + forward * halfDepth,
            center + right * halfWidth - forward * halfDepth,
            center - right * halfWidth - forward * halfDepth,
            center + right * halfWidth,
            center - right * halfWidth,
            center + forward * halfDepth,
            center - forward * halfDepth
        ]
        for pt in testPoints {
            if !isPointClearOfTrack(pt, minDistance: minClearance) {
                return false
            }
        }
        return true
    }
}

// MARK: - Procedural 3D Track Environment Builder

@MainActor
enum TryOn3DTrackBuilder {

    static func buildEnvironment(
        for circuit: CircuitData,
        spline: TrackSpline,
        style: RaceEnvironmentStyle
    ) -> (root: Entity, startLights: [ModelEntity], pitCrew: [Entity], spareTyres: [Entity], skyDome: ModelEntity, nightLights: [PointLight]) {
        let root = Entity()
        let halfW = spline.trackWidth * 0.5

        // 0. Sky dome
        let skyDome = addSkyDome(to: root, spline: spline, style: style)

        // 1. Textured grass ground plane
        addGroundPlane(to: root, spline: spline)

        // 2. Runoff apron ribbon under track
        if let runoffMesh = generateRibbonMesh(
            spline: spline,
            innerOffset: -(spline.trackWidth * 0.72),
            outerOffset: spline.trackWidth * 0.72,
            y: 0.004,
            closed: true,
            metersPerRepeat: 12.0
        ) {
            let runoffMat = RaceTextureLibrary.pbr(
                color: UIColor(red: 0.09, green: 0.10, blue: 0.12, alpha: 1.0),
                roughness: 0.92,
                doubleSided: true
            )
            root.addChild(ModelEntity(mesh: runoffMesh, materials: [runoffMat]))
        }

        // 3. Textured main racing asphalt
        if let asphaltMesh = generateRibbonMesh(
            spline: spline,
            innerOffset: -halfW,
            outerOffset: halfW,
            y: 0.02,
            closed: true,
            metersPerRepeat: 10.0
        ) {
            let asphaltMat = RaceTextureLibrary.pbr(
                color: .white,
                texture: RaceTextureLibrary.asphalt(),
                roughness: 0.78,
                metallic: 0.05,
                doubleSided: true
            )
            root.addChild(ModelEntity(mesh: asphaltMesh, materials: [asphaltMat]))
        }

        // 3b. Rubbered-in racing line groove
        if let grooveMesh = generateRibbonMesh(
            spline: spline,
            innerOffset: -halfW * 0.34,
            outerOffset: halfW * 0.34,
            y: 0.024,
            closed: true,
            metersPerRepeat: 10.0
        ) {
            let grooveMat = RaceTextureLibrary.pbr(
                color: UIColor(red: 0.075, green: 0.08, blue: 0.10, alpha: 1.0),
                roughness: 0.56,
                doubleSided: true
            )
            root.addChild(ModelEntity(mesh: grooveMesh, materials: [grooveMat]))
        }

        // 4. White track boundary lines
        var whiteLineMat = UnlitMaterial(color: UIColor.white.withAlphaComponent(0.9))
        whiteLineMat.faceCulling = .none
        if let leftLine = generateRibbonMesh(spline: spline, innerOffset: -halfW + 0.05, outerOffset: -halfW + 0.28, y: 0.03, closed: true) {
            root.addChild(ModelEntity(mesh: leftLine, materials: [whiteLineMat]))
        }
        if let rightLine = generateRibbonMesh(spline: spline, innerOffset: halfW - 0.28, outerOffset: halfW - 0.05, y: 0.03, closed: true) {
            root.addChild(ModelEntity(mesh: rightLine, materials: [whiteLineMat]))
        }

        // 5. Merged red & white corner kerbs
        addCornerKerbs(to: root, spline: spline, halfWidth: halfW)

        // 6. Gravel traps on outside of tight corners
        addGravelTraps(to: root, spline: spline, halfWidth: halfW)

        // 7. Continuous Armco barriers & tyre walls + 3D overpass bridge deck/pillars (Suzuka)
        addSafetyBarriers(to: root, spline: spline)
        addOverpassBridge(to: root, spline: spline, halfWidth: halfW)

        // 8. Pit complex (pit lane, pit wall, speed line, garages, doors, pit box)
        addPitComplex(to: root, spline: spline)

        // 9. Start/Finish chequered line & APEX GP gantry
        let lights = addStartFinishGantry(to: root, spline: spline)

        // 10. Tiered grandstands with crowd texture + sponsor boards
        addGrandstands(to: root, spline: spline)
        addSponsorBoards(to: root, spline: spline)

        // 11. Trees scattered outside circuit + floodlights (with night/dusk PointLights)
        addTrees(to: root, circuit: circuit, spline: spline)
        let nightLights = addFloodlights(to: root, spline: spline, style: style)

        // 12. Animated 8-member pit crew & 4 spare tyres
        let crew = addPitCrew(to: root, spline: spline)
        let spareTyres = addSpareTyres(to: root, spline: spline)

        return (root, lights, crew, spareTyres, skyDome, nightLights)
    }

    static func applySkyMaterial(to skyDome: ModelEntity, style: RaceEnvironmentStyle) {
        var skyMat = UnlitMaterial(color: .white)
        if let tex = RaceTextureLibrary.sky(style: style) {
            skyMat.color = .init(tint: .white, texture: .init(tex))
        } else {
            skyMat.color = .init(tint: UIColor(red: 0.14, green: 0.22, blue: 0.36, alpha: 1.0))
        }
        skyMat.faceCulling = .none
        skyDome.model?.materials = [skyMat]
    }

    // MARK: - Sky Dome & Ground

    private static func addSkyDome(to root: Entity, spline: TrackSpline, style: RaceEnvironmentStyle) -> ModelEntity {
        let skyRadius = spline.boundsRadius * 4.0
        let skyMesh = MeshResource.generateSphere(radius: skyRadius)
        let skyEntity = ModelEntity(mesh: skyMesh, materials: [])
        applySkyMaterial(to: skyEntity, style: style)
        skyEntity.position = spline.boundsCenter
        root.addChild(skyEntity)
        return skyEntity
    }

    private static func addGroundPlane(to root: Entity, spline: TrackSpline) {
        let groundSize = spline.boundsRadius * 8.0
        let half = groundSize * 0.5
        let uvRepeats = max(16.0, groundSize / 16.0)

        let positions: [SIMD3<Float>] = [
            SIMD3<Float>(-half, -0.05, -half),
            SIMD3<Float>( half, -0.05, -half),
            SIMD3<Float>( half, -0.05,  half),
            SIMD3<Float>(-half, -0.05,  half)
        ]
        let normals = [SIMD3<Float>](repeating: SIMD3<Float>(0, 1, 0), count: 4)
        let uvs: [SIMD2<Float>] = [
            SIMD2<Float>(0, 0),
            SIMD2<Float>(uvRepeats, 0),
            SIMD2<Float>(uvRepeats, uvRepeats),
            SIMD2<Float>(0, uvRepeats)
        ]
        let indices: [UInt32] = [0, 3, 2, 0, 2, 1]

        var desc = MeshDescriptor(name: "GrassGround")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        desc.primitives = .triangles(indices)

        guard let mesh = try? MeshResource.generate(from: [desc]) else { return }
        let grassMat = RaceTextureLibrary.pbr(
            color: .white,
            texture: RaceTextureLibrary.grass(),
            roughness: 0.95,
            metallic: 0.0,
            doubleSided: true
        )
        let ground = ModelEntity(mesh: mesh, materials: [grassMat])
        ground.position = SIMD3<Float>(spline.boundsCenter.x, 0, spline.boundsCenter.z)
        root.addChild(ground)
    }

    // MARK: - Ribbon & Wall Mesh Generators

    private static func generateRibbonMesh(
        spline: TrackSpline,
        innerOffset: Float,
        outerOffset: Float,
        y: Float,
        closed: Bool,
        rangeIndices: [Int]? = nil,
        pitLane: Bool = false,
        metersPerRepeat: Float = 10.0
    ) -> MeshResource? {
        let count = spline.samples.count
        var indices = rangeIndices ?? Array(0..<count)
        guard indices.count >= 2 else { return nil }

        // Close loop by appending start sample so UVs do not snap back at the seam
        if closed, let first = indices.first {
            indices.append(first)
        }

        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var triangles: [UInt32] = []

        positions.reserveCapacity(indices.count * 2)
        normals.reserveCapacity(indices.count * 2)
        uvs.reserveCapacity(indices.count * 2)

        var accumDist: Float = 0
        var prevCenter: SIMD3<Float>?

        for idx in indices {
            let s = spline.samples[idx % count]
            let centerOffset: Float = pitLane ? spline.pitOffset : 0
            let centerPos = s.position + s.right * centerOffset
            if let prev = prevCenter {
                accumDist += simd_length(centerPos - prev)
            }
            prevCenter = centerPos

            let pInner = s.position + s.right * (centerOffset + innerOffset) + SIMD3<Float>(0, y, 0)
            let pOuter = s.position + s.right * (centerOffset + outerOffset) + SIMD3<Float>(0, y, 0)
            let vCoord = accumDist / max(0.5, metersPerRepeat)

            positions.append(pInner)
            positions.append(pOuter)
            normals.append(SIMD3<Float>(0, 1, 0))
            normals.append(SIMD3<Float>(0, 1, 0))
            uvs.append(SIMD2<Float>(0, vCoord))
            uvs.append(SIMD2<Float>(1, vCoord))
        }

        for i in 0..<(indices.count - 1) {
            let i0 = UInt32(i * 2)
            let i1 = UInt32(i * 2 + 1)
            let i2 = UInt32((i + 1) * 2)
            let i3 = UInt32((i + 1) * 2 + 1)

            triangles.append(contentsOf: [i0, i2, i1])
            triangles.append(contentsOf: [i1, i2, i3])
        }

        var descriptor = MeshDescriptor(name: "TrackRibbon")
        descriptor.positions = MeshBuffer(positions)
        descriptor.normals = MeshBuffer(normals)
        descriptor.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        descriptor.primitives = .triangles(triangles)
        return try? MeshResource.generate(from: [descriptor])
    }

    private static func generateWallMesh(
        spline: TrackSpline,
        lateral: (TrackSample) -> Float,
        height: Float,
        baseY: Float = 0,
        thickness: Float = 0.28,
        metersPerRepeat: Float = 4.0,
        filter: ((TrackSample) -> Bool)? = nil
    ) -> MeshResource? {
        let count = spline.samples.count
        guard count >= 4 else { return nil }

        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var triangles: [UInt32] = []

        var vCoord: Float = 0

        for i in 0..<count {
            let sA = spline.samples[i]
            let sB = spline.samples[(i + 1) % count]
            if let filter, (!filter(sA) || !filter(sB)) {
                continue
            }

            let latA = lateral(sA)
            let latB = lateral(sB)
            let signA: Float = latA >= 0 ? 1 : -1
            let signB: Float = latB >= 0 ? 1 : -1

            let pA = sA.position + sA.right * latA
            let pB = sB.position + sB.right * latB

            // Guard: skip any barrier segment that would slice across another track section at the same elevation
            let mid = (pA + pB) * 0.5
            let minWallTrackClearSq = (spline.trackWidth * 0.62) * (spline.trackWidth * 0.62)
            var clipsOtherTrack = false
            for k in 0..<count {
                let dIdx = abs(k - i)
                let cyc = min(dIdx, count - dIdx)
                if cyc < 14 { continue }
                let other = spline.samples[k].position
                if abs(mid.y - other.y) > 3.2 { continue }
                let dx = mid.x - other.x
                let dz = mid.z - other.z
                if (dx * dx + dz * dz) < minWallTrackClearSq {
                    clipsOtherTrack = true
                    break
                }
            }
            if clipsOtherTrack { continue }
            let pAOut = pA + sA.right * (signA * thickness)
            let pBOut = pB + sB.right * (signB * thickness)

            let segLen = simd_length(pB - pA)
            let vNext = vCoord + segLen / max(0.5, metersPerRepeat)

            // Front vertical face
            let b0 = UInt32(positions.count)
            positions.append(pA + SIMD3<Float>(0, baseY, 0))
            positions.append(pB + SIMD3<Float>(0, baseY, 0))
            positions.append(pA + SIMD3<Float>(0, baseY + height, 0))
            positions.append(pB + SIMD3<Float>(0, baseY + height, 0))
            let faceNorm = simd_normalize(-sA.right * signA)
            normals.append(contentsOf: [faceNorm, faceNorm, faceNorm, faceNorm])
            uvs.append(contentsOf: [
                SIMD2<Float>(vCoord, 1),
                SIMD2<Float>(vNext, 1),
                SIMD2<Float>(vCoord, 0),
                SIMD2<Float>(vNext, 0)
            ])
            triangles.append(contentsOf: [b0, b0 + 1, b0 + 2, b0 + 1, b0 + 3, b0 + 2])

            // Top cap
            let b1 = UInt32(positions.count)
            positions.append(pA + SIMD3<Float>(0, baseY + height, 0))
            positions.append(pB + SIMD3<Float>(0, baseY + height, 0))
            positions.append(pAOut + SIMD3<Float>(0, baseY + height, 0))
            positions.append(pBOut + SIMD3<Float>(0, baseY + height, 0))
            let up = SIMD3<Float>(0, 1, 0)
            normals.append(contentsOf: [up, up, up, up])
            uvs.append(contentsOf: [
                SIMD2<Float>(vCoord, 0),
                SIMD2<Float>(vNext, 0),
                SIMD2<Float>(vCoord, 0.25),
                SIMD2<Float>(vNext, 0.25)
            ])
            triangles.append(contentsOf: [b1, b1 + 1, b1 + 2, b1 + 1, b1 + 3, b1 + 2])

            vCoord = vNext
        }

        guard !triangles.isEmpty else { return nil }
        var desc = MeshDescriptor(name: "WallMesh")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        desc.primitives = .triangles(triangles)
        return try? MeshResource.generate(from: [desc])
    }

    // MARK: - Merged Kerbs, Gravel Traps & Barriers

    private static func addCornerKerbs(to root: Entity, spline: TrackSpline, halfWidth: Float) {
        let count = spline.samples.count
        var redPos: [SIMD3<Float>] = []
        var redNorm: [SIMD3<Float>] = []
        var redTris: [UInt32] = []

        var whitePos: [SIMD3<Float>] = []
        var whiteNorm: [SIMD3<Float>] = []
        var whiteTris: [UInt32] = []

        let kerbWidth: Float = 1.1
        let kerbY: Float = 0.05
        let segDist = spline.totalLength / Float(count)

        for i in 0..<count {
            let sA = spline.samples[i]
            let sB = spline.samples[(i + 1) % count]
            guard sA.curvature > 0.28 || sB.curvature > 0.28 else { continue }

            let bandIndex = Int((Float(i) * segDist) / 1.6)
            let isRed = bandIndex % 2 == 0

            for side in [-1.0 as Float, 1.0 as Float] {
                let innerLat = side * halfWidth
                let outerLat = side * (halfWidth + kerbWidth)

                let p0 = sA.position + sA.right * innerLat + SIMD3<Float>(0, kerbY, 0)
                let p1 = sA.position + sA.right * outerLat + SIMD3<Float>(0, kerbY, 0)
                let p2 = sB.position + sB.right * innerLat + SIMD3<Float>(0, kerbY, 0)
                let p3 = sB.position + sB.right * outerLat + SIMD3<Float>(0, kerbY, 0)

                if isRed {
                    let base = UInt32(redPos.count)
                    redPos.append(contentsOf: [p0, p1, p2, p3])
                    redNorm.append(contentsOf: Array(repeating: SIMD3<Float>(0, 1, 0), count: 4))
                    redTris.append(contentsOf: [base, base + 2, base + 1, base + 1, base + 2, base + 3])
                } else {
                    let base = UInt32(whitePos.count)
                    whitePos.append(contentsOf: [p0, p1, p2, p3])
                    whiteNorm.append(contentsOf: Array(repeating: SIMD3<Float>(0, 1, 0), count: 4))
                    whiteTris.append(contentsOf: [base, base + 2, base + 1, base + 1, base + 2, base + 3])
                }
            }
        }

        if !redTris.isEmpty {
            var desc = MeshDescriptor(name: "RedKerbs")
            desc.positions = MeshBuffer(redPos)
            desc.normals = MeshBuffer(redNorm)
            desc.primitives = .triangles(redTris)
            if let mesh = try? MeshResource.generate(from: [desc]) {
                let mat = RaceTextureLibrary.pbr(
                    color: UIColor(red: 0.88, green: 0.02, blue: 0.0, alpha: 1.0),
                    roughness: 0.65,
                    doubleSided: true
                )
                root.addChild(ModelEntity(mesh: mesh, materials: [mat]))
            }
        }

        if !whiteTris.isEmpty {
            var desc = MeshDescriptor(name: "WhiteKerbs")
            desc.positions = MeshBuffer(whitePos)
            desc.normals = MeshBuffer(whiteNorm)
            desc.primitives = .triangles(whiteTris)
            if let mesh = try? MeshResource.generate(from: [desc]) {
                let mat = RaceTextureLibrary.pbr(
                    color: UIColor(white: 0.94, alpha: 1.0),
                    roughness: 0.65,
                    doubleSided: true
                )
                root.addChild(ModelEntity(mesh: mesh, materials: [mat]))
            }
        }
    }

    private static func addGravelTraps(to root: Entity, spline: TrackSpline, halfWidth: Float) {
        let count = spline.samples.count
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var triangles: [UInt32] = []

        let segDist = spline.totalLength / Float(count)
        let repeatM: Float = 6.0

        for i in 0..<count {
            let sA = spline.samples[i]
            let sB = spline.samples[(i + 1) % count]
            guard sA.curvature > 0.45 else { continue }
            guard sA.position.y < 0.25 && sB.position.y < 0.25 else { continue }
            if sA.s >= 0.87 || sA.s <= 0.11 { continue }

            let tPrev = spline.samples[(i - 3 + count) % count].tangent
            let tNext = spline.samples[(i + 3) % count].tangent
            let d = simd_dot(tNext - tPrev, sA.right)
            let outside: Float = d > 0 ? -1.0 : 1.0

            let p0 = sA.position + sA.right * (outside * (halfWidth + 1.2)) + SIMD3<Float>(0, 0.014, 0)
            let p1 = sA.position + sA.right * (outside * (halfWidth + 7.0)) + SIMD3<Float>(0, 0.014, 0)
            let p2 = sB.position + sB.right * (outside * (halfWidth + 1.2)) + SIMD3<Float>(0, 0.014, 0)
            let p3 = sB.position + sB.right * (outside * (halfWidth + 7.0)) + SIMD3<Float>(0, 0.014, 0)

            let v0 = (Float(i) * segDist) / repeatM
            let v1 = (Float(i + 1) * segDist) / repeatM

            let base = UInt32(positions.count)
            positions.append(contentsOf: [p0, p1, p2, p3])
            normals.append(contentsOf: Array(repeating: SIMD3<Float>(0, 1, 0), count: 4))
            uvs.append(contentsOf: [
                SIMD2<Float>(0, v0),
                SIMD2<Float>(1, v0),
                SIMD2<Float>(0, v1),
                SIMD2<Float>(1, v1)
            ])
            triangles.append(contentsOf: [base, base + 2, base + 1, base + 1, base + 2, base + 3])
        }

        guard !triangles.isEmpty else { return }
        var desc = MeshDescriptor(name: "GravelTraps")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        desc.primitives = .triangles(triangles)

        if let mesh = try? MeshResource.generate(from: [desc]) {
            let gravelMat = RaceTextureLibrary.pbr(
                color: .white,
                texture: RaceTextureLibrary.gravel(),
                roughness: 0.96,
                doubleSided: true
            )
            root.addChild(ModelEntity(mesh: mesh, materials: [gravelMat]))
        }
    }

    private static func addSafetyBarriers(to root: Entity, spline: TrackSpline) {
        let armcoMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.56, green: 0.59, blue: 0.64, alpha: 1.0),
            roughness: 0.35,
            metallic: 0.80,
            doubleSided: true
        )

        // Inner Armco wall
        if let innerMesh = generateWallMesh(
            spline: spline,
            lateral: { _ in -(spline.trackWidth * 0.82) },
            height: 0.95
        ) {
            root.addChild(ModelEntity(mesh: innerMesh, materials: [armcoMat]))
        }

        // Outer Armco wall (pushed out around pit lane)
        if let outerMesh = generateWallMesh(
            spline: spline,
            lateral: { s in
                let isPitZone = s.s >= 0.87 || s.s <= 0.11
                return isPitZone ? (spline.pitOffset + 4.0) : (spline.trackWidth * 0.82)
            },
            height: 0.95
        ) {
            root.addChild(ModelEntity(mesh: outerMesh, materials: [armcoMat]))
        }

        // Red/white tyre-wall barriers in front of outer barriers at sharp corners
        if let tyreWallMesh = generateWallMesh(
            spline: spline,
            lateral: { _ in spline.trackWidth * 0.78 },
            height: 1.05,
            thickness: 0.55,
            metersPerRepeat: 3.2,
            filter: { s in
                s.curvature > 0.36 && !(s.s >= 0.87 || s.s <= 0.11)
            }
        ) {
            let tyreWallMat = RaceTextureLibrary.pbr(
                color: .white,
                texture: RaceTextureLibrary.tyreWall(),
                roughness: 0.85,
                metallic: 0.05,
                doubleSided: true
            )
            root.addChild(ModelEntity(mesh: tyreWallMesh, materials: [tyreWallMat]))
        }
    }

    // MARK: - 3D Overpass Bridge Deck & Support Pillars (Figure-8 Circuits like Suzuka)

    private static func addOverpassBridge(to root: Entity, spline: TrackSpline, halfWidth: Float) {
        let count = spline.samples.count
        let elevatedIndices = (0..<count).filter { spline.samples[$0].position.y > 0.35 }
        guard elevatedIndices.count >= 4 else { return }

        let concreteMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.24, green: 0.25, blue: 0.29, alpha: 1.0),
            roughness: 0.82,
            metallic: 0.10,
            doubleSided: true
        )

        // Bridge underside soffit beneath the elevated asphalt
        if let soffit = generateRibbonMesh(
            spline: spline,
            innerOffset: -(halfWidth + 0.8),
            outerOffset: halfWidth + 0.8,
            y: -0.36,
            closed: false,
            rangeIndices: elevatedIndices,
            metersPerRepeat: 8.0
        ) {
            root.addChild(ModelEntity(mesh: soffit, materials: [concreteMat]))
        }

        // Solid bridge parapet walls along both edges of the elevated span
        for side in [-1.0 as Float, 1.0 as Float] {
            if let parapet = generateWallMesh(
                spline: spline,
                lateral: { _ in side * (halfWidth + 0.55) },
                height: 0.95,
                baseY: -0.36,
                thickness: 0.35,
                filter: { $0.position.y > 0.35 }
            ) {
                root.addChild(ModelEntity(mesh: parapet, materials: [concreteMat]))
            }
        }

        // Concrete support columns under the bridge (validated to stay clear of the underpass road)
        let pillarMinClear = spline.trackWidth * 0.68
        for idx in stride(from: 0, to: elevatedIndices.count, by: 6) {
            let sampleIdx = elevatedIndices[idx]
            let s = spline.samples[sampleIdx]
            let h = s.position.y - 0.32
            guard h > 1.2 else { continue }

            for side in [-1.0 as Float, 1.0 as Float] {
                let colBase = SIMD3<Float>(
                    s.position.x + s.right.x * (side * (halfWidth + 0.45)),
                    0,
                    s.position.z + s.right.z * (side * (halfWidth + 0.45))
                )
                // Make sure column doesn't land on the lower crossing road
                var clearOfLowerRoad = true
                for k in 0..<count {
                    let cyc = min(abs(k - sampleIdx), count - abs(k - sampleIdx))
                    if cyc < 18 { continue }
                    let other = spline.samples[k].position
                    let dx = colBase.x - other.x
                    let dz = colBase.z - other.z
                    if (dx * dx + dz * dz) < (pillarMinClear * pillarMinClear) {
                        clearOfLowerRoad = false
                        break
                    }
                }
                guard clearOfLowerRoad else { continue }

                let col = ModelEntity(
                    mesh: MeshResource.generateBox(width: 0.95, height: h, depth: 1.15, cornerRadius: 0.08),
                    materials: [concreteMat]
                )
                col.position = SIMD3<Float>(colBase.x, h * 0.5, colBase.z)
                col.orientation = simd_quatf(angle: atan2(s.tangent.x, s.tangent.z), axis: SIMD3<Float>(0, 1, 0))
                root.addChild(col)
            }
        }
    }

    // MARK: - Pit Complex

    private static func addPitComplex(to root: Entity, spline: TrackSpline) {
        let count = spline.samples.count
        let startIdx = Int(0.88 * Float(count))
        let endIdx = count + Int(0.10 * Float(count))
        let pitIndices = Array(startIdx...endIdx)

        // Pit lane asphalt
        if let pitMesh = generateRibbonMesh(
            spline: spline,
            innerOffset: -2.4,
            outerOffset: 2.4,
            y: 0.025,
            closed: false,
            rangeIndices: pitIndices,
            pitLane: true,
            metersPerRepeat: 8.0
        ) {
            let pitMat = RaceTextureLibrary.pbr(
                color: UIColor(red: 0.88, green: 0.90, blue: 0.95, alpha: 1.0),
                texture: RaceTextureLibrary.asphalt(),
                roughness: 0.74,
                doubleSided: true
            )
            root.addChild(ModelEntity(mesh: pitMesh, materials: [pitMat]))
        }

        // White pit-lane speed limit line
        if let speedLineMesh = generateRibbonMesh(
            spline: spline,
            innerOffset: -2.35,
            outerOffset: -2.12,
            y: 0.032,
            closed: false,
            rangeIndices: pitIndices,
            pitLane: true
        ) {
            var lineMat = UnlitMaterial(color: UIColor(red: 0.95, green: 0.95, blue: 0.98, alpha: 0.9))
            lineMat.faceCulling = .none
            root.addChild(ModelEntity(mesh: speedLineMesh, materials: [lineMat]))
        }

        // Low concrete pit wall separating main track from pit lane
        let pitWallMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.34, green: 0.36, blue: 0.40, alpha: 1.0),
            roughness: 0.75,
            metallic: 0.20,
            doubleSided: true
        )
        if let pitWallMesh = generateWallMesh(
            spline: spline,
            lateral: { _ in spline.pitOffset - 3.0 },
            height: 0.85,
            thickness: 0.32,
            filter: { s in s.s >= 0.89 || s.s <= 0.08 }
        ) {
            root.addChild(ModelEntity(mesh: pitWallMesh, materials: [pitWallMat]))
        }

        // Pit box painted pad at s = 0.97
        let box = spline.pitBoxPose
        let boxYaw = atan2(box.tangent.x, box.tangent.z)
        let boxMat = UnlitMaterial(color: UIColor(red: 0.88, green: 0.02, blue: 0.0, alpha: 0.88))
        let boxPad = ModelEntity(mesh: MeshResource.generateBox(width: 3.1, height: 0.04, depth: 5.4), materials: [boxMat])
        boxPad.position = box.position + SIMD3<Float>(0, 0.03, 0)
        boxPad.orientation = simd_quatf(angle: boxYaw, axis: SIMD3<Float>(0, 1, 0))
        root.addChild(boxPad)

        // Pit garage bays along s 0.90 .. 0.04
        let garageBodyMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.11, green: 0.12, blue: 0.15, alpha: 1.0),
            roughness: 0.65,
            metallic: 0.25
        )
        let roofLipMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.20, green: 0.21, blue: 0.26, alpha: 1.0),
            roughness: 0.5,
            metallic: 0.5
        )
        let teamDoorColors: [UIColor] = [
            UIColor(red: 0.88, green: 0.02, blue: 0.0, alpha: 1.0),
            UIColor(red: 0.15, green: 0.95, blue: 0.82, alpha: 1.0),
            UIColor(red: 1.00, green: 0.48, blue: 0.0, alpha: 1.0),
            UIColor(red: 0.22, green: 0.48, blue: 0.90, alpha: 1.0),
            UIColor(red: 0.62, green: 0.30, blue: 0.95, alpha: 1.0),
            UIColor(red: 0.14, green: 0.65, blue: 0.45, alpha: 1.0)
        ]

        let bayMesh = MeshResource.generateBox(width: 4.2, height: 2.9, depth: 6.4)
        let roofMesh = MeshResource.generateBox(width: 4.9, height: 0.24, depth: 6.6)
        let doorMesh = MeshResource.generatePlane(width: 4.2, height: 2.2)

        let garageFractions: [Float] = [0.91, 0.935, 0.96, 0.985, 0.01, 0.035]
        for (idx, frac) in garageFractions.enumerated() {
            let s = spline.sample(at: frac)
            let yaw = atan2(s.tangent.x, s.tangent.z)
            let rot = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
            let centerPos = s.position + s.right * (spline.pitOffset + 5.2)

            let bay = ModelEntity(mesh: bayMesh, materials: [garageBodyMat])
            bay.position = centerPos + SIMD3<Float>(0, 1.45, 0)
            bay.orientation = rot
            root.addChild(bay)

            let roof = ModelEntity(mesh: roofMesh, materials: [roofLipMat])
            roof.position = centerPos + SIMD3<Float>(0, 3.02, 0) - s.right * 0.2
            roof.orientation = rot
            root.addChild(roof)

            let doorColor = teamDoorColors[idx % teamDoorColors.count]
            let doorMat = RaceTextureLibrary.pbr(
                color: .white,
                texture: RaceTextureLibrary.garageDoor(color: doorColor),
                repeatUV: false,
                roughness: 0.5,
                metallic: 0.3,
                doubleSided: true
            )
            let door = ModelEntity(mesh: doorMesh, materials: [doorMat])
            // Rotate plane so it faces toward the pit lane (-s.right)
            door.position = centerPos - s.right * 2.12 + SIMD3<Float>(0, 1.15, 0)
            door.orientation = rot * simd_quatf(angle: -.pi * 0.5, axis: SIMD3<Float>(0, 1, 0)) * simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(1, 0, 0))
            root.addChild(door)
        }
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
        let gantryMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.16, green: 0.17, blue: 0.22, alpha: 1.0),
            roughness: 0.35,
            metallic: 0.75
        )
        let pillarMesh = MeshResource.generateBox(width: 0.48, height: 5.5, depth: 0.48)
        for side in [-1.0 as Float, 1.0 as Float] {
            let pillar = ModelEntity(mesh: pillarMesh, materials: [gantryMat])
            pillar.position = s0.position + s0.right * (side * (spline.trackWidth * 0.5 + 0.75)) + SIMD3<Float>(0, 2.75, 0)
            pillar.orientation = rot
            root.addChild(pillar)
        }

        let beam = ModelEntity(
            mesh: MeshResource.generateBox(width: spline.trackWidth + 2.2, height: 1.05, depth: 0.60),
            materials: [gantryMat]
        )
        beam.position = s0.position + SIMD3<Float>(0, 5.2, 0)
        beam.orientation = rot
        root.addChild(beam)

        // Overhead "APEX GP" banner on gantry
        let bannerMat = RaceTextureLibrary.pbr(
            color: .white,
            texture: RaceTextureLibrary.sponsor(
                text: "APEX GP",
                bg: UIColor(red: 0.88, green: 0.02, blue: 0.0, alpha: 1.0),
                fg: .white
            ),
            repeatUV: false,
            roughness: 0.4,
            doubleSided: true
        )
        let banner = ModelEntity(
            mesh: MeshResource.generateBox(width: spline.trackWidth * 0.78, height: 0.92, depth: 0.66),
            materials: [bannerMat]
        )
        banner.position = s0.position + SIMD3<Float>(0, 5.95, 0)
        banner.orientation = rot
        root.addChild(banner)

        // Five overhead starting gantry lights
        var lights: [ModelEntity] = []
        let lightMat = UnlitMaterial(color: UIColor(red: 0.95, green: 0.05, blue: 0.10, alpha: 1.0))
        let lightMesh = MeshResource.generateSphere(radius: 0.22)
        for i in 0..<5 {
            let light = ModelEntity(mesh: lightMesh, materials: [lightMat])
            let offset = Float(i - 2) * 1.15
            light.position = s0.position + s0.right * offset - s0.tangent * 0.36 + SIMD3<Float>(0, 4.95, 0)
            root.addChild(light)
            lights.append(light)
        }

        return lights
    }

    // MARK: - Grandstands & Sponsor Boards

    private static func addGrandstands(to root: Entity, spline: TrackSpline) {
        let concreteMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.18, green: 0.19, blue: 0.24, alpha: 1.0),
            roughness: 0.85,
            metallic: 0.1
        )
        let crowdMat = RaceTextureLibrary.pbr(
            color: .white,
            texture: RaceTextureLibrary.crowd(),
            repeatUV: true,
            roughness: 0.78,
            doubleSided: true
        )
        let roofMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.22, green: 0.23, blue: 0.28, alpha: 1.0),
            roughness: 0.4,
            metallic: 0.6
        )
        let fasciaMat = UnlitMaterial(color: UIColor(red: 0.88, green: 0.02, blue: 0.0, alpha: 1.0))

        // Shared meshes for 4 tiers, roof, fascia, pillars
        let tierMesh = MeshResource.generateBox(width: 1.4, height: 0.85, depth: 19.0)
        let roofMesh = MeshResource.generateBox(width: 6.4, height: 0.28, depth: 19.6)
        let fasciaMesh = MeshResource.generateBox(width: 0.22, height: 0.45, depth: 19.6)
        let pillarMesh = MeshResource.generateBox(width: 0.35, height: 5.2, depth: 0.35)

        for frac in [0.03 as Float, 0.30 as Float, 0.52 as Float, 0.78 as Float] {
            let s = spline.sample(at: frac)
            let yaw = atan2(s.tangent.x, s.tangent.z)
            let rot = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
            let minClear = spline.trackWidth * 0.72

            // Try default side (-right), then opposite side (+right), ensuring zero overlap with any track section
            let sideOptions: [Float] = [-1.0, 1.0]
            var chosenSide: Float? = nil
            for side in sideOptions {
                let candidateBase = s.position + s.right * (side * spline.trackWidth * 1.85)
                let footprintCenter = candidateBase + s.right * (side * 2.0)
                if spline.isFootprintClear(
                    center: footprintCenter,
                    right: s.right,
                    forward: s.tangent,
                    halfWidth: 3.4,
                    halfDepth: 9.8,
                    minClearance: minClear
                ) {
                    chosenSide = side
                    break
                }
            }
            guard let side = chosenSide else { continue }
            let baseCenter = s.position + s.right * (side * spline.trackWidth * 1.85)

            // 4 stepped crowd tiers climbing away from the track
            for tier in 0..<4 {
                let tierEntity = ModelEntity(mesh: tierMesh, materials: [crowdMat])
                let stepOut = Float(tier) * 1.25
                let stepUp = Float(tier) * 0.78 + 0.45
                tierEntity.position = baseCenter + s.right * (side * stepOut) + SIMD3<Float>(0, stepUp, 0)
                tierEntity.orientation = rot
                root.addChild(tierEntity)
            }

            // 3 support pillars at rear
            for zOff in [-8.5 as Float, 0.0 as Float, 8.5 as Float] {
                let pillar = ModelEntity(mesh: pillarMesh, materials: [concreteMat])
                pillar.position = baseCenter + s.right * (side * 4.3) + s.tangent * zOff + SIMD3<Float>(0, 2.6, 0)
                pillar.orientation = rot
                root.addChild(pillar)
            }

            // Cantilever roof & E10600 fascia
            let roof = ModelEntity(mesh: roofMesh, materials: [roofMat])
            roof.position = baseCenter + s.right * (side * 1.9) + SIMD3<Float>(0, 5.25, 0)
            roof.orientation = rot
            root.addChild(roof)

            let fascia = ModelEntity(mesh: fasciaMesh, materials: [fasciaMat])
            fascia.position = baseCenter - s.right * (side * 1.25) + SIMD3<Float>(0, 5.15, 0)
            fascia.orientation = rot
            root.addChild(fascia)
        }
    }

    private static func addSponsorBoards(to root: Entity, spline: TrackSpline) {
        let sponsors: [(text: String, bg: UIColor, fg: UIColor)] = [
            ("APEX GP",    UIColor(red: 0.88, green: 0.02, blue: 0.0, alpha: 1.0),  .white),
            ("VELOCITY",   UIColor(red: 0.08, green: 0.09, blue: 0.13, alpha: 1.0), UIColor(red: 0.15, green: 0.95, blue: 0.82, alpha: 1.0)),
            ("TORQUE",     UIColor(red: 0.10, green: 0.11, blue: 0.16, alpha: 1.0), UIColor(red: 1.00, green: 0.80, blue: 0.12, alpha: 1.0)),
            ("NITRO CELL", UIColor(red: 0.94, green: 0.95, blue: 0.97, alpha: 1.0), UIColor(red: 0.88, green: 0.02, blue: 0.0, alpha: 1.0)),
            ("TEAM 23",    UIColor(red: 0.12, green: 0.12, blue: 0.18, alpha: 1.0), .white)
        ]

        let boardMesh = MeshResource.generateBox(width: 0.18, height: 1.05, depth: 5.2)
        let mats: [PhysicallyBasedMaterial] = sponsors.map { sp in
            RaceTextureLibrary.pbr(
                color: .white,
                texture: RaceTextureLibrary.sponsor(text: sp.text, bg: sp.bg, fg: sp.fg),
                repeatUV: false,
                roughness: 0.45
            )
        }

        var placed = 0
        var lastIdx = -25
        let minBoardClear = spline.trackWidth * 0.66
        for i in stride(from: 6, to: spline.samples.count - 6, by: 4) {
            guard placed < 14 else { break }
            let s = spline.samples[i]
            guard s.curvature < 0.22 else { continue }
            guard i - lastIdx >= 18 else { continue }
            let isPitZone = s.s >= 0.86 || s.s <= 0.12
            if isPitZone { continue }

            let preferredSide: Float = placed % 2 == 0 ? 1.0 : -1.0
            let sides: [Float] = [preferredSide, -preferredSide]
            var validPos: SIMD3<Float>? = nil
            for side in sides {
                let candidate = s.position + s.right * (side * (spline.trackWidth * 0.86))
                if spline.isFootprintClear(
                    center: candidate,
                    right: s.right,
                    forward: s.tangent,
                    halfWidth: 0.35,
                    halfDepth: 2.7,
                    minClearance: minBoardClear
                ) {
                    validPos = candidate
                    break
                }
            }
            guard let pos = validPos else { continue }

            lastIdx = i
            let yaw = atan2(s.tangent.x, s.tangent.z)
            let board = ModelEntity(mesh: boardMesh, materials: [mats[placed % mats.count]])
            board.position = pos + SIMD3<Float>(0, 1.38, 0)
            board.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
            root.addChild(board)
            placed += 1
        }
    }

    // MARK: - Trees & Floodlights

    private static func addTrees(to root: Entity, circuit: CircuitData, spline: TrackSpline) {
        let seed = circuit.id.unicodeScalars.reduce(UInt64(1337)) { $0 &* 31 &+ UInt64($1.value) }
        var rng = SeededGenerator(seed: seed)

        let trunkMesh = MeshResource.generateCylinder(height: 1.8, radius: 0.24)
        let coneLowMesh = MeshResource.generateCone(height: 3.2, radius: 1.45)
        let coneTopMesh = MeshResource.generateCone(height: 2.5, radius: 1.10)

        let trunkMat = RaceTextureLibrary.pbr(color: UIColor(red: 0.24, green: 0.16, blue: 0.10, alpha: 1.0), roughness: 0.92)
        let foliageMat = RaceTextureLibrary.pbr(color: UIColor(red: 0.06, green: 0.25, blue: 0.11, alpha: 1.0), roughness: 0.88)

        let minClearance: Float = 15.5
        var placed = 0
        var attempts = 0

        while placed < 50 && attempts < 450 {
            attempts += 1
            let sampleIdx = Int.random(in: 0..<spline.samples.count, using: &rng)
            let s = spline.samples[sampleIdx]
            let side: Float = Bool.random(using: &rng) ? 1.0 : -1.0
            let dist = Float.random(in: 25.0...70.0, using: &rng)
            let candidate = s.position + s.right * (side * dist)

            // Reject if within 15.5 m of ANY track or pit-lane sample
            if !spline.isPointClearOfTrack(candidate, minDistance: minClearance) {
                continue
            }

            let scale = Float.random(in: 0.85...1.35, using: &rng)
            let cluster = Entity()
            cluster.position = candidate
            cluster.scale = SIMD3<Float>(repeating: scale)

            let trunk = ModelEntity(mesh: trunkMesh, materials: [trunkMat])
            trunk.position = SIMD3<Float>(0, 0.9, 0)
            let lowCone = ModelEntity(mesh: coneLowMesh, materials: [foliageMat])
            lowCone.position = SIMD3<Float>(0, 2.8, 0)
            let topCone = ModelEntity(mesh: coneTopMesh, materials: [foliageMat])
            topCone.position = SIMD3<Float>(0, 4.3, 0)

            cluster.addChild(trunk)
            cluster.addChild(lowCone)
            cluster.addChild(topCone)
            root.addChild(cluster)
            placed += 1
        }
    }

    private static func addFloodlights(to root: Entity, spline: TrackSpline, style: RaceEnvironmentStyle) -> [PointLight] {
        let towerMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.42, green: 0.45, blue: 0.52, alpha: 1.0),
            roughness: 0.35,
            metallic: 0.75
        )
        let poleMesh = MeshResource.generateCylinder(height: 10.0, radius: 0.22)
        let lampMesh = MeshResource.generateBox(width: 1.7, height: 0.75, depth: 0.4)
        let lampColor: UIColor = style == .night
            ? UIColor(red: 1.0, green: 0.98, blue: 0.92, alpha: 1.0)
            : UIColor(white: 0.92, alpha: 1.0)
        let lampMat = UnlitMaterial(color: lampColor)

        var pointLights: [PointLight] = []
        let minPoleClear = spline.trackWidth * 0.78
        let fracs: [Float] = [0.02, 0.18, 0.35, 0.52, 0.69, 0.86]
        for (idx, frac) in fracs.enumerated() {
            let s = spline.sample(at: frac)
            var poleBase: SIMD3<Float>? = nil
            for side in [1.0 as Float, -1.0 as Float] {
                let candidate = s.position + s.right * (side * spline.trackWidth * 1.55)
                if spline.isPointClearOfTrack(candidate, minDistance: minPoleClear) {
                    poleBase = candidate
                    break
                }
            }
            guard let base = poleBase else { continue }

            let pole = ModelEntity(mesh: poleMesh, materials: [towerMat])
            pole.position = base + SIMD3<Float>(0, 5.0, 0)
            root.addChild(pole)

            let lamp = ModelEntity(mesh: lampMesh, materials: [lampMat])
            lamp.position = pole.position + SIMD3<Float>(0, 5.1, 0)
            lamp.look(at: s.position, from: lamp.position, relativeTo: nil)
            root.addChild(lamp)

            // Keep dynamic PointLights lean (3 strategic towers) to stay 60 FPS on mobile GPUs
            if idx == 0 || idx == 2 || idx == 5 {
                let pointLight = PointLight()
                pointLight.light.color = UIColor(red: 1.0, green: 0.96, blue: 0.88, alpha: 1.0)
                pointLight.light.attenuationRadius = 58.0
                pointLight.light.intensity = style == .night ? 54000 : (style == .dusk ? 25000 : 0)
                pointLight.isEnabled = (style == .night || style == .dusk)
                pointLight.position = lamp.position - SIMD3<Float>(0, 0.6, 0)
                root.addChild(pointLight)
                pointLights.append(pointLight)
            }
        }
        return pointLights
    }

    // MARK: - Pit Crew & Spare Tyres

    private static func addPitCrew(to root: Entity, spline: TrackSpline) -> [Entity] {
        let box = spline.pitBoxPose
        let yaw = atan2(box.tangent.x, box.tangent.z)
        let rot = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))

        let suitMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.88, green: 0.02, blue: 0.0, alpha: 1.0),
            roughness: 0.6
        )
        let helmetMat = RaceTextureLibrary.pbr(color: .white, roughness: 0.25, metallic: 0.2)
        let gunMat = RaceTextureLibrary.pbr(color: UIColor(white: 0.10, alpha: 1.0), roughness: 0.4, metallic: 0.7)

        let bodyMesh = MeshResource.generateCylinder(height: 1.25, radius: 0.23)
        let headMesh = MeshResource.generateSphere(radius: 0.17)
        let gunMesh = MeshResource.generateBox(width: 0.14, height: 0.16, depth: 0.34)

        // 8 crew positions: 4 tyre gunners, 2 wheel carriers, front jack, rear jack
        let offsets: [(lateral: Float, fore: Float)] = [
            (-1.9,  1.45), (1.9,  1.45), // Front gunners
            (-1.9, -1.35), (1.9, -1.35), // Rear gunners
            (-2.6,  0.40), (2.6,  0.40), // Tyre carriers
            ( 0.0,  2.75), (0.0, -2.55)  // Front & rear jacks
        ]

        var crew: [Entity] = []
        for off in offsets {
            let member = Entity()
            let body = ModelEntity(mesh: bodyMesh, materials: [suitMat])
            body.position = SIMD3<Float>(0, 0.62, 0)
            let head = ModelEntity(mesh: headMesh, materials: [helmetMat])
            head.position = SIMD3<Float>(0, 1.40, 0)
            let gun = ModelEntity(mesh: gunMesh, materials: [gunMat])
            gun.position = SIMD3<Float>(off.lateral > 0 ? -0.22 : 0.22, 0.82, 0.18)

            member.addChild(body)
            member.addChild(head)
            member.addChild(gun)

            member.position = box.position + box.right * off.lateral + box.tangent * off.fore
            member.orientation = rot
            member.isEnabled = false
            root.addChild(member)
            crew.append(member)
        }
        return crew
    }

    private static func addSpareTyres(to root: Entity, spline: TrackSpline) -> [Entity] {
        let box = spline.pitBoxPose
        let yaw = atan2(box.tangent.x, box.tangent.z)
        let rot = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
        let alignAxle = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(0, 0, 1))

        let rubberMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.07, green: 0.07, blue: 0.08, alpha: 1.0),
            roughness: 0.90
        )
        let ringMat = UnlitMaterial(color: UIColor(red: 0.95, green: 0.80, blue: 0.12, alpha: 1.0))

        let tyreMesh = MeshResource.generateCylinder(height: 0.36, radius: 0.34)
        let ringMesh = MeshResource.generateCylinder(height: 0.38, radius: 0.24)

        let sideOffsets: [(lateral: Float, fore: Float)] = [
            (-2.8,  1.55), (2.8,  1.55),
            (-2.8, -1.42), (2.8, -1.42)
        ]

        var spares: [Entity] = []
        for off in sideOffsets {
            let wheel = Entity()
            let tyre = ModelEntity(mesh: tyreMesh, materials: [rubberMat])
            tyre.orientation = alignAxle
            let ring = ModelEntity(mesh: ringMesh, materials: [ringMat])
            ring.orientation = alignAxle
            wheel.addChild(tyre)
            wheel.addChild(ring)

            wheel.position = box.position + box.right * off.lateral + box.tangent * off.fore + SIMD3<Float>(0, 0.34, 0)
            wheel.orientation = rot
            wheel.isEnabled = false
            root.addChild(wheel)
            spares.append(wheel)
        }
        return spares
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
