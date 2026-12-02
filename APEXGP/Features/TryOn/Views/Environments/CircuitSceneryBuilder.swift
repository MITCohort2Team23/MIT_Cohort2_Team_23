//
//  CircuitSceneryBuilder.swift
//  f1
//
//  Location-specific 3D environment & landmark builder for all 24 Formula 1 circuits.
//  Every structure is validated via TrackClearance so no car ever intersects
//  buildings, podiums, grandstands, piers, or landmarks.
//

import Foundation
import RealityKit
import UIKit
import simd

@MainActor
enum CircuitSceneryBuilder {

    static func buildCircuitSpecificScenery(
        to root: Entity,
        detailRoot: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        quality: RenderQuality,
        clearance: TrackClearance
    ) {
        let seed = UInt64(abs(profile.id.unicodeScalars.reduce(0) { $0 &+ Int($1.value) * 37 }))
        let isNight = profile.timeOfDay == .night || profile.timeOfDay == .floodlit

        switch profile.id {
        case "monaco":
            buildMonaco(to: root, detailRoot: detailRoot, spline: spline, halfW: halfW, profile: profile, quality: quality, clearance: clearance, seed: seed)

        case "singapore":
            buildSingapore(to: root, detailRoot: detailRoot, spline: spline, halfW: halfW, profile: profile, clearance: clearance, seed: seed)

        case "abu-dhabi":
            buildAbuDhabi(to: root, detailRoot: detailRoot, spline: spline, halfW: halfW, profile: profile, clearance: clearance, seed: seed)

        case "miami":
            buildMiami(to: root, detailRoot: detailRoot, spline: spline, halfW: halfW, profile: profile, clearance: clearance, seed: seed)

        case "japan":
            buildSuzuka(to: root, detailRoot: detailRoot, spline: spline, halfW: halfW, profile: profile, clearance: clearance)

        case "bahrain":
            buildBahrain(to: root, detailRoot: detailRoot, spline: spline, halfW: halfW, profile: profile, clearance: clearance, isNight: isNight)

        case "saudi-arabia":
            buildJeddah(to: root, detailRoot: detailRoot, spline: spline, halfW: halfW, profile: profile, clearance: clearance, seed: seed)

        case "las-vegas":
            buildLasVegas(to: root, detailRoot: detailRoot, spline: spline, halfW: halfW, profile: profile, clearance: clearance)

        case "azerbaijan":
            buildBaku(to: root, detailRoot: detailRoot, spline: spline, halfW: halfW, profile: profile, clearance: clearance, seed: seed)

        case "australia":
            buildMelbourne(to: root, spline: spline, clearance: clearance, isNight: isNight)

        case "canada":
            buildMontreal(to: root, detailRoot: detailRoot, spline: spline, halfW: halfW, clearance: clearance, seed: seed, isNight: isNight)

        case "netherlands":
            buildZandvoort(to: root, detailRoot: detailRoot, spline: spline, halfW: halfW, clearance: clearance, seed: seed)

        case "united-states":
            buildAustin(to: root, spline: spline, halfW: halfW, profile: profile, clearance: clearance)

        case "mexico":
            buildMexico(to: root, spline: spline, halfW: halfW, profile: profile, clearance: clearance)

        case "italy":
            buildMonza(to: root, spline: spline, halfW: halfW, profile: profile, clearance: clearance)

        case "belgium":
            buildSpa(to: root, spline: spline, halfW: halfW, profile: profile, clearance: clearance)

        case "great-britain":
            buildSilverstone(to: root, spline: spline, halfW: halfW, profile: profile, clearance: clearance)

        case "austria":
            buildAustria(to: root, spline: spline, halfW: halfW, profile: profile, clearance: clearance)

        case "china":
            buildShanghai(to: root, spline: spline, halfW: halfW, profile: profile, clearance: clearance)

        case "brazil":
            buildBrazil(to: root, spline: spline, clearance: clearance, isNight: isNight)

        case "qatar":
            buildQatar(to: root, detailRoot: detailRoot, spline: spline, halfW: halfW, profile: profile, clearance: clearance)

        case "spain":
            buildBarcelona(to: root, spline: spline, halfW: halfW, clearance: clearance)

        case "hungary":
            buildHungary(to: root, spline: spline, halfW: halfW, clearance: clearance)

        case "madrid":
            buildMadrid(to: root, spline: spline, halfW: halfW, clearance: clearance)

        default:
            break
        }
    }

