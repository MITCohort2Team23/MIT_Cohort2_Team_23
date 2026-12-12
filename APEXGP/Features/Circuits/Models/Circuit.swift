<<<<<<< HEAD
//
//  Circuit.swift
//  f1
//
//  Created by Ameya Palamwar on 02/12/26.
//


import Observation
import SwiftUI

/// Single source of truth for the active circuit across Telemetry and TryOn.
@Observable
final class SharedCircuitSelection {
    var selectedCircuit: CircuitData

    init(initialCircuit: CircuitData = CircuitData.all[0]) {
        self.selectedCircuit = initialCircuit
    }

    func select(_ circuit: CircuitData) {
        selectedCircuit = circuit
    }
}

struct CircuitData: Identifiable, Hashable {
    let id: String
    let name: String
    let fullName: String
    let grandPrixName: String
    let locationLabel: String
    let country: String
    let countryCode: String
    let svgFileName: String
    let length: Double
    let turns: Int

    var lengthFormatted: String {
        String(format: "%.3f km", length)
    }

    /// Stable Telemetry/cache identifier matching legacy `GPCircuit` IDs where they overlap.
    var telemetryCircuitID: String {
        switch id {
        case "australia": return "AUS"
        case "china":     return "CHN"
        case "bahrain":   return "BHR"
        case "italy":     return "ITA"
        case "singapore": return "SGP"
        case "miami":     return "MIA"
        case "monaco":    return "MON"
        default:          return id.uppercased()
        }
    }

    /// Converts this `CircuitData` into a `GPCircuit` for `TelemetryManager` and `Matchup`.
    var gpCircuit: GPCircuit {
        let base = GPCircuit.all.first { $0.id == telemetryCircuitID }
        return GPCircuit(
            id: telemetryCircuitID,
            name: grandPrixName,
            place: locationLabel,
            lengthM: length * 1000.0,
            tint: base?.tint ?? F1.red,
            pts: base?.pts ?? GPCircuit.all[0].pts
        )
    }

    /// Search tokens for matching OpenF1 sessions across all 24 circuits.
    var openF1SearchTokens: [String] {
        switch id {
        case "australia":     return ["australia", "melbourne"]
        case "china":         return ["china", "shanghai"]
        case "japan":         return ["japan", "suzuka"]
        case "bahrain":       return ["bahrain", "sakhir"]
        case "saudi-arabia":  return ["saudi", "jeddah"]
        case "miami":         return ["miami"]
        case "canada":        return ["canada", "montreal"]
        case "monaco":        return ["monaco", "monte carlo"]
        case "spain":         return ["spain", "barcelona", "catalunya"]
        case "austria":       return ["austria", "spielberg"]
        case "great-britain": return ["great britain", "united kingdom", "silverstone"]
        case "belgium":       return ["belgium", "spa"]
        case "hungary":       return ["hungary", "budapest", "hungaroring"]
        case "netherlands":   return ["netherlands", "zandvoort"]
        case "italy":         return ["italy", "monza"]
        case "azerbaijan":    return ["azerbaijan", "baku"]
        case "singapore":     return ["singapore", "marina bay"]
        case "united-states": return ["united states", "austin"]
        case "mexico":        return ["mexico"]
        case "brazil":        return ["brazil", "sao paulo", "interlagos"]
        case "las-vegas":     return ["las vegas"]
        case "qatar":         return ["qatar", "lusail"]
        case "abu-dhabi":     return ["abu dhabi", "yas marina", "united arab emirates"]
        case "madrid":        return ["madrid", "madring"]
        default:
            return [name.lowercased(), country.lowercased(), id.lowercased()]
        }
    }

    /// Resolves any `GPCircuit` (such as `DemoMatchup.shared`) back to its `CircuitData`.
    static func matching(_ gpCircuit: GPCircuit) -> CircuitData {
        if let exact = all.first(where: {
            $0.telemetryCircuitID == gpCircuit.id || $0.id.caseInsensitiveCompare(gpCircuit.id) == .orderedSame
        }) {
            return exact
        }
        if let byName = all.first(where: {
            $0.grandPrixName.caseInsensitiveCompare(gpCircuit.name) == .orderedSame
                || $0.name.caseInsensitiveCompare(gpCircuit.name) == .orderedSame
        }) {
            return byName
        }
        return all[0]
    }

