//
//  CircuitEnvironmentCatalog.swift
//  f1
//
//  Per-circuit visual identity for the RealityKit race simulation.
//  Every value here is presentation-only: it never touches lap timing,
//  tyre wear, pit strategy or race progression.
//

import Foundation
import RealityKit
import UIKit

// MARK: - Presentation Enums

enum TrackTimeOfDay {
    case day
    case sunset
    case night
    case floodlit
}

enum RunoffKind {
    case gravel
    case asphalt
    case grass
    case sand
    case concrete
}

enum SceneryKind {
    case parkland
    case forest
    case alpine
    case desert
    case coastal
    case street
    case urban
    case marina
}

enum BarrierStyle {
    case armco
    case tecpro
    case concrete
}

enum RenderQuality: String {
    case high
    case balanced
    case performance

    /// Conservative device-based starting point. The scene can still drop
    /// detail at runtime if frame pacing degrades.
    static var recommended: RenderQuality {
        #if targetEnvironment(simulator)
        return .balanced
        #else
        let memory = ProcessInfo.processInfo.physicalMemory
        if memory < 4 * 1_024 * 1_024 * 1_024 { return .performance }
        if memory < 6 * 1_024 * 1_024 * 1_024 { return .balanced }
        return .high
        #endif
    }

    var sceneryMultiplier: Float {
        switch self {
        case .high:        return 1.0
        case .balanced:    return 0.72
        case .performance: return 0.45
        }
    }
}

// MARK: - Profile

struct CircuitEnvironmentProfile {
    let id: String
    let timeOfDay: TrackTimeOfDay

    // Sky / atmosphere
    let skyTop: UIColor
    let skyHorizon: UIColor
    let groundHaze: UIColor
    let cloudCover: Float
    let sunColor: UIColor
    let sunIntensity: Float
    let sunElevation: Float        // degrees above horizon
    let sunAzimuth: Float          // degrees around Y
    let ambientColor: UIColor
    let fillIntensity: Float
    let rimColor: UIColor
    let rimIntensity: Float
    let exposure: Float

    // Ground / track surroundings
    let runoff: RunoffKind
    let runoffColor: UIColor
    let groundColor: UIColor
    let scenery: SceneryKind
    let sceneryPrimary: UIColor
    let scenerySecondary: UIColor
    let barrierStyle: BarrierStyle
    let barrierAccent: UIColor
    let grandstandAccent: UIColor

    // Scene dressing
    let treeDensity: Float
    let citySkyline: Bool
    let mountainBackdrop: Bool
    let palmTrees: Bool
    let floodlights: Bool
    let water: Bool
}

// MARK: - Catalog

enum CircuitEnvironmentCatalog {

    static var fallback: CircuitEnvironmentProfile { profiles["australia"]! }

    static func profile(for circuit: CircuitData) -> CircuitEnvironmentProfile {
        profiles[circuit.id] ?? profiles["australia"]!
    }

    private static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> UIColor {
        UIColor(red: r / 255, green: g / 255, blue: b / 255, alpha: 1)
    }

