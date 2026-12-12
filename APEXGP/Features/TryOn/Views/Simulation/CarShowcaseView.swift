<<<<<<< HEAD
//
//  CarShowcaseView.swift
//  f1
//
//  3D RealityKit turntable showcase of the Apex Racing Formula car for TryOn Home.
//

import RealityKit
import SwiftUI
import UIKit

struct CarShowcaseView: View {
    var compound: TyreCompound = .soft
    @State private var angle: Float = 0.45
    @State private var subscription: EventSubscription?

    var body: some View {
        RealityView { content in
            let sun = DirectionalLight()
            sun.light.intensity = 2600
            sun.light.color = UIColor(white: 0.98, alpha: 1.0)
            sun.look(at: SIMD3<Float>(0, 0.4, 0), from: SIMD3<Float>(4, 8, 5), relativeTo: nil)
            content.add(sun)

            let fill = DirectionalLight()
            fill.light.intensity = 1200
            fill.light.color = UIColor(red: 0.78, green: 0.85, blue: 1.0, alpha: 1.0)
            fill.look(at: SIMD3<Float>(0, 0.4, 0), from: SIMD3<Float>(-5, 4, -4), relativeTo: nil)
            content.add(fill)

            let rim = DirectionalLight()
            rim.light.intensity = 900
            rim.light.color = UIColor(red: 1.0, green: 0.25, blue: 0.20, alpha: 1.0)
            rim.look(at: SIMD3<Float>(0, 0.4, 0), from: SIMD3<Float>(0, 3, -6), relativeTo: nil)
            content.add(rim)

            let plinthMat = RaceTextureLibrary.pbr(
                color: UIColor(red: 0.25, green: 0.26, blue: 0.30, alpha: 1.0),
                texture: RaceTextureLibrary.asphalt(),
                roughness: 0.72,
                metallic: 0.15
            )
            let plinth = ModelEntity(
                mesh: MeshResource.generateCylinder(height: 0.08, radius: 3.3),
                materials: [plinthMat]
            )
            plinth.position = SIMD3<Float>(0, -0.04, 0)
            content.add(plinth)

            let ring = ModelEntity(
                mesh: MeshResource.generateCylinder(height: 0.09, radius: 3.36),
                materials: [UnlitMaterial(color: UIColor(red: 0.88, green: 0.02, blue: 0.0, alpha: 0.75))]
            )
            ring.position = SIMD3<Float>(0, -0.055, 0)
            content.add(ring)

            let car = CarRig(livery: .apexUser, initialCompound: compound)
            content.add(car.root)

            let cam = PerspectiveCamera()
            cam.camera.fieldOfViewInDegrees = 42
            cam.look(at: SIMD3<Float>(0, 0.42, 0.15), from: SIMD3<Float>(4.4, 2.05, 4.9), relativeTo: nil)
            content.add(cam)

            subscription = content.subscribe(to: SceneEvents.Update.self) { event in
                let dt = min(0.05, Float(event.deltaTime))
                angle = (angle + dt * 0.38).truncatingRemainder(dividingBy: .pi * 2)
                car.root.orientation = simd_quatf(angle: angle, axis: SIMD3<Float>(0, 1, 0))
            }
        }
        .onDisappear {
            subscription?.cancel()
            subscription = nil
        }
        .allowsHitTesting(false)
    }
}
=======
//
//  CarShowcaseView.swift
//  f1
//
//  3D RealityKit turntable showcase of the Apex Racing Formula car for TryOn Home.
//

import RealityKit
import SwiftUI
import UIKit

struct CarShowcaseView: View {
    var compound: TyreCompound = .soft
    @State private var angle: Float = 0.45
    @State private var subscription: EventSubscription?

    var body: some View {
        RealityView { content in
            let sun = DirectionalLight()
            sun.light.intensity = 2600
            sun.light.color = UIColor(white: 0.98, alpha: 1.0)
            sun.look(at: SIMD3<Float>(0, 0.4, 0), from: SIMD3<Float>(4, 8, 5), relativeTo: nil)
            content.add(sun)

            let fill = DirectionalLight()
            fill.light.intensity = 1200
            fill.light.color = UIColor(red: 0.78, green: 0.85, blue: 1.0, alpha: 1.0)
            fill.look(at: SIMD3<Float>(0, 0.4, 0), from: SIMD3<Float>(-5, 4, -4), relativeTo: nil)
            content.add(fill)

            let rim = DirectionalLight()
            rim.light.intensity = 900
            rim.light.color = UIColor(red: 1.0, green: 0.25, blue: 0.20, alpha: 1.0)
            rim.look(at: SIMD3<Float>(0, 0.4, 0), from: SIMD3<Float>(0, 3, -6), relativeTo: nil)
            content.add(rim)

            let plinthMat = RaceTextureLibrary.pbr(
                color: UIColor(red: 0.25, green: 0.26, blue: 0.30, alpha: 1.0),
                texture: RaceTextureLibrary.asphalt(),
                roughness: 0.72,
                metallic: 0.15
            )
            let plinth = ModelEntity(
                mesh: MeshResource.generateCylinder(height: 0.08, radius: 3.3),
                materials: [plinthMat]
            )
            plinth.position = SIMD3<Float>(0, -0.04, 0)
            content.add(plinth)

            let ring = ModelEntity(
                mesh: MeshResource.generateCylinder(height: 0.09, radius: 3.36),
                materials: [UnlitMaterial(color: UIColor(red: 0.88, green: 0.02, blue: 0.0, alpha: 0.75))]
            )
            ring.position = SIMD3<Float>(0, -0.055, 0)
            content.add(ring)

            let car = CarRig(livery: .apexUser, initialCompound: compound)
            content.add(car.root)

            let cam = PerspectiveCamera()
            cam.camera.fieldOfViewInDegrees = 42
            cam.look(at: SIMD3<Float>(0, 0.42, 0.15), from: SIMD3<Float>(4.4, 2.05, 4.9), relativeTo: nil)
            content.add(cam)

            subscription = content.subscribe(to: SceneEvents.Update.self) { event in
                let dt = min(0.05, Float(event.deltaTime))
                angle = (angle + dt * 0.38).truncatingRemainder(dividingBy: .pi * 2)
                car.root.orientation = simd_quatf(angle: angle, axis: SIMD3<Float>(0, 1, 0))
            }
        }
        .onDisappear {
            subscription?.cancel()
            subscription = nil
        }
        .allowsHitTesting(false)
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
