<<<<<<< HEAD
import SwiftUI

struct GridRivalsResultsView: View {
    @Bindable var tryOnStore: TryOnStore
    @Bindable var store: GridRivalsStore

    var body: some View {
        if let result = store.classification, let winner = result.winner {
            let rows: [SharedRaceResultRow] = result.standings.map { row in
                let isWinner = row.finalPosition == 1
                let reactionText: String = {
                    if row.driver.didJumpStart { return "Reaction: Jump Start" }
                    if let ms = row.driver.reactionMs { return "Reaction: \(ms) ms" }
                    return "Reaction: —"
                }()

                return SharedRaceResultRow(
                    id: row.id,
                    position: row.finalPosition,
                    driverName: row.driver.isUser ? "You" : row.driver.name,
                    accentColor: row.driver.color,
                    isHighlighted: row.driver.isUser,
                    strategySummary: row.driver.strategySummary,
                    secondaryMeta: "Grid P\(row.startingPosition)",
                    totalTimeText: TryOnRaceEngine.formatRaceTime(row.totalTime),
                    gapText: isWinner ? "WINNER" : String(format: "+%.3fs", row.gapToWinner),
                    bottomLeftText: reactionText,
                    bottomRightText: "Best Lap: \(TryOnRaceEngine.formatRaceTime(row.fastestLap))"
                )
            }

            SharedRaceResultsView(
                backTitle: "TRY-ON",
                eyebrow: "APEX GP · MULTIPLAYER",
                title: "Final Classification",
                subtitle: "\(result.circuit.grandPrixName) · \(result.circuit.totalLaps) laps · Simulated race result",
                winnerHeading: "RACE WINNER",
                winnerTitle: "\(winner.driver.isUser ? "You take" : "\(winner.driver.name) takes") the flag.",
                winnerSubtitle: "Total \(TryOnRaceEngine.formatRaceTime(winner.totalTime)) · Started P\(winner.startingPosition)",
                classificationHeading: "FINAL CLASSIFICATION (\(result.standings.count)-CAR)",
                rows: rows,
                insightTitle: "Why \(winner.driver.name) was fastest",
                insightBody: result.insightSummary,
                primaryButtonLabel: "Race Again",
                secondaryButtonLabel: "Back to TRY-ON",
                onBack: { tryOnStore.backToHome() },
                onPrimaryAction: { store.raceAgain() },
                onSecondaryAction: { tryOnStore.backToHome() }
            )
        }
    }
}
=======
import SwiftUI

struct GridRivalsResultsView: View {
    @Bindable var tryOnStore: TryOnStore
    @Bindable var store: GridRivalsStore

    var body: some View {
        if let result = store.classification, let winner = result.winner {
            let rows: [SharedRaceResultRow] = result.standings.map { row in
                let isWinner = row.finalPosition == 1
                let reactionText: String = {
                    if row.driver.didJumpStart { return "Reaction: Jump Start" }
                    if let ms = row.driver.reactionMs { return "Reaction: \(ms) ms" }
                    return "Reaction: —"
                }()

                return SharedRaceResultRow(
                    id: row.id,
                    position: row.finalPosition,
                    driverName: row.driver.isUser ? "You" : row.driver.name,
                    accentColor: row.driver.color,
                    isHighlighted: row.driver.isUser,
                    strategySummary: row.driver.strategySummary,
                    secondaryMeta: "Grid P\(row.startingPosition)",
                    totalTimeText: TryOnRaceEngine.formatRaceTime(row.totalTime),
                    gapText: isWinner ? "WINNER" : String(format: "+%.3fs", row.gapToWinner),
                    bottomLeftText: reactionText,
                    bottomRightText: "Best Lap: \(TryOnRaceEngine.formatRaceTime(row.fastestLap))"
                )
            }

            SharedRaceResultsView(
                backTitle: "TRY-ON",
                eyebrow: "APEX GP · MULTIPLAYER",
                title: "Final Classification",
                subtitle: "\(result.circuit.grandPrixName) · \(result.circuit.totalLaps) laps · Simulated race result",
                winnerHeading: "RACE WINNER",
                winnerTitle: "\(winner.driver.isUser ? "You take" : "\(winner.driver.name) takes") the flag.",
                winnerSubtitle: "Total \(TryOnRaceEngine.formatRaceTime(winner.totalTime)) · Started P\(winner.startingPosition)",
                classificationHeading: "FINAL CLASSIFICATION (\(result.standings.count)-CAR)",
                rows: rows,
                insightTitle: "Why \(winner.driver.name) was fastest",
                insightBody: result.insightSummary,
                primaryButtonLabel: "Race Again",
                secondaryButtonLabel: "Back to TRY-ON",
                onBack: { tryOnStore.backToHome() },
                onPrimaryAction: { store.raceAgain() },
                onSecondaryAction: { tryOnStore.backToHome() }
            )
        }
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
