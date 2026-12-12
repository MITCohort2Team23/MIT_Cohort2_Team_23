<<<<<<< HEAD
import SwiftUI

struct RaceDebriefView: View {
    @Bindable var store: TryOnStore

    var body: some View {
        if let result = store.raceResult {
            let userWon = result.finishedAheadOfBot
            let userStrategySummary = strategySummary(result.userStrategy)
            let botStrategySummary = strategySummary(result.botStrategy)
            let winnerTime = min(result.userTotalTime, result.botTotalTime)

            let userRow = SharedRaceResultRow(
                id: Driver.user.id,
                position: userWon ? 1 : 2,
                driverName: "You",
                accentColor: Driver.user.color,
                isHighlighted: true,
                strategySummary: userStrategySummary,
                secondaryMeta: String(format: "Pit loss %.1fs", result.userPitLossTotal),
                totalTimeText: TryOnRaceEngine.formatRaceTime(result.userTotalTime),
                gapText: userWon ? "WINNER" : String(format: "+%.3fs", abs(result.timeDelta)),
                bottomLeftText: "Stops: \(result.userPitStops)",
                bottomRightText: "Best Lap: \(TryOnRaceEngine.formatRaceTime(result.fastestUserLap))"
            )

            let botRow = SharedRaceResultRow(
                id: Driver.bot.id,
                position: userWon ? 2 : 1,
                driverName: Driver.bot.name,
                accentColor: Driver.bot.color,
                isHighlighted: false,
                strategySummary: botStrategySummary,
                secondaryMeta: String(format: "Pit loss %.1fs", result.botPitLossTotal),
                totalTimeText: TryOnRaceEngine.formatRaceTime(result.botTotalTime),
                gapText: userWon ? String(format: "+%.3fs", abs(result.timeDelta)) : "WINNER",
                bottomLeftText: "Stops: \(result.botPitStops)",
                bottomRightText: "Best Lap: \(TryOnRaceEngine.formatRaceTime(result.fastestBotLap))"
            )

            let orderedRows = userWon ? [userRow, botRow] : [botRow, userRow]

            SharedRaceResultsView(
                backTitle: "Strategy Lab",
                eyebrow: "TRY-ON · STRATEGY LAB",
                title: "Final Classification",
                subtitle: "\(result.circuit.grandPrixName) · \(result.circuit.totalLaps) laps · Simulated strategy result",
                winnerHeading: "BEST-PERFORMING STRATEGY",
                winnerTitle: userWon ? "You win on strategy." : "\(Driver.bot.name) takes the flag.",
                winnerSubtitle: "Total \(TryOnRaceEngine.formatRaceTime(winnerTime)) · Delta \(TryOnRaceEngine.formatDelta(result.timeDelta))",
                classificationHeading: "FINAL CLASSIFICATION (2-CAR)",
                rows: orderedRows,
                insightTitle: "Strategy Performance Summary",
                insightBody: summaryText(for: result),
                primaryButtonLabel: "Race Again",
                secondaryButtonLabel: "Back to TRY-ON",
                onBack: { store.rematch() },
                onPrimaryAction: { store.rematch() },
                onSecondaryAction: { store.backToHome() }
            )
        }
    }

    private func strategySummary(_ strategy: RaceStrategy) -> String {
        let codes = strategy.stintCompounds.map(\.shortCode).joined(separator: " → ")
        let stopLabel = strategy.pitStopCount == 1 ? "1 stop" : "\(strategy.pitStopCount) stops"
        return "\(codes) · \(stopLabel)"
    }

    private func summaryText(for result: RaceResult) -> String {
        let gapStr = String(format: "%.2fs", abs(result.timeDelta))
        if result.finishedAheadOfBot {
            return "Your \(result.userPitStops)-stop plan beat \(Driver.bot.name)'s \(result.botPitStops)-stop plan by \(gapStr), balancing tyre degradation against \(String(format: "%.1fs", result.userPitLossTotal)) of pit-lane loss."
        }
        return "\(Driver.bot.name)'s \(result.botPitStops)-stop plan finished \(gapStr) ahead. Try adjusting your pit-lap windows or tyre compounds to reduce stint degradation."
    }
}
=======
import SwiftUI

