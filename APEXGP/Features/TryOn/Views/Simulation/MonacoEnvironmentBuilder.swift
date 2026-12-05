//
//  MonacoEnvironmentBuilder.swift
//  f1
//
//  Procedural Monaco Grand Prix environment: Port Hercule harbour, yachts,
//  quayside, Monaco Tunnel, Casino Square, Belle Epoque city buildings, and palms.
//

import RealityKit
import UIKit

@MainActor
enum MonacoEnvironmentBuilder {

    static func buildMonacoScenery(
        to root: Entity,
        spline: TrackSpline,
        style: RaceEnvironmentStyle
    ) {
        let isNight = (style == .night)

        // 1. Continuous Mediterranean Sea (Port Hercule)
        addHarbourWater(to: root, spline: spline, isNight: isNight)

        // 2. Quayside & City Street Base under the circuit
        addQuaysideBase(to: root, spline: spline)

        // 3. Monaco Tunnel (Tunnel Louis II)
        addMonacoTunnel(to: root, spline: spline, isNight: isNight)

        // 4. Monaco City Buildings & Casino Square
        addMonacoBuildings(to: root, spline: spline, isNight: isNight)

        // 5. Port Hercule Marina & Superyachts
        addHarbourYachts(to: root, spline: spline, isNight: isNight)

        // 6. Mediterranean Palm Trees
        addPalmTrees(to: root, spline: spline)

        // 7. Distant Coastal Hillside (subtle, natural Mediterranean rock)
        addCoastalHills(to: root, spline: spline, isNight: isNight)
    }

    // MARK: - Harbour Water

    private static func addHarbourWater(to root: Entity, spline: TrackSpline, isNight: Bool) {
        let size = spline.boundsRadius * 10.0
        let half = size * 0.5
        let uvRepeats: Float = 42.0

        let positions: [SIMD3<Float>] = [
            SIMD3<Float>(-half, -0.85, -half),
            SIMD3<Float>( half, -0.85, -half),
            SIMD3<Float>( half, -0.85,  half),
            SIMD3<Float>(-half, -0.85,  half)
        ]
        let normals = [SIMD3<Float>](repeating: SIMD3<Float>(0, 1, 0), count: 4)
        let uvs: [SIMD2<Float>] = [
            SIMD2<Float>(0, 0),
            SIMD2<Float>(uvRepeats, 0),
            SIMD2<Float>(uvRepeats, uvRepeats),
            SIMD2<Float>(0, uvRepeats)
        ]
        let indices: [UInt32] = [0, 3, 2, 0, 2, 1]

        var desc = MeshDescriptor(name: "MonacoHarbourWater")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        desc.primitives = .triangles(indices)

        guard let mesh = try? MeshResource.generate(from: [desc]) else { return }
        let waterMat = RaceTextureLibrary.pbr(
            color: .white,
            texture: RaceTextureLibrary.monacoWater(isNight: isNight),
            roughness: isNight ? 0.12 : 0.16,
            metallic: 0.25,
            doubleSided: true
        )
        let water = ModelEntity(mesh: mesh, materials: [waterMat])
        water.position = SIMD3<Float>(spline.boundsCenter.x, 0, spline.boundsCenter.z)
        root.addChild(water)
    }

    // MARK: - Quayside & Street Base

    private static func addQuaysideBase(to root: Entity, spline: TrackSpline) {
        // Broad stone quayside apron around the circuit so the street circuit sits on solid ground
        // while leaving the harbour basin open to the sea.
        let quayMat = RaceTextureLibrary.pbr(
            color: .white,
            texture: RaceTextureLibrary.quaysideStone(),
            roughness: 0.85,
            metallic: 0.02,
            doubleSided: true
        )

        // Build a continuous quayside deck along the circuit with wider city-side apron
        let count = spline.samples.count
        guard count >= 8 else { return }

        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var indices: [UInt32] = []

        let innerOff: Float = -(spline.trackWidth * 1.45)
        let outerOff: Float = spline.trackWidth * 2.15
        let y: Float = -0.06

        for i in 0...count {
            let sample = spline.samples[i % count]
            let pIn = sample.position + sample.right * innerOff
            let pOut = sample.position + sample.right * outerOff
            positions.append(SIMD3<Float>(pIn.x, y, pIn.z))
            positions.append(SIMD3<Float>(pOut.x, y, pOut.z))
            normals.append(SIMD3<Float>(0, 1, 0))
            normals.append(SIMD3<Float>(0, 1, 0))
            let v = Float(i) * 0.5
            uvs.append(SIMD2<Float>(0, v))
            uvs.append(SIMD2<Float>(3.0, v))
        }

        for i in 0..<count {
            let base = UInt32(i * 2)
            indices.append(contentsOf: [base, base + 2, base + 3, base, base + 3, base + 1])
        }

        var desc = MeshDescriptor(name: "MonacoQuayside")
        desc.positions = MeshBuffer(positions)
        desc.normals = MeshBuffer(normals)
        desc.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        desc.primitives = .triangles(indices)

        if let mesh = try? MeshResource.generate(from: [desc]) {
            root.addChild(ModelEntity(mesh: mesh, materials: [quayMat]))
        }
    }