    // MARK: - 1. Monaco (Port Hercule Harbour, Yachts, Tunnel, Casino Square, Riviera Apartments)

    private static func buildMonaco(
        to root: Entity,
        detailRoot: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        quality: RenderQuality,
        clearance: TrackClearance,
        seed: UInt64
    ) {
        let yachtCount = quality == .performance ? 7 : 12
        EnvironmentPropsLibrary.addHarbourSystem(
            to: root,
            detailRoot: detailRoot,
            spline: spline,
            clearance: clearance,
            anchorFraction: 0.84,
            deepColor: UIColor(red: 0.05, green: 0.28, blue: 0.52, alpha: 1),
            shallowColor: UIColor(red: 0.10, green: 0.48, blue: 0.64, alpha: 1),
            isNight: false,
            yachtCount: yachtCount,
            seed: seed
        )

        // Iconic Monaco Tunnel on the fast harbour-side approach.
        EnvironmentPropsLibrary.addTunnel(
            to: root,
            detailRoot: detailRoot,
            spline: spline,
            startFraction: 0.40,
            endFraction: 0.47,
            halfW: halfW
        )

        // Waterfront Riviera apartments & Casino Square architecture on clear inland/hillside spots.
        var creamBuildings = MeshAccumulator()
        var terracottaRoofs = MeshAccumulator()
        var casinoDome = MeshAccumulator()

        let rivieraFractions: [Float] = [0.16, 0.22, 0.28, 0.34, 0.52, 0.58, 0.65, 0.72]
        var rng = PropRandom(seed: seed ^ 0x4D4F4E)
        for (idx, f) in rivieraFractions.enumerated() {
            let s = spline.sample(at: f)
            let yaw = atan2(s.tangent.x, s.tangent.z)
            for side in [-1.0 as Float, 1.0 as Float] {
                let dist = halfW + 15.0 + rng.unit() * 14.0
                let pos = s.position + s.right * (side * dist)
                let w: Float = 10.0 + rng.unit() * 8.0
                let d: Float = 12.0 + rng.unit() * 10.0
                let h: Float = 12.0 + rng.unit() * 18.0
                guard clearance.isOrientedBoxClear(center: pos, halfWidth: w * 0.5, halfDepth: d * 0.5, yaw: yaw, extraMargin: 5.0) else { continue }

                creamBuildings.addBox(center: pos + SIMD3<Float>(0, h * 0.5, 0), size: SIMD3<Float>(w, h, d), yaw: yaw)
                terracottaRoofs.addBox(center: pos + SIMD3<Float>(0, h + 0.45, 0), size: SIMD3<Float>(w + 0.6, 0.9, d + 0.6), yaw: yaw)

                // Casino de Monte-Carlo Belle Époque landmark near Turn 3/4.
                if idx == 1 && side < 0 {
                    let casinoPos = pos + s.right * (-12.0)
                    if clearance.isOrientedBoxClear(center: casinoPos, halfWidth: 11, halfDepth: 11, yaw: yaw, extraMargin: 5.0) {
                        creamBuildings.addBox(center: casinoPos + SIMD3<Float>(0, 6.5, 0), size: SIMD3<Float>(20, 13, 18), yaw: yaw)
                        casinoDome.addCone(center: casinoPos + SIMD3<Float>(0, 15.5, 0), radius: 5.5, height: 5.5, sides: 10, yaw: yaw)
                    }
                }
            }
        }

        if let e = creamBuildings.makeEntity(named: "MonacoApartments", material: TrackSurfaceLibrary.facade(tint: UIColor(red: 0.92, green: 0.85, blue: 0.72, alpha: 1))) {
            root.addChild(e)
        }
        if let e = terracottaRoofs.makeEntity(named: "MonacoRoofs", material: TrackSurfaceLibrary.concrete(tint: UIColor(red: 0.72, green: 0.34, blue: 0.24, alpha: 1))) {
            detailRoot.addChild(e)
        }
        if let e = casinoDome.makeEntity(named: "CasinoDome", material: TrackSurfaceLibrary.accent(tint: UIColor(red: 0.26, green: 0.56, blue: 0.48, alpha: 1))) {
            root.addChild(e)
        }
    }

