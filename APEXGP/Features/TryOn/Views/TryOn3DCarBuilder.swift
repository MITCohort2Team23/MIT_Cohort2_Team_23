//
//  TryOn3DCarBuilder.swift
//  f1
//
//  Sculpted procedural 3D Formula car builder and RealityKit scene/camera controller.
//

import Foundation
import RealityKit
import SwiftUI
import UIKit
import simd

// MARK: - Car Livery

struct CarLivery {
    let primary: UIColor
    let secondary: UIColor
    let accent: UIColor
    let helmet: UIColor
    let number: String

    static let apexUser = CarLivery(
        primary: UIColor(red: 0.88, green: 0.02, blue: 0.0, alpha: 1.0),
        secondary: UIColor(red: 0.10, green: 0.10, blue: 0.13, alpha: 1.0),
        accent: .white,
        helmet: .white,
        number: "23"
    )

    static let vortexBot = CarLivery(
        primary: UIColor(red: 0.08, green: 0.78, blue: 0.70, alpha: 1.0),
        secondary: UIColor(red: 0.07, green: 0.09, blue: 0.14, alpha: 1.0),
        accent: UIColor(red: 0.15, green: 0.95, blue: 0.82, alpha: 1.0),
        helmet: UIColor(red: 1.0, green: 0.80, blue: 0.12, alpha: 1.0),
        number: "7"
    )

    static func rival(_ driver: GridRivalDriver) -> CarLivery {
        let numbers = ["23", "4", "16", "81"]
        let num = numbers[driver.slotIndex % numbers.count]
        return CarLivery(
            primary: driver.uiColor,
            secondary: UIColor(red: 0.08, green: 0.09, blue: 0.13, alpha: 1.0),
            accent: driver.isUser ? .white : UIColor(white: 0.92, alpha: 1.0),
            helmet: driver.isUser ? .white : UIColor(red: 1.0, green: 0.82, blue: 0.15, alpha: 1.0),
            number: num
        )
    }
}

// MARK: - Procedural 3D Formula Car Rig

@MainActor
final class CarRig {
    let root = Entity()
    private let chassisTiltNode = Entity()
    private let frontWingNode = Entity()
    private var wheelSpinNodes: [Entity] = []
    private var sidewallRings: [ModelEntity] = []
    private var rainLightEntity: ModelEntity?
    private var currentCompound: TyreCompound?
    private var wheelSpinAngle: Float = 0

    init(livery: CarLivery, initialCompound: TyreCompound) {
        root.addChild(chassisTiltNode)
        chassisTiltNode.addChild(frontWingNode)
        buildChassis(livery: livery)
        buildWheels()
        updateTyreCompound(initialCompound)
    }

    convenience init(primaryColor: UIColor, accentColor: UIColor, helmetColor: UIColor, initialCompound: TyreCompound) {
        let livery = CarLivery(
            primary: primaryColor,
            secondary: UIColor(red: 0.09, green: 0.09, blue: 0.12, alpha: 1.0),
            accent: accentColor,
            helmet: helmetColor,
            number: "23"
        )
        self.init(livery: livery, initialCompound: initialCompound)
    }