    // MARK: - Monaco Tunnel

    private static func addMonacoTunnel(to root: Entity, spline: TrackSpline, isNight: Bool) {
        // Tunnel spans roughly s = 0.51...0.59 on the Monaco circuit
        let startS: Float = 0.51
        let endS: Float = 0.59
        let steps = 16
        let tunnelWidth = spline.trackWidth + 2.8
        let wallHeight: Float = 5.4

        let concreteMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.28, green: 0.29, blue: 0.31, alpha: 1.0),
            roughness: 0.85,
            metallic: 0.05,
            doubleSided: true
        )
        let roofMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.20, green: 0.21, blue: 0.24, alpha: 1.0),
            roughness: 0.80,
            doubleSided: true
        )
        var lightStripMat = UnlitMaterial(color: UIColor(red: 1.0, green: 0.90, blue: 0.68, alpha: 1.0))
        lightStripMat.faceCulling = .none

        let roofMesh = MeshResource.generateBox(width: tunnelWidth, height: 0.45, depth: 7.5)
        let wallMesh = MeshResource.generateBox(width: 0.55, height: wallHeight, depth: 7.5)
        let stripMesh = MeshResource.generateBox(width: 0.4, height: 0.12, depth: 5.5)

        for i in 0..<steps {
            let t = Float(i) / Float(steps - 1)
            let s = startS + (endS - startS) * t
            let sample = spline.sample(at: s)
            let yaw = atan2(sample.tangent.x, sample.tangent.z)
            let rot = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))

            let roof = ModelEntity(mesh: roofMesh, materials: [roofMat])
            roof.position = sample.position + SIMD3<Float>(0, wallHeight, 0)
            roof.orientation = rot
            root.addChild(roof)

            let leftWall = ModelEntity(mesh: wallMesh, materials: [concreteMat])
            leftWall.position = sample.position - sample.right * (tunnelWidth * 0.5) + SIMD3<Float>(0, wallHeight * 0.5, 0)
            leftWall.orientation = rot
            root.addChild(leftWall)

            let rightWall = ModelEntity(mesh: wallMesh, materials: [concreteMat])
            rightWall.position = sample.position + sample.right * (tunnelWidth * 0.5) + SIMD3<Float>(0, wallHeight * 0.5, 0)
            rightWall.orientation = rot
            root.addChild(rightWall)

            if i % 2 == 0 {
                let strip = ModelEntity(mesh: stripMesh, materials: [lightStripMat])
                strip.position = sample.position + SIMD3<Float>(0, wallHeight - 0.28, 0)
                strip.orientation = rot
                root.addChild(strip)
            }
        }
    }

    // MARK: - Monaco City Buildings & Casino Square

    private static func addMonacoBuildings(to root: Entity, spline: TrackSpline, isNight: Bool) {
        var rng = SeededGenerator(seed: 2026)

        let facadeMats: [PhysicallyBasedMaterial] = (0..<4).map { v in
            RaceTextureLibrary.pbr(
                color: .white,
                texture: RaceTextureLibrary.monacoFacade(variant: v, isNight: isNight),
                roughness: 0.72,
                metallic: 0.04
            )
        }
        let roofMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.56, green: 0.30, blue: 0.22, alpha: 1.0),
            roughness: 0.80
        )
        let slateRoofMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.24, green: 0.27, blue: 0.32, alpha: 1.0),
            roughness: 0.68
        )

        // Place varied buildings along the city side (outside the track)
        let buildingCount = 58
        for i in 0..<buildingCount {
            let s = Float(i) / Float(buildingCount)
            // Leave harbourfront open around Tabac / Swimming Pool (s ~ 0.64...0.84)
            if s > 0.64 && s < 0.84 { continue }

            let sample = spline.sample(at: s)
            let side: Float = (i % 3 == 0) ? -1.0 : 1.0
            let dist = Float.random(in: 19.5...34.0, using: &rng)
            let pos = sample.position + sample.right * (side * dist)

            // Ensure building doesn't clip any other part of the track
            guard isClearOfTrack(pos, spline: spline, minDistance: 15.5) else { continue }

            let w = Float.random(in: 10.0...18.0, using: &rng)
            let d = Float.random(in: 9.0...16.0, using: &rng)
            let h = Float.random(in: 14.0...40.0, using: &rng)

            let bodyMesh = MeshResource.generateBox(width: w, height: h, depth: d)
            let mat = facadeMats[i % facadeMats.count]
            let building = ModelEntity(mesh: bodyMesh, materials: [mat])
            building.position = SIMD3<Float>(pos.x, h * 0.5 - 0.1, pos.z)
            let yaw = atan2(sample.tangent.x, sample.tangent.z)
            building.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
            root.addChild(building)

            // Pitched or terraced roof cap
            let roofH: Float = (i % 2 == 0) ? 1.8 : 0.7
            let roofMesh = MeshResource.generateBox(width: w + 0.6, height: roofH, depth: d + 0.6)
            let roof = ModelEntity(mesh: roofMesh, materials: [(i % 2 == 0) ? roofMat : slateRoofMat])
            roof.position = SIMD3<Float>(pos.x, h + roofH * 0.5 - 0.1, pos.z)
            roof.orientation = building.orientation
            root.addChild(roof)
        }

        // Casino de Monte-Carlo landmark near s = 0.25
        let casinoSample = spline.sample(at: 0.25)
        let casinoPos = casinoSample.position + casinoSample.right * 24.0
        if isClearOfTrack(casinoPos, spline: spline, minDistance: 16.0) {
            let casinoMat = RaceTextureLibrary.pbr(
                color: .white,
                texture: RaceTextureLibrary.monacoFacade(variant: 0, isNight: isNight),
                roughness: 0.62
            )
            let domeMat = RaceTextureLibrary.pbr(
                color: UIColor(red: 0.24, green: 0.52, blue: 0.48, alpha: 1.0),
                roughness: 0.35,
                metallic: 0.35
            )
            let mainBody = ModelEntity(mesh: MeshResource.generateBox(width: 24, height: 18, depth: 16), materials: [casinoMat])
            mainBody.position = SIMD3<Float>(casinoPos.x, 8.9, casinoPos.z)
            let yaw = atan2(casinoSample.tangent.x, casinoSample.tangent.z)
            mainBody.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
            root.addChild(mainBody)

            let dome = ModelEntity(mesh: MeshResource.generateSphere(radius: 5.5), materials: [domeMat])
            dome.position = SIMD3<Float>(casinoPos.x, 18.5, casinoPos.z)
            root.addChild(dome)
        }
    }

    // MARK: - Port Hercule Marina & Yachts

    private static func addHarbourYachts(to root: Entity, spline: TrackSpline, isNight: Bool) {
        let hullMat = RaceTextureLibrary.paint(color: .white)
        let deckMat = RaceTextureLibrary.pbr(color: UIColor(red: 0.72, green: 0.56, blue: 0.38, alpha: 1.0), roughness: 0.65)
        let glassMat = RaceTextureLibrary.pbr(
            color: isNight ? UIColor(red: 1.0, green: 0.86, blue: 0.55, alpha: 1.0) : UIColor(red: 0.12, green: 0.18, blue: 0.24, alpha: 1.0),
            roughness: 0.15,
            metallic: 0.4
        )

        let yachtSlots: [Float] = [0.66, 0.70, 0.74, 0.78, 0.82]
        for (idx, s) in yachtSlots.enumerated() {
            let sample = spline.sample(at: s)
            let offset: Float = -24.0 - Float(idx % 2) * 8.0
            let pos = sample.position + sample.right * offset
            guard isClearOfTrack(pos, spline: spline, minDistance: 16.0) else { continue }

            let length: Float = 14.0 + Float(idx % 3) * 4.5
            let width: Float = 4.2 + Float(idx % 2) * 1.1
            let yaw = atan2(sample.tangent.x, sample.tangent.z) + 0.35
            let rot = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))

            let hull = ModelEntity(mesh: MeshResource.generateBox(width: width, height: 2.0, depth: length, cornerRadius: 0.6), materials: [hullMat])
            hull.position = SIMD3<Float>(pos.x, -0.1, pos.z)
            hull.orientation = rot
            root.addChild(hull)

            let deck = ModelEntity(mesh: MeshResource.generateBox(width: width * 0.82, height: 1.3, depth: length * 0.68, cornerRadius: 0.3), materials: [deckMat])
            deck.position = SIMD3<Float>(pos.x, 1.4, pos.z)
            deck.orientation = rot
            root.addChild(deck)

            let bridge = ModelEntity(mesh: MeshResource.generateBox(width: width * 0.65, height: 1.1, depth: length * 0.36, cornerRadius: 0.25), materials: [glassMat])
            bridge.position = SIMD3<Float>(pos.x, 2.5, pos.z)
            bridge.orientation = rot
            root.addChild(bridge)
        }
    }

    // MARK: - Mediterranean Palm Trees

    private static func addPalmTrees(to root: Entity, spline: TrackSpline) {
        let trunkMesh = MeshResource.generateCylinder(height: 5.5, radius: 0.22)
        let trunkMat = RaceTextureLibrary.pbr(color: UIColor(red: 0.42, green: 0.32, blue: 0.22, alpha: 1.0), roughness: 0.9)
        let frondMesh = MeshResource.generateCone(height: 2.4, radius: 1.9)
        let frondMat = RaceTextureLibrary.pbr(color: UIColor(red: 0.16, green: 0.42, blue: 0.18, alpha: 1.0), roughness: 0.78)

        for i in 0..<28 {
            let s = Float(i) / 28.0
            let sample = spline.sample(at: s)
            let side: Float = (i % 2 == 0) ? 1.0 : -1.0
            let pos = sample.position + sample.right * (side * 14.5)
            guard isClearOfTrack(pos, spline: spline, minDistance: 12.5) else { continue }

            let trunk = ModelEntity(mesh: trunkMesh, materials: [trunkMat])
            trunk.position = SIMD3<Float>(pos.x, 2.65, pos.z)
            root.addChild(trunk)

            let crown = ModelEntity(mesh: frondMesh, materials: [frondMat])
            crown.position = SIMD3<Float>(pos.x, 5.6, pos.z)
            root.addChild(crown)
        }
    }

    // MARK: - Distant Coastal Hillside

    private static func addCoastalHills(to root: Entity, spline: TrackSpline, isNight: Bool) {
        let hillMat = RaceTextureLibrary.pbr(
            color: isNight
                ? UIColor(red: 0.08, green: 0.10, blue: 0.14, alpha: 1.0)
                : UIColor(red: 0.36, green: 0.40, blue: 0.32, alpha: 1.0),
            roughness: 0.95
        )
        let angles: [Float] = [0.2, 0.9, 1.6, 2.4, 3.1]
        for (i, angle) in angles.enumerated() {
            let dist = spline.boundsRadius * 1.85
            let x = spline.boundsCenter.x + cos(angle) * dist
            let z = spline.boundsCenter.z + sin(angle) * dist
            let w = spline.boundsRadius * 0.9
            let h: Float = 26.0 + Float(i % 3) * 10.0
            let hill = ModelEntity(mesh: MeshResource.generateBox(width: w, height: h, depth: w * 0.65, cornerRadius: 8.0), materials: [hillMat])
            hill.position = SIMD3<Float>(x, h * 0.35 - 4.0, z)
            hill.orientation = simd_quatf(angle: angle, axis: SIMD3<Float>(0, 1, 0))
            root.addChild(hill)
        }
    }

    // MARK: - Clearance Helper

    private static func isClearOfTrack(_ point: SIMD3<Float>, spline: TrackSpline, minDistance: Float) -> Bool {
        let minSq = minDistance * minDistance
        for i in stride(from: 0, to: spline.samples.count, by: 3) {
            let p = spline.samples[i].position
            let dx = point.x - p.x
            let dz = point.z - p.z
            if dx * dx + dz * dz < minSq {
                return false
            }
        }
        return true
    }
}