    // MARK: - 2. Singapore (Marina Bay Waterfront, MBS Towers, Flyer)

    private static func buildSingapore(
        to root: Entity,
        detailRoot: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        clearance: TrackClearance,
        seed: UInt64
    ) {
        EnvironmentPropsLibrary.addHarbourSystem(
            to: root,
            detailRoot: detailRoot,
            spline: spline,
            clearance: clearance,
            anchorFraction: 0.62,
            deepColor: UIColor(red: 0.03, green: 0.11, blue: 0.22, alpha: 1),
            shallowColor: UIColor(red: 0.05, green: 0.20, blue: 0.34, alpha: 1),
            isNight: true,
            yachtCount: 6,
            seed: seed
        )

        // Marina Bay Sands-style 3 towers + sky-park deck.
        if let spot = findClearSpot(spline: spline, clearance: clearance, fractions: [0.58, 0.65, 0.72], dist: halfW + 46, halfExtent: 22) {
            var towers = MeshAccumulator()
            var skyPark = MeshAccumulator()
            for offset in [-14.0 as Float, 0.0, 14.0] {
                let p = spot.pos + spot.tangent * offset
                towers.addBox(center: p + SIMD3<Float>(0, 26, 0), size: SIMD3<Float>(8.5, 52, 9.5), yaw: spot.yaw)
            }
            skyPark.addBox(center: spot.pos + SIMD3<Float>(0, 53.5, 0), size: SIMD3<Float>(11.5, 2.8, 46.0), yaw: spot.yaw)
            if let e = towers.makeEntity(named: "MarinaBayTowers", material: TrackSurfaceLibrary.tintedGlass(emissive: true)) {
                root.addChild(e)
            }
            if let e = skyPark.makeEntity(named: "MarinaBaySkyPark", material: TrackSurfaceLibrary.lampEmissive(tint: UIColor(red: 0.95, green: 0.85, blue: 0.62, alpha: 1))) {
                detailRoot.addChild(e)
            }
        }

        // Singapore Flyer ferris wheel.
        if let wheelSpot = findClearSpot(spline: spline, clearance: clearance, fractions: [0.18, 0.25, 0.32], dist: halfW + 26, halfExtent: 14) {
            EnvironmentPropsLibrary.addFerrisWheel(to: root, center: wheelSpot.pos, radius: 16, yaw: wheelSpot.yaw, accent: UIColor(red: 0.2, green: 0.85, blue: 0.95, alpha: 1))
        }
    }

    // MARK: - 3. Abu Dhabi (Yas Marina, Yas Hotel, Twilight Water)

    private static func buildAbuDhabi(
        to root: Entity,
        detailRoot: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        clearance: TrackClearance,
        seed: UInt64
    ) {
        EnvironmentPropsLibrary.addHarbourSystem(
            to: root,
            detailRoot: detailRoot,
            spline: spline,
            clearance: clearance,
            anchorFraction: 0.72,
            deepColor: UIColor(red: 0.06, green: 0.22, blue: 0.40, alpha: 1),
            shallowColor: UIColor(red: 0.12, green: 0.38, blue: 0.52, alpha: 1),
            isNight: true,
            yachtCount: 10,
            seed: seed
        )

        // Yas Hotel illuminated canopy landmark.
        if let spot = findClearSpot(spline: spline, clearance: clearance, fractions: [0.68, 0.76, 0.80], dist: halfW + 22, halfExtent: 14) {
            var shell = MeshAccumulator()
            shell.addBox(center: spot.pos + SIMD3<Float>(0, 8.5, 0), size: SIMD3<Float>(16, 17, 28), yaw: spot.yaw)
            if let e = shell.makeEntity(named: "YasHotel", material: TrackSurfaceLibrary.tintedGlass(emissive: true, tint: UIColor(red: 0.24, green: 0.36, blue: 0.64, alpha: 1))) {
                root.addChild(e)
            }
        }
    }

