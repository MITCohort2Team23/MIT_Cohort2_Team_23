//
//  TryOn3DCarBuilder.swift
//  f1
//
//  Procedural 3D Formula 1 car builder and RealityKit scene/camera controller.
//

import Foundation
import RealityKit
import SwiftUI
import UIKit
import simd

// MARK: - Procedural 3D F1 Car Rig

final class CarRig {
    let root = Entity()
    private let chassisTiltNode = Entity()
    private var wheelSpinNodes: [Entity] = []
    private var frontSteerNodes: [Entity] = []
    private var sidewallRings: [ModelEntity] = []
    private var brakeLights: [ModelEntity] = []
    private var brakeLightOnMat: PhysicallyBasedMaterial?
    private var brakeLightOffMat: PhysicallyBasedMaterial?
    private var isBrakeLightOn = false
    private var drsFlap: ModelEntity?
    private var currentCompound: TyreCompound?
    private var wheelSpinAngle: Float = 0
    private var lastYaw: Float?
    private var lastSpeedKmh: Int = 0
    private var smoothSteering: Float = 0
    private var smoothRoll: Float = 0

    init(primaryColor: UIColor, accentColor: UIColor, helmetColor: UIColor, initialCompound: TyreCompound) {
        root.name = "F1Car"
        root.addChild(chassisTiltNode)
        buildChassis(primaryColor: primaryColor, accentColor: accentColor, helmetColor: helmetColor)
        buildWheels()
        updateTyreCompound(initialCompound)
    }

    // MARK: Materials

    private func bodyMaterial(_ color: UIColor) -> PhysicallyBasedMaterial {
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = .init(tint: color)
        mat.metallic = .init(floatLiteral: 0.52)
        mat.roughness = .init(floatLiteral: 0.20)
        mat.clearcoat = .init(floatLiteral: 0.9)
        mat.clearcoatRoughness = .init(floatLiteral: 0.10)
        return mat
    }

    private func carbonMaterial() -> PhysicallyBasedMaterial {
        var mat = TrackSurfaceLibrary.carbon()
        mat.roughness = .init(floatLiteral: 0.40)
        mat.metallic = .init(floatLiteral: 0.18)
        return mat
    }

    private func accentMaterial(_ color: UIColor) -> PhysicallyBasedMaterial {
        var mat = TrackSurfaceLibrary.accent(tint: color)
        mat.clearcoat = .init(floatLiteral: 0.7)
        mat.clearcoatRoughness = .init(floatLiteral: 0.16)
        return mat
    }

    // MARK: Chassis