    static let all: [CircuitData] = [
        CircuitData(
            id: "australia",
            name: "Melbourne",
            fullName: "Albert Park Grand Prix Circuit",
            grandPrixName: "Australian Grand Prix",
            locationLabel: "Albert Park · Melbourne, Australia",
            country: "Australia",
            countryCode: "AU",
            svgFileName: "melbourne-2",
            length: 5.278,
            turns: 14
        ),
        CircuitData(
            id: "china",
            name: "Shanghai",
            fullName: "Shanghai International Circuit",
            grandPrixName: "Chinese Grand Prix",
            locationLabel: "Shanghai · China",
            country: "China",
            countryCode: "CN",
            svgFileName: "shanghai-1",
            length: 5.451,
            turns: 16
        ),
        CircuitData(
            id: "japan",
            name: "Suzuka",
            fullName: "Suzuka International Racing Course",
            grandPrixName: "Japanese Grand Prix",
            locationLabel: "Suzuka · Japan",
            country: "Japan",
            countryCode: "JP",
            svgFileName: "suzuka-2",
            length: 5.807,
            turns: 18
        ),
        CircuitData(
            id: "bahrain",
            name: "Bahrain",
            fullName: "Bahrain International Circuit",
            grandPrixName: "Bahrain Grand Prix",
            locationLabel: "Sakhir · Bahrain",
            country: "Bahrain",
            countryCode: "BH",
            svgFileName: "bahrain-1",
            length: 5.412,
            turns: 15
        ),
        CircuitData(
            id: "saudi-arabia",
            name: "Jeddah",
            fullName: "Jeddah Corniche Circuit",
            grandPrixName: "Saudi Arabian Grand Prix",
            locationLabel: "Jeddah · Saudi Arabia",
            country: "Saudi Arabia",
            countryCode: "SA",
            svgFileName: "jeddah-1",
            length: 6.174,
            turns: 27
        ),
        CircuitData(
            id: "miami",
            name: "Miami",
            fullName: "Miami International Autodrome",
            grandPrixName: "Miami Grand Prix",
            locationLabel: "Miami Gardens · USA",
            country: "USA",
            countryCode: "US",
            svgFileName: "miami-1",
            length: 5.412,
            turns: 19
        ),
        CircuitData(
            id: "canada",
            name: "Montreal",
            fullName: "Circuit Gilles-Villeneuve",
            grandPrixName: "Canadian Grand Prix",
            locationLabel: "Montreal · Canada",
            country: "Canada",
            countryCode: "CA",
            svgFileName: "montreal-6",
            length: 4.361,
            turns: 14
        ),
        CircuitData(
            id: "monaco",
            name: "Monaco",
            fullName: "Circuit de Monaco",
            grandPrixName: "Monaco Grand Prix",
            locationLabel: "Monte Carlo · Monaco",
            country: "Monaco",
            countryCode: "MC",
            svgFileName: "monaco-6",
            length: 3.337,
            turns: 19
        ),
        CircuitData(
            id: "spain",
            name: "Barcelona",
            fullName: "Circuit de Barcelona-Catalunya",
            grandPrixName: "Spanish Grand Prix",
            locationLabel: "Barcelona · Spain",
            country: "Spain",
            countryCode: "ES",
            svgFileName: "catalunya-6",
            length: 4.657,
            turns: 14
        ),
        CircuitData(
            id: "austria",
            name: "Spielberg",
            fullName: "Red Bull Ring",
            grandPrixName: "Austrian Grand Prix",
            locationLabel: "Spielberg · Austria",
            country: "Austria",
            countryCode: "AT",
            svgFileName: "spielberg-3",
            length: 4.326,
            turns: 10
        ),
        CircuitData(
            id: "great-britain",
            name: "Silverstone",
            fullName: "Silverstone Circuit",
            grandPrixName: "British Grand Prix",
            locationLabel: "Silverstone · Great Britain",
            country: "Great Britain",
            countryCode: "GB",
            svgFileName: "silverstone-8",
            length: 5.891,
            turns: 18
        ),
        CircuitData(
            id: "belgium",
            name: "Spa-Francorchamps",
            fullName: "Circuit de Spa-Francorchamps",
            grandPrixName: "Belgian Grand Prix",
            locationLabel: "Spa-Francorchamps · Belgium",
            country: "Belgium",
            countryCode: "BE",
            svgFileName: "spa-francorchamps-4",
            length: 7.004,
            turns: 19
        ),
        CircuitData(
            id: "hungary",
            name: "Hungaroring",
            fullName: "Hungaroring",
            grandPrixName: "Hungarian Grand Prix",
            locationLabel: "Mogyoród · Hungary",
            country: "Hungary",
            countryCode: "HU",
            svgFileName: "hungaroring-3",
            length: 4.381,
            turns: 14
        ),
        CircuitData(
            id: "netherlands",
            name: "Zandvoort",
            fullName: "Circuit Zandvoort",
            grandPrixName: "Dutch Grand Prix",
            locationLabel: "Zandvoort · Netherlands",
            country: "Netherlands",
            countryCode: "NL",
            svgFileName: "zandvoort-5",
            length: 4.259,
            turns: 14
        ),
        CircuitData(
            id: "italy",
            name: "Monza",
            fullName: "Autodromo Nazionale Monza",
            grandPrixName: "Italian Grand Prix",
            locationLabel: "Monza · Italy",
            country: "Italy",
            countryCode: "IT",
            svgFileName: "monza-7",
            length: 5.793,
            turns: 11
        ),
        CircuitData(
            id: "azerbaijan",
            name: "Baku",
            fullName: "Baku City Circuit",
            grandPrixName: "Azerbaijan Grand Prix",
            locationLabel: "Baku · Azerbaijan",
            country: "Azerbaijan",
            countryCode: "AZ",
            svgFileName: "baku-1",
            length: 6.003,
            turns: 20
        ),
        CircuitData(
            id: "singapore",
            name: "Marina Bay",
            fullName: "Marina Bay Street Circuit",
            grandPrixName: "Singapore Grand Prix",
            locationLabel: "Marina Bay · Singapore",
            country: "Singapore",
            countryCode: "SG",
            svgFileName: "marina-bay-4",
            length: 4.927,
            turns: 19
        ),
        CircuitData(
            id: "united-states",
            name: "Austin",
            fullName: "Circuit of The Americas",
            grandPrixName: "United States Grand Prix",
            locationLabel: "Austin · USA",
            country: "USA",
            countryCode: "US",
            svgFileName: "austin-1",
            length: 5.513,
            turns: 20
        ),
        CircuitData(
            id: "mexico",
            name: "Mexico City",
            fullName: "Autódromo Hermanos Rodríguez",
            grandPrixName: "Mexico City Grand Prix",
            locationLabel: "Mexico City · Mexico",
            country: "Mexico",
            countryCode: "MX",
            svgFileName: "mexico-city-3",
            length: 4.304,
            turns: 17
        ),
        CircuitData(
            id: "brazil",
            name: "Interlagos",
            fullName: "Autódromo José Carlos Pace",
            grandPrixName: "São Paulo Grand Prix",
            locationLabel: "São Paulo · Brazil",
            country: "Brazil",
            countryCode: "BR",
            svgFileName: "interlagos-2",
            length: 4.309,
            turns: 15
        ),
        CircuitData(
            id: "las-vegas",
            name: "Las Vegas",
            fullName: "Las Vegas Strip Circuit",
            grandPrixName: "Las Vegas Grand Prix",
            locationLabel: "Las Vegas · USA",
            country: "USA",
            countryCode: "US",
            svgFileName: "las-vegas-1",
            length: 6.201,
            turns: 17
        ),
        CircuitData(
            id: "qatar",
            name: "Lusail",
            fullName: "Lusail International Circuit",
            grandPrixName: "Qatar Grand Prix",
            locationLabel: "Lusail · Qatar",
            country: "Qatar",
            countryCode: "QA",
            svgFileName: "lusail-1",
            length: 5.419,
            turns: 16
        ),
        CircuitData(
            id: "abu-dhabi",
            name: "Yas Marina",
            fullName: "Yas Marina Circuit",
            grandPrixName: "Abu Dhabi Grand Prix",
            locationLabel: "Yas Marina · UAE",
            country: "United Arab Emirates",
            countryCode: "AE",
            svgFileName: "yas-marina-2",
            length: 5.281,
            turns: 16
        ),
        CircuitData(
            id: "madrid",
            name: "Madrid",
            fullName: "Madring",
            grandPrixName: "Madrid Grand Prix",
            locationLabel: "Madrid · Spain",
            country: "Spain",
            countryCode: "ES",
            svgFileName: "madring-1",
            length: 5.416,
            turns: 22
        )
    ]
}
=======
//
//  Circuit.swift
//  f1
//
//  Created by Ameya Palamwar on 02/12/26.
//