    private func buildChassis(livery: CarLivery) {
        let bodyMat = RaceTextureLibrary.paint(color: livery.primary)
        let secondaryMat = RaceTextureLibrary.paint(color: livery.secondary)
        let accentMat = RaceTextureLibrary.paint(color: livery.accent)

        let carbonMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.08, green: 0.08, blue: 0.10, alpha: 1.0),
            roughness: 0.55,
            metallic: 0.25
        )
        let haloMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.15, green: 0.15, blue: 0.18, alpha: 1.0),
            roughness: 0.35,
            metallic: 0.65
        )
        let helmetMat = RaceTextureLibrary.paint(color: livery.helmet)
        let visorMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.04, green: 0.05, blue: 0.08, alpha: 1.0),
            roughness: 0.08,
            metallic: 0.90
        )

        // Ground contact shadow under chassis (~5.4m footprint)
        let shadowMat = UnlitMaterial(color: UIColor.black.withAlphaComponent(0.58))
        let shadowPlane = ModelEntity(
            mesh: MeshResource.generatePlane(width: 2.05, depth: 5.25, cornerRadius: 0.65),
            materials: [shadowMat]
        )
        shadowPlane.position = SIMD3<Float>(0, 0.035, 0.0)
        root.addChild(shadowPlane)

        // Carbon Venturi floor plank + floor edge wings
        let floor = ModelEntity(
            mesh: MeshResource.generateBox(width: 1.72, height: 0.06, depth: 4.35, cornerRadius: 0.02),
            materials: [carbonMat]
        )
        floor.position = SIMD3<Float>(0, 0.11, -0.10)
        chassisTiltNode.addChild(floor)

        for side in [-1.0 as Float, 1.0 as Float] {
            let floorEdge = ModelEntity(
                mesh: MeshResource.generateBox(width: 0.07, height: 0.09, depth: 2.10, cornerRadius: 0.015),
                materials: [accentMat]
            )
            floorEdge.position = SIMD3<Float>(side * 0.87, 0.14, -0.18)
            chassisTiltNode.addChild(floorEdge)

            let bargeboard = ModelEntity(
                mesh: MeshResource.generateBox(width: 0.05, height: 0.24, depth: 0.52),
                materials: [carbonMat]
            )
            bargeboard.position = SIMD3<Float>(side * 0.68, 0.24, 0.82)
            bargeboard.orientation = simd_quatf(angle: side * -0.18, axis: SIMD3<Float>(0, 1, 0))
            chassisTiltNode.addChild(bargeboard)
        }

        // Stepped monocoque fuselage (+Z is forward, ~5.4m total car length)
        let rearTub = ModelEntity(
            mesh: MeshResource.generateBox(width: 0.62, height: 0.36, depth: 1.80, cornerRadius: 0.13),
            materials: [bodyMat]
        )
        rearTub.position = SIMD3<Float>(0, 0.32, -0.35)
        chassisTiltNode.addChild(rearTub)

        let midTub = ModelEntity(
            mesh: MeshResource.generateBox(width: 0.54, height: 0.32, depth: 1.45, cornerRadius: 0.11),
            materials: [bodyMat]
        )
        midTub.position = SIMD3<Float>(0, 0.31, 0.90)
        chassisTiltNode.addChild(midTub)

        // Tapered downward-angled nose cone + accent tip
        let noseMid = ModelEntity(
            mesh: MeshResource.generateBox(width: 0.38, height: 0.21, depth: 1.10, cornerRadius: 0.07),
            materials: [bodyMat]
        )
        noseMid.position = SIMD3<Float>(0, 0.27, 1.92)
        noseMid.orientation = simd_quatf(angle: 0.10, axis: SIMD3<Float>(1, 0, 0))
        chassisTiltNode.addChild(noseMid)

        let noseTip = ModelEntity(
            mesh: MeshResource.generateBox(width: 0.24, height: 0.13, depth: 0.70, cornerRadius: 0.05),
            materials: [accentMat]
        )
        noseTip.position = SIMD3<Float>(0, 0.20, 2.55)
        noseTip.orientation = simd_quatf(angle: 0.14, axis: SIMD3<Float>(1, 0, 0))
        chassisTiltNode.addChild(noseTip)

        // Racing number on nose top
        let numberMat = UnlitMaterial(color: livery.accent)
        let noseNumMesh = MeshResource.generateText(
            livery.number,
            extrusionDepth: 0.015,
            font: .systemFont(ofSize: 0.22, weight: .black),
            containerFrame: .zero,
            alignment: .center,
            lineBreakMode: .byClipping
        )
        let noseNum = ModelEntity(mesh: noseNumMesh, materials: [numberMat])
        let nBounds = noseNum.visualBounds(relativeTo: nil)
        let nCenter = (nBounds.min + nBounds.max) * 0.5
        noseNum.position = SIMD3<Float>(-nCenter.x, 0.38, 1.92 - nCenter.y * 0.4)
        noseNum.orientation = simd_quatf(angle: -.pi * 0.5 + 0.11, axis: SIMD3<Float>(1, 0, 0))
        chassisTiltNode.addChild(noseNum)

        // Sculpted Sidepods (intake inset, undercut box, sloped downwash ramp)
        for side in [-1.0 as Float, 1.0 as Float] {
            let sidepod = ModelEntity(
                mesh: MeshResource.generateBox(width: 0.46, height: 0.30, depth: 1.55, cornerRadius: 0.10),
                materials: [bodyMat]
            )
            sidepod.position = SIMD3<Float>(side * 0.54, 0.34, -0.18)
            chassisTiltNode.addChild(sidepod)

            // Undercut channel
            let undercut = ModelEntity(
                mesh: MeshResource.generateBox(width: 0.36, height: 0.12, depth: 1.40, cornerRadius: 0.04),
                materials: [secondaryMat]
            )
            undercut.position = SIMD3<Float>(side * 0.48, 0.18, -0.18)
            chassisTiltNode.addChild(undercut)

            // Dark radiator intake inset
            let intake = ModelEntity(
                mesh: MeshResource.generateBox(width: 0.34, height: 0.18, depth: 0.10),
                materials: [carbonMat]
            )
            intake.position = SIMD3<Float>(side * 0.54, 0.37, 0.60)
            chassisTiltNode.addChild(intake)

            // Sloped downwash ramp toward rear floor
            let ramp = ModelEntity(
                mesh: MeshResource.generateBox(width: 0.40, height: 0.18, depth: 0.95, cornerRadius: 0.06),
                materials: [bodyMat]
            )
            ramp.position = SIMD3<Float>(side * 0.46, 0.27, -1.18)
            ramp.orientation = simd_quatf(angle: -0.22, axis: SIMD3<Float>(1, 0, 0))
            chassisTiltNode.addChild(ramp)

            // Aerodynamic wing mirrors on slender stalks
            let stalk = ModelEntity(
                mesh: MeshResource.generateBox(width: 0.16, height: 0.025, depth: 0.05),
                materials: [carbonMat]
            )
            stalk.position = SIMD3<Float>(side * 0.38, 0.53, 0.68)
            chassisTiltNode.addChild(stalk)

            let mirror = ModelEntity(
                mesh: MeshResource.generateBox(width: 0.14, height: 0.07, depth: 0.11, cornerRadius: 0.02),
                materials: [accentMat]
            )
            mirror.position = SIMD3<Float>(side * 0.47, 0.55, 0.68)
            chassisTiltNode.addChild(mirror)
        }

        // Engine cover tapering to rear + roll-hoop intake + shark fin with 3D number
        let rollHoop = ModelEntity(
            mesh: MeshResource.generateBox(width: 0.32, height: 0.34, depth: 0.72, cornerRadius: 0.08),
            materials: [bodyMat]
        )
        rollHoop.position = SIMD3<Float>(0, 0.60, -0.30)
        chassisTiltNode.addChild(rollHoop)

        let rollIntake = ModelEntity(
            mesh: MeshResource.generateBox(width: 0.20, height: 0.18, depth: 0.10),
            materials: [carbonMat]
        )
        rollIntake.position = SIMD3<Float>(0, 0.68, 0.06)
        chassisTiltNode.addChild(rollIntake)

        let engineTaper = ModelEntity(
            mesh: MeshResource.generateBox(width: 0.24, height: 0.26, depth: 1.25, cornerRadius: 0.08),
            materials: [bodyMat]
        )
        engineTaper.position = SIMD3<Float>(0, 0.44, -1.12)
        engineTaper.orientation = simd_quatf(angle: -0.14, axis: SIMD3<Float>(1, 0, 0))
        chassisTiltNode.addChild(engineTaper)

        let sharkFin = ModelEntity(
            mesh: MeshResource.generateBox(width: 0.04, height: 0.38, depth: 1.18),
            materials: [secondaryMat]
        )
        sharkFin.position = SIMD3<Float>(0, 0.72, -1.18)
        chassisTiltNode.addChild(sharkFin)

        let finAccent = ModelEntity(
            mesh: MeshResource.generateBox(width: 0.045, height: 0.07, depth: 1.14),
            materials: [accentMat]
        )
        finAccent.position = SIMD3<Float>(0, 0.89, -1.18)
        chassisTiltNode.addChild(finAccent)

        // Number extruded across both faces of the shark fin
        let finNumMesh = MeshResource.generateText(
            livery.number,
            extrusionDepth: 0.065,
            font: .systemFont(ofSize: 0.24, weight: .black),
            containerFrame: .zero,
            alignment: .center,
            lineBreakMode: .byClipping
        )
        let finNum = ModelEntity(mesh: finNumMesh, materials: [numberMat])
        let fBounds = finNum.visualBounds(relativeTo: nil)
        let fCenter = (fBounds.min + fBounds.max) * 0.5
        finNum.orientation = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(0, 1, 0))
        finNum.position = SIMD3<Float>(-0.032, 0.70 - fCenter.y, -1.18 + fCenter.x)
        chassisTiltNode.addChild(finNum)

        // Cockpit tub + driver helmet + visor + livery stripe + halo
        let cockpit = ModelEntity(
            mesh: MeshResource.generateBox(width: 0.44, height: 0.11, depth: 0.74),
            materials: [carbonMat]
        )
        cockpit.position = SIMD3<Float>(0, 0.47, 0.30)
        chassisTiltNode.addChild(cockpit)

        let helmet = ModelEntity(mesh: MeshResource.generateSphere(radius: 0.148), materials: [helmetMat])
        helmet.position = SIMD3<Float>(0, 0.57, 0.22)
        chassisTiltNode.addChild(helmet)

        let visor = ModelEntity(
            mesh: MeshResource.generateBox(width: 0.22, height: 0.075, depth: 0.14, cornerRadius: 0.03),
            materials: [visorMat]
        )
        visor.position = SIMD3<Float>(0, 0.58, 0.30)
        chassisTiltNode.addChild(visor)

        let helmetStripe = ModelEntity(
            mesh: MeshResource.generateBox(width: 0.06, height: 0.04, depth: 0.24, cornerRadius: 0.015),
            materials: [bodyMat]
        )
        helmetStripe.position = SIMD3<Float>(0, 0.70, 0.20)
        chassisTiltNode.addChild(helmetStripe)

        // Halo hoop + center pillar
        let haloCenter = ModelEntity(
            mesh: MeshResource.generateBox(width: 0.052, height: 0.052, depth: 0.56),
            materials: [haloMat]
        )
        haloCenter.position = SIMD3<Float>(0, 0.68, 0.52)
        haloCenter.orientation = simd_quatf(angle: 0.34, axis: SIMD3<Float>(1, 0, 0))
        chassisTiltNode.addChild(haloCenter)

        for side in [-1.0 as Float, 1.0 as Float] {
            let haloArm = ModelEntity(
                mesh: MeshResource.generateBox(width: 0.048, height: 0.048, depth: 0.68),
                materials: [haloMat]
            )
            haloArm.position = SIMD3<Float>(side * 0.21, 0.67, 0.24)
            haloArm.orientation = simd_quatf(angle: side * -0.24, axis: SIMD3<Float>(0, 1, 0))
            chassisTiltNode.addChild(haloArm)
        }

        // 3-Element Front Wing + Endplates (parented to frontWingNode so crash damage can skew/droop it)
        let wingWidths: [Float] = [2.04, 1.98, 1.92]
        let wingZ: [Float] = [2.72, 2.54, 2.38]
        let wingY: [Float] = [0.10, 0.14, 0.18]
        for idx in 0..<3 {
            let mat = idx == 0 ? carbonMat : (idx == 1 ? bodyMat : accentMat)
            let element = ModelEntity(
                mesh: MeshResource.generateBox(width: wingWidths[idx], height: 0.035, depth: 0.20, cornerRadius: 0.01),
                materials: [mat]
            )
            element.position = SIMD3<Float>(0, wingY[idx], wingZ[idx])
            element.orientation = simd_quatf(angle: -0.18 * Float(idx), axis: SIMD3<Float>(1, 0, 0))
            frontWingNode.addChild(element)
        }

        for side in [-1.0 as Float, 1.0 as Float] {
            let endplate = ModelEntity(
                mesh: MeshResource.generateBox(width: 0.05, height: 0.28, depth: 0.62, cornerRadius: 0.02),
                materials: [bodyMat]
            )
            endplate.position = SIMD3<Float>(side * 1.03, 0.22, 2.54)
            frontWingNode.addChild(endplate)
        }

        // Rear Wing: lower beam wing, mainplane, DRS upper flap, twin endplates
        let beamWing = ModelEntity(
            mesh: MeshResource.generateBox(width: 0.98, height: 0.05, depth: 0.24),
            materials: [carbonMat]
        )
        beamWing.position = SIMD3<Float>(0, 0.42, -2.26)
        chassisTiltNode.addChild(beamWing)

        let rearMain = ModelEntity(
            mesh: MeshResource.generateBox(width: 1.26, height: 0.065, depth: 0.36, cornerRadius: 0.015),
            materials: [carbonMat]
        )
        rearMain.position = SIMD3<Float>(0, 0.88, -2.28)
        chassisTiltNode.addChild(rearMain)

        let rearFlap = ModelEntity(
            mesh: MeshResource.generateBox(width: 1.26, height: 0.19, depth: 0.075, cornerRadius: 0.015),
            materials: [accentMat]
        )
        rearFlap.position = SIMD3<Float>(0, 0.98, -2.42)
        rearFlap.orientation = simd_quatf(angle: -0.38, axis: SIMD3<Float>(1, 0, 0))
        chassisTiltNode.addChild(rearFlap)

        for side in [-1.0 as Float, 1.0 as Float] {
            let rearEndplate = ModelEntity(
                mesh: MeshResource.generateBox(width: 0.05, height: 0.68, depth: 0.56, cornerRadius: 0.02),
                materials: [bodyMat]
            )
            rearEndplate.position = SIMD3<Float>(side * 0.64, 0.68, -2.30)
            chassisTiltNode.addChild(rearEndplate)
        }

        // Rear FIA rain light (can blink in pit lane)
        let rainLight = ModelEntity(
            mesh: MeshResource.generateBox(width: 0.10, height: 0.13, depth: 0.06),
            materials: [UnlitMaterial(color: UIColor(red: 1.0, green: 0.08, blue: 0.10, alpha: 1.0))]
        )
        rainLight.position = SIMD3<Float>(0, 0.26, -2.36)
        chassisTiltNode.addChild(rainLight)
        self.rainLightEntity = rainLight
    }

    private func buildWheels() {
        let rubberMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.06, green: 0.06, blue: 0.075, alpha: 1.0),
            roughness: 0.90,
            metallic: 0.0
        )
        let wheelCoverMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.14, green: 0.15, blue: 0.18, alpha: 1.0),
            roughness: 0.35,
            metallic: 0.72
        )
        let wishboneMat = RaceTextureLibrary.pbr(
            color: UIColor(red: 0.08, green: 0.08, blue: 0.10, alpha: 1.0),
            roughness: 0.5,
            metallic: 0.3
        )

        let configs: [(x: Float, z: Float, width: Float, radius: Float)] = [
            (-0.96,  1.72, 0.35, 0.34), // Front Left
            ( 0.96,  1.72, 0.35, 0.34), // Front Right
            (-0.98, -1.62, 0.45, 0.36), // Rear Left
            ( 0.98, -1.62, 0.45, 0.36)  // Rear Right
        ]

        let alignAxle = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(0, 0, 1))

        for cfg in configs {
            let spinNode = Entity()
            spinNode.position = SIMD3<Float>(cfg.x, cfg.radius, cfg.z)

            let tire = ModelEntity(
                mesh: MeshResource.generateCylinder(height: cfg.width, radius: cfg.radius),
                materials: [rubberMat]
            )
            tire.orientation = alignAxle
            spinNode.addChild(tire)

            // Aero wheel cover
            let cover = ModelEntity(
                mesh: MeshResource.generateCylinder(height: cfg.width + 0.02, radius: cfg.radius * 0.55),
                materials: [wheelCoverMat]
            )
            cover.orientation = alignAxle
            spinNode.addChild(cover)

            // Compound sidewall ring
            let compoundRing = ModelEntity(
                mesh: MeshResource.generateCylinder(height: cfg.width + 0.014, radius: cfg.radius * 0.72),
                materials: [UnlitMaterial(color: .white)]
            )
            compoundRing.orientation = alignAxle
            spinNode.addChild(compoundRing)

            // Double-wishbone suspension arms
            for (yOff, zSpread) in [(0.06 as Float, 0.12 as Float), (-0.06 as Float, -0.12 as Float)] {
                let arm = ModelEntity(
                    mesh: MeshResource.generateBox(width: abs(cfg.x) * 0.85, height: 0.032, depth: 0.065),
                    materials: [wishboneMat]
                )
                arm.position = SIMD3<Float>(cfg.x * 0.50, cfg.radius + yOff, cfg.z + zSpread)
                arm.orientation = simd_quatf(angle: (cfg.x > 0 ? -1 : 1) * (zSpread * 0.85), axis: SIMD3<Float>(0, 1, 0))
                chassisTiltNode.addChild(arm)
            }

            root.addChild(spinNode)
            wheelSpinNodes.append(spinNode)
            sidewallRings.append(compoundRing)
        }
    }

    func updateTyreCompound(_ compound: TyreCompound) {
        guard compound != currentCompound else { return }
        currentCompound = compound
        let uiColor: UIColor = {
            switch compound {
            case .soft:   return UIColor(red: 0.95, green: 0.08, blue: 0.15, alpha: 1.0)
            case .medium: return UIColor(red: 1.00, green: 0.80, blue: 0.12, alpha: 1.0)
            case .hard:   return UIColor(white: 0.94, alpha: 1.0)
            }
        }()
        let mat = UnlitMaterial(color: uiColor)
        for ring in sidewallRings {
            ring.model?.materials = [mat]
        }
    }

    func setRainLightBlinking(_ on: Bool, time: Float) {
        guard let rainLightEntity else { return }
        if on {
            let phase = sin(time * 16.0)
            rainLightEntity.isEnabled = phase > 0
        } else {
            rainLightEntity.isEnabled = true
        }
    }

    func setFrontWingDamaged(_ damaged: Bool) {
        if damaged {
            frontWingNode.position = SIMD3<Float>(0.14, -0.05, -0.08)
            frontWingNode.orientation =
                simd_quatf(angle: 0.22, axis: SIMD3<Float>(0, 0, 1)) *
                simd_quatf(angle: 0.16, axis: SIMD3<Float>(0, 1, 0))
        } else {
            frontWingNode.position = .zero
            frontWingNode.orientation = simd_quatf(angle: 0, axis: SIMD3<Float>(0, 1, 0))
        }
    }

    func applyPose(position: SIMD3<Float>, yaw: Float, pitch: Float, roll: Float = 0, speedKmh: Int, dt: Float) {
        root.position = position
        root.orientation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0))
        chassisTiltNode.orientation =
            simd_quatf(angle: pitch, axis: SIMD3<Float>(1, 0, 0)) *
            simd_quatf(angle: roll, axis: SIMD3<Float>(0, 0, 1))

        let angularSpeed = Float(speedKmh) * 0.14
        wheelSpinAngle = (wheelSpinAngle + angularSpeed * dt).truncatingRemainder(dividingBy: .pi * 2)
        let spinQuat = simd_quatf(angle: wheelSpinAngle, axis: SIMD3<Float>(1, 0, 0))
        for wheel in wheelSpinNodes {
            wheel.orientation = spinQuat
        }
    }
}