    private func buildChassis(primaryColor: UIColor, accentColor: UIColor, helmetColor: UIColor) {
        let bodyMat = bodyMaterial(primaryColor)
        let carbonMat = carbonMaterial()
        let accentMat = accentMaterial(accentColor)
        let chromeMat = TrackSurfaceLibrary.rim()

        var body = MeshAccumulator()
        var carbon = MeshAccumulator()
        var accent = MeshAccumulator()
        var chrome = MeshAccumulator()

        // Soft ground contact shadow.
        let shadowPlane = ModelEntity(
            mesh: MeshResource.generatePlane(width: 2.25, depth: 5.1),
            materials: [TrackSurfaceLibrary.contactShadow()]
        )
        shadowPlane.position = SIMD3<Float>(0, 0.032, 0.08)
        root.addChild(shadowPlane)

        // Floor, plank, venturi tunnels and multi-strake rear diffuser.
        carbon.addBox(center: SIMD3<Float>(0, 0.120, -0.04), size: SIMD3<Float>(1.66, 0.050, 4.38))
        carbon.addBox(center: SIMD3<Float>(0, 0.082, -0.04), size: SIMD3<Float>(0.56, 0.024, 2.75))
        let diffuserOrientation = simd_quatf(angle: -0.22, axis: SIMD3<Float>(1, 0, 0))
        carbon.addBox(center: SIMD3<Float>(0, 0.20, -2.18),
                      size: SIMD3<Float>(1.38, 0.19, 0.44),
                      orientation: diffuserOrientation)
        for strake in [-0.46 as Float, -0.16, 0.16, 0.46] {
            carbon.addBox(center: SIMD3<Float>(strake, 0.16, -2.20),
                          size: SIMD3<Float>(0.025, 0.16, 0.42),
                          orientation: diffuserOrientation)
        }
        // Floor edge winglets.
        for side in [-1.0 as Float, 1.0 as Float] {
            accent.addBox(center: SIMD3<Float>(side * 0.83, 0.155, -0.62),
                          size: SIMD3<Float>(0.11, 0.032, 1.65))
        }

        // Sculpted lofted monocoque and tapered F1 nose cone.
        body.addLoftedStations([
            (SIMD3<Float>(0, 0.37, -0.85), 0.66, 0.36),
            (SIMD3<Float>(0, 0.37,  0.40), 0.70, 0.38),
            (SIMD3<Float>(0, 0.35,  1.10), 0.56, 0.30),
            (SIMD3<Float>(0, 0.30,  1.72), 0.40, 0.21),
            (SIMD3<Float>(0, 0.25,  2.32), 0.25, 0.14),
            (SIMD3<Float>(0, 0.20,  2.82), 0.15, 0.08)
        ])
        carBonNoseTip(&carbon)

        // Front wing — swept 3-element assembly with sculpted endplates, diveplanes and pylons.
        carbon.addBox(center: SIMD3<Float>(0, 0.135, 2.58), size: SIMD3<Float>(2.02, 0.042, 0.56))
        accent.addBox(center: SIMD3<Float>(0, 0.188, 2.42), size: SIMD3<Float>(1.94, 0.034, 0.36),
                      orientation: simd_quatf(angle: -0.11, axis: SIMD3<Float>(1, 0, 0)))
        accent.addBox(center: SIMD3<Float>(0, 0.242, 2.29), size: SIMD3<Float>(1.80, 0.028, 0.28),
                      orientation: simd_quatf(angle: -0.18, axis: SIMD3<Float>(1, 0, 0)))
        for side in [-1.0 as Float, 1.0 as Float] {
            body.addBox(center: SIMD3<Float>(side * 1.01, 0.215, 2.52),
                        size: SIMD3<Float>(0.045, 0.32, 0.62))
            accent.addBox(center: SIMD3<Float>(side * 1.03, 0.24, 2.46),
                          size: SIMD3<Float>(0.05, 0.03, 0.32),
                          orientation: simd_quatf(angle: -0.15, axis: SIMD3<Float>(1, 0, 0)))
            carbon.addBox(center: SIMD3<Float>(side * 0.18, 0.185, 2.26),
                          size: SIMD3<Float>(0.045, 0.19, 0.28))
        }

        // Sculpted sidepods with Coke-bottle taper, undercut and cooling intake mouths.
        for side in [-1.0 as Float, 1.0 as Float] {
            body.addLoftedStations([
                (SIMD3<Float>(side * 0.34, 0.30, -1.65), 0.20, 0.22),
                (SIMD3<Float>(side * 0.48, 0.35, -0.95), 0.42, 0.33),
                (SIMD3<Float>(side * 0.57, 0.38, -0.10), 0.55, 0.39),
                (SIMD3<Float>(side * 0.56, 0.40,  0.72), 0.50, 0.35)
            ])
            carbon.addBox(center: SIMD3<Float>(side * 0.56, 0.41, 0.74),
                          size: SIMD3<Float>(0.42, 0.26, 0.08))
            accent.addBox(center: SIMD3<Float>(side * 0.80, 0.32, -0.25),
                          size: SIMD3<Float>(0.04, 0.12, 1.32))
            // Bargeboard / turning vane.
            carbon.addBox(center: SIMD3<Float>(side * 0.47, 0.30, 0.62),
                          size: SIMD3<Float>(0.05, 0.26, 0.42),
                          orientation: simd_quatf(angle: side * 0.22, axis: SIMD3<Float>(0, 1, 0)))
        }

        // Sculpted engine cover, overhead airbox intake and dorsal shark fin.
        body.addLoftedStations([
            (SIMD3<Float>(0, 0.42, -1.92), 0.14, 0.18),
            (SIMD3<Float>(0, 0.52, -1.30), 0.30, 0.28),
            (SIMD3<Float>(0, 0.56, -0.55), 0.44, 0.38),
            (SIMD3<Float>(0, 0.68, -0.22), 0.32, 0.32)
        ])
        // Air intake mouth above driver's head.
        carbon.addBox(center: SIMD3<Float>(0, 0.76, -0.16), size: SIMD3<Float>(0.24, 0.16, 0.12))
        accent.addBox(center: SIMD3<Float>(0, 0.74, -1.28), size: SIMD3<Float>(0.030, 0.30, 1.28))
        carbon.addBox(center: SIMD3<Float>(0, 0.66, -0.06), size: SIMD3<Float>(0.40, 0.10, 0.72))

        // Cockpit opening, headrest and driver.
        carbon.addBox(center: SIMD3<Float>(0, 0.51, 0.30), size: SIMD3<Float>(0.48, 0.075, 0.78))
        accent.addBox(center: SIMD3<Float>(0, 0.565, 0.03), size: SIMD3<Float>(0.50, 0.13, 0.20))

        // Curved Halo hoop and central titanium pillar.
        chrome.addBox(center: SIMD3<Float>(0, 0.695, 0.54), size: SIMD3<Float>(0.042, 0.052, 0.50),
                      orientation: simd_quatf(angle: 0.28, axis: SIMD3<Float>(1, 0, 0)))
        let haloArcPoints: [(x: Float, z: Float, yaw: Float)] = [
            (-0.18, 0.36, -0.45), (-0.23, 0.18, -0.15), (-0.22, -0.02, 0.12),
            ( 0.18, 0.36,  0.45), ( 0.23, 0.18,  0.15), ( 0.22, -0.02, -0.12)
        ]
        for pt in haloArcPoints {
            chrome.addBox(center: SIMD3<Float>(pt.x, 0.69, pt.z),
                          size: SIMD3<Float>(0.040, 0.040, 0.24),
                          yaw: pt.yaw)
        }
        chrome.addBox(center: SIMD3<Float>(0, 0.69, -0.11), size: SIMD3<Float>(0.44, 0.042, 0.042))

        // Mirrors.
        for side in [-1.0 as Float, 1.0 as Float] {
            accent.addBox(center: SIMD3<Float>(side * 0.42, 0.565, 0.59),
                          size: SIMD3<Float>(0.15, 0.062, 0.19))
            carbon.addBox(center: SIMD3<Float>(side * 0.33, 0.548, 0.55),
                          size: SIMD3<Float>(0.17, 0.022, 0.022))
        }

        // Rear wing assembly (mainplane, beam wing, swan-neck pylon, endplates).
        carbon.addBox(center: SIMD3<Float>(0, 0.90, -2.02), size: SIMD3<Float>(1.24, 0.052, 0.38))
        carbon.addBox(center: SIMD3<Float>(0, 0.54, -2.00), size: SIMD3<Float>(1.12, 0.042, 0.22))
        carbon.addBox(center: SIMD3<Float>(0, 0.80, -1.94), size: SIMD3<Float>(0.05, 0.26, 0.28))
        for side in [-1.0 as Float, 1.0 as Float] {
            body.addBox(center: SIMD3<Float>(side * 0.64, 0.74, -2.03),
                        size: SIMD3<Float>(0.042, 0.64, 0.54))
        }
        // DRS flap is a separate node so it can visually open at speed.
        var flapAccumulator = MeshAccumulator()
        flapAccumulator.addBox(center: .zero, size: SIMD3<Float>(1.22, 0.15, 0.065))
        if let mesh = flapAccumulator.mesh(named: "DRSFlap") {
            let flap = ModelEntity(mesh: mesh, materials: [accentMat])
            flap.position = SIMD3<Float>(0, 1.00, -2.10)
            flap.orientation = simd_quatf(angle: -0.30, axis: SIMD3<Float>(1, 0, 0))
            chassisTiltNode.addChild(flap)
            drsFlap = flap
        }

        // Front & rear suspension wishbones + pushrods.
        let wheelGeometry: [(x: Float, z: Float, width: Float, radius: Float)] = [
            (-0.98,  1.60, 0.34, 0.34),
            ( 0.98,  1.60, 0.34, 0.34),
            (-1.02, -1.44, 0.44, 0.36),
            ( 1.02, -1.44, 0.44, 0.36)
        ]
        for cfg in wheelGeometry {
            let sign: Float = cfg.x < 0 ? -1 : 1
            carbon.addBox(center: SIMD3<Float>(cfg.x * 0.62, cfg.radius + 0.06, cfg.z + 0.16),
                          size: SIMD3<Float>(abs(cfg.x) * 0.65, 0.032, 0.070),
                          orientation: simd_quatf(angle: sign * 0.13, axis: SIMD3<Float>(0, 0, 1)))
            carbon.addBox(center: SIMD3<Float>(cfg.x * 0.60, cfg.radius - 0.10, cfg.z - 0.18),
                          size: SIMD3<Float>(abs(cfg.x) * 0.60, 0.028, 0.062),
                          orientation: simd_quatf(angle: sign * -0.10, axis: SIMD3<Float>(0, 0, 1)))
            // Pushrod / pullrod diagonal strut.
            carbon.addBox(center: SIMD3<Float>(cfg.x * 0.58, cfg.radius + 0.08, cfg.z - 0.02),
                          size: SIMD3<Float>(abs(cfg.x) * 0.66, 0.026, 0.030),
                          orientation: simd_quatf(angle: sign * -0.26, axis: SIMD3<Float>(0, 0, 1)))
        }

        // Add merged chassis parts.
        if let entity = body.makeEntity(named: "CarBody", material: bodyMat) {
            entity.name = "CarBody"
            chassisTiltNode.addChild(entity)
        }
        if let entity = carbon.makeEntity(named: "CarCarbon", material: carbonMat) {
            entity.name = "CarCarbon"
            chassisTiltNode.addChild(entity)
        }
        if let entity = accent.makeEntity(named: "CarAccent", material: accentMat) {
            entity.name = "CarAccent"
            chassisTiltNode.addChild(entity)
        }
        if let entity = chrome.makeEntity(named: "CarChrome", material: chromeMat) {
            entity.name = "CarChrome"
            chassisTiltNode.addChild(entity)
        }

        // Driver helmet with visor.
        var helmetMat = bodyMaterial(helmetColor)
        helmetMat.roughness = .init(floatLiteral: 0.24)
        let helmet = ModelEntity(mesh: MeshResource.generateSphere(radius: 0.155), materials: [helmetMat])
        helmet.position = SIMD3<Float>(0, 0.60, 0.19)
        chassisTiltNode.addChild(helmet)
        let visor = ModelEntity(
            mesh: MeshResource.generateBox(width: 0.21, height: 0.055, depth: 0.05),
            materials: [UnlitMaterial(color: UIColor(white: 0.06, alpha: 1))]
        )
        visor.position = SIMD3<Float>(0, 0.615, 0.33)
        chassisTiltNode.addChild(visor)

        // Rear rain / brake light (pre-cached on/off materials to avoid per-frame allocations).
        var brakeOn = PhysicallyBasedMaterial()
        brakeOn.baseColor = .init(tint: UIColor(red: 0.30, green: 0.01, blue: 0.02, alpha: 1))
        brakeOn.emissiveColor = .init(color: UIColor(red: 1.0, green: 0.05, blue: 0.08, alpha: 1))
        brakeOn.emissiveIntensity = 4.2
        var brakeOff = brakeOn
        brakeOff.emissiveIntensity = 0.35
        self.brakeLightOnMat = brakeOn
        self.brakeLightOffMat = brakeOff

        let rainLight = ModelEntity(mesh: MeshResource.generateBox(width: 0.11, height: 0.13, depth: 0.055),
                                    materials: [brakeOff])
        rainLight.position = SIMD3<Float>(0, 0.31, -2.22)
        chassisTiltNode.addChild(rainLight)
        brakeLights.append(rainLight)
    }

