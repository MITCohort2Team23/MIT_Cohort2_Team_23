<<<<<<< HEAD
//
//  TryOn3DCarBuilder.swift
//  f1
//
//  Sculpted procedural 3D Formula car builder and RealityKit scene/camera controller.
//

import Foundation
import ImageIO
import os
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
    private static var templates: [String: Entity] = [:]
    private static var attemptedTemplates: Set<String> = []
    let root = Entity()
    private let chassisTiltNode = Entity()
    private let frontWingNode = Entity()
    private let contactShadow = Entity()
    private var wheelSpinNodes: [Entity] = []
    private var frontSteerNodes: [Entity] = []
    private var smoothSteerAngle: Float = 0
    private var sidewallRings: [ModelEntity] = []
    private var rainLightEntity: ModelEntity?
    private var rainGlow: ModelEntity?
    private var currentCompound: TyreCompound?
    private var wheelSpinAngles = [Float](repeating: 0, count: 4)
    var motion = RaceMotion()
    private var suspensionPitch: Float = 0
    private var lastRootPose: (position: SIMD3<Float>, yaw: Float)?
    private var lastChassisTilt: (pitch: Float, roll: Float)?
    private var lastShadowPitch: Float?

    @MainActor
    private struct WheelGeometry {
        let rubber: MeshResource
        let cover: MeshResource
        let ring: MeshResource

        init(width: Float, radius: Float) {
            rubber = .generateCylinder(height: width, radius: radius)
            cover = .generateCylinder(height: width + 0.02, radius: radius * 0.55)
            ring = .generateCylinder(height: width + 0.014, radius: radius * 0.72)
        }
    }

    private static let frontWheel = WheelGeometry(width: 0.35, radius: 0.34)
    private static let rearWheel = WheelGeometry(width: 0.45, radius: 0.36)
    private static let contactShadowMesh = MeshResource.generatePlane(width: 2.26, depth: 5.12, cornerRadius: 0.58)
    private static let importedRainLightMesh = MeshResource.generateBox(width: 0.15, height: 0.12, depth: 0.06)
    private static let proceduralRainLightMesh = MeshResource.generateBox(width: 0.10, height: 0.13, depth: 0.06)
    private static let wheelLocations: [SIMD3<Float>] = [
        SIMD3(-0.96, 0.34, 1.72), SIMD3(0.96, 0.34, 1.72),
        SIMD3(-0.98, 0.36, -1.62), SIMD3(0.98, 0.36, -1.62)
    ]

    private struct Wishbone {
        let center: SIMD3<Float>
        let halfSize: SIMD3<Float>
        let orientation: simd_quatf
    }

    private static let wishbones = wheelLocations.flatMap { wheel -> [Wishbone] in
        [(0.06 as Float, 0.12 as Float), (-0.06 as Float, -0.12 as Float)].map { y, z in
            Wishbone(
                center: SIMD3(wheel.x * 0.50, wheel.y + y, wheel.z + z),
                halfSize: SIMD3(abs(wheel.x) * 0.425, 0.016, 0.0325),
                orientation: simd_quatf(angle: (wheel.x > 0 ? -1 : 1) * z * 0.85, axis: SIMD3(0, 1, 0))
            )
        }
    }

    // Every arm has the same material and chassis-relative transform. Combine
    // their hard-edged boxes while leaving each animated wheel independent.
    private static let suspensionMesh: MeshResource? = {
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []
        let faces: [(normal: SIMD3<Float>, u: SIMD3<Float>, v: SIMD3<Float>)] = [
            (SIMD3(1, 0, 0), SIMD3(0, 1, 0), SIMD3(0, 0, 1)),
            (SIMD3(-1, 0, 0), SIMD3(0, 0, 1), SIMD3(0, 1, 0)),
            (SIMD3(0, 1, 0), SIMD3(0, 0, 1), SIMD3(1, 0, 0)),
            (SIMD3(0, -1, 0), SIMD3(1, 0, 0), SIMD3(0, 0, 1)),
            (SIMD3(0, 0, 1), SIMD3(1, 0, 0), SIMD3(0, 1, 0)),
            (SIMD3(0, 0, -1), SIMD3(0, 1, 0), SIMD3(1, 0, 0))
        ]
        for arm in wishbones {
            for face in faces {
                let center = face.normal * arm.halfSize
                let u = face.u * arm.halfSize
                let v = face.v * arm.halfSize
                let first = UInt32(positions.count)
                for corner in [center - u - v, center + u - v, center + u + v, center - u + v] {
                    positions.append(arm.center + arm.orientation.act(corner))
                    normals.append(arm.orientation.act(face.normal))
                }
                indices.append(contentsOf: [first, first + 1, first + 2, first, first + 2, first + 3])
            }
        }
        var mesh = MeshDescriptor(name: "Formula suspension")
        mesh.positions = MeshBuffer(positions)
        mesh.normals = MeshBuffer(normals)
        mesh.primitives = .triangles(indices)
        return try? MeshResource.generate(from: [mesh])
    }()

    var onboardView: (pos: SIMD3<Float>, lookAt: SIMD3<Float>) {
        (chassisTiltNode.convert(position: RaceMotion.cockpit, to: nil),
         chassisTiltNode.convert(position: RaceMotion.sightLine, to: nil))
    }
    private var lockedWheel: Int?
    private var lockupTime: Float = 0

    init(livery: CarLivery, initialCompound: TyreCompound, detail: String = "FormulaHero") {
        root.addChild(chassisTiltNode)
        chassisTiltNode.addChild(frontWingNode)
        if !installImportedBody(livery: livery, detail: detail) {
            buildChassis(livery: livery)
        }
        if let light = rainLightEntity,
           let halo = RaceTextureLibrary.glow(color: .red, width: 0.44, height: 0.36) {
            halo.position.z = -0.04
            halo.isEnabled = false
            light.addChild(halo)
            rainGlow = halo
        }
        buildContactShadow()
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

    static func preload(multiplayer: Bool) async {
        for detail in multiplayer ? ["FormulaHero", "FormulaRace"] : ["FormulaHero"] {
            guard !Task.isCancelled, !attemptedTemplates.contains(detail) else { continue }
            if let url = raceAssetURL(detail, fileExtension: "usdz") {
                do {
                    let template = try await Entity(contentsOf: url)
                    guard !Task.isCancelled else { return }
                    if template.findEntity(named: "FrontWing") != nil {
                        templates[detail] = template
                        #if DEBUG
                        print("TryOn: loaded \(detail).usdz")
                        #endif
                    } else {
                        #if DEBUG
                        print("TryOn: \(detail).usdz has no FrontWing; using procedural chassis")
                        #endif
                    }
                } catch {
                    guard !Task.isCancelled else { return }
                    #if DEBUG
                    print("TryOn: could not load \(detail).usdz: \(error)")
                    #endif
                }
            } else {
                #if DEBUG
                print("TryOn: \(detail).usdz is missing from the app bundle")
                #endif
            }
            attemptedTemplates.insert(detail)
        }
    }

    private func installImportedBody(livery: CarLivery, detail: String) -> Bool {
        guard let body = Self.templates[detail]?.clone(recursive: true),
              let wing = body.findEntity(named: "FrontWing") else { return false }
        let paints: [String: PhysicallyBasedMaterial] = [
            "Primary": RaceTextureLibrary.paint(color: livery.primary),
            "Accent": RaceTextureLibrary.paint(color: livery.accent),
            "Helmet": RaceTextureLibrary.paint(color: livery.helmet)
        ]
        func applyLivery(_ entity: Entity) {
            if let paint = paints[entity.name], var model = entity.components[ModelComponent.self] {
                model.materials = [paint]
                entity.components.set(model)
            }
            for child in entity.children { applyLivery(child) }
        }
        applyLivery(body)
        // The USDZ wing geometry is in the same local car space as the body.
        wing.removeFromParent()
        frontWingNode.addChild(wing)
        chassisTiltNode.addChild(body)

        let light = ModelEntity(
            mesh: Self.importedRainLightMesh,
            materials: [UnlitMaterial(color: .red)]
        )
        light.position = SIMD3<Float>(0, 0.30, -2.20)
        chassisTiltNode.addChild(light)
        rainLightEntity = light
        return true
    }

    private func buildContactShadow() {
        var material = UnlitMaterial(color: .black)
        if let texture = RaceTextureLibrary.vehicleShadow() {
            material.blending = .transparent(opacity: .init(texture: RaceTextureLibrary.opacityMap(texture, repeatUV: false)))
        } else {
            material.blending = .transparent(opacity: .init(scale: 0.38))
        }
        let plane = ModelEntity(
            mesh: Self.contactShadowMesh,
            materials: [material]
        )
        plane.components.set(DynamicLightShadowComponent(castsShadow: false))
        plane.position.y = 0.044
        contactShadow.addChild(plane)
        root.addChild(contactShadow)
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
            mesh: Self.proceduralRainLightMesh,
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

        let alignAxle = simd_quatf(angle: .pi * 0.5, axis: SIMD3<Float>(0, 0, 1))
        let spokeMat = RaceTextureLibrary.pbr(
            color: UIColor(white: 0.78, alpha: 1.0),
            roughness: 0.28,
            metallic: 0.85
        )
        let treadRibMat = RaceTextureLibrary.pbr(
            color: UIColor(white: 0.14, alpha: 1.0),
            roughness: 0.72
        )

        for (index, position) in Self.wheelLocations.enumerated() {
            let geometry = index < 2 ? Self.frontWheel : Self.rearWheel
            let wheelWidth = index < 2 ? Float(0.35) : Float(0.45)
            let wheelRadius = index < 2 ? Float(0.34) : Float(0.36)
            let spinNode = Entity()
            if index < 2 {
                let steerNode = Entity()
                steerNode.position = position
                spinNode.position = .zero
                steerNode.addChild(spinNode)
                chassisTiltNode.addChild(steerNode)
                frontSteerNodes.append(steerNode)
            } else {
                spinNode.position = position
                chassisTiltNode.addChild(spinNode)
            }

            let tire = ModelEntity(
                mesh: geometry.rubber,
                materials: [rubberMat]
            )
            tire.orientation = alignAxle
            spinNode.addChild(tire)

            // Aero wheel cover
            let cover = ModelEntity(
                mesh: geometry.cover,
                materials: [wheelCoverMat]
            )
            cover.orientation = alignAxle
            spinNode.addChild(cover)

            // Compound sidewall ring
            let compoundRing = ModelEntity(
                mesh: geometry.ring,
                materials: [UnlitMaterial(color: .white)]
            )
            compoundRing.orientation = alignAxle
            spinNode.addChild(compoundRing)

            // Metallic rim spokes so wheel rotation is clearly visible
            let spokeMesh = MeshResource.generateBox(width: wheelWidth + 0.014, height: wheelRadius * 1.15, depth: 0.032)
            for s in 0..<3 {
                let spoke = ModelEntity(mesh: spokeMesh, materials: [spokeMat])
                spoke.orientation = simd_quatf(angle: Float(s) * (.pi / 3), axis: SIMD3<Float>(1, 0, 0))
                spinNode.addChild(spoke)
            }

            // Subtle tyre tread marker ribs so rolling is visible from rear Chase view
            let ribMesh = MeshResource.generateBox(width: wheelWidth * 0.92, height: 0.012, depth: 0.045)
            for r in 0..<2 {
                let rib = ModelEntity(mesh: ribMesh, materials: [treadRibMat])
                let angle = Float(r) * .pi
                let offsetR = wheelRadius + 0.002
                rib.position = SIMD3<Float>(0, cos(angle) * offsetR, sin(angle) * offsetR)
                rib.orientation = simd_quatf(angle: angle, axis: SIMD3<Float>(1, 0, 0))
                spinNode.addChild(rib)
            }

            wheelSpinNodes.append(spinNode)
            sidewallRings.append(compoundRing)
        }

        if let suspension = Self.suspensionMesh {
            chassisTiltNode.addChild(ModelEntity(mesh: suspension, materials: [wishboneMat]))
        } else {
            for wishbone in Self.wishbones {
                let arm = ModelEntity(
                    mesh: .generateBox(
                        width: wishbone.halfSize.x * 2,
                        height: wishbone.halfSize.y * 2,
                        depth: wishbone.halfSize.z * 2
                    ),
                    materials: [wishboneMat]
                )
                arm.position = wishbone.center
                arm.orientation = wishbone.orientation
                chassisTiltNode.addChild(arm)
            }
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

    func setRainLightBlinking(_ on: Bool, time: Float, night: Bool) {
        if let rainGlow, rainGlow.isEnabled != night { rainGlow.isEnabled = night }
        guard let rainLightEntity else { return }
        let enabled = !on || sin(time * 16) > 0
        if rainLightEntity.isEnabled != enabled { rainLightEntity.isEnabled = enabled }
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

    func frontTyreContact(for wheel: Int) -> SIMD3<Float> {
        wheelSpinNodes[wheel].position(relativeTo: nil) - SIMD3<Float>(0, 0.30, 0)
    }

    func startLockup(wheel: Int) {
        lockedWheel = wheel
        lockupTime = 0.18
    }

    func applyPose(position: SIMD3<Float>, yaw: Float, pitch: Float, surfacePitch: Float = 0,
                   roll: Float = 0, speedKmh: Int, dt: Float) {
        var yawDelta: Float = 0
        if let prevYaw = lastRootPose?.yaw, dt > 0.0001 {
            yawDelta = yaw - prevYaw
            while yawDelta > .pi { yawDelta -= .pi * 2 }
            while yawDelta < -.pi { yawDelta += .pi * 2 }
        }
        let yawRate = yawDelta / max(dt, 0.008)
        let targetSteer: Float = speedKmh > 5 ? max(-0.42, min(0.42, yawRate * 0.45)) : 0
        smoothSteerAngle += (targetSteer - smoothSteerAngle) * min(1, 1 - exp(-dt * 14))
        let steerQuat = simd_quatf(angle: smoothSteerAngle, axis: SIMD3<Float>(0, 1, 0))
        for steerNode in frontSteerNodes {
            steerNode.orientation = steerQuat
        }

        let positionChanged = lastRootPose?.position != position
        let headingChanged = lastRootPose?.yaw != yaw
        if positionChanged || headingChanged {
            var transform = root.transform
            if positionChanged { transform.translation = position }
            if headingChanged { transform.rotation = simd_quatf(angle: yaw, axis: SIMD3<Float>(0, 1, 0)) }
            root.transform = transform
            lastRootPose = (position, yaw)
        }
        // A velocity change is sampled once per store tick. Filter it instead of
        // jolting the whole rig for one render frame, especially in the cockpit.
        suspensionPitch += (pitch - surfacePitch - suspensionPitch) * (1 - exp(-dt * 8))
        let chassisPitch = surfacePitch + suspensionPitch
        if lastChassisTilt?.pitch != chassisPitch || lastChassisTilt?.roll != roll {
            let pitchRotation = simd_quatf(angle: chassisPitch, axis: SIMD3<Float>(1, 0, 0))
            chassisTiltNode.orientation = roll == 0 ? pitchRotation
                : pitchRotation * simd_quatf(angle: roll, axis: SIMD3<Float>(0, 0, 1))
            lastChassisTilt = (chassisPitch, roll)
        }
        if lastShadowPitch != surfacePitch {
            contactShadow.orientation = simd_quatf(angle: surfacePitch, axis: SIMD3<Float>(1, 0, 0))
            lastShadowPitch = surfacePitch
        }
        guard speedKmh > 0 else { return }
        lockupTime = max(0, lockupTime - dt)
        for (index, wheel) in wheelSpinNodes.enumerated() {
            let wheelRadius: Float = index < 2 ? 0.34 : 0.36
            let angularSpeed = Float(speedKmh) / (3.6 * wheelRadius)
            let grip: Float = lockedWheel == index && lockupTime > 0 ? 0.14 : 1
            wheelSpinAngles[index] = (wheelSpinAngles[index] + angularSpeed * grip * dt)
                .truncatingRemainder(dividingBy: .pi * 2)
            wheel.orientation = simd_quatf(angle: wheelSpinAngles[index], axis: SIMD3<Float>(1, 0, 0))
        }
    }
}

func raceAssetURL(_ name: String, fileExtension: String) -> URL? {
    Bundle.main.url(forResource: name, withExtension: fileExtension, subdirectory: "TryOnRace")
        ?? Bundle.main.url(forResource: name, withExtension: fileExtension, subdirectory: "Resources/TryOnRace")
        ?? Bundle.main.url(forResource: name, withExtension: fileExtension)
}

// MARK: - RealityKit Scene & Camera Controller

@MainActor
final class RaceSceneController {
    private static var environments: [String: EnvironmentResource] = [:]
    private struct LockupSample {
        let time: Double
        let speed: Int
        var lastBurst: Double
    }
    private var lockupSamples: [String: LockupSample] = [:]
    private var smokeEmitters: [Entity] = []
    private var nextSmokeTime: Float = 0
    private var nextEmitter = 0
    private var effectsPaused = false
    #if DEBUG
    private var frameSeconds: Double = 0
    private var frameCount = 0
    private var longFrames = 0
    private var worstFrame: Double = 0

    // Use the raw scene-event interval, before animation clamping. This measures
    // update cadence, not GPU presentation time. No per-frame UI publication.
    private func recordFrame(_ interval: Double) {
        guard interval > 0, !renderedPause else { return }
        frameSeconds += interval
        frameCount += 1
        if interval > 0.0335 { longFrames += 1 }
        worstFrame = max(worstFrame, interval)
        if frameSeconds >= 5 {
            let hz = Int((Double(frameCount) / frameSeconds).rounded())
            print("TryOn: \(currentStyle.rawValue) \(cameraMode.rawValue) \(hz) Hz, \(longFrames) updates over 33.5 ms, worst \(Int(worstFrame * 1000)) ms")
            frameSeconds = 0
            frameCount = 0
            longFrames = 0
            worstFrame = 0
        }
    }
    #endif
    private var lastRaceTime: Double?
    private var heldTracksideCamera: SIMD3<Float>?
    private var lastCameraMode: RaceCameraMode?
    private var submittedCamera: (eye: SIMD3<Float>, target: SIMD3<Float>)?
    private static let frameTrace = OSSignposter(subsystem: "APEXGP", category: "TryOnRendering")

    private var renderedPause = false
    private var lastPitVisible: Bool?
    private var lastStartVisible: Bool?
    private func updateVisibility(pitting: Bool, starting: Bool) {
        if lastPitVisible != pitting {
            for member in pitCrew { member.isEnabled = pitting }
            for tyre in spareTyres { tyre.isEnabled = pitting }
            lastPitVisible = pitting
        }
        if lastStartVisible != starting {
            for light in startLights { light.isEnabled = starting }
            lastStartVisible = starting
        }
    }
    private var lastOrbit = false
    private var orbit = RaceCameraOrbit()

    func orbitCamera(horizontal: Float, vertical: Float) {
        guard cameraMode.isChaseStyle else { return }
        orbit.drag(horizontal: horizontal, vertical: vertical)
        renderedPause = false
    }

    func zoomCamera(by factor: Float) {
        guard cameraMode.isChaseStyle else { return }
        orbit.zoom(by: factor)
        renderedPause = false
    }

    func resetChaseCamera() {
        orbit = RaceCameraOrbit()
        renderedPause = false
    }

    private var lastLandscape = false

    private func skipFrozenFrame(_ paused: Bool) -> Bool {
        let skip = paused && renderedPause && hasInitializedCamera && lastCameraMode == cameraMode
            && lastOrbit == introOrbit && lastLandscape == isLandscape
        renderedPause = paused
        return skip
    }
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
    private var environmentTask: Task<Void, Never>?
    private var skyDome: ModelEntity?
    private weak var asphaltEntity: ModelEntity?
    private var rainEmitter: Entity?
    private var solarHalo: ModelEntity?
    private static let haloMesh = MeshResource.generatePlane(width: 1, height: 1)
    private var nightLights: TryOn3DTrackBuilder.FloodlightRig?
    private var requestedStyle: RaceEnvironmentStyle?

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
    private var prevMultiSpeeds: [String: Int] = [:]
    private var latestMultiState: GridRivalsRaceState?

    func teardown() {
        resetChaseCamera()
        updateSubscription?.cancel()
        updateSubscription = nil
        environmentTask?.cancel()
        environmentTask = nil
        iblEntity = nil
        requestedStyle = nil
        nightLights = nil
        solarHalo = nil
        skyDome = nil
        asphaltEntity = nil
        rainEmitter?.removeFromParent()
        rainEmitter = nil
        cameraEntity = nil
        carYou = nil
        carBot = nil
        multiCars.removeAll()
        lastGridTick = nil
        pitCrew.removeAll()
        spareTyres.removeAll()
        startLights.removeAll()
        lastPitVisible = nil
        lastStartVisible = nil
        sunLight = nil
        fillLight = nil
        rimLight = nil
        latestState = nil
        latestMultiState = nil
        renderedPause = false
        for emitter in smokeEmitters { emitter.removeFromParent() }
        smokeEmitters.removeAll()
        lockupSamples.removeAll()
        nextSmokeTime = 0
        nextEmitter = 0
        effectsPaused = false
        lastRaceTime = nil
        #if DEBUG
        frameSeconds = 0
        frameCount = 0
        longFrames = 0
        worstFrame = 0
        #endif
        heldTracksideCamera = nil
        lastCameraMode = nil
        submittedCamera = nil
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
        self.asphaltEntity = env.root.findEntity(named: "RacingAsphalt") as? ModelEntity
        addRainEmitter(to: env.root, style: style)
        configureSolarHalo(style: style, boundsRadius: spline.boundsRadius)
        self.nightLights = env.nightLights
        if let iblEntity {
            env.root.components.set(ImageBasedLightReceiverComponent(imageBasedLight: iblEntity))
        }
        content.add(env.root)
        addSmokeEmitters(to: env.root)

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
        cam.camera.fieldOfViewOrientation = .vertical
        cam.camera.fieldOfViewInDegrees = 54
        cam.camera.far = spline.boundsRadius * 10.0
        content.add(cam)
        self.cameraEntity = cam

        applyFrame(dt: 0.016)

        updateSubscription = content.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            #if DEBUG
            self?.recordFrame(event.deltaTime)
            #endif
            self?.renderFrame(event.deltaTime, multiplayer: false)
        }
    }

    func update(
        state: RaceState,
        cameraMode: RaceCameraMode,
        introOrbit: Bool = false,
        isLandscape: Bool = false,
        lightingStyle: RaceEnvironmentStyle? = nil
    ) {
        if state.isPaused, latestState != state { renderedPause = false }
        self.latestState = state
        self.cameraMode = cameraMode
        self.introOrbit = introOrbit
        self.isLandscape = isLandscape
        if let lightingStyle, lightingStyle != (requestedStyle ?? currentStyle) {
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
        self.prevMultiSpeeds = [:]

        let style = lightingStyle ?? RaceEnvironmentStyle(weather: circuit.weather)
        self.currentStyle = style
        let iblEntity = addLighting(content: content, spline: spline, style: style)

        let env = TryOn3DTrackBuilder.buildEnvironment(for: circuit, spline: spline, style: style)
        self.startLights = env.startLights
        self.pitCrew = env.pitCrew
        self.spareTyres = env.spareTyres
        self.skyDome = env.skyDome
        self.asphaltEntity = env.root.findEntity(named: "RacingAsphalt") as? ModelEntity
        addRainEmitter(to: env.root, style: style)
        configureSolarHalo(style: style, boundsRadius: spline.boundsRadius)
        self.nightLights = env.nightLights
        if let iblEntity {
            env.root.components.set(ImageBasedLightReceiverComponent(imageBasedLight: iblEntity))
        }
        content.add(env.root)
        addSmokeEmitters(to: env.root)

        for driver in drivers {
            let compound = driver.strategy.stintCompounds.first ?? .medium
            let rig = CarRig(livery: .rival(driver), initialCompound: compound,
                             detail: driver.isUser ? "FormulaHero" : "FormulaRace")
            if let iblEntity {
                rig.root.components.set(ImageBasedLightReceiverComponent(imageBasedLight: iblEntity))
            }
            content.add(rig.root)
            multiCars[driver.id] = rig
        }

        let cam = PerspectiveCamera()
        cam.camera.fieldOfViewOrientation = .vertical
        cam.camera.fieldOfViewInDegrees = 54
        cam.camera.far = spline.boundsRadius * 10.0
        content.add(cam)
        self.cameraEntity = cam

        applyMultiplayerFrame(dt: 0.016)

        updateSubscription = content.subscribe(to: SceneEvents.Update.self) { [weak self] event in
            #if DEBUG
            self?.recordFrame(event.deltaTime)
            #endif
            self?.renderFrame(event.deltaTime, multiplayer: true)
        }
    }

    func updateMultiplayer(
        state: GridRivalsRaceState,
        cameraMode: RaceCameraMode,
        introOrbit: Bool = false,
        isLandscape: Bool = false,
        lightingStyle: RaceEnvironmentStyle? = nil
    ) {
        if state.isPaused, latestMultiState != state { renderedPause = false }
        // Strategy changes can replace positions without advancing the race clock.
        if let old = latestMultiState, old.elapsedTime == state.elapsedTime, old.cars != state.cars {
            lastGridTick = nil
        }
        self.latestMultiState = state
        self.cameraMode = cameraMode
        self.introOrbit = introOrbit
        self.isLandscape = isLandscape
        if let lightingStyle, lightingStyle != (requestedStyle ?? currentStyle) {
            applyLightingStyle(lightingStyle)
        }
    }

    // MARK: - Shared Lighting & Live Day / Dusk / Night Switching

    private static var pendingEnvironments: [String: Task<EnvironmentResource?, Never>] = [:]

    private static func environment(for style: RaceEnvironmentStyle) async -> EnvironmentResource? {
        if let cached = environments[style.rawValue] { return cached }
        if let pending = pendingEnvironments[style.rawValue] { return await pending.value }
        // This job retains no scene. Returning to a preset joins its in-flight load.
        let job = Task { @MainActor in await Self.loadEnvironment(for: style) }
        pendingEnvironments[style.rawValue] = job
        defer { pendingEnvironments[style.rawValue] = nil }
        return await job.value
    }

    private static func loadEnvironment(for style: RaceEnvironmentStyle) async -> EnvironmentResource? {
        if let cached = Self.environments[style.rawValue] { return cached }
        let name = style.skyName
        if let resource = try? await EnvironmentResource(named: name, in: .main) {
            Self.environments[style.rawValue] = resource
            #if DEBUG
            print("TryOn: loaded \(name).skybox")
            #endif
            return resource
        }
        // Some synchronized folders copy the input rather than compiling a skybox.
        let input = raceAssetURL(name, fileExtension: "hdr")
            ?? Bundle.main.url(forResource: name, withExtension: "hdr", subdirectory: "\(name).skybox")
            ?? Bundle.main.url(forResource: name, withExtension: "hdr", subdirectory: "Resources/TryOnRace/\(name).skybox")
            ?? Bundle.main.url(forResource: name, withExtension: "hdr", subdirectory: "TryOnRace/\(name).skybox")
        let photo: CGImage? = input.flatMap {
                CGImageSourceCreateWithURL($0 as CFURL, nil)
            }.flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }
        if let photo, let resource = try? await EnvironmentResource(equirectangular: photo, withName: name) {
            guard !Task.isCancelled else { return nil }
            Self.environments[style.rawValue] = resource
            #if DEBUG
            print("TryOn: loaded \(name).hdr")
            #endif
            return resource
        }
        guard !Task.isCancelled, let sky = RaceTextureLibrary.skyCGImage(style: style),
              let resource = try? await EnvironmentResource(equirectangular: sky, withName: "sky_\(style.rawValue)"),
              !Task.isCancelled else {
            return nil
        }
        Self.environments[style.rawValue] = resource
        #if DEBUG
        print("TryOn: using procedural lighting for \(style.rawValue)")
        #endif
        return resource
    }

    static func prepareLighting(_ style: RaceEnvironmentStyle) async {
        await RaceTextureLibrary.prepareSky(style)
        guard !Task.isCancelled else { return }
        _ = await environment(for: style)
    }

    private func updateEnvironment(for style: RaceEnvironmentStyle) {
        guard let iblEntity else { return }
        if let resource = Self.environments[style.rawValue] {
            let intensity: Float
            switch style {
            case .day:   intensity = 0.45
            case .rain:  intensity = 0.20
            case .dusk:  intensity = 0.28
            case .night: intensity = 0.45
            }
            iblEntity.components.set(ImageBasedLightComponent(source: .single(resource), intensityExponent: intensity))
        } else {
            iblEntity.components.remove(ImageBasedLightComponent.self)
        }
    }

    private func configureSun(_ sun: DirectionalLight, style: RaceEnvironmentStyle, spline: TrackSpline) {
        let offset: SIMD3<Float>
        switch style {
        case .day:
            sun.light.intensity = 3400
            sun.light.color = UIColor(red: 1.0, green: 0.97, blue: 0.90, alpha: 1)
            offset = (style.solarDirection ?? SIMD3<Float>(0, 0.75, -0.66)) * 140
        case .rain:
            sun.light.intensity = 1350
            sun.light.color = UIColor(red: 0.76, green: 0.82, blue: 0.90, alpha: 1)
            offset = SIMD3<Float>(25, 130, -35)
        case .dusk:
            sun.light.intensity = 2500
            sun.light.color = UIColor(red: 1.0, green: 0.76, blue: 0.48, alpha: 1)
            offset = (style.solarDirection ?? SIMD3<Float>(0, 0.15, -0.99)) * 140
        case .night:
            sun.light.intensity = 2200
            sun.light.color = UIColor(red: 0.86, green: 0.92, blue: 1.0, alpha: 1)
            offset = SIMD3<Float>(65, 110, 40)
        }
        sun.look(at: spline.boundsCenter, from: spline.boundsCenter + offset, relativeTo: nil)
    }

    private func configureSolarHalo(style: RaceEnvironmentStyle, boundsRadius: Float) {
        guard let skyDome, let direction = style.solarDirection,
              let material = RaceTextureLibrary.solarHaloMaterial(style: style) else {
            solarHalo?.removeFromParent()
            solarHalo = nil
            return
        }
        let halo: ModelEntity
        if let existing = solarHalo {
            halo = existing
            halo.model?.materials = [material]
        } else {
            halo = ModelEntity(mesh: Self.haloMesh, materials: [material])
            halo.components.set(DynamicLightShadowComponent(castsShadow: false))
            skyDome.addChild(halo)
            solarHalo = halo
        }
        // The halo stays in front of the dome but behind circuit geometry.
        let distance = boundsRadius * 3.65
        let position = direction * distance
        halo.look(at: .zero, from: position, relativeTo: skyDome)
        halo.scale = SIMD3<Float>(repeating: distance * (style == .dusk ? 0.28 : 0.18))
    }

    // Keep the old sky, reflections and lights together until the new preset is ready.
    private func applyLightingStyle(_ style: RaceEnvironmentStyle) {
        environmentTask?.cancel()
        requestedStyle = style
        environmentTask = Task { @MainActor [weak self] in
            await Self.prepareLighting(style)
            guard !Task.isCancelled, let self, self.requestedStyle == style,
                  self.iblEntity != nil else { return }
            self.requestedStyle = nil
            self.currentStyle = style
            self.renderedPause = false
            if let dome = self.skyDome {
                TryOn3DTrackBuilder.applySkyMaterial(to: dome, style: style)
            }
            self.asphaltEntity?.model?.materials = [RaceTextureLibrary.roadMaterial(wet: style == .rain)]
            if var emitter = self.rainEmitter?.components[ParticleEmitterComponent.self] {
                emitter.isEmitting = (style == .rain)
                self.rainEmitter?.components.set(emitter)
            }
            if let sun = self.sunLight, let spline = self.spline {
                self.configureSun(sun, style: style, spline: spline)
                self.configureSolarHalo(style: style, boundsRadius: spline.boundsRadius)
            }
            self.fillLight?.light.intensity = style.fillIntensity
            self.rimLight?.light.intensity = style.rimIntensity
            self.nightLights?.setNight(style == .night)
            self.updateEnvironment(for: style)
        }
    }

    @discardableResult
    private func addLighting(
        content: RealityViewCameraContent,
        spline: TrackSpline,
        style: RaceEnvironmentStyle
    ) -> Entity? {
        let sun = DirectionalLight()
        configureSun(sun, style: style, spline: spline)
        sun.shadow = DirectionalLightComponent.Shadow(maximumDistance: 90, depthBias: 2)
        content.add(sun)
        self.sunLight = sun

        let fill = DirectionalLight()
        fill.light.intensity = style.fillIntensity
        fill.light.color = UIColor(red: 0.75, green: 0.82, blue: 1.0, alpha: 1.0)
        fill.look(at: spline.boundsCenter, from: spline.boundsCenter + SIMD3<Float>(-70, 50, -60), relativeTo: nil)
        content.add(fill)
        self.fillLight = fill

        let rim = DirectionalLight()
        rim.light.intensity = style.rimIntensity
        rim.light.color = UIColor(red: 1.0, green: 0.90, blue: 0.82, alpha: 1.0)
        rim.look(at: spline.boundsCenter, from: spline.boundsCenter + SIMD3<Float>(0, 35, -95), relativeTo: nil)
        content.add(rim)
        self.rimLight = rim

        let ibl = Entity()
        content.add(ibl)
        self.iblEntity = ibl
        updateEnvironment(for: style)
        return ibl
    }

    // MARK: - Per-Frame Updates

    private static let smokeTexture: TextureResource? = {
        guard let url = raceAssetURL("TyreSmoke", fileExtension: "png"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        return try? TextureResource.generate(from: image, withName: "TyreSmoke", options: .init(semantic: .color))
    }()

    private func addRainEmitter(to root: Entity, style: RaceEnvironmentStyle) {
        var rain = ParticleEmitterComponent()
        rain.emitterShape = .box
        rain.emitterShapeSize = SIMD3<Float>(26, 2, 26)
        rain.birthDirection = .world
        rain.emissionDirection = SIMD3<Float>(0, -1, 0)
        rain.particlesInheritTransform = false
        rain.isEmitting = (style == .rain)
        rain.speed = 18.0
        rain.speedVariation = 3.0
        rain.mainEmitter.birthRate = 550
        rain.mainEmitter.lifeSpan = 0.75
        rain.mainEmitter.size = 0.045
        rain.mainEmitter.stretchFactor = 9.0
        rain.mainEmitter.acceleration = SIMD3<Float>(0, -28, 0)
        rain.mainEmitter.color = .constant(.single(UIColor(red: 0.82, green: 0.88, blue: 0.96, alpha: 0.48)))
        let entity = Entity()
        entity.components.set(rain)
        root.addChild(entity)
        self.rainEmitter = entity
    }

    private func addSmokeEmitters(to root: Entity) {
        var smoke = ParticleEmitterComponent()
        smoke.emitterShape = .sphere
        smoke.emitterShapeSize = SIMD3<Float>(0.20, 0.12, 0.28)
        smoke.birthDirection = .world
        smoke.particlesInheritTransform = false
        smoke.burstCount = 12
        smoke.burstCountVariation = 2
        smoke.speed = 2.1
        smoke.speedVariation = 0.8
        smoke.mainEmitter.birthRate = 0
        smoke.mainEmitter.lifeSpan = 0.63
        smoke.mainEmitter.size = 0.38
        smoke.mainEmitter.sizeMultiplierAtEndOfLifespan = 3
        smoke.mainEmitter.color = .evolving(
            start: .single(UIColor(white: 0.87, alpha: 0.48)),
            end: .single(UIColor(white: 0.78, alpha: 0))
        )
        if let sprite = Self.smokeTexture { smoke.mainEmitter.image = sprite }
        for _ in 0..<2 {
            let entity = Entity()
            entity.components.set(smoke)
            root.addChild(entity)
            smokeEmitters.append(entity)
        }
    }

    private func setEffectsPaused(_ paused: Bool) {
        guard paused != effectsPaused else { return }
        effectsPaused = paused
        for entity in smokeEmitters {
            guard var smoke = entity.components[ParticleEmitterComponent.self] else { continue }
            smoke.simulationState = paused ? .pause : .play
            entity.components.set(smoke)
        }
    }

    private func updateEffectsClock(dt: Float, raceTime: Double, paused: Bool) {
        let restarted = lastRaceTime.map { raceTime < $0 } ?? false
        lastRaceTime = raceTime
        if restarted {
            resetChaseCamera()
            lockupSamples.removeAll()
            nextSmokeTime = 0
            nextEmitter = 0
            simClock = 0
            hasInitializedCamera = false
            heldTracksideCamera = nil
            for entity in smokeEmitters {
                guard var smoke = entity.components[ParticleEmitterComponent.self] else { continue }
                smoke.simulationState = .stop
                entity.components.set(smoke)
            }
            effectsPaused = !paused
            return
        }
        if !paused { simClock += dt }
        setEffectsPaused(paused)
    }

    private func updateLockup(id: String, rig: CarRig, time: Double, speed: Int,
                              progress: Float, tangent: SIMD3<Float>, eligible: Bool) {
        guard let spline, eligible, !smokeEmitters.isEmpty else {
            lockupSamples[id] = nil
            return
        }
        if let previous = lockupSamples[id], time == previous.time { return }
        let previous = lockupSamples[id]
        lockupSamples[id] = LockupSample(time: time, speed: speed, lastBurst: previous?.lastBurst ?? -20)
        guard let previous, time > previous.time, time - previous.time < 2,
              time - previous.lastBurst > 4, simClock >= nextSmokeTime,
              speed > 100, previous.speed - speed >= 3 else { return }
        let sample = spline.sample(at: progress)
        let ahead = spline.sample(at: (progress + 0.012).truncatingRemainder(dividingBy: 1))
        guard sample.curvature > 0.26,
              sample.speedFactor - ahead.speedFactor > 0.035 || previous.speed - speed >= 9 else { return }
        let nextHeading = -tangent.x * ahead.tangent.z + tangent.z * ahead.tangent.x
        let wheel = nextHeading >= 0 ? 1 : 0
        let emitter = smokeEmitters[nextEmitter]
        guard var smoke = emitter.components[ParticleEmitterComponent.self] else { return }
        emitter.position = rig.frontTyreContact(for: wheel)
        smoke.emissionDirection = simd_normalize(SIMD3<Float>(-tangent.x, 0.34, -tangent.z))
        smoke.burst()
        emitter.components.set(smoke)
        rig.startLockup(wheel: wheel)
        lockupSamples[id]?.lastBurst = time
        nextSmokeTime = simClock + 0.38
        nextEmitter = (nextEmitter + 1) % smokeEmitters.count
    }

    private func renderFrame(_ interval: Double, multiplayer: Bool) {
        let trace = Self.frameTrace
        let span = trace.isEnabled ? trace.beginInterval("TryOn scene update", id: trace.makeSignpostID()) : nil
        defer {
            if let span { trace.endInterval("TryOn scene update", span) }
        }
        let dt = min(0.05, Float(interval))
        if multiplayer {
            applyMultiplayerFrame(dt: dt)
        } else {
            applyFrame(dt: dt)
        }
    }

    private func applyFrame(dt: Float) {
        guard let spline, let state = latestState, let carYou, let carBot, let cameraEntity else { return }
        guard !skipFrozenFrame(state.isPaused) else { return }
        updateEffectsClock(dt: dt, raceTime: state.elapsedTime, paused: state.isPaused)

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

        smoothUserProgress = carYou.motion.sample(target: targetUserS, time: state.elapsedTime, dt: dt, paused: state.isPaused)
        smoothBotProgress = carBot.motion.sample(target: targetBotS, time: state.elapsedTime, dt: dt, paused: state.isPaused)

        // 3D elevation-aware proximity so bridge over/underpass cars don't falsely shift lanes
        let uSample = spline.sample(at: smoothUserProgress)
        let bSample = spline.sample(at: smoothBotProgress)
        let sameLevel = abs(uSample.position.y - bSample.position.y) < 2.5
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

        let uPose = spline.carPose(from: uSample, pitBlend: Float(state.userPitBlend), raceLaneOffset: smoothUserLane)
        let bPose = spline.carPose(from: bSample, pitBlend: Float(state.botPitBlend), raceLaneOffset: smoothBotLane)

        let targetUserYaw = atan2(uPose.tangent.x, uPose.tangent.z)
        let targetBotYaw = atan2(bPose.tangent.x, bPose.tangent.z)

        if !hasInitializedCamera {
            smoothUserYaw = targetUserYaw
            smoothBotYaw = targetBotYaw
        } else {
            smoothUserYaw = lerpAngle(from: smoothUserYaw, to: targetUserYaw, t: 1 - exp(-dt * 24))
            smoothBotYaw = lerpAngle(from: smoothBotYaw, to: targetBotYaw, t: 1 - exp(-dt * 24))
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
        carYou.setRainLightBlinking(state.isPittingUser || currentStyle == .night || currentStyle == .rain, time: simClock, night: currentStyle == .night || currentStyle == .rain)
        carBot.setRainLightBlinking(state.isPittingBot || currentStyle == .night || currentStyle == .rain, time: simClock, night: currentStyle == .night || currentStyle == .rain)
        carYou.applyPose(position: uPose.position, yaw: smoothUserYaw, pitch: uPitch, surfacePitch: uSlope,
                         speedKmh: state.isPaused ? 0 : state.userSpeedKmh, dt: dt)
        carBot.applyPose(position: bPose.position, yaw: smoothBotYaw, pitch: bPitch, surfacePitch: bSlope,
                         speedKmh: state.isPaused ? 0 : state.botSpeedKmh, dt: dt)
        let active = !state.isPaused && !state.isFinished && !introOrbit
        updateLockup(id: "solo-user", rig: carYou, time: state.elapsedTime, speed: state.userSpeedKmh,
                     progress: smoothUserProgress, tangent: uPose.tangent, eligible: active && !state.isPittingUser)
        updateLockup(id: "solo-bot", rig: carBot, time: state.elapsedTime, speed: state.botSpeedKmh,
                     progress: smoothBotProgress, tangent: bPose.tangent, eligible: active && !state.isPittingBot)

        // Pit crew animation (6 side crew + front/rear jacks)
        if state.isUserInPitBox {
            let box = spline.pitBoxPose
            for (idx, member) in pitCrew.enumerated() {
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
        if state.isPittingUser {
            let box = spline.pitBoxPose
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
                if idx < tyreCorners.count {
                    let c = tyreCorners[idx]
                    let lat = c.startLat + (c.endLat - c.startLat) * serviceFrac
                    let target = box.position + box.right * lat + box.tangent * c.fore + SIMD3<Float>(0, 0.34, 0)
                    tyre.position = simd_mix(tyre.position, target, SIMD3<Float>(repeating: min(1, dt * 10)))
                }
            }
        }

        // Dim start lights after lap 1 gets underway
        let showLights = state.currentLap == 1 && state.userTrackProgress < 0.04
        updateVisibility(pitting: state.isPittingUser, starting: showLights)

        updateCamera(
            cameraEntity: cameraEntity,
            spline: spline,
            rig: carYou,
            focusPosition: uPose.position,
            focusTangent: uPose.tangent,
            focusYaw: smoothUserYaw,
            dt: dt
        )
    }

    // Lane decisions depend on snapshots, not the display refresh rate.
    private var lastGridTick: Double?
    private var visualProgressByID: [String: Float] = [:]
    private var targetLaneByID: [String: Float] = [:]

    private func resolveGridPositions(_ state: GridRivalsRaceState, trackLength: Float) {
        visualProgressByID.removeAll(keepingCapacity: true)
        targetLaneByID.removeAll(keepingCapacity: true)
        let clearance: Float = 6.6 / trackLength
        let blend = Float(max(0, 1 - state.elapsedTime / 10))
        let release = blend * blend * (3 - 2 * blend)

        // Fade the starting stagger continuously. Never drop the entire grid offset
        // on a single tick, and leave space for two rows when four drivers bunch up.
        func stagger(_ car: GridRivalCarTelemetry) -> Float {
            Float(max(0, car.driver.startingGridPosition - 1)) * 6.4 * release / trackLength
        }
        // At launch the official time order can differ from the staggered visual order.
        // Solve front to back so a faster driver cannot push a car behind its own grid slot.
        let cars = release > 0 ? state.cars.sorted {
            Float($0.raceDistance) - stagger($0) > Float($1.raceDistance) - stagger($1)
        } : state.cars
        for (rank, car) in cars.enumerated() {
            let slot = max(0, car.driver.startingGridPosition - 1)
            var progress = RaceMotion.wrapped(Float(car.trackProgress) - stagger(car))
            let side: Float = slot.isMultiple(of: 2) ? -1.8 : 1.8
            var separation = release
            for other in cars where other.id != car.id && abs(car.pitBlend - other.pitBlend) < 0.35 {
                let distance = abs(RaceMotion.delta(Float(car.trackProgress), Float(other.trackProgress)))
                separation = max(separation, min(1, (2 * clearance - distance) / (0.65 * clearance)))
            }
            var lane = side * separation
            let inPit = car.pitBlend > 0.30
            // At most four drivers. Recheck after queuing behind a preceding row.
            for _ in 0...rank {
                var queued = false
                for previous in cars.prefix(rank) {
                    guard abs(car.pitBlend - previous.pitBlend) < 0.35,
                          let ahead = visualProgressByID[previous.id] else { continue }
                    let gap = RaceMotion.delta(progress, ahead)
                    guard abs(gap) < clearance * 2 else { continue }
                    if !inPit {
                        let proximity = min(1, (2 * clearance - abs(gap)) / (0.65 * clearance))
                        if abs(lane) < abs(side * proximity) { lane = side * proximity }
                        let otherLane = targetLaneByID[previous.id] ?? 0
                        if abs(lane - otherLane) >= 2.55 { continue }
                    }
                    if abs(gap) < clearance - 0.000001 {
                        progress = RaceMotion.wrapped(ahead - clearance)
                        queued = true
                        break
                    }
                }
                if !queued { break }
            }
            visualProgressByID[car.id] = progress
            targetLaneByID[car.id] = lane
        }
    }

    private func applyMultiplayerFrame(dt: Float) {
        guard let spline, let state = latestMultiState, let cameraEntity else { return }
        guard !skipFrozenFrame(state.isPaused) else { return }
        updateEffectsClock(dt: dt, raceTime: state.elapsedTime, paused: state.isPaused)

        var userPose: (position: SIMD3<Float>, tangent: SIMD3<Float>, speedFactor: Float)?
        var userRig: CarRig?
        var userYaw: Float = 0

        // 2D Lateral + Longitudinal Collision Avoidance for Multiplayer (prevents cars merging/clipping)
        let trackLength = max(80.0, spline.totalLength)
        if lastGridTick != state.elapsedTime {
            lastGridTick = state.elapsedTime
            resolveGridPositions(state, trackLength: trackLength)
        }

        let playerProgress = state.userCar?.trackProgress

        for car in state.cars {
            guard let rig = multiCars[car.id] else { continue }

            let targetLane = targetLaneByID[car.id] ?? 0.0
            let prevLane = smoothMultiLanes[car.id] ?? targetLane
            let smoothLane = hasInitializedCamera ? (prevLane + (targetLane - prevLane) * min(1, dt * 6.5)) : targetLane
            smoothMultiLanes[car.id] = smoothLane

            let targetS = visualProgressByID[car.id] ?? Float(car.trackProgress)
            let smoothS = rig.motion.sample(target: targetS, time: state.elapsedTime, dt: dt,
                                            paused: state.isPaused, rawProgress: Float(car.trackProgress))

            let pose = spline.carPose(at: smoothS, pitBlend: Float(car.pitBlend), raceLaneOffset: smoothLane)
            let targetYaw = atan2(pose.tangent.x, pose.tangent.z)
            let prevYaw = smoothMultiYaws[car.id] ?? targetYaw
            let nextYaw = hasInitializedCamera ? lerpAngle(from: prevYaw, to: targetYaw, t: 1 - exp(-dt * 24)) : targetYaw
            smoothMultiYaws[car.id] = nextYaw

            let prevSpd = prevMultiSpeeds[car.id] ?? car.speedKmh
            let accel = Float(car.speedKmh - prevSpd)
            prevMultiSpeeds[car.id] = car.speedKmh
            let slopePitch = -asin(max(-0.30, min(0.30, pose.tangent.y)))
            let pitch = slopePitch + max(-0.03, min(0.03, -accel * 0.0015))

            rig.updateTyreCompound(car.compound)
            rig.setRainLightBlinking(car.isInPit || currentStyle == .night || currentStyle == .rain, time: simClock, night: currentStyle == .night || currentStyle == .rain)
            rig.applyPose(position: pose.position, yaw: nextYaw, pitch: pitch, surfacePitch: slopePitch,
                          speedKmh: state.isPaused ? 0 : car.speedKmh, dt: dt)
            let visible = car.driver.isUser || playerProgress.map {
                let distance = abs($0 - car.trackProgress)
                return min(distance, 1 - distance) < 0.055
            } == true
            updateLockup(id: car.id, rig: rig, time: state.elapsedTime, speed: car.speedKmh,
                         progress: smoothS, tangent: pose.tangent,
                         eligible: visible && !state.isPaused && !state.isFinished && !car.isInPit && !introOrbit)

            if car.driver.isUser {
                userRig = rig
                userPose = pose
                userYaw = nextYaw
            }
        }

        let userInPit = state.userCar?.isInPit ?? false
        let userInBox = state.userCar?.isInPitBox ?? false
        if userInBox {
            let box = spline.pitBoxPose
            for (idx, member) in pitCrew.enumerated() {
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


        let userProgress = playerProgress ?? 0
        let showLights = state.currentLap == 1 && userProgress < 0.04
        updateVisibility(pitting: userInPit, starting: showLights)

        let focusPose = userPose ?? spline.carPose(at: 0, pitBlend: 0, raceLaneOffset: 0)
        updateCamera(
            cameraEntity: cameraEntity,
            spline: spline,
            rig: userRig,
            focusPosition: focusPose.position,
            focusTangent: focusPose.tangent,
            focusYaw: userYaw,
            dt: dt
        )
    }

    private func updateCamera(
        cameraEntity: PerspectiveCamera,
        spline: TrackSpline,
        rig: CarRig?,
        focusPosition: SIMD3<Float>,
        focusTangent: SIMD3<Float>,
        focusYaw: Float,
        dt: Float
    ) {
        let reduceMotion = UIAccessibility.isReduceMotionEnabled
        let cut = lastCameraMode != cameraMode || lastOrbit != introOrbit || lastLandscape != isLandscape
        lastOrbit = introOrbit
        lastLandscape = isLandscape
        if lastCameraMode != cameraMode {
            heldTracksideCamera = nil
            lastCameraMode = cameraMode
        }
        let desiredCam: (pos: SIMD3<Float>, lookAt: SIMD3<Float>, fov: Float) = {
            if introOrbit && (!cameraMode.isChaseStyle || orbit.isDefault) {
                let angle = reduceMotion ? 0.65 : simClock * 0.25 + 0.65
                let radius: Float = isLandscape ? 8.2 : 9.0
                let orbitPos = focusPosition + SIMD3<Float>(sin(angle) * radius, isLandscape ? 2.7 : 3.0, cos(angle) * radius)
                return (orbitPos, focusPosition + SIMD3<Float>(0, 0.55, 0), isLandscape ? 48 : 54)
            }

            switch cameraMode {
            case .chase, .farChase:
                let isFar = cameraMode == .farChase
                let forward = SIMD3<Float>(sin(focusYaw), 0, cos(focusYaw))
                let dynamicFov: Float = isLandscape ? (isFar ? 38 : 35) : (isFar ? 60 : 59)
                let back: Float = isLandscape ? (isFar ? 11.2 : 7.1) : (isFar ? 12.6 : 8.1)
                let ahead: Float = isLandscape ? (isFar ? 3.2 : 2.4) : (isFar ? 8.5 : 7.9)
                let height: Float = isLandscape ? (isFar ? 3.4 : 2.45) : (isFar ? 4.4 : 3.25)
                let aimHeight: Float = isLandscape ? (isFar ? 0.35 : 0.25) : (isFar ? 0.85 : 0.78)
                let grade = max(-0.2, min(0.2, focusTangent.y))
                let bias = SIMD3<Float>(forward.z, 0, -forward.x) * (isLandscape ? 0.4 : 0)
                let placement = orbit.placement(back: back, height: height, grade: grade)
                let heading = focusYaw + orbit.yaw
                let cameraForward = SIMD3<Float>(sin(heading), 0, cos(heading))
                let camPos = focusPosition - cameraForward * placement.radius + bias
                    + SIMD3<Float>(0, placement.height, 0)
                let chaseTarget = focusPosition + forward * ahead + bias
                    + SIMD3<Float>(0, aimHeight + grade * ahead, 0)
                let carTarget = focusPosition + SIMD3<Float>(0, 0.60, 0)
                let lookTarget = chaseTarget + (carTarget - chaseTarget) * placement.aimBlend
                return (camPos, lookTarget, dynamicFov)

            case .onboard:
                if let rig {
                    let mount = rig.onboardView
                    return (mount.pos, mount.lookAt, isLandscape ? 62 : 70)
                }
                let eye = focusPosition + SIMD3<Float>(0, 1.11, 0)
                return (eye, eye + focusTangent, 62)

            case .trackside:
                var nearestCam = focusPosition + SIMD3<Float>(12, 10, 12)
                var nearestDistanceSquared = Float.infinity
                for candidate in spline.tracksideCameras {
                    let distanceSquared = simd_distance_squared(candidate, focusPosition)
                    if distanceSquared < nearestDistanceSquared {
                        nearestDistanceSquared = distanceSquared
                        nearestCam = candidate
                    }
                }
                if let held = heldTracksideCamera,
                   simd_distance(held, focusPosition) <= simd_distance(nearestCam, focusPosition) + 7 {
                    return (held, focusPosition + SIMD3<Float>(0, 0.6, 0), isLandscape ? 46 : 52)
                }
                heldTracksideCamera = nearestCam
                return (nearestCam, focusPosition + SIMD3<Float>(0, 0.6, 0), isLandscape ? 46 : 52)

            case .top:
                let height = spline.boundsRadius * (isLandscape ? 1.65 : 2.05)
                let camPos = spline.boundsCenter + SIMD3<Float>(0, height, spline.boundsRadius * 0.25)
                return (camPos, spline.boundsCenter, isLandscape ? 50 : 54)
            }
        }()

        // The rig already interpolates its pose. A second world-space camera
        // filter introduced metres of drift, even on a perfectly straight road.
        let mounted = (!introOrbit && (cameraMode == .onboard || cameraMode.isChaseStyle))
            || (cameraMode.isChaseStyle && !orbit.isDefault)
        if !hasInitializedCamera || reduceMotion || mounted || cut {
            smoothCameraPos = desiredCam.pos
            smoothLookTarget = desiredCam.lookAt
            if abs(cameraEntity.camera.fieldOfViewInDegrees - desiredCam.fov) > 0.05 {
                cameraEntity.camera.fieldOfViewInDegrees = desiredCam.fov
            }
            hasInitializedCamera = true
        } else {
            let posRate: Float = introOrbit ? 14.0 : (cameraMode == .trackside ? 5.0 : 8.5)
            let lookRate: Float = introOrbit ? 16.0 : (cameraMode == .trackside ? 9.0 : 11.0)
            smoothCameraPos = simd_mix(smoothCameraPos, desiredCam.pos, SIMD3<Float>(repeating: 1 - exp(-dt * posRate)))
            smoothLookTarget = simd_mix(smoothLookTarget, desiredCam.lookAt, SIMD3<Float>(repeating: 1 - exp(-dt * lookRate)))
            let fov = cameraEntity.camera.fieldOfViewInDegrees
            cameraEntity.camera.fieldOfViewInDegrees = fov + (desiredCam.fov - fov) * (1 - exp(-dt * 5))
        }

        // Translate only. The photograph stays world-aligned as the camera turns.
        if currentStyle == .night { nightLights?.update(near: focusPosition) }
        if submittedCamera?.eye != smoothCameraPos {
            skyDome?.position = smoothCameraPos
            if currentStyle == .rain {
                rainEmitter?.position = smoothCameraPos + SIMD3<Float>(0, 9.5, 0)
            }
        }
        if let solarHalo, let direction = currentStyle.solarDirection {
            let facing = simd_dot(smoothLookTarget - smoothCameraPos, direction) > 0
            if solarHalo.isEnabled != facing { solarHalo.isEnabled = facing }
        }
        if submittedCamera?.eye != smoothCameraPos || submittedCamera?.target != smoothLookTarget {
            cameraEntity.look(at: smoothLookTarget, from: smoothCameraPos, relativeTo: nil)
            submittedCamera = (smoothCameraPos, smoothLookTarget)
        }
    }

    private func lerpAngle(from a: Float, to b: Float, t: Float) -> Float {
        var diff = (b - a).truncatingRemainder(dividingBy: .pi * 2)
        if diff > .pi { diff -= .pi * 2 }
        if diff < -.pi { diff += .pi * 2 }
        return a + diff * t
    }
}
=======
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
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