// MARK: - RealityKit Scene & Camera Controller

@MainActor
final class RaceSceneController {
    private var spline: TrackSpline?
    private var latestState: RaceState?
    private var cameraMode: RaceCameraMode = .chase
    private var introOrbit: Bool = false
    private var isLandscape: Bool = false

    private var carYou: CarRig?
    private var carBot: CarRig?
    private var pitCrew: [Entity] = []
    private var spareTyres: [Entity] = []
    private var startLights: [ModelEntity] = []
    private var cameraEntity: PerspectiveCamera?
    private var updateSubscription: EventSubscription?

    // Live Day / Dusk / Night lighting handles
    private var currentStyle: RaceEnvironmentStyle = .day
    private var sunLight: DirectionalLight?
    private var fillLight: DirectionalLight?
    private var rimLight: DirectionalLight?
    private var iblEntity: Entity?
    private var skyDome: ModelEntity?
    private var nightLights: [PointLight] = []

    // Smoothed camera & animation states
    private var smoothCameraPos = SIMD3<Float>(0, 8, -14)
    private var smoothLookTarget = SIMD3<Float>(0, 0, 0)
    private var smoothUserYaw: Float = 0
    private var smoothBotYaw: Float = 0
    private var smoothUserLane: Float = 0
    private var smoothBotLane: Float = 0
    private var smoothUserProgress: Float = 0
    private var smoothBotProgress: Float = 0
    private var prevUserSpeed: Int = 0
    private var prevBotSpeed: Int = 0
    private var hasInitializedCamera = false
    private var simClock: Float = 0