    // MARK: - 4. Miami (Marina Basin, Stadium Bowl, Art Deco)

    private static func buildMiami(
        to root: Entity,
        detailRoot: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        clearance: TrackClearance,
        seed: UInt64
    ) {
        EnvironmentPropsLibrary.addHarbourSystem(
            to: root,
            detailRoot: detailRoot,
            spline: spline,
            clearance: clearance,
            anchorFraction: 0.42,
            deepColor: UIColor(red: 0.04, green: 0.48, blue: 0.64, alpha: 1),
            shallowColor: UIColor(red: 0.16, green: 0.70, blue: 0.76, alpha: 1),
            isNight: false,
            yachtCount: 9,
            seed: seed
        )

        // Hard Rock Stadium canopy landmark.
        if let spot = findClearSpot(spline: spline, clearance: clearance, fractions: [0.16, 0.24, 0.78], dist: halfW + 34, halfExtent: 20) {
            var bowl = MeshAccumulator()
            var roof = MeshAccumulator()
            bowl.addCylinderY(center: spot.pos + SIMD3<Float>(0, 6, 0), radius: 19, height: 12, sides: 16)
            roof.addBox(center: spot.pos + SIMD3<Float>(0, 12.6, 0), size: SIMD3<Float>(36, 1.4, 30), yaw: spot.yaw)
            if let e = bowl.makeEntity(named: "MiamiStadium", material: TrackSurfaceLibrary.concrete(tint: UIColor(white: 0.84, alpha: 1))) {
                root.addChild(e)
            }
            if let e = roof.makeEntity(named: "MiamiStadiumRoof", material: TrackSurfaceLibrary.accent(tint: UIColor(red: 0.12, green: 0.74, blue: 0.74, alpha: 1))) {
                detailRoot.addChild(e)
            }
        }
    }

    // MARK: - 5. Suzuka (Ferris Wheel + Pagoda Tower)

    private static func buildSuzuka(
        to root: Entity,
        detailRoot: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        clearance: TrackClearance
    ) {
        if let spot = findClearSpot(spline: spline, clearance: clearance, fractions: [0.15, 0.22, 0.76], dist: halfW + 28, halfExtent: 14) {
            EnvironmentPropsLibrary.addFerrisWheel(to: root, center: spot.pos, radius: 15, yaw: spot.yaw, accent: profile.grandstandAccent)
        }
    }

    // MARK: - 6. Bahrain (Sakhir Tower)

    private static func buildBahrain(
        to root: Entity,
        detailRoot: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        clearance: TrackClearance,
        isNight: Bool
    ) {
        if let spot = findClearSpot(spline: spline, clearance: clearance, fractions: [0.92, 0.06, 0.20], dist: halfW + 24, halfExtent: 8) {
            var tower = MeshAccumulator()
            tower.addCylinderY(center: spot.pos + SIMD3<Float>(0, 18, 0), radius: 3.4, height: 36, sides: 10)
            tower.addCylinderY(center: spot.pos + SIMD3<Float>(0, 32, 0), radius: 5.5, height: 3.2, sides: 12)
            if let e = tower.makeEntity(named: "SakhirTower", material: TrackSurfaceLibrary.facade(tint: UIColor(red: 0.92, green: 0.86, blue: 0.76, alpha: 1), emissive: isNight)) {
                root.addChild(e)
            }
        }
    }

    // MARK: - 7. Jeddah (Red Sea Corniche)