struct RaceDebriefView: View {
    @Bindable var store: TryOnStore

    var body: some View {
        if let result = store.raceResult {
            let userWon = result.finishedAheadOfBot
            let userStrategySummary = strategySummary(result.userStrategy)
            let botStrategySummary = strategySummary(result.botStrategy)
            let winnerTime = min(result.userTotalTime, result.botTotalTime)

            let userRow = SharedRaceResultRow(
                id: Driver.user.id,
                position: userWon ? 1 : 2,
                driverName: "You",
                accentColor: Driver.user.color,
                isHighlighted: true,
                strategySummary: userStrategySummary,
                secondaryMeta: String(format: "Pit loss %.1fs", result.userPitLossTotal),
                totalTimeText: TryOnRaceEngine.formatRaceTime(result.userTotalTime),
                gapText: userWon ? "WINNER" : String(format: "+%.3fs", abs(result.timeDelta)),
                bottomLeftText: "Stops: \(result.userPitStops)",
                bottomRightText: "Best Lap: \(TryOnRaceEngine.formatRaceTime(result.fastestUserLap))"
            )

            let botRow = SharedRaceResultRow(
                id: Driver.bot.id,
                position: userWon ? 2 : 1,
                driverName: Driver.bot.name,
                accentColor: Driver.bot.color,
                isHighlighted: false,
                strategySummary: botStrategySummary,
                secondaryMeta: String(format: "Pit loss %.1fs", result.botPitLossTotal),
                totalTimeText: TryOnRaceEngine.formatRaceTime(result.botTotalTime),
                gapText: userWon ? String(format: "+%.3fs", abs(result.timeDelta)) : "WINNER",
                bottomLeftText: "Stops: \(result.botPitStops)",
                bottomRightText: "Best Lap: \(TryOnRaceEngine.formatRaceTime(result.fastestBotLap))"
            )

            let orderedRows = userWon ? [userRow, botRow] : [botRow, userRow]

            SharedRaceResultsView(
                backTitle: "Strategy Lab",
                eyebrow: "TRY-ON · STRATEGY LAB",
                title: "Final Classification",
                subtitle: "\(result.circuit.grandPrixName) · \(result.circuit.totalLaps) laps · Simulated strategy result",
                winnerHeading: "BEST-PERFORMING STRATEGY",
                winnerTitle: userWon ? "You win on strategy." : "\(Driver.bot.name) takes the flag.",
                winnerSubtitle: "Total \(TryOnRaceEngine.formatRaceTime(winnerTime)) · Delta \(TryOnRaceEngine.formatDelta(result.timeDelta))",
                classificationHeading: "FINAL CLASSIFICATION (2-CAR)",
                rows: orderedRows,
                insightTitle: "Strategy Performance Summary",
                insightBody: summaryText(for: result),
                primaryButtonLabel: "Race Again",
                secondaryButtonLabel: "Back to TRY-ON",
                onBack: { store.rematch() },
                onPrimaryAction: { store.rematch() },
                onSecondaryAction: { store.backToHome() }
            )
        }
    }

    private func strategySummary(_ strategy: RaceStrategy) -> String {
        let codes = strategy.stintCompounds.map(\.shortCode).joined(separator: " → ")
        let stopLabel = strategy.pitStopCount == 1 ? "1 stop" : "\(strategy.pitStopCount) stops"
        return "\(codes) · \(stopLabel)"
    }

    private func summaryText(for result: RaceResult) -> String {
        let gapStr = String(format: "%.2fs", abs(result.timeDelta))
        if result.finishedAheadOfBot {
            return "Your \(result.userPitStops)-stop plan beat \(Driver.bot.name)'s \(result.botPitStops)-stop plan by \(gapStr), balancing tyre degradation against \(String(format: "%.1fs", result.userPitLossTotal)) of pit-lane loss."
        }
        return "\(Driver.bot.name)'s \(result.botPitStops)-stop plan finished \(gapStr) ahead. Try adjusting your pit-lap windows or tyre compounds to reduce stint degradation."
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