    // Multiplayer (Grid Rivals) state
    private var multiCars: [String: CarRig] = [:]
    private var smoothMultiYaws: [String: Float] = [:]
    private var smoothMultiLanes: [String: Float] = [:]
    private var smoothMultiProgress: [String: Float] = [:]
    private var prevMultiSpeeds: [String: Int] = [:]
    private var latestMultiState: GridRivalsRaceState?

    func teardown() {
        updateSubscription?.cancel()
        updateSubscription = nil
    }

    func setupScene(
        in content: RealityViewCameraContent,
        circuit: CircuitData,
        spline: TrackSpline,
        initialState: RaceState,
        lightingStyle: RaceEnvironmentStyle? = nil
    ) {
        teardown()
        self.spline = spline
        self.latestState = initialState
        self.latestMultiState = nil
        self.hasInitializedCamera = false
        self.simClock = 0

        let style = lightingStyle ?? RaceEnvironmentStyle(weather: circuit.weather)
        self.currentStyle = style
        let iblEntity = addLighting(content: content, spline: spline, style: style)

        let env = TryOn3DTrackBuilder.buildEnvironment(for: circuit, spline: spline, style: style)
        self.startLights = env.startLights
        self.pitCrew = env.pitCrew
        self.spareTyres = env.spareTyres
        self.skyDome = env.skyDome
        self.nightLights = env.nightLights
        if let iblEntity {
            env.root.components.set(ImageBasedLightReceiverComponent(imageBasedLight: iblEntity))
        }
        content.add(env.root)

        let you = CarRig(livery: .apexUser, initialCompound: initialState.userCompound)
        if let iblEntity {
            you.root.components.set(ImageBasedLightReceiverComponent(imageBasedLight: iblEntity))
        }
        content.add(you.root)
        self.carYou = you

        let bot = CarRig(livery: .vortexBot, initialCompound: initialState.botCompound)
        if let iblEntity {
            bot.root.components.set(ImageBasedLightReceiverComponent(imageBasedLight: iblEntity))
        }
        content.add(bot.root)
        self.carBot = bot

        let cam = PerspectiveCamera()
        cam.camera.fieldOfViewInDegrees = 54
        cam.camera.far = spline.boundsRadius * 10.0
        content.add(cam)
        self.cameraEntity = cam

        applyFrame(dt: 0.016)

        updateSubscription = content.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            self?.applyFrame(dt: min(0.05, Float(event.deltaTime)))
        }
    }

    func update(
        state: RaceState,
        cameraMode: RaceCameraMode,
        introOrbit: Bool = false,
        isLandscape: Bool = false,
        lightingStyle: RaceEnvironmentStyle? = nil
    ) {
        self.latestState = state
        self.cameraMode = cameraMode
        self.introOrbit = introOrbit
        self.isLandscape = isLandscape
        if let lightingStyle, lightingStyle != currentStyle {
            applyLightingStyle(lightingStyle)
        }
    }

    func setupMultiplayerScene(
        in content: RealityViewCameraContent,
        circuit: CircuitData,
        spline: TrackSpline,
        drivers: [GridRivalDriver],
        initialState: GridRivalsRaceState,
        lightingStyle: RaceEnvironmentStyle? = nil
    ) {
        teardown()
        self.spline = spline
        self.latestMultiState = initialState
        self.latestState = nil
        self.hasInitializedCamera = false
        self.simClock = 0
        self.multiCars = [:]
        self.smoothMultiYaws = [:]
        self.smoothMultiLanes = [:]
        self.smoothMultiProgress = [:]
        self.prevMultiSpeeds = [:]

        let style = lightingStyle ?? RaceEnvironmentStyle(weather: circuit.weather)
        self.currentStyle = style
        let iblEntity = addLighting(content: content, spline: spline, style: style)

        let env = TryOn3DTrackBuilder.buildEnvironment(for: circuit, spline: spline, style: style)
        self.startLights = env.startLights
        self.pitCrew = env.pitCrew
        self.spareTyres = env.spareTyres
        self.skyDome = env.skyDome
        self.nightLights = env.nightLights
        if let iblEntity {
            env.root.components.set(ImageBasedLightReceiverComponent(imageBasedLight: iblEntity))
        }
        content.add(env.root)

        for driver in drivers {
            let compound = driver.strategy.stintCompounds.first ?? .medium
            let rig = CarRig(livery: .rival(driver), initialCompound: compound)
            if let iblEntity {
                rig.root.components.set(ImageBasedLightReceiverComponent(imageBasedLight: iblEntity))
            }
            content.add(rig.root)
            multiCars[driver.id] = rig
        }

        let cam = PerspectiveCamera()
        cam.camera.fieldOfViewInDegrees = 54
        cam.camera.far = spline.boundsRadius * 10.0
        content.add(cam)
        self.cameraEntity = cam

        applyMultiplayerFrame(dt: 0.016)

        updateSubscription = content.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            self?.applyMultiplayerFrame(dt: min(0.05, Float(event.deltaTime)))
        }
    }

    func updateMultiplayer(
        state: GridRivalsRaceState,
        cameraMode: RaceCameraMode,
        introOrbit: Bool = false,
        isLandscape: Bool = false,
        lightingStyle: RaceEnvironmentStyle? = nil
    ) {
        self.latestMultiState = state
        self.cameraMode = cameraMode
        self.introOrbit = introOrbit
        self.isLandscape = isLandscape
        if let lightingStyle, lightingStyle != currentStyle {
            applyLightingStyle(lightingStyle)
        }
    }

    // MARK: - Shared Lighting & Live Day / Dusk / Night Switching

    func applyLightingStyle(_ style: RaceEnvironmentStyle) {
        currentStyle = style
        if let skyDome {
            TryOn3DTrackBuilder.applySkyMaterial(to: skyDome, style: style)
        }

        if let sun = sunLight {
            switch style {
            case .day:
                sun.light.intensity = 2800
                sun.light.color = UIColor(white: 0.99, alpha: 1.0)
            case .dusk:
                sun.light.intensity = 1850
                sun.light.color = UIColor(red: 1.0, green: 0.84, blue: 0.68, alpha: 1.0)
            case .night:
                sun.light.intensity = 820
                sun.light.color = UIColor(red: 0.72, green: 0.80, blue: 1.0, alpha: 1.0)
            }
        }
        fillLight?.light.intensity = style == .night ? 680 : 1050
        rimLight?.light.intensity = style == .night ? 520 : 700

        for light in nightLights {
            light.isEnabled = (style == .night || style == .dusk)
            light.light.intensity = style == .night ? 56000 : (style == .dusk ? 26000 : 0)
        }

        if let iblEntity,
           let skyCG = RaceTextureLibrary.skyCGImage(style: style),
           let envRes = try? EnvironmentResource(equirectangular: skyCG, withName: "sky_\(style.rawValue)") {
            iblEntity.components.set(ImageBasedLightComponent(
                source: .single(envRes),
                intensityExponent: style == .night ? -0.35 : 0.45
            ))
        }
    }

    @discardableResult
    private func addLighting(
        content: RealityViewCameraContent,
        spline: TrackSpline,
        style: RaceEnvironmentStyle
    ) -> Entity? {
        let sun = DirectionalLight()
        switch style {
        case .day:
            sun.light.intensity = 2800
            sun.light.color = UIColor(white: 0.99, alpha: 1.0)
        case .dusk:
            sun.light.intensity = 1850
            sun.light.color = UIColor(red: 1.0, green: 0.84, blue: 0.68, alpha: 1.0)
        case .night:
            sun.light.intensity = 820
            sun.light.color = UIColor(red: 0.72, green: 0.80, blue: 1.0, alpha: 1.0)
        }
        sun.shadow = DirectionalLightComponent.Shadow(maximumDistance: 90, depthBias: 2)
        sun.look(at: spline.boundsCenter, from: spline.boundsCenter + SIMD3<Float>(60, 110, 40), relativeTo: nil)
        content.add(sun)
        self.sunLight = sun

        let fill = DirectionalLight()
        fill.light.intensity = style == .night ? 680 : 1050
        fill.light.color = UIColor(red: 0.75, green: 0.82, blue: 1.0, alpha: 1.0)
        fill.look(at: spline.boundsCenter, from: spline.boundsCenter + SIMD3<Float>(-70, 50, -60), relativeTo: nil)
        content.add(fill)
        self.fillLight = fill

        let rim = DirectionalLight()
        rim.light.intensity = style == .night ? 520 : 700
        rim.light.color = UIColor(red: 1.0, green: 0.90, blue: 0.82, alpha: 1.0)
        rim.look(at: spline.boundsCenter, from: spline.boundsCenter + SIMD3<Float>(0, 35, -95), relativeTo: nil)
        content.add(rim)
        self.rimLight = rim

        if let skyCG = RaceTextureLibrary.skyCGImage(style: style),
           let envRes = try? EnvironmentResource(equirectangular: skyCG, withName: "sky_\(style.rawValue)") {
            let ibl = Entity()
            ibl.components.set(ImageBasedLightComponent(
                source: .single(envRes),
                intensityExponent: style == .night ? -0.35 : 0.45
            ))
            content.add(ibl)
            self.iblEntity = ibl
            return ibl
        }
        return nil
    }

    // MARK: - Per-Frame Updates

    private func applyFrame(dt: Float) {
        guard let spline, let state = latestState, let carYou, let carBot, let cameraEntity else { return }
        simClock += dt

        let rawDiff = abs(state.userTrackProgress - state.botTrackProgress)
        let wrappedDiff = min(rawDiff, 1.0 - rawDiff)
        let trackLength = max(80.0, spline.totalLength)
        let minLongArc: Float = 6.6 / trackLength

        let targetUserS = Float(state.userTrackProgress)
        var targetBotS = Float(state.botTrackProgress)

        // Pit-lane single-file queuing when both cars are in the pit lane together
        if state.userPitBlend > 0.30 && state.botPitBlend > 0.30 && Float(wrappedDiff) < minLongArc {
            targetBotS = (targetUserS - minLongArc + 1.0).truncatingRemainder(dividingBy: 1.0)
        }

        if !hasInitializedCamera {
            smoothUserProgress = targetUserS
            smoothBotProgress = targetBotS
        } else {
            let rate = min(1, dt * 18.0)
            smoothUserProgress = lerpProgress(from: smoothUserProgress, to: targetUserS, t: rate)
            smoothBotProgress = lerpProgress(from: smoothBotProgress, to: targetBotS, t: rate)
        }

        // 3D elevation-aware proximity so bridge over/underpass cars don't falsely shift lanes
        let uElev = spline.sample(at: smoothUserProgress).position.y
        let bElev = spline.sample(at: smoothBotProgress).position.y
        let sameLevel = abs(uElev - bElev) < 2.5
        let proximity: Float = sameLevel ? max(0.0, min(1.0, (0.075 - Float(wrappedDiff)) / 0.05)) : 0.0
        let targetUserLane: Float = -1.75 * proximity
        let targetBotLane: Float = 1.75 * proximity

        if !hasInitializedCamera {
            smoothUserLane = targetUserLane
            smoothBotLane = targetBotLane
        } else {
            let laneRate = min(1, dt * 7.5)
            smoothUserLane += (targetUserLane - smoothUserLane) * laneRate
            smoothBotLane += (targetBotLane - smoothBotLane) * laneRate
        }

        let uPose = spline.carPose(at: smoothUserProgress, pitBlend: Float(state.userPitBlend), raceLaneOffset: smoothUserLane)
        let bPose = spline.carPose(at: smoothBotProgress, pitBlend: Float(state.botPitBlend), raceLaneOffset: smoothBotLane)

        let targetUserYaw = atan2(uPose.tangent.x, uPose.tangent.z)
        let targetBotYaw = atan2(bPose.tangent.x, bPose.tangent.z)

        if !hasInitializedCamera {
            smoothUserYaw = targetUserYaw
            smoothBotYaw = targetBotYaw
        } else {
            smoothUserYaw = lerpAngle(from: smoothUserYaw, to: targetUserYaw, t: min(1, dt * 10.0))
            smoothBotYaw = lerpAngle(from: smoothBotYaw, to: targetBotYaw, t: min(1, dt * 10.0))
        }

        let uAccel = Float(state.userSpeedKmh - prevUserSpeed)
        let bAccel = Float(state.botSpeedKmh - prevBotSpeed)
        prevUserSpeed = state.userSpeedKmh
        prevBotSpeed = state.botSpeedKmh
        let uSlope = -asin(max(-0.30, min(0.30, uPose.tangent.y)))
        let bSlope = -asin(max(-0.30, min(0.30, bPose.tangent.y)))
        let uPitch = uSlope + max(-0.03, min(0.03, -uAccel * 0.0015))
        let bPitch = bSlope + max(-0.03, min(0.03, -bAccel * 0.0015))

        carYou.updateTyreCompound(state.userCompound)
        carBot.updateTyreCompound(state.botCompound)
        carYou.setRainLightBlinking(state.isPittingUser || currentStyle == .night, time: simClock)
        carBot.setRainLightBlinking(state.isPittingBot || currentStyle == .night, time: simClock)
        carYou.applyPose(position: uPose.position, yaw: smoothUserYaw, pitch: uPitch, speedKmh: state.isPaused ? 0 : state.userSpeedKmh, dt: dt)
        carBot.applyPose(position: bPose.position, yaw: smoothBotYaw, pitch: bPitch, speedKmh: state.isPaused ? 0 : state.botSpeedKmh, dt: dt)

        // Pit crew animation (6 side crew + front/rear jacks)
        let box = spline.pitBoxPose
        for (idx, member) in pitCrew.enumerated() {
            member.isEnabled = state.isPittingUser
            if state.isUserInPitBox {
                let targetPos: SIMD3<Float>
                if idx >= 6 {
                    // Front & rear jack operators stay centered fore/aft
                    let fore: Float = idx == 6 ? 2.45 : -2.35
                    targetPos = box.position + box.tangent * fore
                } else {
                    let side: Float = idx % 2 == 0 ? -1.42 : 1.42
                    let fore: Float = idx < 2 ? 1.50 : (idx < 4 ? -1.40 : 0.15)
                    targetPos = box.position + box.right * side + box.tangent * fore
                }
                member.position = simd_mix(member.position, targetPos, SIMD3<Float>(repeating: min(1, dt * 8)))
            }
        }

        // Spare tyres slide inward toward wheel corners as pit service progresses
        let serviceFrac = state.isUserInPitBox
            ? max(0.0, min(1.0, Float(1.0 - state.userPitTimerRemaining / 2.6)))
            : 0.0
        let tyreCorners: [(startLat: Float, endLat: Float, fore: Float)] = [
            (-2.8, -1.05,  1.65),
            ( 2.8,  1.05,  1.65),
            (-2.8, -1.05, -1.55),
            ( 2.8,  1.05, -1.55)
        ]
        for (idx, tyre) in spareTyres.enumerated() {
            tyre.isEnabled = state.isPittingUser
            if idx < tyreCorners.count {
                let c = tyreCorners[idx]
                let lat = c.startLat + (c.endLat - c.startLat) * serviceFrac
                let target = box.position + box.right * lat + box.tangent * c.fore + SIMD3<Float>(0, 0.34, 0)
                tyre.position = simd_mix(tyre.position, target, SIMD3<Float>(repeating: min(1, dt * 10)))
            }
        }

        // Dim start lights after lap 1 gets underway
        let showLights = state.currentLap == 1 && state.userTrackProgress < 0.04
        for light in startLights {
            light.isEnabled = showLights
        }

        updateCamera(
            cameraEntity: cameraEntity,
            spline: spline,
            focusPosition: uPose.position,
            focusYaw: smoothUserYaw,
            speedKmh: state.isPaused ? 0 : state.userSpeedKmh,
            dt: dt
        )
    }

    private func applyMultiplayerFrame(dt: Float) {
        guard let spline, let state = latestMultiState, let cameraEntity else { return }
        simClock += dt

        var userPose: (position: SIMD3<Float>, tangent: SIMD3<Float>, speedFactor: Float)?
        var userYaw: Float = 0
        var userSpeed: Int = 0

        // 2D Lateral + Longitudinal Collision Avoidance for Multiplayer (prevents cars merging/clipping)
        let trackLength = max(80.0, spline.totalLength)
        let minLongitudinalArc: Float = 6.6 / trackLength
        let wideLeft: Float = -1.80
        let wideRight: Float = 1.80

        var visualProgressByID: [String: Float] = [:]
        var targetLaneByID: [String: Float] = [:]

        for (rankIdx, car) in state.cars.enumerated() {
            var s = Float(car.trackProgress)
            let isGridLaunch = car.currentLap == 1 && car.trackProgress < 0.035 && state.elapsedTime < 4.0
            let gridSide: Float = (car.driver.startingGridPosition % 2 == 1) ? wideLeft : wideRight
            var lane: Float = isGridLaunch ? gridSide : 0.0

            if isGridLaunch {
                let gridBackMeters = Float(max(0, car.driver.startingGridPosition - 1)) * 6.4
                let gridBlend = max(0.0, min(1.0, Float(1.0 - state.elapsedTime / 3.5)))
                s = (s - (gridBackMeters / trackLength) * gridBlend + 1.0).truncatingRemainder(dividingBy: 1.0)
            } else {
                for prevIdx in 0..<rankIdx {
                    let ahead = state.cars[prevIdx]
                    guard let aheadS = visualProgressByID[ahead.id] else { continue }
                    let sameZone = abs(car.pitBlend - ahead.pitBlend) < 0.35
                    guard sameZone else { continue }

                    var diff = aheadS - s
                    if diff < -0.5 { diff += 1.0 }
                    if diff > 0.5 { diff -= 1.0 }

                    if abs(diff) < minLongitudinalArc * 1.45 {
                        if car.pitBlend > 0.30 {
                            if abs(diff) < minLongitudinalArc {
                                s = (aheadS - minLongitudinalArc + 1.0).truncatingRemainder(dividingBy: 1.0)
                            }
                        } else {
                            let aheadLane = targetLaneByID[ahead.id] ?? 0.0
                            let desiredSide: Float = aheadLane <= 0 ? wideRight : wideLeft
                            if abs(lane) < 0.2 {
                                lane = desiredSide
                            } else if abs(lane - aheadLane) < 2.2 && abs(diff) < minLongitudinalArc {
                                s = (aheadS - minLongitudinalArc + 1.0).truncatingRemainder(dividingBy: 1.0)
                            }
                        }
                    }
                }
            }

            visualProgressByID[car.id] = s
            targetLaneByID[car.id] = lane
        }

        for car in state.cars {
            guard let rig = multiCars[car.id] else { continue }

            let targetLane = targetLaneByID[car.id] ?? 0.0
            let prevLane = smoothMultiLanes[car.id] ?? targetLane
            let smoothLane = hasInitializedCamera ? (prevLane + (targetLane - prevLane) * min(1, dt * 6.5)) : targetLane
            smoothMultiLanes[car.id] = smoothLane

            let targetS = visualProgressByID[car.id] ?? Float(car.trackProgress)
            let prevS = smoothMultiProgress[car.id] ?? targetS
            let smoothS = hasInitializedCamera ? lerpProgress(from: prevS, to: targetS, t: min(1, dt * 18.0)) : targetS
            smoothMultiProgress[car.id] = smoothS

            let pose = spline.carPose(at: smoothS, pitBlend: Float(car.pitBlend), raceLaneOffset: smoothLane)
            let targetYaw = atan2(pose.tangent.x, pose.tangent.z)
            let prevYaw = smoothMultiYaws[car.id] ?? targetYaw
            let nextYaw = hasInitializedCamera ? lerpAngle(from: prevYaw, to: targetYaw, t: min(1, dt * 10.0)) : targetYaw
            smoothMultiYaws[car.id] = nextYaw

            let prevSpd = prevMultiSpeeds[car.id] ?? car.speedKmh
            let accel = Float(car.speedKmh - prevSpd)
            prevMultiSpeeds[car.id] = car.speedKmh
            let slopePitch = -asin(max(-0.30, min(0.30, pose.tangent.y)))
            let pitch = slopePitch + max(-0.03, min(0.03, -accel * 0.0015))

            rig.updateTyreCompound(car.compound)
            rig.setRainLightBlinking(car.isInPit || currentStyle == .night, time: simClock)
            rig.applyPose(position: pose.position, yaw: nextYaw, pitch: pitch, speedKmh: state.isPaused ? 0 : car.speedKmh, dt: dt)

            if car.driver.isUser {
                userPose = pose
                userYaw = nextYaw
                userSpeed = car.speedKmh
            }
        }

        let userInPit = state.userCar?.isInPit ?? false
        let userInBox = state.userCar?.isInPitBox ?? false
        let box = spline.pitBoxPose
        for (idx, member) in pitCrew.enumerated() {
            member.isEnabled = userInPit
            if userInBox {
                let targetPos: SIMD3<Float>
                if idx >= 6 {
                    let fore: Float = idx == 6 ? 2.45 : -2.35
                    targetPos = box.position + box.tangent * fore
                } else {
                    let side: Float = idx % 2 == 0 ? -1.42 : 1.42
                    let fore: Float = idx < 2 ? 1.50 : (idx < 4 ? -1.40 : 0.15)
                    targetPos = box.position + box.right * side + box.tangent * fore
                }
                member.position = simd_mix(member.position, targetPos, SIMD3<Float>(repeating: min(1, dt * 8)))
            }
        }
        for tyre in spareTyres {
            tyre.isEnabled = userInPit
        }

        let userProgress = state.userCar?.trackProgress ?? 0
        let showLights = state.currentLap == 1 && userProgress < 0.04
        for light in startLights {
            light.isEnabled = showLights
        }

        let focusPose = userPose ?? spline.carPose(at: 0, pitBlend: 0, raceLaneOffset: 0)
        updateCamera(
            cameraEntity: cameraEntity,
            spline: spline,
            focusPosition: focusPose.position,
            focusYaw: userYaw,
            speedKmh: state.isPaused ? 0 : userSpeed,
            dt: dt
        )
    }

    private func updateCamera(
        cameraEntity: PerspectiveCamera,
        spline: TrackSpline,
        focusPosition: SIMD3<Float>,
        focusYaw: Float,
        speedKmh: Int,
        dt: Float
    ) {
        let desiredCam: (pos: SIMD3<Float>, lookAt: SIMD3<Float>, fov: Float) = {
            if introOrbit {
                let angle = simClock * 0.25 + 0.65
                let radius: Float = isLandscape ? 8.2 : 9.0
                let orbitPos = focusPosition + SIMD3<Float>(sin(angle) * radius, isLandscape ? 2.7 : 3.0, cos(angle) * radius)
                return (orbitPos, focusPosition + SIMD3<Float>(0, 0.55, 0), isLandscape ? 48 : 54)
            }

            switch cameraMode {
            case .chase:
                let forward = SIMD3<Float>(sin(focusYaw), 0, cos(focusYaw))
                let speedNorm = max(0, min(1, Float(speedKmh) / 330.0))
                let dynamicFov: Float = isLandscape
                    ? (48.0 + speedNorm * 10.0)
                    : (54.0 + speedNorm * 12.0)
                let shakeAmp: Float = speedKmh > 220 ? 0.032 * ((Float(speedKmh) - 220.0) / 120.0) : 0
                let shake = SIMD3<Float>(
                    sin(simClock * 37.0) * shakeAmp,
                    cos(simClock * 43.0) * shakeAmp * 0.6,
                    0
                )
                let camPos = focusPosition - forward * 10.5 + SIMD3<Float>(0, 4.4, 0) + shake
                let lookTarget = focusPosition + forward * 9.5 + SIMD3<Float>(0, 0.8, 0)
                return (camPos, lookTarget, dynamicFov)

            case .onboard:
                let forward = SIMD3<Float>(sin(focusYaw), 0, cos(focusYaw))
                let camPos = focusPosition + SIMD3<Float>(0, 1.25, 0) + forward * 0.2
                let lookTarget = focusPosition + forward * 25.0 + SIMD3<Float>(0, 0.7, 0)
                return (camPos, lookTarget, isLandscape ? 56 : 62)

            case .trackside:
                let nearestCam = spline.tracksideCameras.min {
                    simd_distance($0, focusPosition) < simd_distance($1, focusPosition)
                } ?? (focusPosition + SIMD3<Float>(12, 10, 12))
                return (nearestCam, focusPosition + SIMD3<Float>(0, 0.6, 0), isLandscape ? 46 : 52)

            case .top:
                let height = spline.boundsRadius * (isLandscape ? 1.65 : 2.05)
                let camPos = spline.boundsCenter + SIMD3<Float>(0, height, spline.boundsRadius * 0.25)
                return (camPos, spline.boundsCenter, isLandscape ? 50 : 54)
            }
        }()

        if !hasInitializedCamera {
            smoothCameraPos = desiredCam.pos
            smoothLookTarget = desiredCam.lookAt
            hasInitializedCamera = true
        } else {
            let posRate: Float = (introOrbit || cameraMode == .onboard) ? 14.0 : (cameraMode == .trackside ? 5.0 : 8.5)
            let lookRate: Float = (introOrbit || cameraMode == .onboard) ? 16.0 : (cameraMode == .trackside ? 9.0 : 11.0)
            smoothCameraPos = simd_mix(smoothCameraPos, desiredCam.pos, SIMD3<Float>(repeating: min(1, dt * posRate)))
            smoothLookTarget = simd_mix(smoothLookTarget, desiredCam.lookAt, SIMD3<Float>(repeating: min(1, dt * lookRate)))
        }

        cameraEntity.camera.fieldOfViewInDegrees = desiredCam.fov
        cameraEntity.look(at: smoothLookTarget, from: smoothCameraPos, relativeTo: nil)
    }

    private func lerpProgress(from a: Float, to b: Float, t: Float) -> Float {
        var diff = b - a
        if diff < -0.5 { diff += 1.0 }
        if diff > 0.5 { diff -= 1.0 }
        return (a + diff * t + 1.0).truncatingRemainder(dividingBy: 1.0)
    }

    private func lerpAngle(from a: Float, to b: Float, t: Float) -> Float {
        var diff = (b - a).truncatingRemainder(dividingBy: .pi * 2)
        if diff > .pi { diff -= .pi * 2 }
        if diff < -.pi { diff += .pi * 2 }
        return a + diff * t
    }
}