    private func carBonNoseTip(_ carbon: inout MeshAccumulator) {
        // Small front bulkhead detail under the nose tip.
        carbon.addBox(center: SIMD3<Float>(0, 0.19, 2.76), size: SIMD3<Float>(0.22, 0.09, 0.18))
    }

    private func buildWheels() {
        let rubber = TrackSurfaceLibrary.tyreTread()
        let rimMat = TrackSurfaceLibrary.rim()
        let carbonMat = carbonMaterial()
        let brakeDiscMat = TrackSurfaceLibrary.accent(tint: UIColor(white: 0.24, alpha: 1))
        let nutMat = TrackSurfaceLibrary.accent(tint: UIColor(red: 0.92, green: 0.12, blue: 0.16, alpha: 1))

        let configs: [(x: Float, z: Float, width: Float, radius: Float, front: Bool)] = [
            (-0.99,  1.60, 0.36, 0.345, true),
            ( 0.99,  1.60, 0.36, 0.345, true),
            (-1.03, -1.44, 0.46, 0.365, false),
            ( 1.03, -1.44, 0.46, 0.365, false)
        ]

        for cfg in configs {
            let sign: Float = cfg.x < 0 ? -1 : 1
            let steerNode = Entity()
            steerNode.position = SIMD3<Float>(cfg.x, cfg.radius, cfg.z)

            // Non-spinning carbon brake duct scoop on the inboard side of the upright.
            var duct = MeshAccumulator()
            duct.addBox(center: SIMD3<Float>(-sign * (cfg.width * 0.5 + 0.045), 0.02, 0.04),
                        size: SIMD3<Float>(0.08, 0.22, 0.26))
            duct.addBox(center: SIMD3<Float>(-sign * (cfg.width * 0.5 + 0.075), 0.04, 0.12),
                        size: SIMD3<Float>(0.06, 0.12, 0.14))
            if let ductEntity = duct.makeEntity(named: "BrakeDuct", material: carbonMat) {
                steerNode.addChild(ductEntity)
            }

            let spinNode = Entity()
            steerNode.addChild(spinNode)

            // Tyre.
            var tyre = MeshAccumulator()
            tyre.addCylinderX(center: .zero, radius: cfg.radius, length: cfg.width, sides: 24)
            if let entity = tyre.makeEntity(named: "Tyre", material: rubber) {
                entity.name = "Tyre"
                spinNode.addChild(entity)
            }

            // Rim, spokes, and centre-lock wheel nut.
            var rim = MeshAccumulator()
            rim.addCylinderX(center: .zero, radius: cfg.radius * 0.58, length: cfg.width * 0.90, sides: 20)
            for spoke in 0..<6 {
                let angle = Float(spoke) / 6 * .pi * 2
                let orientation = simd_quatf(angle: angle, axis: SIMD3<Float>(1, 0, 0))
                rim.addBox(center: .zero,
                           size: SIMD3<Float>(cfg.width * 0.68, cfg.radius * 0.98, 0.048),
                           orientation: orientation)
            }
            if let entity = rim.makeEntity(named: "Rim", material: rimMat) {
                entity.name = "Rim"
                spinNode.addChild(entity)
            }

            var nut = MeshAccumulator()
            nut.addCylinderX(center: SIMD3<Float>(sign * (cfg.width * 0.48), 0, 0),
                             radius: cfg.radius * 0.16, length: 0.055, sides: 10)
            if let nutEntity = nut.makeEntity(named: "WheelNut", material: nutMat) {
                spinNode.addChild(nutEntity)
            }

            var brake = MeshAccumulator()
            brake.addCylinderX(center: SIMD3<Float>(-sign * cfg.width * 0.18, 0, 0),
                               radius: cfg.radius * 0.52, length: cfg.width * 0.18, sides: 18)
            if let entity = brake.makeEntity(named: "BrakeDisc", material: brakeDiscMat) {
                entity.name = "BrakeDisc"
                spinNode.addChild(entity)
            }

            // Coloured sidewall band identifies the compound from the broadcast camera.
            var sidewall = MeshAccumulator()
            let bandInset = cfg.width * 0.5 + 0.008
            sidewall.addRingX(center: SIMD3<Float>( bandInset, 0, 0),
                              innerRadius: cfg.radius * 0.62,
                              outerRadius: cfg.radius * 0.94,
                              sides: 22, facing: 1)
            sidewall.addRingX(center: SIMD3<Float>(-bandInset, 0, 0),
                              innerRadius: cfg.radius * 0.62,
                              outerRadius: cfg.radius * 0.94,
                              sides: 22, facing: -1)
            // Shoulder stripe keeps the compound readable from broadcast cameras
            // where the sidewall face is edge-on.
            let shoulderX = cfg.width * 0.5 - 0.04
            sidewall.addTubeX(center: SIMD3<Float>( shoulderX, 0, 0),
                              radius: cfg.radius * 1.012, length: 0.08, sides: 22)
            sidewall.addTubeX(center: SIMD3<Float>(-shoulderX, 0, 0),
                              radius: cfg.radius * 1.012, length: 0.08, sides: 22)
            if let mesh = sidewall.mesh(named: "Sidewall") {
                var sidewallMaterial = PhysicallyBasedMaterial()
                sidewallMaterial.baseColor = .init(tint: .white)
                sidewallMaterial.roughness = .init(floatLiteral: 0.55)
                sidewallMaterial.metallic = .init(floatLiteral: 0)
                sidewallMaterial.faceCulling = .none
                let ring = ModelEntity(mesh: mesh, materials: [sidewallMaterial])
                ring.name = "Sidewall"
                spinNode.addChild(ring)
                sidewallRings.append(ring)
            }

            root.addChild(steerNode)
            wheelSpinNodes.append(spinNode)
            if cfg.front { frontSteerNodes.append(steerNode) }
        }
    }