import Observation
import SwiftUI

/// Single source of truth for the active circuit across Telemetry and TryOn.
@Observable
final class SharedCircuitSelection {
    var selectedCircuit: CircuitData

    init(initialCircuit: CircuitData = CircuitData.all[0]) {
        self.selectedCircuit = initialCircuit
    }

    func select(_ circuit: CircuitData) {
        selectedCircuit = circuit
    }
}

struct CircuitData: Identifiable, Hashable {
    let id: String
    let name: String
    let fullName: String
    let grandPrixName: String
    let locationLabel: String
    let country: String
    let countryCode: String
    let svgFileName: String
    let length: Double
    let turns: Int

    var lengthFormatted: String {
        String(format: "%.3f km", length)
    }

    /// Stable Telemetry/cache identifier matching legacy `GPCircuit` IDs where they overlap.
    var telemetryCircuitID: String {
        switch id {
        case "australia": return "AUS"
        case "china":     return "CHN"
        case "bahrain":   return "BHR"
        case "italy":     return "ITA"
        case "singapore": return "SGP"
        case "miami":     return "MIA"
        case "monaco":    return "MON"
        default:          return id.uppercased()
        }
    }

    /// Converts this `CircuitData` into a `GPCircuit` for `TelemetryManager` and `Matchup`.
    var gpCircuit: GPCircuit {
        let base = GPCircuit.all.first { $0.id == telemetryCircuitID }
        return GPCircuit(
            id: telemetryCircuitID,
            name: grandPrixName,
            place: locationLabel,
            lengthM: length * 1000.0,
            tint: base?.tint ?? F1.red,
            pts: base?.pts ?? GPCircuit.all[0].pts
        )
    }