    private static func buildJeddah(
        to root: Entity,
        detailRoot: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        clearance: TrackClearance,
        seed: UInt64
    ) {
        EnvironmentPropsLibrary.addHarbourSystem(
            to: root,
            detailRoot: detailRoot,
            spline: spline,
            clearance: clearance,
            anchorFraction: 0.50,
            deepColor: UIColor(red: 0.03, green: 0.14, blue: 0.26, alpha: 1),
            shallowColor: UIColor(red: 0.06, green: 0.24, blue: 0.36, alpha: 1),
            isNight: true,
            yachtCount: 4,
            seed: seed
        )
    }

    // MARK: - 8. Las Vegas (Neon Sphere & Strip Casinos)

    private static func buildLasVegas(
        to root: Entity,
        detailRoot: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        clearance: TrackClearance
    ) {
        if let spot = findClearSpot(spline: spline, clearance: clearance, fractions: [0.28, 0.42, 0.65], dist: halfW + 30, halfExtent: 16) {
            let sphereMat = TrackSurfaceLibrary.lampEmissive(tint: UIColor(red: 0.92, green: 0.26, blue: 0.78, alpha: 1))
            let sphere = ModelEntity(mesh: MeshResource.generateSphere(radius: 13.5), materials: [sphereMat])
            sphere.position = spot.pos + SIMD3<Float>(0, 12.0, 0)
            sphere.name = "VegasSphere"
            root.addChild(sphere)
        }
    }

    // MARK: - 9. Baku (Caspian Sea + Flame Towers + Old City Wall)

    private static func buildBaku(
        to root: Entity,
        detailRoot: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        clearance: TrackClearance,
        seed: UInt64
    ) {
        EnvironmentPropsLibrary.addHarbourSystem(
            to: root,
            detailRoot: detailRoot,
            spline: spline,
            clearance: clearance,
            anchorFraction: 0.85,
            deepColor: UIColor(red: 0.07, green: 0.28, blue: 0.42, alpha: 1),
            shallowColor: UIColor(red: 0.14, green: 0.42, blue: 0.52, alpha: 1),
            isNight: false,
            yachtCount: 3,
            seed: seed
        )

        // Old City sandstone fortress wall.
        if let spot = findClearSpot(spline: spline, clearance: clearance, fractions: [0.38, 0.48, 0.56], dist: halfW + 14, halfExtent: 12) {
            var wall = MeshAccumulator()
            wall.addBox(center: spot.pos + SIMD3<Float>(0, 4.5, 0), size: SIMD3<Float>(4.0, 9.0, 28.0), yaw: spot.yaw)
            wall.addCylinderY(center: spot.pos + spot.tangent * 13 + SIMD3<Float>(0, 6.0, 0), radius: 3.2, height: 12, sides: 10)
            wall.addCylinderY(center: spot.pos - spot.tangent * 13 + SIMD3<Float>(0, 6.0, 0), radius: 3.2, height: 12, sides: 10)
            if let e = wall.makeEntity(named: "BakuOldCityWall", material: TrackSurfaceLibrary.concrete(tint: UIColor(red: 0.78, green: 0.67, blue: 0.50, alpha: 1))) {
                root.addChild(e)
            }
        }
    }

    // MARK: - 10. Melbourne (Albert Park Lake)

    private static func buildMelbourne(to root: Entity, spline: TrackSpline, clearance: TrackClearance, isNight: Bool) {
        EnvironmentPropsLibrary.addLakeOrWaterPocket(
            to: root,
            spline: spline,
            clearance: clearance,
            center: spline.boundsCenter,
            radiusX: spline.boundsRadius * 0.45,
            radiusZ: spline.boundsRadius * 0.35,
            deepColor: UIColor(red: 0.08, green: 0.34, blue: 0.48, alpha: 1),
            shallowColor: UIColor(red: 0.62, green: 0.60, blue: 0.52, alpha: 1),
            isNight: isNight
        )
    }

    // MARK: - 11. Montreal (St. Lawrence River / Rowing Basin)

