<<<<<<< HEAD
import Foundation

struct PodiumFinisher: Identifiable, Equatable {
    let position: Int
    let driverName: String
    let teamName: String
    var id: Int { position }
}

struct PositionGainer: Equatable {
    let driverName: String
    let teamName: String
    let gridPosition: Int
    let finishPosition: Int
    var positionsGained: Int { max(0, gridPosition - finishPosition) }
}

struct DriverOfTheDayInfo: Equatable {
    let driverName: String
    let teamName: String
}

struct RaceWeatherInfo: Equatable {
    let airTempC: Int
    let trackTempC: Int?
    let condition: String
    let rainfallPercent: Int?
    let symbolName: String
}

struct ScheduleRaceResult: Identifiable, Equatable {
    let id: String // matches Race.id (e.g. "AUS", "CHN", ...)
    let podium: [PodiumFinisher] // 1st, 2nd, 3rd
    let biggestGainer: PositionGainer?
    let driverOfTheDay: DriverOfTheDayInfo?
    let totalLaps: Int
    let winningTime: String
    let fastestLapDriver: String
    let fastestLapTime: String
    var weather: RaceWeatherInfo? = nil

    func fastestLapTeam() -> String {
        podium.first(where: { $0.driverName == fastestLapDriver })?.teamName ?? "Formula 1"
    }
}

enum ScheduleRaceResultCatalog {
    static func result(for race: Race) -> ScheduleRaceResult? {
        resultsByRaceID[race.id]
    }

    static func highlightsURL(for race: Race) -> URL? {
        let query = "2026 \(race.circuit.name) Race Highlights"
            .addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "2026+F1+Race+Highlights"
        return URL(string: "https://www.youtube.com/watch?v=G_FfByX4QBI")
    }

