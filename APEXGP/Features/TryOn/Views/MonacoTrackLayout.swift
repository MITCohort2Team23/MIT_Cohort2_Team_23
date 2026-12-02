//
//  MonacoTrackLayout.swift
//  f1
//
//  Dedicated Circuit de Monaco racing layout and section landmarks.
//

import Foundation
import simd

enum MonacoTrackLayout {
    static let turnCount = 19
    static let routeScaleX: Float = 210.0
    static let routeScaleZ: Float = 155.0

    // Approximate editorial 3D layout derived from the public FIA circuit map:
    // it preserves the working world-scale route and 19-turn sequence while the
    // named positions below improve the recognisability of the key corners.
    static let routeControlPoints: [SIMD3<Float>] = [
        // Anthony Noghes / start-finish release, then clockwise toward Rascasse
        p(0.66, 0.74), p(0.62, 0.78), p(0.56, 0.82),
        p(0.50, 0.84), p(0.46, 0.82), // Rascasse
        p(0.41, 0.78), p(0.36, 0.74), p(0.31, 0.70),
        p(0.27, 0.67), p(0.23, 0.63), // Swimming Pool
        p(0.18, 0.60), p(0.15, 0.56), p(0.14, 0.50),
        p(0.13, 0.45), p(0.12, 0.40), // Tabac / Nouvelle Chicane
        p(0.13, 0.34), p(0.16, 0.29), p(0.20, 0.24),
        p(0.25, 0.20), p(0.31, 0.17),
        p(0.36, 0.14), p(0.40, 0.11), p(0.44, 0.10), // tunnel exit / Portier
        p(0.49, 0.12), p(0.54, 0.15),
        p(0.58, 0.18), p(0.62, 0.20), p(0.64, 0.23),
        p(0.63, 0.27), p(0.59, 0.29), p(0.55, 0.30), // tighter Fairmont hairpin
        p(0.57, 0.31),
        p(0.52, 0.34), p(0.47, 0.36), // Mirabeau
        p(0.46, 0.40), p(0.49, 0.44),
        p(0.54, 0.48), p(0.59, 0.50), // Casino / Massenet
        p(0.64, 0.51), p(0.69, 0.54), p(0.74, 0.58),
        p(0.78, 0.62), p(0.80, 0.67), // Beau Rivage
        p(0.79, 0.72), p(0.76, 0.76),
        p(0.72, 0.78), p(0.68, 0.77), // Sainte Devote
        p(0.66, 0.74)
    ]

    enum Section: String, CaseIterable {
        case saintDevote = "Sainte-Devote"
        case beauRivage = "Beau Rivage"
        case massenet = "Massenet"
        case casino = "Casino Square"
        case mirabeau = "Mirabeau"
        case fairmont = "Fairmont Hairpin"
        case portier = "Portier"
        case tunnel = "Tunnel"
        case nouvelleChicane = "Nouvelle Chicane"
        case tabac = "Tabac"
        case swimmingPool = "Swimming Pool"
        case rascasse = "Rascasse"
        case anthonyNoghes = "Anthony Noghes"
    }

    static let sectionFractions: [Section: Float] = [
        .anthonyNoghes: 0.00,
        .rascasse: 0.09,
        .swimmingPool: 0.21,
        .tabac: 0.27,
        .nouvelleChicane: 0.31,
        .tunnel: 0.39,
        .portier: 0.44,
        .fairmont: 0.55,
        .mirabeau: 0.60,
        .casino: 0.67,
        .massenet: 0.71,
        .beauRivage: 0.82,
        .saintDevote: 0.92
    ]

    static var routePointCount: Int { routeControlPoints.count }

    private static func p(_ x: Double, _ z: Double) -> SIMD3<Float> {
        SIMD3<Float>((Float(x) - 0.5) * routeScaleX, 0, (Float(z) - 0.5) * routeScaleZ)
    }
}