    func updateTyreCompound(_ compound: TyreCompound) {
        guard compound != currentCompound else { return }
        currentCompound = compound
        let color: UIColor = {
            switch compound {
            case .soft:   return UIColor(red: 0.95, green: 0.06, blue: 0.13, alpha: 1)
            case .medium: return UIColor(red: 1.00, green: 0.78, blue: 0.10, alpha: 1)
            case .hard:   return UIColor(white: 0.95, alpha: 1)
            }
        }()
        var mat = PhysicallyBasedMaterial()
        mat.baseColor = .init(tint: color)
        mat.emissiveColor = .init(color: color)
        mat.emissiveIntensity = 0.30
        mat.roughness = .init(floatLiteral: 0.58)
        mat.metallic = .init(floatLiteral: 0.0)
        for ring in sidewallRings {
            ring.model?.materials = [mat]
        }
    }

    /// Compatibility entry point used by the existing scene controller.
    func applyPose(position: SIMD3<Float>, yaw: Float, pitch: Float, speedKmh: Int, dt: Float) {
        let braking = speedKmh < lastSpeedKmh
        applyPose(position: position, yaw: yaw, pitch: pitch, speedKmh: speedKmh, dt: dt, braking: braking)
    }

    func applyPose(position: SIMD3<Float>, yaw: Float, pitch: Float, speedKmh: Int, dt: Float, braking: Bool) {
        root.position = position
        root.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))

        // Steering and body roll are derived from frame-to-frame yaw change only.
        // They are presentation values and never feed back into the race engine.
        var yawDelta: Float = 0
        if let previous = lastYaw {
            yawDelta = shortestAngle(from: previous, to: yaw)
        }
        lastYaw = yaw
        lastSpeedKmh = speedKmh

        let speedRatio = min(1.0, max(0.0, Float(speedKmh) / 320.0))
        let targetSteering = max(-0.46, min(0.46, yawDelta * 4.2))
        let targetRoll = max(-0.045, min(0.045, -yawDelta * 1.5))
        smoothSteering += (targetSteering - smoothSteering) * min(1, dt * 12)
        smoothRoll += (targetRoll - smoothRoll) * min(1, dt * 7)

        let pitchQ = simd_quatf(angle: pitch, axis: SIMD3<Float>(1, 0, 0))
        let rollQ = simd_quatf(angle: smoothRoll, axis: SIMD3<Float>(0, 0, 1))
        chassisTiltNode.orientation = simd_mul(pitchQ, rollQ)

        for steer in frontSteerNodes {
            steer.orientation = simd_quatf(angle: smoothSteering, axis: SIMD3<Float>(0, 1, 0))
        }

        // Wheels spin with ground speed; locked under braking.
        let angularSpeed = Float(speedKmh) * 0.145
        wheelSpinAngle = (wheelSpinAngle + angularSpeed * dt).truncatingRemainder(dividingBy: .pi * 2)
        let spinQuat = simd_quatf(angle: wheelSpinAngle, axis: SIMD3<Float>(1, 0, 0))
        for wheel in wheelSpinNodes {
            wheel.orientation = spinQuat
        }

        // DRS opens only at high speed and closes under braking.
        let targetDRS: Float = (speedKmh > 255 && !braking) ? -0.55 : -0.30
        if let flap = drsFlap {
            let current = flap.orientation.angle
            let next = current + (targetDRS - current) * min(1, dt * 5)
            flap.orientation = simd_quatf(angle: next, axis: SIMD3<Float>(1, 0, 0))
        }

        // Brake light glows under deceleration (only update material on state change).
        let shouldGlow = braking || speedRatio < 0.05
        if shouldGlow != isBrakeLightOn {
            isBrakeLightOn = shouldGlow
            if let mat = shouldGlow ? brakeLightOnMat : brakeLightOffMat {
                for light in brakeLights {
                    light.model?.materials = [mat]
                }
            }
        }
    }

    private func shortestAngle(from a: Float, to b: Float) -> Float {
        var diff = (b - a).truncatingRemainder(dividingBy: .pi * 2)
        if diff > .pi { diff -= .pi * 2 }
        if diff < -.pi { diff += .pi * 2 }
        return diff
    }
}