    private static func buildMontreal(
        to root: Entity,
        detailRoot: Entity,
        spline: TrackSpline,
        halfW: Float,
        clearance: TrackClearance,
        seed: UInt64,
        isNight: Bool
    ) {
        EnvironmentPropsLibrary.addHarbourSystem(
            to: root,
            detailRoot: detailRoot,
            spline: spline,
            clearance: clearance,
            anchorFraction: 0.35,
            deepColor: UIColor(red: 0.07, green: 0.30, blue: 0.48, alpha: 1),
            shallowColor: UIColor(red: 0.14, green: 0.44, blue: 0.56, alpha: 1),
            isNight: isNight,
            yachtCount: 2,
            seed: seed
        )
    }

    // MARK: - 12. Zandvoort (North Sea & Coastal Dunes)

    private static func buildZandvoort(
        to root: Entity,
        detailRoot: Entity,
        spline: TrackSpline,
        halfW: Float,
        clearance: TrackClearance,
        seed: UInt64
    ) {
        EnvironmentPropsLibrary.addHarbourSystem(
            to: root,
            detailRoot: detailRoot,
            spline: spline,
            clearance: clearance,
            anchorFraction: 0.45,
            deepColor: UIColor(red: 0.09, green: 0.30, blue: 0.42, alpha: 1),
            shallowColor: UIColor(red: 0.18, green: 0.44, blue: 0.50, alpha: 1),
            isNight: false,
            yachtCount: 0,
            seed: seed
        )
    }

    // MARK: - 13. Austin (COTA Observation Tower)

    private static func buildAustin(
        to root: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        clearance: TrackClearance
    ) {
        if let spot = findClearSpot(spline: spline, clearance: clearance, fractions: [0.55, 0.65, 0.45], dist: halfW + 24, halfExtent: 8) {
            var tower = MeshAccumulator()
            tower.addCylinderY(center: spot.pos + SIMD3<Float>(0, 21, 0), radius: 1.6, height: 42, sides: 10)
            tower.addCylinderY(center: spot.pos + SIMD3<Float>(0, 34, 0), radius: 5.2, height: 2.6, sides: 14)
            if let e = tower.makeEntity(named: "COTATower", material: TrackSurfaceLibrary.accent(tint: UIColor(red: 0.85, green: 0.12, blue: 0.16, alpha: 1))) {
                root.addChild(e)
            }
        }
    }

    // MARK: - 14. Mexico City (Foro Sol Stadium)

    private static func buildMexico(
        to root: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        clearance: TrackClearance
    ) {
        if let spot = findClearSpot(spline: spline, clearance: clearance, fractions: [0.80, 0.72, 0.64], dist: halfW + 24, halfExtent: 16) {
            var bowl = MeshAccumulator()
            bowl.addBox(center: spot.pos + SIMD3<Float>(0, 5.5, 0), size: SIMD3<Float>(12, 11, 34), yaw: spot.yaw)
            if let e = bowl.makeEntity(named: "ForoSolBowl", material: TrackSurfaceLibrary.concrete(tint: UIColor(red: 0.62, green: 0.58, blue: 0.54, alpha: 1))) {
                root.addChild(e)
            }
        }
    }

    // MARK: - 15. Monza (Royal Park Pavilions & Historic Banking Embankment)

    private static func buildMonza(
        to root: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        clearance: TrackClearance
    ) {
        if let spot = findClearSpot(spline: spline, clearance: clearance, fractions: [0.40, 0.52, 0.68], dist: halfW + 22, halfExtent: 14) {
            var villa = MeshAccumulator()
            villa.addBox(center: spot.pos + SIMD3<Float>(0, 4.5, 0), size: SIMD3<Float>(14, 9, 26), yaw: spot.yaw)
            if let e = villa.makeEntity(named: "MonzaPavilion", material: TrackSurfaceLibrary.facade(tint: UIColor(red: 0.90, green: 0.80, blue: 0.64, alpha: 1))) {
                root.addChild(e)
            }
        }
    }

    // MARK: - 16. Spa-Francorchamps (Ardennes Chalet & Forest)