    /// Search tokens for matching OpenF1 sessions across all 24 circuits.
    var openF1SearchTokens: [String] {
        switch id {
        case "australia":     return ["australia", "melbourne"]
        case "china":         return ["china", "shanghai"]
        case "japan":         return ["japan", "suzuka"]
        case "bahrain":       return ["bahrain", "sakhir"]
        case "saudi-arabia":  return ["saudi", "jeddah"]
        case "miami":         return ["miami"]
        case "canada":        return ["canada", "montreal"]
        case "monaco":        return ["monaco", "monte carlo"]
        case "spain":         return ["spain", "barcelona", "catalunya"]
        case "austria":       return ["austria", "spielberg"]
        case "great-britain": return ["great britain", "united kingdom", "silverstone"]
        case "belgium":       return ["belgium", "spa"]
        case "hungary":       return ["hungary", "budapest", "hungaroring"]
        case "netherlands":   return ["netherlands", "zandvoort"]
        case "italy":         return ["italy", "monza"]
        case "azerbaijan":    return ["azerbaijan", "baku"]
        case "singapore":     return ["singapore", "marina bay"]
        case "united-states": return ["united states", "austin"]
        case "mexico":        return ["mexico"]
        case "brazil":        return ["brazil", "sao paulo", "interlagos"]
        case "las-vegas":     return ["las vegas"]
        case "qatar":         return ["qatar", "lusail"]
        case "abu-dhabi":     return ["abu dhabi", "yas marina", "united arab emirates"]
        case "madrid":        return ["madrid", "madring"]
        default:
            return [name.lowercased(), country.lowercased(), id.lowercased()]
        }
    }

    /// Resolves any `GPCircuit` (such as `DemoMatchup.shared`) back to its `CircuitData`.
    static func matching(_ gpCircuit: GPCircuit) -> CircuitData {
        if let exact = all.first(where: {
            $0.telemetryCircuitID == gpCircuit.id || $0.id.caseInsensitiveCompare(gpCircuit.id) == .orderedSame
        }) {
            return exact
        }
        if let byName = all.first(where: {
            $0.grandPrixName.caseInsensitiveCompare(gpCircuit.name) == .orderedSame
                || $0.name.caseInsensitiveCompare(gpCircuit.name) == .orderedSame
        }) {
            return byName
        }
        return all[0]
    }