// MARK: - RealityKit Scene & Camera Controller

@MainActor
final class RaceSceneController {
    private var spline: TrackSpline?
    private var latestState: RaceState?
    private var cameraMode: RaceCameraMode = .chase
    private var quality: RenderQuality = .recommended
    private var profile: CircuitEnvironmentProfile?

    private var carYou: CarRig?
    private var carBot: CarRig?
    private var pitCrew: [Entity] = []
    private var startLights: [ModelEntity] = []
    private var detailRoot: Entity?
    private var cameraEntity: PerspectiveCamera?
    private var updateSubscription: EventSubscription?

    // Smoothed camera & car animation states
    private var smoothCameraPos = SIMD3<Float>(0, 8, -14)
    private var smoothLookTarget = SIMD3<Float>(0, 0, 0)
    private var smoothUserYaw: Float = 0
    private var smoothBotYaw: Float = 0
    private var prevUserSpeed: Int = 0
    private var prevBotSpeed: Int = 0
    private var hasInitializedCamera = false

    // Adaptive quality
    private var frameAccumulator: Float = 0
    private var frameSampleCount = 0
    private var didReduceDetail = false

    // Multiplayer (Grid Rivals) state
    private var multiCars: [String: CarRig] = [:]
    private var smoothMultiYaws: [String: Float] = [:]
    private var prevMultiSpeeds: [String: Int] = [:]
    private var latestMultiState: GridRivalsRaceState?