    // swiftlint:disable:next function_body_length
    private static let profiles: [String: CircuitEnvironmentProfile] = {
        var p: [String: CircuitEnvironmentProfile] = [:]

        func add(
            _ id: String,
            time: TrackTimeOfDay,
            skyTop: UIColor,
            skyHorizon: UIColor,
            groundHaze: UIColor,
            clouds: Float,
            sun: UIColor,
            sunIntensity: Float,
            elevation: Float,
            azimuth: Float,
            ambient: UIColor,
            fill: Float,
            rim: UIColor,
            rimIntensity: Float,
            exposure: Float,
            runoff: RunoffKind,
            runoffColor: UIColor,
            ground: UIColor,
            scenery: SceneryKind,
            primary: UIColor,
            secondary: UIColor,
            barrier: BarrierStyle,
            barrierAccent: UIColor,
            standAccent: UIColor,
            trees: Float,
            city: Bool,
            mountains: Bool,
            palms: Bool,
            floodlights: Bool,
            water: Bool
        ) {
            p[id] = CircuitEnvironmentProfile(
                id: id,
                timeOfDay: time,
                skyTop: skyTop,
                skyHorizon: skyHorizon,
                groundHaze: groundHaze,
                cloudCover: clouds,
                sunColor: sun,
                sunIntensity: sunIntensity,
                sunElevation: elevation,
                sunAzimuth: azimuth,
                ambientColor: ambient,
                fillIntensity: fill,
                rimColor: rim,
                rimIntensity: rimIntensity,
                exposure: exposure,
                runoff: runoff,
                runoffColor: runoffColor,
                groundColor: ground,
                scenery: scenery,
                sceneryPrimary: primary,
                scenerySecondary: secondary,
                barrierStyle: barrier,
                barrierAccent: barrierAccent,
                grandstandAccent: standAccent,
                treeDensity: trees,
                citySkyline: city,
                mountainBackdrop: mountains,
                palmTrees: palms,
                floodlights: floodlights,
                water: water
            )
        }

        // Australia — Albert Park, fresh parkland morning.
        add("australia", time: .day,
            skyTop: rgb(56, 130, 212), skyHorizon: rgb(181, 217, 240), groundHaze: rgb(126, 150, 126),
            clouds: 0.42, sun: rgb(255, 246, 226), sunIntensity: 2250, elevation: 48, azimuth: 132,
            ambient: rgb(176, 198, 220), fill: 900, rim: rgb(255, 232, 196), rimIntensity: 620, exposure: 0.0,
            runoff: .gravel, runoffColor: rgb(156, 146, 122), ground: rgb(56, 104, 52),
            scenery: .parkland, primary: rgb(42, 92, 50), secondary: rgb(96, 134, 58),
            barrier: .armco, barrierAccent: rgb(205, 28, 38), standAccent: rgb(24, 86, 156),
            trees: 1.0, city: false, mountains: false, palms: false, floodlights: false, water: true)

        // China — Shanghai, hazy overcast parkland.
        add("china", time: .day,
            skyTop: rgb(111, 145, 174), skyHorizon: rgb(197, 209, 214), groundHaze: rgb(140, 153, 148),
            clouds: 0.72, sun: rgb(246, 244, 235), sunIntensity: 1750, elevation: 42, azimuth: 110,
            ambient: rgb(178, 190, 198), fill: 980, rim: rgb(232, 238, 240), rimIntensity: 480, exposure: -0.1,
            runoff: .gravel, runoffColor: rgb(148, 141, 124), ground: rgb(63, 103, 57),
            scenery: .parkland, primary: rgb(45, 88, 48), secondary: rgb(105, 132, 62),
            barrier: .armco, barrierAccent: rgb(196, 30, 40), standAccent: rgb(184, 36, 44),
            trees: 0.85, city: false, mountains: false, palms: false, floodlights: false, water: false)

        // Japan — Suzuka, bright forest hills.
        add("japan", time: .day,
            skyTop: rgb(48, 122, 205), skyHorizon: rgb(190, 221, 240), groundHaze: rgb(104, 136, 110),
            clouds: 0.30, sun: rgb(255, 249, 233), sunIntensity: 2200, elevation: 52, azimuth: 155,
            ambient: rgb(178, 202, 216), fill: 860, rim: rgb(255, 236, 200), rimIntensity: 600, exposure: 0.05,
            runoff: .gravel, runoffColor: rgb(165, 154, 128), ground: rgb(37, 86, 45),
            scenery: .forest, primary: rgb(27, 70, 38), secondary: rgb(62, 106, 45),
            barrier: .armco, barrierAccent: rgb(210, 35, 45), standAccent: rgb(30, 92, 160),
            trees: 1.25, city: false, mountains: true, palms: false, floodlights: false, water: false)

        // Bahrain — Sakhir, floodlit desert night.
        add("bahrain", time: .night,
            skyTop: rgb(5, 10, 26), skyHorizon: rgb(48, 40, 62), groundHaze: rgb(34, 30, 38),
            clouds: 0.08, sun: rgb(193, 211, 255), sunIntensity: 320, elevation: 58, azimuth: 250,
            ambient: rgb(86, 97, 135), fill: 520, rim: rgb(255, 206, 156), rimIntensity: 440, exposure: 0.35,
            runoff: .sand, runoffColor: rgb(158, 139, 106), ground: rgb(86, 73, 52),
            scenery: .desert, primary: rgb(80, 65, 44), secondary: rgb(116, 94, 58),
            barrier: .tecpro, barrierAccent: rgb(214, 44, 48), standAccent: rgb(198, 148, 38),
            trees: 0.28, city: false, mountains: false, palms: true, floodlights: true, water: false)

        // Saudi Arabia — Jeddah, fast floodlit street circuit.
        add("saudi-arabia", time: .floodlit,
            skyTop: rgb(7, 14, 30), skyHorizon: rgb(57, 48, 68), groundHaze: rgb(38, 36, 44),
            clouds: 0.06, sun: rgb(186, 207, 255), sunIntensity: 340, elevation: 55, azimuth: 220,
            ambient: rgb(82, 96, 132), fill: 560, rim: rgb(255, 214, 166), rimIntensity: 520, exposure: 0.42,
            runoff: .concrete, runoffColor: rgb(104, 103, 106), ground: rgb(88, 78, 58),
            scenery: .street, primary: rgb(70, 74, 86), secondary: rgb(118, 120, 126),
            barrier: .concrete, barrierAccent: rgb(220, 44, 48), standAccent: rgb(34, 110, 170),
            trees: 0.20, city: true, mountains: false, palms: true, floodlights: true, water: false)

        // Miami — tropical, bright, pastel.
        add("miami", time: .day,
            skyTop: rgb(46, 137, 207), skyHorizon: rgb(214, 233, 238), groundHaze: rgb(143, 169, 150),
            clouds: 0.48, sun: rgb(255, 250, 236), sunIntensity: 2320, elevation: 55, azimuth: 130,
            ambient: rgb(188, 210, 222), fill: 900, rim: rgb(255, 228, 198), rimIntensity: 640, exposure: 0.05,
            runoff: .asphalt, runoffColor: rgb(109, 112, 118), ground: rgb(57, 111, 63),
            scenery: .marina, primary: rgb(38, 102, 76), secondary: rgb(214, 140, 162),
            barrier: .tecpro, barrierAccent: rgb(32, 156, 156), standAccent: rgb(228, 82, 134),
            trees: 0.74, city: true, mountains: false, palms: true, floodlights: false, water: true)

        // Canada — Montreal, island parkland.
        add("canada", time: .day,
            skyTop: rgb(61, 124, 196), skyHorizon: rgb(191, 218, 233), groundHaze: rgb(126, 150, 132),
            clouds: 0.56, sun: rgb(255, 247, 231), sunIntensity: 2080, elevation: 44, azimuth: 145,
            ambient: rgb(174, 197, 214), fill: 900, rim: rgb(255, 234, 204), rimIntensity: 560, exposure: 0.0,
            runoff: .grass, runoffColor: rgb(80, 120, 65), ground: rgb(49, 99, 54),
            scenery: .parkland, primary: rgb(38, 84, 46), secondary: rgb(94, 129, 57),
            barrier: .armco, barrierAccent: rgb(204, 34, 44), standAccent: rgb(188, 40, 48),
            trees: 1.05, city: false, mountains: false, palms: false, floodlights: false, water: true)

        // Monaco — Mediterranean street circuit.
        add("monaco", time: .sunset,
            skyTop: rgb(62, 118, 184), skyHorizon: rgb(248, 186, 138), groundHaze: rgb(156, 142, 130),
            clouds: 0.24, sun: rgb(255, 210, 160), sunIntensity: 2000, elevation: 20, azimuth: 235,
            ambient: rgb(182, 178, 182), fill: 860, rim: rgb(255, 196, 142), rimIntensity: 760, exposure: 0.12,
            runoff: .concrete, runoffColor: rgb(132, 129, 126), ground: rgb(92, 96, 88),
            scenery: .marina, primary: rgb(74, 97, 88), secondary: rgb(150, 146, 132),
            barrier: .armco, barrierAccent: rgb(206, 38, 44), standAccent: rgb(224, 72, 72),
            trees: 0.30, city: true, mountains: true, palms: true, floodlights: false, water: true)

        // Spain — Barcelona, hot dry parkland.
        add("spain", time: .day,
            skyTop: rgb(43, 126, 208), skyHorizon: rgb(206, 226, 238), groundHaze: rgb(151, 157, 130),
            clouds: 0.20, sun: rgb(255, 247, 224), sunIntensity: 2450, elevation: 62, azimuth: 150,
            ambient: rgb(190, 202, 210), fill: 860, rim: rgb(255, 230, 186), rimIntensity: 600, exposure: 0.05,
            runoff: .gravel, runoffColor: rgb(171, 156, 126), ground: rgb(96, 118, 60),
            scenery: .parkland, primary: rgb(74, 104, 50), secondary: rgb(128, 140, 62),
            barrier: .armco, barrierAccent: rgb(210, 36, 44), standAccent: rgb(30, 94, 168),
            trees: 0.62, city: false, mountains: true, palms: false, floodlights: false, water: false)

        // Austria — Spielberg, alpine forests.
        add("austria", time: .day,
            skyTop: rgb(35, 115, 195), skyHorizon: rgb(187, 218, 234), groundHaze: rgb(96, 128, 102),
            clouds: 0.38, sun: rgb(255, 248, 228), sunIntensity: 2180, elevation: 50, azimuth: 165,
            ambient: rgb(170, 194, 208), fill: 820, rim: rgb(255, 236, 198), rimIntensity: 580, exposure: 0.0,
            runoff: .gravel, runoffColor: rgb(161, 150, 125), ground: rgb(39, 88, 45),
            scenery: .alpine, primary: rgb(24, 66, 36), secondary: rgb(58, 102, 44),
            barrier: .armco, barrierAccent: rgb(208, 32, 42), standAccent: rgb(34, 92, 156),
            trees: 1.4, city: false, mountains: true, palms: false, floodlights: false, water: false)

        // Great Britain — Silverstone, changeable overcast.
        add("great-britain", time: .day,
            skyTop: rgb(98, 133, 166), skyHorizon: rgb(192, 205, 212), groundHaze: rgb(130, 146, 134),
            clouds: 0.80, sun: rgb(246, 246, 240), sunIntensity: 1680, elevation: 38, azimuth: 125,
            ambient: rgb(174, 190, 200), fill: 1020, rim: rgb(230, 236, 240), rimIntensity: 480, exposure: -0.08,
            runoff: .gravel, runoffColor: rgb(152, 145, 126), ground: rgb(62, 104, 56),
            scenery: .parkland, primary: rgb(44, 88, 46), secondary: rgb(100, 129, 60),
            barrier: .armco, barrierAccent: rgb(202, 34, 44), standAccent: rgb(196, 42, 48),
            trees: 0.85, city: false, mountains: false, palms: false, floodlights: false, water: false)

        // Belgium — Spa, dark Ardennes forest.
        add("belgium", time: .day,
            skyTop: rgb(70, 112, 154), skyHorizon: rgb(175, 197, 207), groundHaze: rgb(98, 122, 104),
            clouds: 0.68, sun: rgb(244, 245, 236), sunIntensity: 1820, elevation: 35, azimuth: 175,
            ambient: rgb(158, 180, 190), fill: 950, rim: rgb(226, 234, 236), rimIntensity: 500, exposure: -0.05,
            runoff: .gravel, runoffColor: rgb(142, 136, 118), ground: rgb(32, 74, 42),
            scenery: .forest, primary: rgb(20, 56, 34), secondary: rgb(47, 88, 42),
            barrier: .armco, barrierAccent: rgb(202, 32, 42), standAccent: rgb(190, 36, 44),
            trees: 1.5, city: false, mountains: true, palms: false, floodlights: false, water: false)

        // Hungary — Hungaroring, hot green bowl.
        add("hungary", time: .day,
            skyTop: rgb(53, 130, 206), skyHorizon: rgb(204, 225, 236), groundHaze: rgb(146, 156, 124),
            clouds: 0.18, sun: rgb(255, 247, 220), sunIntensity: 2500, elevation: 60, azimuth: 145,
            ambient: rgb(194, 206, 208), fill: 840, rim: rgb(255, 228, 180), rimIntensity: 610, exposure: 0.05,
            runoff: .gravel, runoffColor: rgb(169, 154, 122), ground: rgb(89, 116, 57),
            scenery: .parkland, primary: rgb(66, 100, 48), secondary: rgb(126, 138, 60),
            barrier: .armco, barrierAccent: rgb(208, 36, 44), standAccent: rgb(30, 92, 164),
            trees: 0.68, city: false, mountains: false, palms: false, floodlights: false, water: false)

        // Netherlands — Zandvoort, coastal dunes.
        add("netherlands", time: .day,
            skyTop: rgb(61, 130, 196), skyHorizon: rgb(202, 222, 232), groundHaze: rgb(160, 164, 140),
            clouds: 0.52, sun: rgb(255, 248, 230), sunIntensity: 2100, elevation: 42, azimuth: 138,
            ambient: rgb(182, 200, 212), fill: 940, rim: rgb(255, 234, 198), rimIntensity: 580, exposure: 0.0,
            runoff: .sand, runoffColor: rgb(188, 174, 139), ground: rgb(104, 122, 70),
            scenery: .coastal, primary: rgb(84, 108, 56), secondary: rgb(174, 166, 114),
            barrier: .armco, barrierAccent: rgb(204, 36, 44), standAccent: rgb(228, 112, 36),
            trees: 0.44, city: false, mountains: false, palms: false, floodlights: false, water: true)

        // Italy — Monza, royal park, hard sunlight.
        add("italy", time: .day,
            skyTop: rgb(39, 124, 210), skyHorizon: rgb(202, 225, 240), groundHaze: rgb(150, 155, 126),
            clouds: 0.22, sun: rgb(255, 249, 226), sunIntensity: 2400, elevation: 57, azimuth: 152,
            ambient: rgb(190, 202, 212), fill: 880, rim: rgb(255, 230, 190), rimIntensity: 600, exposure: 0.05,
            runoff: .gravel, runoffColor: rgb(162, 151, 124), ground: rgb(55, 104, 52),
            scenery: .parkland, primary: rgb(42, 91, 47), secondary: rgb(106, 133, 59),
            barrier: .armco, barrierAccent: rgb(210, 34, 44), standAccent: rgb(206, 38, 48),
            trees: 1.1, city: false, mountains: false, palms: false, floodlights: false, water: false)

        // Azerbaijan — Baku, old-city walls and Caspian light.
        add("azerbaijan", time: .day,
            skyTop: rgb(58, 128, 196), skyHorizon: rgb(206, 222, 226), groundHaze: rgb(146, 151, 145),
            clouds: 0.26, sun: rgb(255, 246, 224), sunIntensity: 2220, elevation: 49, azimuth: 118,
            ambient: rgb(178, 194, 204), fill: 920, rim: rgb(255, 228, 190), rimIntensity: 600, exposure: 0.0,
            runoff: .concrete, runoffColor: rgb(129, 126, 120), ground: rgb(120, 116, 96),
            scenery: .street, primary: rgb(122, 98, 74), secondary: rgb(160, 140, 112),
            barrier: .concrete, barrierAccent: rgb(198, 36, 42), standAccent: rgb(34, 100, 164),
            trees: 0.34, city: true, mountains: false, palms: false, floodlights: false, water: true)

        // Singapore — Marina Bay, humid floodlit night race.
        add("singapore", time: .floodlit,
            skyTop: rgb(5, 11, 24), skyHorizon: rgb(53, 46, 64), groundHaze: rgb(39, 38, 44),
            clouds: 0.38, sun: rgb(184, 204, 244), sunIntensity: 300, elevation: 62, azimuth: 245,
            ambient: rgb(82, 92, 124), fill: 540, rim: rgb(255, 210, 164), rimIntensity: 540, exposure: 0.45,
            runoff: .concrete, runoffColor: rgb(106, 104, 106), ground: rgb(52, 78, 58),
            scenery: .marina, primary: rgb(32, 72, 56), secondary: rgb(150, 150, 144),
            barrier: .concrete, barrierAccent: rgb(220, 44, 48), standAccent: rgb(230, 142, 40),
            trees: 0.46, city: true, mountains: false, palms: true, floodlights: true, water: true)

        // United States — COTA, big Texan sky.
        add("united-states", time: .day,
            skyTop: rgb(48, 134, 216), skyHorizon: rgb(205, 228, 240), groundHaze: rgb(158, 157, 130),
            clouds: 0.30, sun: rgb(255, 248, 222), sunIntensity: 2520, elevation: 63, azimuth: 142,
            ambient: rgb(192, 204, 212), fill: 850, rim: rgb(255, 230, 184), rimIntensity: 610, exposure: 0.05,
            runoff: .gravel, runoffColor: rgb(174, 160, 128), ground: rgb(103, 116, 62),
            scenery: .parkland, primary: rgb(78, 98, 50), secondary: rgb(138, 138, 64),
            barrier: .tecpro, barrierAccent: rgb(204, 36, 44), standAccent: rgb(36, 94, 166),
            trees: 0.56, city: false, mountains: false, palms: false, floodlights: false, water: false)

        // Mexico — Mexico City, stadium and smog haze.
        add("mexico", time: .day,
            skyTop: rgb(76, 136, 194), skyHorizon: rgb(205, 216, 218), groundHaze: rgb(158, 156, 142),
            clouds: 0.44, sun: rgb(255, 244, 220), sunIntensity: 2260, elevation: 58, azimuth: 128,
            ambient: rgb(184, 196, 204), fill: 900, rim: rgb(255, 224, 184), rimIntensity: 580, exposure: 0.0,
            runoff: .gravel, runoffColor: rgb(158, 148, 123), ground: rgb(98, 108, 58),
            scenery: .urban, primary: rgb(96, 92, 80), secondary: rgb(148, 140, 120),
            barrier: .tecpro, barrierAccent: rgb(204, 36, 44), standAccent: rgb(34, 98, 166),
            trees: 0.38, city: true, mountains: true, palms: false, floodlights: false, water: false)

        // Brazil — Interlagos, humid, dramatic clouds.
        add("brazil", time: .day,
            skyTop: rgb(72, 121, 176), skyHorizon: rgb(196, 210, 214), groundHaze: rgb(128, 146, 128),
            clouds: 0.64, sun: rgb(252, 244, 226), sunIntensity: 1960, elevation: 41, azimuth: 158,
            ambient: rgb(172, 192, 202), fill: 960, rim: rgb(240, 232, 214), rimIntensity: 520, exposure: -0.02,
            runoff: .grass, runoffColor: rgb(85, 118, 66), ground: rgb(52, 98, 54),
            scenery: .parkland, primary: rgb(40, 86, 48), secondary: rgb(98, 128, 60),
            barrier: .armco, barrierAccent: rgb(206, 38, 44), standAccent: rgb(228, 170, 36),
            trees: 1.0, city: true, mountains: false, palms: false, floodlights: false, water: false)

        // Las Vegas — neon night street circuit.
        add("las-vegas", time: .night,
            skyTop: rgb(3, 7, 20), skyHorizon: rgb(46, 34, 66), groundHaze: rgb(34, 27, 42),
            clouds: 0.04, sun: rgb(180, 198, 242), sunIntensity: 280, elevation: 56, azimuth: 210,
            ambient: rgb(78, 86, 118), fill: 520, rim: rgb(255, 180, 206), rimIntensity: 700, exposure: 0.52,
            runoff: .concrete, runoffColor: rgb(94, 92, 98), ground: rgb(84, 76, 68),
            scenery: .street, primary: rgb(62, 60, 78), secondary: rgb(120, 116, 130),
            barrier: .concrete, barrierAccent: rgb(226, 40, 46), standAccent: rgb(214, 54, 180),
            trees: 0.12, city: true, mountains: true, palms: true, floodlights: true, water: false)

        // Qatar — Lusail, floodlit desert.
        add("qatar", time: .floodlit,
            skyTop: rgb(6, 12, 28), skyHorizon: rgb(54, 46, 58), groundHaze: rgb(42, 37, 40),
            clouds: 0.10, sun: rgb(190, 208, 250), sunIntensity: 320, elevation: 60, azimuth: 230,
            ambient: rgb(84, 94, 126), fill: 540, rim: rgb(255, 212, 168), rimIntensity: 560, exposure: 0.42,
            runoff: .gravel, runoffColor: rgb(158, 142, 108), ground: rgb(92, 80, 56),
            scenery: .desert, primary: rgb(88, 72, 48), secondary: rgb(126, 102, 62),
            barrier: .tecpro, barrierAccent: rgb(216, 42, 46), standAccent: rgb(188, 120, 40),
            trees: 0.22, city: false, mountains: false, palms: true, floodlights: true, water: false)

        // Abu Dhabi — Yas Marina, twilight desert marina.
        add("abu-dhabi", time: .sunset,
            skyTop: rgb(28, 64, 126), skyHorizon: rgb(248, 164, 118), groundHaze: rgb(124, 108, 102),
            clouds: 0.14, sun: rgb(255, 198, 146), sunIntensity: 1750, elevation: 14, azimuth: 245,
            ambient: rgb(162, 158, 174), fill: 780, rim: rgb(255, 176, 130), rimIntensity: 820, exposure: 0.18,
            runoff: .sand, runoffColor: rgb(178, 160, 126), ground: rgb(112, 102, 76),
            scenery: .marina, primary: rgb(60, 92, 76), secondary: rgb(156, 144, 118),
            barrier: .tecpro, barrierAccent: rgb(208, 38, 46), standAccent: rgb(32, 104, 166),
            trees: 0.36, city: true, mountains: false, palms: true, floodlights: true, water: true)

        // Madrid — Madring, dry urban fringe.
        add("madrid", time: .day,
            skyTop: rgb(55, 132, 208), skyHorizon: rgb(207, 224, 232), groundHaze: rgb(158, 154, 130),
            clouds: 0.20, sun: rgb(255, 247, 222), sunIntensity: 2420, elevation: 59, azimuth: 148,
            ambient: rgb(190, 202, 208), fill: 860, rim: rgb(255, 228, 184), rimIntensity: 600, exposure: 0.05,
            runoff: .asphalt, runoffColor: rgb(112, 111, 112), ground: rgb(118, 116, 82),
            scenery: .urban, primary: rgb(124, 116, 102), secondary: rgb(154, 146, 132),
            barrier: .concrete, barrierAccent: rgb(208, 38, 44), standAccent: rgb(32, 100, 168),
            trees: 0.30, city: true, mountains: false, palms: false, floodlights: false, water: false)

        return p
    }()