    private static func buildSpa(
        to root: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        clearance: TrackClearance
    ) {
        if let spot = findClearSpot(spline: spline, clearance: clearance, fractions: [0.22, 0.30, 0.48], dist: halfW + 22, halfExtent: 12) {
            var chalet = MeshAccumulator()
            chalet.addBox(center: spot.pos + SIMD3<Float>(0, 4.0, 0), size: SIMD3<Float>(14, 8, 22), yaw: spot.yaw)
            if let e = chalet.makeEntity(named: "SpaChalet", material: TrackSurfaceLibrary.concrete(tint: UIColor(red: 0.42, green: 0.34, blue: 0.28, alpha: 1))) {
                root.addChild(e)
            }
        }
    }

    // MARK: - 17. Silverstone (The Wing Paddock Landmark)

    private static func buildSilverstone(
        to root: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        clearance: TrackClearance
    ) {
        if let spot = findClearSpot(spline: spline, clearance: clearance, fractions: [0.36, 0.50, 0.66], dist: halfW + 22, halfExtent: 15) {
            var wing = MeshAccumulator()
            wing.addBox(center: spot.pos + SIMD3<Float>(0, 5.5, 0), size: SIMD3<Float>(14, 11, 32), yaw: spot.yaw)
            if let e = wing.makeEntity(named: "SilverstoneWing", material: TrackSurfaceLibrary.concrete(tint: UIColor(white: 0.76, alpha: 1))) {
                root.addChild(e)
            }
        }
    }

    // MARK: - 18. Austria (Red Bull Ring Styrian Pavilion)

    private static func buildAustria(
        to root: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        clearance: TrackClearance
    ) {
        if let spot = findClearSpot(spline: spline, clearance: clearance, fractions: [0.35, 0.55, 0.72], dist: halfW + 22, halfExtent: 12) {
            var wing = MeshAccumulator()
            wing.addBox(center: spot.pos + SIMD3<Float>(0, 5.0, 0), size: SIMD3<Float>(14, 10, 22), yaw: spot.yaw)
            if let e = wing.makeEntity(named: "SpielbergPavilion", material: TrackSurfaceLibrary.accent(tint: UIColor(red: 0.14, green: 0.22, blue: 0.46, alpha: 1))) {
                root.addChild(e)
            }
        }
    }

    // MARK: - 19. Shanghai (Twin Paddock Skybridge)

    private static func buildShanghai(
        to root: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        clearance: TrackClearance
    ) {
        if let spot = findClearSpot(spline: spline, clearance: clearance, fractions: [0.30, 0.45, 0.60], dist: halfW + 24, halfExtent: 14) {
            var towers = MeshAccumulator()
            towers.addBox(center: spot.pos - spot.tangent * 9 + SIMD3<Float>(0, 11, 0), size: SIMD3<Float>(8, 22, 8), yaw: spot.yaw)
            towers.addBox(center: spot.pos + spot.tangent * 9 + SIMD3<Float>(0, 11, 0), size: SIMD3<Float>(8, 22, 8), yaw: spot.yaw)
            towers.addBox(center: spot.pos + SIMD3<Float>(0, 19, 0), size: SIMD3<Float>(6, 4, 24), yaw: spot.yaw)
            if let e = towers.makeEntity(named: "ShanghaiTowers", material: TrackSurfaceLibrary.tintedGlass(emissive: false)) {
                root.addChild(e)
            }
        }
    }

    // MARK: - 20. Brazil (Interlagos Lake)

    private static func buildBrazil(to root: Entity, spline: TrackSpline, clearance: TrackClearance, isNight: Bool) {
        EnvironmentPropsLibrary.addLakeOrWaterPocket(
            to: root,
            spline: spline,
            clearance: clearance,
            center: spline.boundsCenter + SIMD3<Float>(spline.boundsRadius * 0.9, 0, -spline.boundsRadius * 0.6),
            radiusX: 38,
            radiusZ: 28,
            deepColor: UIColor(red: 0.08, green: 0.34, blue: 0.44, alpha: 1),
            shallowColor: UIColor(red: 0.52, green: 0.58, blue: 0.46, alpha: 1),
            isNight: isNight
        )
    }

    // MARK: - 21. Qatar (Lusail Floodlit Pavilion)

