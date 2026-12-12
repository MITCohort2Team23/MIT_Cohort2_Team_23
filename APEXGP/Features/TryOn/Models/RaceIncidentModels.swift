<<<<<<< HEAD
//
//  RaceIncidentModels.swift
//  f1
//
//  Models for Driver Pace/Push modes, Race Incidents (Car Crash, Front-Wing Damage,
//  Safety Car), and Track Lighting (Day / Dusk / Night) shared across Solo & Multiplayer.
//

import Foundation
import SwiftUI

// MARK: - Lighting Style UI Helpers

extension RaceEnvironmentStyle: CaseIterable, Identifiable {
    static var allCases: [RaceEnvironmentStyle] { [.day, .rain, .dusk, .night] }
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .day:   return "Sunny"
        case .rain:  return "Rain"
        case .dusk:  return "Sunset"
        case .night: return "Night"
        }
    }

    var icon: String {
        switch self {
        case .day:   return "sun.max.fill"
        case .rain:  return "cloud.rain.fill"
        case .dusk:  return "sunset.fill"
        case .night: return "moon.stars.fill"
        }
    }

    var accentColor: Color {
        switch self {
        case .day:   return F1.yellow
        case .rain:  return Color(hex: "38BDF8")
        case .dusk:  return F1.mclaren
        case .night: return Color(hex: "60A5FA")
        }
    }

    var next: RaceEnvironmentStyle {
        switch self {
        case .day:   return .rain
        case .rain:  return .dusk
        case .dusk:  return .night
        case .night: return .day
        }
    }
}

// MARK: - Driver Pace / Push Mode

enum PaceMode: String, CaseIterable, Identifiable, Equatable {
    case conserve = "Conserve"
    case balanced = "Balanced"
    case push     = "Push"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .conserve: return "SAVE"
        case .balanced: return "STD"
        case .push:     return "PUSH"
        }
    }

    var icon: String {
        switch self {
        case .conserve: return "leaf.fill"
        case .balanced: return "equal.circle.fill"
        case .push:     return "flame.fill"
        }
    }

    var color: Color {
        switch self {
        case .conserve: return F1.green
        case .balanced: return Color(hex: "38BDF8")
        case .push:     return F1.racingRed
        }
    }

    /// Lap time delta applied to remaining laps (negative = faster).
    var lapTimeDeltaSeconds: Double {
        switch self {
        case .conserve: return 0.35
        case .balanced: return 0.0
        case .push:     return -0.28
        }
    }

    /// Multiplier on fuel burn rate.
    var fuelBurnMultiplier: Double {
        switch self {
        case .conserve: return 0.90
        case .balanced: return 1.00
        case .push:     return 1.12
        }
    }

    /// Multiplier on tyre wear & degradation rate.
    var tyreWearMultiplier: Double {
        switch self {
        case .conserve: return 0.85
        case .balanced: return 1.00
        case .push:     return 1.22
        }
    }

    /// Additional tyre surface temperature offset in °C.
    var tyreTempOffsetC: Double {
        switch self {
        case .conserve: return -4.5
        case .balanced: return 0.0
        case .push:     return 5.5
        }
    }
}
=======
//
//  RaceIncidentModels.swift
//  f1
//
//  Models for Driver Pace/Push modes, Race Incidents (Car Crash, Front-Wing Damage,
//  Safety Car), and Track Lighting (Day / Dusk / Night) shared across Solo & Multiplayer.
//

import Foundation
import SwiftUI

// MARK: - Lighting Style UI Helpers

extension RaceEnvironmentStyle: CaseIterable, Identifiable {
    static var allCases: [RaceEnvironmentStyle] { [.day, .dusk, .night] }
    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .day:   return "Day"
        case .dusk:  return "Dusk"
        case .night: return "Night"
        }
    }

    var icon: String {
        switch self {
        case .day:   return "sun.max.fill"
        case .dusk:  return "sunset.fill"
        case .night: return "moon.stars.fill"
        }
    }

    var accentColor: Color {
        switch self {
        case .day:   return F1.yellow
        case .dusk:  return F1.mclaren
        case .night: return Color(hex: "60A5FA")
        }
    }

    var next: RaceEnvironmentStyle {
        switch self {
        case .day:   return .night
        case .dusk:  return .night
        case .night: return .day
        }
    }
}

// MARK: - Driver Pace / Push Mode

enum PaceMode: String, CaseIterable, Identifiable, Equatable {
    case conserve = "Conserve"
    case balanced = "Balanced"
    case push     = "Push"

    var id: String { rawValue }

    var shortLabel: String {
        switch self {
        case .conserve: return "SAVE"
        case .balanced: return "STD"
        case .push:     return "PUSH"
        }
    }

    var icon: String {
        switch self {
        case .conserve: return "leaf.fill"
        case .balanced: return "equal.circle.fill"
        case .push:     return "flame.fill"
        }
    }

    var color: Color {
        switch self {
        case .conserve: return F1.green
        case .balanced: return Color(hex: "38BDF8")
        case .push:     return F1.racingRed
        }
    }

    /// Lap time delta applied to remaining laps (negative = faster).
    var lapTimeDeltaSeconds: Double {
        switch self {
        case .conserve: return 0.35
        case .balanced: return 0.0
        case .push:     return -0.28
        }
    }

    /// Multiplier on fuel burn rate.
    var fuelBurnMultiplier: Double {
        switch self {
        case .conserve: return 0.90
        case .balanced: return 1.00
        case .push:     return 1.12
        }
    }

    /// Multiplier on tyre wear & degradation rate.
    var tyreWearMultiplier: Double {
        switch self {
        case .conserve: return 0.85
        case .balanced: return 1.00
        case .push:     return 1.22
        }
    }

    /// Additional tyre surface temperature offset in °C.
    var tyreTempOffsetC: Double {
        switch self {
        case .conserve: return -4.5
        case .balanced: return 0.0
        case .push:     return 5.5
        }
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