    // MARK: - Procedural Sky / IBL

    private static var environmentCache: [String: EnvironmentResource] = [:]

    /// Builds a low-resolution equirectangular sky once per circuit and reuses it
    /// for both the viewport background and image-based lighting/reflections.
    static func environmentResource(for profile: CircuitEnvironmentProfile) -> EnvironmentResource? {
        if let cached = environmentCache[profile.id] { return cached }

        let size = CGSize(width: 1_024, height: 512)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { context in
            let cg = context.cgContext
            let width = size.width
            let height = size.height
            let horizon = height * 0.5

            // Sky dome: zenith -> horizon.
            let skyColors = [profile.skyTop.cgColor, profile.skyHorizon.cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: skyColors, locations: [0, 1]) {
                cg.saveGState()
                cg.clip(to: CGRect(x: 0, y: 0, width: width, height: horizon + 24))
                cg.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: horizon), options: [])
                cg.restoreGState()
            }

            // Ground half: horizon haze blending into the location's ground tone.
            let groundColors = [profile.groundHaze.cgColor, profile.groundColor.cgColor] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: groundColors, locations: [0, 1]) {
                cg.saveGState()
                cg.clip(to: CGRect(x: 0, y: horizon - 8, width: width, height: height - horizon + 8))
                cg.drawLinearGradient(gradient, start: CGPoint(x: 0, y: horizon), end: CGPoint(x: 0, y: height), options: [])
                cg.restoreGState()
            }

            // Horizon haze band softens the seam.
            cg.setFillColor(profile.skyHorizon.withAlphaComponent(0.42).cgColor)
            cg.fill(CGRect(x: 0, y: horizon - 22, width: width, height: 46))

            // Sun / moon glow.
            let elevation = max(0.01, profile.sunElevation)
            let sunX = CGFloat(profile.sunAzimuth / 360) * width
            let sunY = horizon - CGFloat(elevation / 90) * (height * 0.46)
            let sunRadius: CGFloat = profile.timeOfDay == .night ? 12 : 26
            let glowColors = [
                profile.sunColor.withAlphaComponent(profile.timeOfDay == .night ? 0.30 : 0.72).cgColor,
                profile.sunColor.withAlphaComponent(0.0).cgColor
            ] as CFArray
            if let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: glowColors, locations: [0, 1]) {
                cg.drawRadialGradient(glow, startCenter: CGPoint(x: sunX, y: sunY), startRadius: 0,
                                      endCenter: CGPoint(x: sunX, y: sunY), endRadius: sunRadius * 5.5, options: [])
            }
            cg.setFillColor(profile.sunColor.cgColor)
            cg.fillEllipse(in: CGRect(x: sunX - sunRadius * 0.5, y: sunY - sunRadius * 0.5,
                                      width: sunRadius, height: sunRadius))

            // Soft cloud bands (deterministic, no randomness needed for the look).
            let cloudCount = Int(profile.cloudCover * 18)
            if cloudCount > 0 {
                for i in 0..<cloudCount {
                    let t = CGFloat(i) / CGFloat(max(1, cloudCount))
                    let cx = (t * width * 1.7 + CGFloat(i * 37 % 211)).truncatingRemainder(dividingBy: width)
                    let cy = horizon * (0.16 + CGFloat((i * 53) % 60) / 100)
                    let cw = width * (0.07 + CGFloat((i * 29) % 9) / 100)
                    let ch = cw * 0.16
                    cg.setFillColor(UIColor.white.withAlphaComponent(0.05 + CGFloat(profile.cloudCover) * 0.06).cgColor)
                    cg.fillEllipse(in: CGRect(x: cx - cw * 0.5, y: cy, width: cw, height: ch))
                }
            }

            // Night city glow along the horizon.
            if profile.timeOfDay == .night || profile.timeOfDay == .floodlit {
                for i in 0..<26 {
                    let cx = CGFloat(i) / 26 * width + CGFloat((i * 43) % 17)
                    let warm = i % 3 == 0
                    cg.setFillColor((warm ? UIColor(red: 1, green: 0.68, blue: 0.34, alpha: 1)
                                          : UIColor(red: 0.52, green: 0.68, blue: 1, alpha: 1))
                        .withAlphaComponent(0.10).cgColor)
                    cg.fillEllipse(in: CGRect(x: cx, y: horizon - 14, width: 34, height: 20))
                }
            }
        }

        guard let cgImage = image.cgImage,
              let resource = try? EnvironmentResource(equirectangular: cgImage,
                                                      withName: "apex-sky-\(profile.id)") else {
            return nil
        }
        environmentCache[profile.id] = resource
        return resource
    }

    /// Sun direction in world space for the profile.
    static func sunDirection(for profile: CircuitEnvironmentProfile) -> SIMD3<Float> {
        let elevation = profile.sunElevation * .pi / 180
        let azimuth = profile.sunAzimuth * .pi / 180
        return SIMD3<Float>(
            cos(elevation) * sin(azimuth),
            sin(elevation),
            cos(elevation) * cos(azimuth)
        )
    }
}