    func setupScene(in content: inout RealityViewCameraContent, circuit: CircuitData, spline: TrackSpline, initialState: RaceState) {
        self.spline = spline
        self.latestState = initialState
        self.hasInitializedCamera = false
        self.quality = RenderQuality.recommended
        let profile = CircuitEnvironmentCatalog.profile(for: circuit)
        self.profile = profile

        configureEnvironment(in: &content, profile: profile, spline: spline)

        let env = TryOn3DTrackBuilder.buildEnvironment(for: circuit, spline: spline, quality: quality)
        self.startLights = env.startLights
        self.pitCrew = env.pitCrew
        self.detailRoot = env.detailRoot
        content.add(env.root)

        // Player car (F1 Ferrari/Red livery)
        let you = CarRig(
            primaryColor: UIColor(red: 0.90, green: 0.06, blue: 0.12, alpha: 1.0),
            accentColor: UIColor(red: 0.10, green: 0.10, blue: 0.12, alpha: 1.0),
            helmetColor: .white,
            initialCompound: initialState.userCompound
        )
        content.add(you.root)
        self.carYou = you

        // Bot car (Cyan/Teal dark carbon livery)
        let bot = CarRig(
            primaryColor: UIColor(red: 0.08, green: 0.78, blue: 0.70, alpha: 1.0),
            accentColor: UIColor(red: 0.07, green: 0.10, blue: 0.16, alpha: 1.0),
            helmetColor: UIColor(red: 1.0, green: 0.80, blue: 0.12, alpha: 1.0),
            initialCompound: initialState.botCompound
        )
        content.add(bot.root)
        self.carBot = bot

        installCamera(in: content, profile: profile)

        // Place initial poses immediately.
        applyFrame(dt: 0.016)

        // Subscribe to RealityKit per-frame updates for smooth 60fps camera & wheel motion.
        updateSubscription = content.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            self?.applyFrame(dt: min(0.05, Float(event.deltaTime)))
        }
    }

    func update(state: RaceState, cameraMode: RaceCameraMode) {
        self.latestState = state
        self.cameraMode = cameraMode
    }

    func setupMultiplayerScene(
        in content: inout RealityViewCameraContent,
        circuit: CircuitData,
        spline: TrackSpline,
        drivers: [GridRivalDriver],
        initialState: GridRivalsRaceState
    ) {
        self.spline = spline
        self.latestMultiState = initialState
        self.latestState = nil
        self.hasInitializedCamera = false
        self.quality = RenderQuality.recommended
        let profile = CircuitEnvironmentCatalog.profile(for: circuit)
        self.profile = profile
        self.multiCars = [:]
        self.smoothMultiYaws = [:]
        self.prevMultiSpeeds = [:]
        self.didReduceDetail = false

        configureEnvironment(in: &content, profile: profile, spline: spline)

        let env = TryOn3DTrackBuilder.buildEnvironment(for: circuit, spline: spline, quality: quality)
        self.startLights = env.startLights
        self.pitCrew = env.pitCrew
        self.detailRoot = env.detailRoot
        content.add(env.root)

        for driver in drivers {
            let compound = driver.strategy.stintCompounds.first ?? .medium
            let rig = CarRig(
                primaryColor: driver.uiColor,
                accentColor: UIColor(red: 0.08, green: 0.09, blue: 0.13, alpha: 1.0),
                helmetColor: driver.isUser ? .white : UIColor(red: 1.0, green: 0.82, blue: 0.15, alpha: 1.0),
                initialCompound: compound
            )
            content.add(rig.root)
            multiCars[driver.id] = rig
        }

        installCamera(in: content, profile: profile)

        applyMultiplayerFrame(dt: 0.016)

        updateSubscription = content.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            self?.applyMultiplayerFrame(dt: min(0.05, Float(event.deltaTime)))
        }
    }

    func updateMultiplayer(state: GridRivalsRaceState, cameraMode: RaceCameraMode) {
        self.latestMultiState = state
        self.cameraMode = cameraMode
    }

    // MARK: - Environment / Lighting

    private func configureEnvironment(in content: inout RealityViewCameraContent, profile: CircuitEnvironmentProfile, spline: TrackSpline) {
        if let sky = CircuitEnvironmentCatalog.environmentResource(for: profile) {
            content.environment = .skybox(sky)
        } else {
            content.environment = .default
        }

        content.renderingEffects.antialiasing = quality == .performance ? .none : .multisample4X
        content.renderingEffects.motionBlur = .disabled
        content.renderingEffects.cameraGrain = .disabled
        content.renderingEffects.dynamicRange = .default

        let center = spline.boundsCenter
        let sunDirection = CircuitEnvironmentCatalog.sunDirection(for: profile)
        let isNight = profile.timeOfDay == .night || profile.timeOfDay == .floodlit

        // Key light.
        let sun = DirectionalLight()
        sun.light.color = profile.sunColor
        sun.light.intensity = profile.sunIntensity
        sun.look(at: center, from: center + sunDirection * 380, relativeTo: nil)
        if quality != .performance {
            sun.shadow = DirectionalLightComponent.Shadow(
                shadowProjection: .automatic(maximumDistance: quality == .high ? 56 : 42),
                depthBias: 0.015
            )
        }
        content.add(sun)

        // Cool sky fill.
        let fill = DirectionalLight()
        fill.light.color = profile.ambientColor
        fill.light.intensity = profile.fillIntensity
        fill.look(at: center, from: center + SIMD3<Float>(-120, 70, -110), relativeTo: nil)
        content.add(fill)

        // Warm rim / floodlight wash.
        let rim = DirectionalLight()
        rim.light.color = profile.rimColor
        rim.light.intensity = profile.rimIntensity
        rim.look(at: center, from: center + SIMD3<Float>(80, isNight ? 150 : 45, -120), relativeTo: nil)
        content.add(rim)

        if profile.floodlights {
            let flood = DirectionalLight()
            flood.light.color = UIColor(red: 1.0, green: 0.93, blue: 0.80, alpha: 1)
            flood.light.intensity = isNight ? 1650 : 700
            flood.look(at: center, from: center + SIMD3<Float>(0, 240, 60), relativeTo: nil)
            content.add(flood)

            if quality == .high {
                // Two local pools of light around the pit straight sell the night atmosphere.
                for f in [0.02 as Float, 0.94 as Float] {
                    let s = spline.sample(at: f)
                    let light = PointLight()
                    light.light.color = UIColor(red: 1.0, green: 0.88, blue: 0.72, alpha: 1)
                    light.light.intensity = 9_000
                    light.light.attenuationRadius = 65
                    light.position = s.position + SIMD3<Float>(0, 10, 0)
                    content.add(light)
                }
            }
        }
    }

    private func installCamera(in content: RealityViewCameraContent, profile: CircuitEnvironmentProfile) {
        let cam = PerspectiveCamera()
        cam.camera.fieldOfViewInDegrees = 54
        cam.camera.near = 0.05
        cam.camera.far = 1_500
        cam.components.set(ToneMappingComponent(exposure: profile.exposure))
        content.add(cam)
        self.cameraEntity = cam
    }

    // MARK: - Frame updates

    private func applyFrame(dt: Float) {
        guard let spline, let state = latestState, let carYou, let carBot, let cameraEntity else { return }
        monitorFramePacing(dt: dt)

        // Separate cars slightly laterally when close on track so overtakes happen cleanly side-by-side
        let rawDiff = abs(state.userTrackProgress - state.botTrackProgress)
        let wrappedDiff = min(rawDiff, 1.0 - rawDiff)
        let proximity = max(0.0, min(1.0, (0.07 - Float(wrappedDiff)) / 0.05))
        let userLaneOffset: Float = -1.25 * proximity
        let botLaneOffset: Float = 1.25 * proximity

        let uPose = spline.carPose(at: Float(state.userTrackProgress), pitBlend: Float(state.userPitBlend), raceLaneOffset: userLaneOffset)
        let bPose = spline.carPose(at: Float(state.botTrackProgress), pitBlend: Float(state.botPitBlend), raceLaneOffset: botLaneOffset)

        let targetUserYaw = atan2(uPose.tangent.x, uPose.tangent.z)
        let targetBotYaw = atan2(bPose.tangent.x, bPose.tangent.z)

        if !hasInitializedCamera {
            smoothUserYaw = targetUserYaw
            smoothBotYaw = targetBotYaw
        } else {
            smoothUserYaw = lerpAngle(from: smoothUserYaw, to: targetUserYaw, t: min(1, dt * 10.0))
            smoothBotYaw = lerpAngle(from: smoothBotYaw, to: targetBotYaw, t: min(1, dt * 10.0))
        }

        // Subtle braking nose-dive / acceleration squat pitch + track elevation slope pitch
        let uAccel = Float(state.userSpeedKmh - prevUserSpeed)
        let bAccel = Float(state.botSpeedKmh - prevBotSpeed)
        prevUserSpeed = state.userSpeedKmh
        prevBotSpeed = state.botSpeedKmh
        let uSlope = -asin(max(-0.45, min(0.45, uPose.tangent.y)))
        let bSlope = -asin(max(-0.45, min(0.45, bPose.tangent.y)))
        let uPitch = uSlope + max(-0.03, min(0.03, -uAccel * 0.0015))
        let bPitch = bSlope + max(-0.03, min(0.03, -bAccel * 0.0015))

        carYou.updateTyreCompound(state.userCompound)
        carBot.updateTyreCompound(state.botCompound)
        carYou.applyPose(position: uPose.position, yaw: smoothUserYaw, pitch: uPitch,
                         speedKmh: state.isPaused ? 0 : state.userSpeedKmh, dt: dt,
                         braking: !state.isPaused && uAccel < -2)
        carBot.applyPose(position: bPose.position, yaw: smoothBotYaw, pitch: bPitch,
                         speedKmh: state.isPaused ? 0 : state.botSpeedKmh, dt: dt,
                         braking: !state.isPaused && bAccel < -2)

        // Pit crew animation when player car is stopped in pit box
        for (idx, member) in pitCrew.enumerated() {
            member.isEnabled = state.isPittingUser
            if state.isUserInPitBox {
                let side: Float = idx % 2 == 0 ? -1.45 : 1.45
                let fore: Float = idx < 2 ? 1.45 : -1.45
                let box = spline.pitBoxPose
                let targetPos = box.position + box.right * side + box.tangent * fore
                member.position = simd_mix(member.position, targetPos, SIMD3<Float>(repeating: min(1, dt * 8)))
            }
        }

        // Dim start lights after lap 1 gets underway
        let showLights = state.currentLap == 1 && state.userTrackProgress < 0.04
        for light in startLights {
            light.isEnabled = showLights
        }

        // Smooth camera system with crisp broadcast framing.
        let desiredCam: (pos: SIMD3<Float>, lookAt: SIMD3<Float>) = {
            switch cameraMode {
            case .chase:
                let forward = SIMD3<Float>(sin(smoothUserYaw), 0, cos(smoothUserYaw))
                let camPos = uPose.position - forward * 9.4 + SIMD3<Float>(0, 3.8, 0)
                let lookTarget = uPose.position + forward * 10.2 + SIMD3<Float>(0, 0.75, 0)
                return (camPos, lookTarget)

            case .trackside:
                let nearestCam = spline.tracksideCameras.min {
                    simd_distance($0, uPose.position) < simd_distance($1, uPose.position)
                } ?? (uPose.position + SIMD3<Float>(12, 10, 12))
                return (nearestCam, uPose.position + SIMD3<Float>(0, 0.6, 0))

            case .top:
                let height = spline.boundsRadius * 2.05
                let camPos = spline.boundsCenter + SIMD3<Float>(0, height, spline.boundsRadius * 0.25)
                return (camPos, spline.boundsCenter)
            }
        }()

        if !hasInitializedCamera {
            smoothCameraPos = desiredCam.pos
            smoothLookTarget = desiredCam.lookAt
            hasInitializedCamera = true
        } else {
            let posRate: Float = cameraMode == .trackside ? 5.0 : 7.5
            let lookRate: Float = cameraMode == .trackside ? 9.0 : 10.0
            smoothCameraPos = simd_mix(smoothCameraPos, desiredCam.pos, SIMD3<Float>(repeating: min(1, dt * posRate)))
            smoothLookTarget = simd_mix(smoothLookTarget, desiredCam.lookAt, SIMD3<Float>(repeating: min(1, dt * lookRate)))
        }

        if cameraMode == .chase {
            let targetFOV = 54 + min(6, Float(state.userSpeedKmh) / 55)
            cameraEntity.camera.fieldOfViewInDegrees += (targetFOV - cameraEntity.camera.fieldOfViewInDegrees) * min(1, dt * 2)
        } else {
            cameraEntity.camera.fieldOfViewInDegrees = 54
        }

        cameraEntity.look(at: smoothLookTarget, from: smoothCameraPos, relativeTo: nil)
    }

    private func applyMultiplayerFrame(dt: Float) {
        guard let spline, let state = latestMultiState, let cameraEntity else { return }
        monitorFramePacing(dt: dt)

        var userPose: (position: SIMD3<Float>, tangent: SIMD3<Float>, speedFactor: Float)?
        var userYaw: Float = 0

        let laneSlots: [Float] = [-1.65, -0.55, 0.55, 1.65]

        for car in state.cars {
            guard let rig = multiCars[car.id] else { continue }

            // Compute lateral lane offset when another car is nearby so overtakes don't overlap
            var proximity: Float = 0
            for other in state.cars where other.id != car.id {
                let rawDiff = abs(car.trackProgress - other.trackProgress)
                let wrapped = min(rawDiff, 1.0 - rawDiff)
                let p = max(0.0, min(1.0, (0.075 - Float(wrapped)) / 0.055))
                proximity = max(proximity, p)
            }
            let slotOffset = laneSlots[car.driver.slotIndex % laneSlots.count]
            let laneOffset = slotOffset * proximity

            let pose = spline.carPose(at: Float(car.trackProgress), pitBlend: Float(car.pitBlend), raceLaneOffset: laneOffset)
            let targetYaw = atan2(pose.tangent.x, pose.tangent.z)
            let prevYaw = smoothMultiYaws[car.id] ?? targetYaw
            let nextYaw = hasInitializedCamera ? lerpAngle(from: prevYaw, to: targetYaw, t: min(1, dt * 10.0)) : targetYaw
            smoothMultiYaws[car.id] = nextYaw

            let prevSpd = prevMultiSpeeds[car.id] ?? car.speedKmh
            let accel = Float(car.speedKmh - prevSpd)
            prevMultiSpeeds[car.id] = car.speedKmh
            let slope = -asin(max(-0.45, min(0.45, pose.tangent.y)))
            let pitch = slope + max(-0.03, min(0.03, -accel * 0.0015))

            rig.updateTyreCompound(car.compound)
            rig.applyPose(position: pose.position, yaw: nextYaw, pitch: pitch,
                          speedKmh: state.isPaused ? 0 : car.speedKmh, dt: dt,
                          braking: !state.isPaused && accel < -2)

            if car.driver.isUser {
                userPose = pose
                userYaw = nextYaw
            }
        }

        let userInPit = state.userCar?.isInPit ?? false
        let userInBox = state.userCar?.isInPitBox ?? false
        for (idx, member) in pitCrew.enumerated() {
            member.isEnabled = userInPit
            if userInBox {
                let side: Float = idx % 2 == 0 ? -1.45 : 1.45
                let fore: Float = idx < 2 ? 1.45 : -1.45
                let box = spline.pitBoxPose
                let targetPos = box.position + box.right * side + box.tangent * fore
                member.position = simd_mix(member.position, targetPos, SIMD3<Float>(repeating: min(1, dt * 8)))
            }
        }

        let userProgress = state.userCar?.trackProgress ?? 0
        let showLights = state.currentLap == 1 && userProgress < 0.04
        for light in startLights {
            light.isEnabled = showLights
        }

        let focusPose = userPose ?? spline.carPose(at: 0, pitBlend: 0, raceLaneOffset: 0)
        let desiredCam: (pos: SIMD3<Float>, lookAt: SIMD3<Float>) = {
            switch cameraMode {
            case .chase:
                let forward = SIMD3<Float>(sin(userYaw), 0, cos(userYaw))
                let camPos = focusPose.position - forward * 9.4 + SIMD3<Float>(0, 3.8, 0)
                let lookTarget = focusPose.position + forward * 10.2 + SIMD3<Float>(0, 0.75, 0)
                return (camPos, lookTarget)

            case .trackside:
                let nearestCam = spline.tracksideCameras.min {
                    simd_distance($0, focusPose.position) < simd_distance($1, focusPose.position)
                } ?? (focusPose.position + SIMD3<Float>(12, 10, 12))
                return (nearestCam, focusPose.position + SIMD3<Float>(0, 0.6, 0))

            case .top:
                let height = spline.boundsRadius * 2.05
                let camPos = spline.boundsCenter + SIMD3<Float>(0, height, spline.boundsRadius * 0.25)
                return (camPos, spline.boundsCenter)
            }
        }()

        if !hasInitializedCamera {
            smoothCameraPos = desiredCam.pos
            smoothLookTarget = desiredCam.lookAt
            hasInitializedCamera = true
        } else {
            let posRate: Float = cameraMode == .trackside ? 5.0 : 7.5
            let lookRate: Float = cameraMode == .trackside ? 9.0 : 10.0
            smoothCameraPos = simd_mix(smoothCameraPos, desiredCam.pos, SIMD3<Float>(repeating: min(1, dt * posRate)))
            smoothLookTarget = simd_mix(smoothLookTarget, desiredCam.lookAt, SIMD3<Float>(repeating: min(1, dt * lookRate)))
        }

        if cameraMode == .chase {
            let targetFOV = 54 + min(6, Float(state.userCar?.speedKmh ?? 0) / 55)
            cameraEntity.camera.fieldOfViewInDegrees += (targetFOV - cameraEntity.camera.fieldOfViewInDegrees) * min(1, dt * 2)
        } else {
            cameraEntity.camera.fieldOfViewInDegrees = 54
        }

        cameraEntity.look(at: smoothLookTarget, from: smoothCameraPos, relativeTo: nil)
    }

    // MARK: - Adaptive quality

    private func monitorFramePacing(dt: Float) {
        guard !didReduceDetail else { return }
        frameAccumulator += dt
        frameSampleCount += 1
        guard frameSampleCount >= 90 else { return }
        let average = frameAccumulator / Float(frameSampleCount)
        frameAccumulator = 0
        frameSampleCount = 0
        if average > 1.0 / 42.0 {
            detailRoot?.isEnabled = false
            didReduceDetail = true
        }
    }

    private func lerpAngle(from a: Float, to b: Float, t: Float) -> Float {
        var diff = (b - a).truncatingRemainder(dividingBy: .pi * 2)
        if diff > .pi { diff -= .pi * 2 }
        if diff < -.pi { diff += .pi * 2 }
        return a + diff * t
    }
}