    private static let resultsByRaceID: [String: ScheduleRaceResult] = [
        "AUS": ScheduleRaceResult(
            id: "AUS",
            podium: [
                PodiumFinisher(position: 1, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 3, driverName: "George Russell", teamName: "Mercedes")
            ],
            biggestGainer: PositionGainer(driverName: "Kimi Antonelli", teamName: "Mercedes", gridPosition: 16, finishPosition: 4),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Lando Norris", teamName: "McLaren"),
            totalLaps: 57,
            winningTime: "1:42:06.304",
            fastestLapDriver: "Lando Norris",
            fastestLapTime: "1:22.167"
        ),
        "CHN": ScheduleRaceResult(
            id: "CHN",
            podium: [
                PodiumFinisher(position: 1, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "George Russell", teamName: "Mercedes")
            ],
            biggestGainer: PositionGainer(driverName: "Oliver Bearman", teamName: "Haas", gridPosition: 17, finishPosition: 8),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Kimi Antonelli", teamName: "Mercedes"),
            totalLaps: 56,
            winningTime: "1:30:55.026",
            fastestLapDriver: "Lewis Hamilton",
            fastestLapTime: "1:35.069"
        ),
        "JPN": ScheduleRaceResult(
            id: "JPN",
            podium: [
                PodiumFinisher(position: 1, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 2, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "Oscar Piastri", teamName: "McLaren")
            ],
            biggestGainer: PositionGainer(driverName: "Isack Hadjar", teamName: "Racing Bulls", gridPosition: 14, finishPosition: 8),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Kimi Antonelli", teamName: "Mercedes"),
            totalLaps: 53,
            winningTime: "1:22:06.983",
            fastestLapDriver: "Kimi Antonelli",
            fastestLapTime: "1:30.965"
        ),
        "BHR": ScheduleRaceResult(
            id: "BHR",
            podium: [
                PodiumFinisher(position: 1, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "George Russell", teamName: "Mercedes"),
                PodiumFinisher(position: 3, driverName: "Lando Norris", teamName: "McLaren")
            ],
            biggestGainer: PositionGainer(driverName: "Oliver Bearman", teamName: "Haas", gridPosition: 20, finishPosition: 10),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Lewis Hamilton", teamName: "Ferrari"),
            totalLaps: 57,
            winningTime: "1:35:39.435",
            fastestLapDriver: "Oscar Piastri",
            fastestLapTime: "1:35.140"
        ),
        "KSA": ScheduleRaceResult(
            id: "KSA",
            podium: [
                PodiumFinisher(position: 1, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 3, driverName: "Charles Leclerc", teamName: "Ferrari")
            ],
            biggestGainer: PositionGainer(driverName: "Lando Norris", teamName: "McLaren", gridPosition: 10, finishPosition: 4),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Max Verstappen", teamName: "Red Bull Racing"),
            totalLaps: 50,
            winningTime: "1:21:06.758",
            fastestLapDriver: "Lando Norris",
            fastestLapTime: "1:31.778"
        ),
        "MIA": ScheduleRaceResult(
            id: "MIA",
            podium: [
                PodiumFinisher(position: 1, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "George Russell", teamName: "Mercedes")
            ],
            biggestGainer: PositionGainer(driverName: "Alex Albon", teamName: "Williams", gridPosition: 12, finishPosition: 5),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Oscar Piastri", teamName: "McLaren"),
            totalLaps: 57,
            winningTime: "1:28:51.587",
            fastestLapDriver: "Lando Norris",
            fastestLapTime: "1:29.746"
        ),
        "CAN": ScheduleRaceResult(
            id: "CAN",
            podium: [
                PodiumFinisher(position: 1, driverName: "George Russell", teamName: "Mercedes"),
                PodiumFinisher(position: 2, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 3, driverName: "Kimi Antonelli", teamName: "Mercedes")
            ],
            biggestGainer: PositionGainer(driverName: "Carlos Sainz", teamName: "Williams", gridPosition: 16, finishPosition: 10),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Kimi Antonelli", teamName: "Mercedes"),
            totalLaps: 70,
            winningTime: "1:31:52.688",
            fastestLapDriver: "George Russell",
            fastestLapTime: "1:14.119"
        ),
        "MON": ScheduleRaceResult(
            id: "MON",
            podium: [
                PodiumFinisher(position: 1, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Charles Leclerc", teamName: "Ferrari"),
                PodiumFinisher(position: 3, driverName: "Oscar Piastri", teamName: "McLaren")
            ],
            biggestGainer: PositionGainer(driverName: "Lewis Hamilton", teamName: "Ferrari", gridPosition: 7, finishPosition: 5),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Charles Leclerc", teamName: "Ferrari"),
            totalLaps: 78,
            winningTime: "1:40:33.843",
            fastestLapDriver: "Lando Norris",
            fastestLapTime: "1:13.221"
        ),
        "CAT": ScheduleRaceResult(
            id: "CAT",
            podium: [
                PodiumFinisher(position: 1, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "Charles Leclerc", teamName: "Ferrari")
            ],
            biggestGainer: PositionGainer(driverName: "Nico Hülkenberg", teamName: "Audi", gridPosition: 15, finishPosition: 5),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Max Verstappen", teamName: "Red Bull Racing"),
            totalLaps: 66,
            winningTime: "1:32:57.375",
            fastestLapDriver: "Oscar Piastri",
            fastestLapTime: "1:15.743"
        ),
        "AUT": ScheduleRaceResult(
            id: "AUT",
            podium: [
                PodiumFinisher(position: 1, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "Charles Leclerc", teamName: "Ferrari")
            ],
            biggestGainer: PositionGainer(driverName: "Gabriel Bortoleto", teamName: "Audi", gridPosition: 14, finishPosition: 8),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Gabriel Bortoleto", teamName: "Audi"),
            totalLaps: 70,
            winningTime: "1:23:47.693",
            fastestLapDriver: "Oscar Piastri",
            fastestLapTime: "1:07.924"
        ),
        "GBR": ScheduleRaceResult(
            id: "GBR",
            podium: [
                PodiumFinisher(position: 1, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "Nico Hülkenberg", teamName: "Audi")
            ],
            biggestGainer: PositionGainer(driverName: "Nico Hülkenberg", teamName: "Audi", gridPosition: 19, finishPosition: 3),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Nico Hülkenberg", teamName: "Audi"),
            totalLaps: 52,
            winningTime: "1:37:15.735",
            fastestLapDriver: "Oscar Piastri",
            fastestLapTime: "1:29.337"
        ),
        "BEL": ScheduleRaceResult(
            id: "BEL",
            podium: [
                PodiumFinisher(position: 1, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "Charles Leclerc", teamName: "Ferrari")
            ],
            biggestGainer: PositionGainer(driverName: "Lewis Hamilton", teamName: "Ferrari", gridPosition: 18, finishPosition: 7),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Lewis Hamilton", teamName: "Ferrari"),
            totalLaps: 44,
            winningTime: "1:25:22.601",
            fastestLapDriver: "Kimi Antonelli",
            fastestLapTime: "1:44.861"
        ),
        "HUN": ScheduleRaceResult(
            id: "HUN",
            podium: [
                PodiumFinisher(position: 1, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "George Russell", teamName: "Mercedes")
            ],
            biggestGainer: PositionGainer(driverName: "Kimi Antonelli", teamName: "Mercedes", gridPosition: 15, finishPosition: 10),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Gabriel Bortoleto", teamName: "Audi"),
            totalLaps: 70,
            winningTime: "1:35:21.231",
            fastestLapDriver: "George Russell",
            fastestLapTime: "1:19.409"
        ),
        "NED": ScheduleRaceResult(
            id: "NED",
            podium: [
                PodiumFinisher(position: 1, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 3, driverName: "Isack Hadjar", teamName: "Racing Bulls")
            ],
            biggestGainer: PositionGainer(driverName: "Alex Albon", teamName: "Williams", gridPosition: 15, finishPosition: 5),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Isack Hadjar", teamName: "Racing Bulls"),
            totalLaps: 72,
            winningTime: "1:38:29.849",
            fastestLapDriver: "Oscar Piastri",
            fastestLapTime: "1:12.271"
        ),
        "ITA": ScheduleRaceResult(
            id: "ITA",
            podium: [
                PodiumFinisher(position: 1, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 2, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "Oscar Piastri", teamName: "McLaren")
            ],
            biggestGainer: PositionGainer(driverName: "Lewis Hamilton", teamName: "Ferrari", gridPosition: 10, finishPosition: 6),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Max Verstappen", teamName: "Red Bull Racing"),
            totalLaps: 53,
            winningTime: "1:13:24.325",
            fastestLapDriver: "Lando Norris",
            fastestLapTime: "1:20.901"
        ),
        "MAD": ScheduleRaceResult(
            id: "MAD",
            podium: [
                PodiumFinisher(position: 1, driverName: "Charles Leclerc", teamName: "Ferrari"),
                PodiumFinisher(position: 2, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "Max Verstappen", teamName: "Red Bull Racing")
            ],
            biggestGainer: PositionGainer(driverName: "Carlos Sainz", teamName: "Williams", gridPosition: 13, finishPosition: 6),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Carlos Sainz", teamName: "Williams"),
            totalLaps: 55,
            winningTime: "1:31:14.210",
            fastestLapDriver: "Charles Leclerc",
            fastestLapTime: "1:23.480"
        ),
        "AZE": ScheduleRaceResult(
            id: "AZE",
            podium: [
                PodiumFinisher(position: 1, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 2, driverName: "George Russell", teamName: "Mercedes"),
                PodiumFinisher(position: 3, driverName: "Carlos Sainz", teamName: "Williams")
            ],
            biggestGainer: PositionGainer(driverName: "Yuki Tsunoda", teamName: "Red Bull Racing", gridPosition: 12, finishPosition: 6),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Carlos Sainz", teamName: "Williams"),
            totalLaps: 51,
            winningTime: "1:33:26.408",
            fastestLapDriver: "Max Verstappen",
            fastestLapTime: "1:43.388"
        ),
        "SGP": ScheduleRaceResult(
            id: "SGP",
            podium: [
                PodiumFinisher(position: 1, driverName: "George Russell", teamName: "Mercedes"),
                PodiumFinisher(position: 2, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 3, driverName: "Lando Norris", teamName: "McLaren")
            ],
            biggestGainer: PositionGainer(driverName: "Oliver Bearman", teamName: "Haas", gridPosition: 14, finishPosition: 9),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "George Russell", teamName: "Mercedes"),
            totalLaps: 62,
            winningTime: "1:40:22.367",
            fastestLapDriver: "Lewis Hamilton",
            fastestLapTime: "1:33.808"
        ),
        "USA": ScheduleRaceResult(
            id: "USA",
            podium: [
                PodiumFinisher(position: 1, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 2, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "Charles Leclerc", teamName: "Ferrari")
            ],
            biggestGainer: PositionGainer(driverName: "Yuki Tsunoda", teamName: "Red Bull Racing", gridPosition: 13, finishPosition: 7),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Charles Leclerc", teamName: "Ferrari"),
            totalLaps: 56,
            winningTime: "1:34:00.161",
            fastestLapDriver: "Kimi Antonelli",
            fastestLapTime: "1:37.577"
        ),
        "MEX": ScheduleRaceResult(
            id: "MEX",
            podium: [
                PodiumFinisher(position: 1, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Charles Leclerc", teamName: "Ferrari"),
                PodiumFinisher(position: 3, driverName: "Max Verstappen", teamName: "Red Bull Racing")
            ],
            biggestGainer: PositionGainer(driverName: "Oliver Bearman", teamName: "Haas", gridPosition: 9, finishPosition: 4),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Oliver Bearman", teamName: "Haas"),
            totalLaps: 71,
            winningTime: "1:37:58.574",
            fastestLapDriver: "George Russell",
            fastestLapTime: "1:20.052"
        ),
        "BRA": ScheduleRaceResult(
            id: "BRA",
            podium: [
                PodiumFinisher(position: 1, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Kimi Antonelli", teamName: "Mercedes"),
                PodiumFinisher(position: 3, driverName: "Max Verstappen", teamName: "Red Bull Racing")
            ],
            biggestGainer: PositionGainer(driverName: "Max Verstappen", teamName: "Red Bull Racing", gridPosition: 19, finishPosition: 3),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Max Verstappen", teamName: "Red Bull Racing"),
            totalLaps: 71,
            winningTime: "1:32:01.596",
            fastestLapDriver: "Alex Albon",
            fastestLapTime: "1:12.400"
        ),
        "LVG": ScheduleRaceResult(
            id: "LVG",
            podium: [
                PodiumFinisher(position: 1, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 2, driverName: "George Russell", teamName: "Mercedes"),
                PodiumFinisher(position: 3, driverName: "Kimi Antonelli", teamName: "Mercedes")
            ],
            biggestGainer: PositionGainer(driverName: "Kimi Antonelli", teamName: "Mercedes", gridPosition: 17, finishPosition: 3),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Kimi Antonelli", teamName: "Mercedes"),
            totalLaps: 50,
            winningTime: "1:21:08.429",
            fastestLapDriver: "Max Verstappen",
            fastestLapTime: "1:33.365"
        )
    ]
}
=======
import Foundation

struct PodiumFinisher: Identifiable, Equatable {
    let position: Int
    let driverName: String
    let teamName: String
    var id: Int { position }
}

struct PositionGainer: Equatable {
    let driverName: String
    let teamName: String
    let gridPosition: Int
    let finishPosition: Int
    var positionsGained: Int { max(0, gridPosition - finishPosition) }
}

struct DriverOfTheDayInfo: Equatable {
    let driverName: String
    let teamName: String
}

struct RaceWeatherInfo: Equatable {
    let airTempC: Int
    let trackTempC: Int?
    let condition: String
    let rainfallPercent: Int?
    let symbolName: String
}

struct ScheduleRaceResult: Identifiable, Equatable {
    let id: String // matches Race.id (e.g. "AUS", "CHN", ...)
    let podium: [PodiumFinisher] // 1st, 2nd, 3rd
    let biggestGainer: PositionGainer?
    let driverOfTheDay: DriverOfTheDayInfo?
    let totalLaps: Int
    let winningTime: String
    let fastestLapDriver: String
    let fastestLapTime: String
    var weather: RaceWeatherInfo? = nil

    func fastestLapTeam() -> String {
        podium.first(where: { $0.driverName == fastestLapDriver })?.teamName ?? "Formula 1"
    }
}

enum ScheduleRaceResultCatalog {
    static func result(for race: Race) -> ScheduleRaceResult? {
        resultsByRaceID[race.id]
    }

    static func highlightsURL(for race: Race) -> URL? {
        let query = "2026 \(race.circuit.name) Race Highlights"
            .addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "2026+F1+Race+Highlights"
        return URL(string: "https://www.youtube.com/watch?v=G_FfByX4QBI")
    }

    private static let resultsByRaceID: [String: ScheduleRaceResult] = [
        "AUS": ScheduleRaceResult(
            id: "AUS",
            podium: [
                PodiumFinisher(position: 1, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 3, driverName: "George Russell", teamName: "Mercedes")
            ],
            biggestGainer: PositionGainer(driverName: "Kimi Antonelli", teamName: "Mercedes", gridPosition: 16, finishPosition: 4),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Lando Norris", teamName: "McLaren"),
            totalLaps: 57,
            winningTime: "1:42:06.304",
            fastestLapDriver: "Lando Norris",
            fastestLapTime: "1:22.167"
        ),
        "CHN": ScheduleRaceResult(
            id: "CHN",
            podium: [
                PodiumFinisher(position: 1, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "George Russell", teamName: "Mercedes")
            ],
            biggestGainer: PositionGainer(driverName: "Oliver Bearman", teamName: "Haas", gridPosition: 17, finishPosition: 8),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Kimi Antonelli", teamName: "Mercedes"),
            totalLaps: 56,
            winningTime: "1:30:55.026",
            fastestLapDriver: "Lewis Hamilton",
            fastestLapTime: "1:35.069"
        ),
        "JPN": ScheduleRaceResult(
            id: "JPN",
            podium: [
                PodiumFinisher(position: 1, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 2, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "Oscar Piastri", teamName: "McLaren")
            ],
            biggestGainer: PositionGainer(driverName: "Isack Hadjar", teamName: "Racing Bulls", gridPosition: 14, finishPosition: 8),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Kimi Antonelli", teamName: "Mercedes"),
            totalLaps: 53,
            winningTime: "1:22:06.983",
            fastestLapDriver: "Kimi Antonelli",
            fastestLapTime: "1:30.965"
        ),
        "BHR": ScheduleRaceResult(
            id: "BHR",
            podium: [
                PodiumFinisher(position: 1, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "George Russell", teamName: "Mercedes"),
                PodiumFinisher(position: 3, driverName: "Lando Norris", teamName: "McLaren")
            ],
            biggestGainer: PositionGainer(driverName: "Oliver Bearman", teamName: "Haas", gridPosition: 20, finishPosition: 10),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Lewis Hamilton", teamName: "Ferrari"),
            totalLaps: 57,
            winningTime: "1:35:39.435",
            fastestLapDriver: "Oscar Piastri",
            fastestLapTime: "1:35.140"
        ),
        "KSA": ScheduleRaceResult(
            id: "KSA",
            podium: [
                PodiumFinisher(position: 1, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 3, driverName: "Charles Leclerc", teamName: "Ferrari")
            ],
            biggestGainer: PositionGainer(driverName: "Lando Norris", teamName: "McLaren", gridPosition: 10, finishPosition: 4),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Max Verstappen", teamName: "Red Bull Racing"),
            totalLaps: 50,
            winningTime: "1:21:06.758",
            fastestLapDriver: "Lando Norris",
            fastestLapTime: "1:31.778"
        ),
        "MIA": ScheduleRaceResult(
            id: "MIA",
            podium: [
                PodiumFinisher(position: 1, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "George Russell", teamName: "Mercedes")
            ],
            biggestGainer: PositionGainer(driverName: "Alex Albon", teamName: "Williams", gridPosition: 12, finishPosition: 5),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Oscar Piastri", teamName: "McLaren"),
            totalLaps: 57,
            winningTime: "1:28:51.587",
            fastestLapDriver: "Lando Norris",
            fastestLapTime: "1:29.746"
        ),
        "CAN": ScheduleRaceResult(
            id: "CAN",
            podium: [
                PodiumFinisher(position: 1, driverName: "George Russell", teamName: "Mercedes"),
                PodiumFinisher(position: 2, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 3, driverName: "Kimi Antonelli", teamName: "Mercedes")
            ],
            biggestGainer: PositionGainer(driverName: "Carlos Sainz", teamName: "Williams", gridPosition: 16, finishPosition: 10),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Kimi Antonelli", teamName: "Mercedes"),
            totalLaps: 70,
            winningTime: "1:31:52.688",
            fastestLapDriver: "George Russell",
            fastestLapTime: "1:14.119"
        ),
        "MON": ScheduleRaceResult(
            id: "MON",
            podium: [
                PodiumFinisher(position: 1, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Charles Leclerc", teamName: "Ferrari"),
                PodiumFinisher(position: 3, driverName: "Oscar Piastri", teamName: "McLaren")
            ],
            biggestGainer: PositionGainer(driverName: "Lewis Hamilton", teamName: "Ferrari", gridPosition: 7, finishPosition: 5),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Charles Leclerc", teamName: "Ferrari"),
            totalLaps: 78,
            winningTime: "1:40:33.843",
            fastestLapDriver: "Lando Norris",
            fastestLapTime: "1:13.221"
        ),
        "CAT": ScheduleRaceResult(
            id: "CAT",
            podium: [
                PodiumFinisher(position: 1, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "Charles Leclerc", teamName: "Ferrari")
            ],
            biggestGainer: PositionGainer(driverName: "Nico Hülkenberg", teamName: "Audi", gridPosition: 15, finishPosition: 5),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Max Verstappen", teamName: "Red Bull Racing"),
            totalLaps: 66,
            winningTime: "1:32:57.375",
            fastestLapDriver: "Oscar Piastri",
            fastestLapTime: "1:15.743"
        ),
        "AUT": ScheduleRaceResult(
            id: "AUT",
            podium: [
                PodiumFinisher(position: 1, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "Charles Leclerc", teamName: "Ferrari")
            ],
            biggestGainer: PositionGainer(driverName: "Gabriel Bortoleto", teamName: "Audi", gridPosition: 14, finishPosition: 8),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Gabriel Bortoleto", teamName: "Audi"),
            totalLaps: 70,
            winningTime: "1:23:47.693",
            fastestLapDriver: "Oscar Piastri",
            fastestLapTime: "1:07.924"
        ),
        "GBR": ScheduleRaceResult(
            id: "GBR",
            podium: [
                PodiumFinisher(position: 1, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "Nico Hülkenberg", teamName: "Audi")
            ],
            biggestGainer: PositionGainer(driverName: "Nico Hülkenberg", teamName: "Audi", gridPosition: 19, finishPosition: 3),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Nico Hülkenberg", teamName: "Audi"),
            totalLaps: 52,
            winningTime: "1:37:15.735",
            fastestLapDriver: "Oscar Piastri",
            fastestLapTime: "1:29.337"
        ),
        "BEL": ScheduleRaceResult(
            id: "BEL",
            podium: [
                PodiumFinisher(position: 1, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "Charles Leclerc", teamName: "Ferrari")
            ],
            biggestGainer: PositionGainer(driverName: "Lewis Hamilton", teamName: "Ferrari", gridPosition: 18, finishPosition: 7),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Lewis Hamilton", teamName: "Ferrari"),
            totalLaps: 44,
            winningTime: "1:25:22.601",
            fastestLapDriver: "Kimi Antonelli",
            fastestLapTime: "1:44.861"
        ),
        "HUN": ScheduleRaceResult(
            id: "HUN",
            podium: [
                PodiumFinisher(position: 1, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "George Russell", teamName: "Mercedes")
            ],
            biggestGainer: PositionGainer(driverName: "Kimi Antonelli", teamName: "Mercedes", gridPosition: 15, finishPosition: 10),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Gabriel Bortoleto", teamName: "Audi"),
            totalLaps: 70,
            winningTime: "1:35:21.231",
            fastestLapDriver: "George Russell",
            fastestLapTime: "1:19.409"
        ),
        "NED": ScheduleRaceResult(
            id: "NED",
            podium: [
                PodiumFinisher(position: 1, driverName: "Oscar Piastri", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 3, driverName: "Isack Hadjar", teamName: "Racing Bulls")
            ],
            biggestGainer: PositionGainer(driverName: "Alex Albon", teamName: "Williams", gridPosition: 15, finishPosition: 5),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Isack Hadjar", teamName: "Racing Bulls"),
            totalLaps: 72,
            winningTime: "1:38:29.849",
            fastestLapDriver: "Oscar Piastri",
            fastestLapTime: "1:12.271"
        ),
        "ITA": ScheduleRaceResult(
            id: "ITA",
            podium: [
                PodiumFinisher(position: 1, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 2, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "Oscar Piastri", teamName: "McLaren")
            ],
            biggestGainer: PositionGainer(driverName: "Lewis Hamilton", teamName: "Ferrari", gridPosition: 10, finishPosition: 6),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Max Verstappen", teamName: "Red Bull Racing"),
            totalLaps: 53,
            winningTime: "1:13:24.325",
            fastestLapDriver: "Lando Norris",
            fastestLapTime: "1:20.901"
        ),
        "MAD": ScheduleRaceResult(
            id: "MAD",
            podium: [
                PodiumFinisher(position: 1, driverName: "Charles Leclerc", teamName: "Ferrari"),
                PodiumFinisher(position: 2, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "Max Verstappen", teamName: "Red Bull Racing")
            ],
            biggestGainer: PositionGainer(driverName: "Carlos Sainz", teamName: "Williams", gridPosition: 13, finishPosition: 6),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Carlos Sainz", teamName: "Williams"),
            totalLaps: 55,
            winningTime: "1:31:14.210",
            fastestLapDriver: "Charles Leclerc",
            fastestLapTime: "1:23.480"
        ),
        "AZE": ScheduleRaceResult(
            id: "AZE",
            podium: [
                PodiumFinisher(position: 1, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 2, driverName: "George Russell", teamName: "Mercedes"),
                PodiumFinisher(position: 3, driverName: "Carlos Sainz", teamName: "Williams")
            ],
            biggestGainer: PositionGainer(driverName: "Yuki Tsunoda", teamName: "Red Bull Racing", gridPosition: 12, finishPosition: 6),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Carlos Sainz", teamName: "Williams"),
            totalLaps: 51,
            winningTime: "1:33:26.408",
            fastestLapDriver: "Max Verstappen",
            fastestLapTime: "1:43.388"
        ),
        "SGP": ScheduleRaceResult(
            id: "SGP",
            podium: [
                PodiumFinisher(position: 1, driverName: "George Russell", teamName: "Mercedes"),
                PodiumFinisher(position: 2, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 3, driverName: "Lando Norris", teamName: "McLaren")
            ],
            biggestGainer: PositionGainer(driverName: "Oliver Bearman", teamName: "Haas", gridPosition: 14, finishPosition: 9),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "George Russell", teamName: "Mercedes"),
            totalLaps: 62,
            winningTime: "1:40:22.367",
            fastestLapDriver: "Lewis Hamilton",
            fastestLapTime: "1:33.808"
        ),
        "USA": ScheduleRaceResult(
            id: "USA",
            podium: [
                PodiumFinisher(position: 1, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 2, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 3, driverName: "Charles Leclerc", teamName: "Ferrari")
            ],
            biggestGainer: PositionGainer(driverName: "Yuki Tsunoda", teamName: "Red Bull Racing", gridPosition: 13, finishPosition: 7),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Charles Leclerc", teamName: "Ferrari"),
            totalLaps: 56,
            winningTime: "1:34:00.161",
            fastestLapDriver: "Kimi Antonelli",
            fastestLapTime: "1:37.577"
        ),
        "MEX": ScheduleRaceResult(
            id: "MEX",
            podium: [
                PodiumFinisher(position: 1, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Charles Leclerc", teamName: "Ferrari"),
                PodiumFinisher(position: 3, driverName: "Max Verstappen", teamName: "Red Bull Racing")
            ],
            biggestGainer: PositionGainer(driverName: "Oliver Bearman", teamName: "Haas", gridPosition: 9, finishPosition: 4),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Oliver Bearman", teamName: "Haas"),
            totalLaps: 71,
            winningTime: "1:37:58.574",
            fastestLapDriver: "George Russell",
            fastestLapTime: "1:20.052"
        ),
        "BRA": ScheduleRaceResult(
            id: "BRA",
            podium: [
                PodiumFinisher(position: 1, driverName: "Lando Norris", teamName: "McLaren"),
                PodiumFinisher(position: 2, driverName: "Kimi Antonelli", teamName: "Mercedes"),
                PodiumFinisher(position: 3, driverName: "Max Verstappen", teamName: "Red Bull Racing")
            ],
            biggestGainer: PositionGainer(driverName: "Max Verstappen", teamName: "Red Bull Racing", gridPosition: 19, finishPosition: 3),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Max Verstappen", teamName: "Red Bull Racing"),
            totalLaps: 71,
            winningTime: "1:32:01.596",
            fastestLapDriver: "Alex Albon",
            fastestLapTime: "1:12.400"
        ),
        "LVG": ScheduleRaceResult(
            id: "LVG",
            podium: [
                PodiumFinisher(position: 1, driverName: "Max Verstappen", teamName: "Red Bull Racing"),
                PodiumFinisher(position: 2, driverName: "George Russell", teamName: "Mercedes"),
                PodiumFinisher(position: 3, driverName: "Kimi Antonelli", teamName: "Mercedes")
            ],
            biggestGainer: PositionGainer(driverName: "Kimi Antonelli", teamName: "Mercedes", gridPosition: 17, finishPosition: 3),
            driverOfTheDay: DriverOfTheDayInfo(driverName: "Kimi Antonelli", teamName: "Mercedes"),
            totalLaps: 50,
            winningTime: "1:21:08.429",
            fastestLapDriver: "Max Verstappen",
            fastestLapTime: "1:33.365"
        )
    ]
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