    private static func buildQatar(
        to root: Entity,
        detailRoot: Entity,
        spline: TrackSpline,
        halfW: Float,
        profile: CircuitEnvironmentProfile,
        clearance: TrackClearance
    ) {
        if let spot = findClearSpot(spline: spline, clearance: clearance, fractions: [0.32, 0.50, 0.68], dist: halfW + 24, halfExtent: 14) {
            var pavilion = MeshAccumulator()
            pavilion.addBox(center: spot.pos + SIMD3<Float>(0, 7, 0), size: SIMD3<Float>(14, 14, 26), yaw: spot.yaw)
            if let e = pavilion.makeEntity(named: "LusailPavilion", material: TrackSurfaceLibrary.facade(tint: UIColor(red: 0.86, green: 0.76, blue: 0.58, alpha: 1), emissive: true)) {
                root.addChild(e)
            }
        }
    }

    // MARK: - 22. Spain (Barcelona Catalan Ridge)

    private static func buildBarcelona(to root: Entity, spline: TrackSpline, halfW: Float, clearance: TrackClearance) {
        if let spot = findClearSpot(spline: spline, clearance: clearance, fractions: [0.35, 0.55], dist: halfW + 24, halfExtent: 14) {
            var ridge = MeshAccumulator()
            ridge.addBox(center: spot.pos + SIMD3<Float>(0, 5, 0), size: SIMD3<Float>(14, 10, 24), yaw: spot.yaw)
            if let e = ridge.makeEntity(named: "CatalunyaPavilion", material: TrackSurfaceLibrary.concrete(tint: UIColor(red: 0.76, green: 0.70, blue: 0.60, alpha: 1))) {
                root.addChild(e)
            }
        }
    }

    // MARK: - 23. Hungary (Hungaroring Bowl)

    private static func buildHungary(to root: Entity, spline: TrackSpline, halfW: Float, clearance: TrackClearance) {
        if let spot = findClearSpot(spline: spline, clearance: clearance, fractions: [0.34, 0.58], dist: halfW + 22, halfExtent: 12) {
            var tower = MeshAccumulator()
            tower.addBox(center: spot.pos + SIMD3<Float>(0, 7, 0), size: SIMD3<Float>(10, 14, 14), yaw: spot.yaw)
            if let e = tower.makeEntity(named: "HungaroringTower", material: TrackSurfaceLibrary.concrete(tint: UIColor(white: 0.80, alpha: 1))) {
                root.addChild(e)
            }
        }
    }

    // MARK: - 24. Madrid (Madring Exhibition Halls)

    private static func buildMadrid(to root: Entity, spline: TrackSpline, halfW: Float, clearance: TrackClearance) {
        if let spot = findClearSpot(spline: spline, clearance: clearance, fractions: [0.25, 0.45, 0.65], dist: halfW + 24, halfExtent: 16) {
            var hall = MeshAccumulator()
            hall.addBox(center: spot.pos + SIMD3<Float>(0, 6, 0), size: SIMD3<Float>(18, 12, 32), yaw: spot.yaw)
            if let e = hall.makeEntity(named: "MadringHall", material: TrackSurfaceLibrary.facade(tint: UIColor(red: 0.78, green: 0.78, blue: 0.80, alpha: 1))) {
                root.addChild(e)
            }
        }
    }

    // MARK: - Helper

    private static func findClearSpot(
        spline: TrackSpline,
        clearance: TrackClearance,
        fractions: [Float],
        dist: Float,
        halfExtent: Float
    ) -> (pos: SIMD3<Float>, yaw: Float, tangent: SIMD3<Float>)? {
        for f in fractions {
            let s = spline.sample(at: f)
            let yaw = atan2(s.tangent.x, s.tangent.z)
            for side in [-1.0 as Float, 1.0 as Float] {
                if side > 0 && TrackClearance.isPitZone(f) { continue }
                let pos = s.position + s.right * (side * dist)
                if clearance.isOrientedBoxClear(center: pos, halfWidth: halfExtent, halfDepth: halfExtent, yaw: yaw, extraMargin: 4.5) {
                    return (pos, yaw, s.tangent)
                }
            }
        }
        return nil
    }
}