    static let all: [CircuitData] = [
        CircuitData(
            id: "australia",
            name: "Melbourne",
            fullName: "Albert Park Grand Prix Circuit",
            grandPrixName: "Australian Grand Prix",
            locationLabel: "Albert Park · Melbourne, Australia",
            country: "Australia",
            countryCode: "AU",
            svgFileName: "melbourne-2",
            length: 5.278,
            turns: 14
        ),
        CircuitData(
            id: "china",
            name: "Shanghai",
            fullName: "Shanghai International Circuit",
            grandPrixName: "Chinese Grand Prix",
            locationLabel: "Shanghai · China",
            country: "China",
            countryCode: "CN",
            svgFileName: "shanghai-1",
            length: 5.451,
            turns: 16
        ),
        CircuitData(
            id: "japan",
            name: "Suzuka",
            fullName: "Suzuka International Racing Course",
            grandPrixName: "Japanese Grand Prix",
            locationLabel: "Suzuka · Japan",
            country: "Japan",
            countryCode: "JP",
            svgFileName: "suzuka-2",
            length: 5.807,
            turns: 18
        ),
        CircuitData(
            id: "bahrain",
            name: "Bahrain",
            fullName: "Bahrain International Circuit",
            grandPrixName: "Bahrain Grand Prix",
            locationLabel: "Sakhir · Bahrain",
            country: "Bahrain",
            countryCode: "BH",
            svgFileName: "bahrain-1",
            length: 5.412,
            turns: 15
        ),
        CircuitData(
            id: "saudi-arabia",
            name: "Jeddah",
            fullName: "Jeddah Corniche Circuit",
            grandPrixName: "Saudi Arabian Grand Prix",
            locationLabel: "Jeddah · Saudi Arabia",
            country: "Saudi Arabia",
            countryCode: "SA",
            svgFileName: "jeddah-1",
            length: 6.174,
            turns: 27
        ),
        CircuitData(
            id: "miami",
            name: "Miami",
            fullName: "Miami International Autodrome",
            grandPrixName: "Miami Grand Prix",
            locationLabel: "Miami Gardens · USA",
            country: "USA",
            countryCode: "US",
            svgFileName: "miami-1",
            length: 5.412,
            turns: 19
        ),
        CircuitData(
            id: "canada",
            name: "Montreal",
            fullName: "Circuit Gilles-Villeneuve",
            grandPrixName: "Canadian Grand Prix",
            locationLabel: "Montreal · Canada",
            country: "Canada",
            countryCode: "CA",
            svgFileName: "montreal-6",
            length: 4.361,
            turns: 14
        ),
        CircuitData(
            id: "monaco",
            name: "Monaco",
            fullName: "Circuit de Monaco",
            grandPrixName: "Monaco Grand Prix",
            locationLabel: "Monte Carlo · Monaco",
            country: "Monaco",
            countryCode: "MC",
            svgFileName: "monaco-6",
            length: 3.337,
            turns: 19
        ),
        CircuitData(
            id: "spain",
            name: "Barcelona",
            fullName: "Circuit de Barcelona-Catalunya",
            grandPrixName: "Spanish Grand Prix",
            locationLabel: "Barcelona · Spain",
            country: "Spain",
            countryCode: "ES",
            svgFileName: "catalunya-6",
            length: 4.657,
            turns: 14
        ),
        CircuitData(
            id: "austria",
            name: "Spielberg",
            fullName: "Red Bull Ring",
            grandPrixName: "Austrian Grand Prix",
            locationLabel: "Spielberg · Austria",
            country: "Austria",
            countryCode: "AT",
            svgFileName: "spielberg-3",
            length: 4.326,
            turns: 10
        ),
        CircuitData(
            id: "great-britain",
            name: "Silverstone",
            fullName: "Silverstone Circuit",
            grandPrixName: "British Grand Prix",
            locationLabel: "Silverstone · Great Britain",
            country: "Great Britain",
            countryCode: "GB",
            svgFileName: "silverstone-8",
            length: 5.891,
            turns: 18
        ),
        CircuitData(
            id: "belgium",
            name: "Spa-Francorchamps",
            fullName: "Circuit de Spa-Francorchamps",
            grandPrixName: "Belgian Grand Prix",
            locationLabel: "Spa-Francorchamps · Belgium",
            country: "Belgium",
            countryCode: "BE",
            svgFileName: "spa-francorchamps-4",
            length: 7.004,
            turns: 19
        ),
        CircuitData(
            id: "hungary",
            name: "Hungaroring",
            fullName: "Hungaroring",
            grandPrixName: "Hungarian Grand Prix",
            locationLabel: "Mogyoród · Hungary",
            country: "Hungary",
            countryCode: "HU",
            svgFileName: "hungaroring-3",
            length: 4.381,
            turns: 14
        ),
        CircuitData(
            id: "netherlands",
            name: "Zandvoort",
            fullName: "Circuit Zandvoort",
            grandPrixName: "Dutch Grand Prix",
            locationLabel: "Zandvoort · Netherlands",
            country: "Netherlands",
            countryCode: "NL",
            svgFileName: "zandvoort-5",
            length: 4.259,
            turns: 14
        ),
        CircuitData(
            id: "italy",
            name: "Monza",
            fullName: "Autodromo Nazionale Monza",
            grandPrixName: "Italian Grand Prix",
            locationLabel: "Monza · Italy",
            country: "Italy",
            countryCode: "IT",
            svgFileName: "monza-7",
            length: 5.793,
            turns: 11
        ),
        CircuitData(
            id: "azerbaijan",
            name: "Baku",
            fullName: "Baku City Circuit",
            grandPrixName: "Azerbaijan Grand Prix",
            locationLabel: "Baku · Azerbaijan",
            country: "Azerbaijan",
            countryCode: "AZ",
            svgFileName: "baku-1",
            length: 6.003,
            turns: 20
        ),
        CircuitData(
            id: "singapore",
            name: "Marina Bay",
            fullName: "Marina Bay Street Circuit",
            grandPrixName: "Singapore Grand Prix",
            locationLabel: "Marina Bay · Singapore",
            country: "Singapore",
            countryCode: "SG",
            svgFileName: "marina-bay-4",
            length: 4.927,
            turns: 19
        ),
        CircuitData(
            id: "united-states",
            name: "Austin",
            fullName: "Circuit of The Americas",
            grandPrixName: "United States Grand Prix",
            locationLabel: "Austin · USA",
            country: "USA",
            countryCode: "US",
            svgFileName: "austin-1",
            length: 5.513,
            turns: 20
        ),
        CircuitData(
            id: "mexico",
            name: "Mexico City",
            fullName: "Autódromo Hermanos Rodríguez",
            grandPrixName: "Mexico City Grand Prix",
            locationLabel: "Mexico City · Mexico",
            country: "Mexico",
            countryCode: "MX",
            svgFileName: "mexico-city-3",
            length: 4.304,
            turns: 17
        ),
        CircuitData(
            id: "brazil",
            name: "Interlagos",
            fullName: "Autódromo José Carlos Pace",
            grandPrixName: "São Paulo Grand Prix",
            locationLabel: "São Paulo · Brazil",
            country: "Brazil",
            countryCode: "BR",
            svgFileName: "interlagos-2",
            length: 4.309,
            turns: 15
        ),
        CircuitData(
            id: "las-vegas",
            name: "Las Vegas",
            fullName: "Las Vegas Strip Circuit",
            grandPrixName: "Las Vegas Grand Prix",
            locationLabel: "Las Vegas · USA",
            country: "USA",
            countryCode: "US",
            svgFileName: "las-vegas-1",
            length: 6.201,
            turns: 17
        ),
        CircuitData(
            id: "qatar",
            name: "Lusail",
            fullName: "Lusail International Circuit",
            grandPrixName: "Qatar Grand Prix",
            locationLabel: "Lusail · Qatar",
            country: "Qatar",
            countryCode: "QA",
            svgFileName: "lusail-1",
            length: 5.419,
            turns: 16
        ),
        CircuitData(
            id: "abu-dhabi",
            name: "Yas Marina",
            fullName: "Yas Marina Circuit",
            grandPrixName: "Abu Dhabi Grand Prix",
            locationLabel: "Yas Marina · UAE",
            country: "United Arab Emirates",
            countryCode: "AE",
            svgFileName: "yas-marina-2",
            length: 5.281,
            turns: 16
        ),
        CircuitData(
            id: "madrid",
            name: "Madrid",
            fullName: "Madring",
            grandPrixName: "Madrid Grand Prix",
            locationLabel: "Madrid · Spain",
            country: "Spain",
            countryCode: "ES",
            svgFileName: "madring-1",
            length: 5.416,
            turns: 22
        )
    ]
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
