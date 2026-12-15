//
//  RaceIntelDataProvider.swift
//  f1
//
//  Data provider abstraction and deterministic local mock backend for
//  development/demo mode, cleanly separated from verified live OpenF1 data.
//

import Foundation

protocol RaceIntelDataProviding {
    func productionEvents() -> [RaceIntelEvent]
    func demoUpcomingEvent(now: Date) -> RaceIntelEvent
    func demoEntryList() -> [RaceIntelEntryDriver]
    func demoSeededTheses() -> [RaceIntelThesis]
    func demoSimulatedClassification(for raceId: String, entryList: [RaceIntelEntryDriver]) -> RaceIntelOfficialClassification?
    func demoCareerProgress(theses: [RaceIntelThesis], simulatedBreakdowns: [RaceIntelScoreBreakdown], persistedUnlockedIds: Set<String>) -> RaceIntelDemoCareerProgress
    func advancedInsights(rank: RaceIntelAnalystRank, breakdowns: [RaceIntelScoreBreakdown], theses: [RaceIntelThesis]) -> [RaceIntelAdvancedInsight]
    func circuitTrends(from breakdowns: [RaceIntelScoreBreakdown]) -> [RaceIntelCircuitTrend]
    func driverTrends(from theses: [RaceIntelThesis]) -> [RaceIntelDriverTrend]
    func initialDemoLeagues(profile: RaceIntelAnalystProfile, userPoints: Int, rank: RaceIntelAnalystRank) -> [RaceIntelDemoLeague]
    func joinableDemoLeague(forCode code: String) -> RaceIntelDemoLeague?
}

struct RaceIntelLocalMockProvider: RaceIntelDataProviding {
    func productionEvents() -> [RaceIntelEvent] {
        RaceCalendar.all.map { race in
            RaceIntelEvent(
                id: race.id,
                round: race.round,
                name: race.circuit.name,
                place: race.circuit.place,
                flag: race.circuit.flag,
                lengthMeters: race.circuit.lengthM,
                raceDate: race.date,
                predictionDeadline: race.date.addingTimeInterval(-30 * 60),
                accentHex: "E8002D",
                isDemoEvent: false
            )
        }
    }

    func demoUpcomingEvent(now: Date = .now) -> RaceIntelEvent {
        // Stable upcoming Demo Grand Prix relative to launch so Demo Mode is always open
        let raceStart = now.addingTimeInterval(48 * 3_600)
        return RaceIntelEvent(
            id: "DEMO_AUS",
            round: 1,
            name: "Australian Grand Prix (Demo)",
            place: "Albert Park · Melbourne",
            flag: "🇦🇺",
            lengthMeters: 5278,
            raceDate: raceStart,
            predictionDeadline: raceStart.addingTimeInterval(-30 * 60),
            accentHex: "2B6CB0",
            isDemoEvent: true
        )
    }

    func demoEntryList() -> [RaceIntelEntryDriver] {
        let grid: [(id: String, first: String, last: String, team: String, number: String, hex: String)] = [
            ("NOR", "Lando", "Norris", "McLaren", "4", "FF8000"),
            ("PIA", "Oscar", "Piastri", "McLaren", "81", "FF8000"),
            ("LEC", "Charles", "Leclerc", "Ferrari", "16", "E8002D"),
            ("HAM", "Lewis", "Hamilton", "Ferrari", "44", "E8002D"),
            ("VER", "Max", "Verstappen", "Red Bull", "1", "3671C6"),
            ("LAW", "Liam", "Lawson", "Red Bull", "30", "3671C6"),
            ("RUS", "George", "Russell", "Mercedes", "63", "00A19C"),
            ("ANT", "Kimi", "Antonelli", "Mercedes", "12", "00A19C"),
            ("ALO", "Fernando", "Alonso", "Aston Martin", "14", "229971"),
            ("STR", "Lance", "Stroll", "Aston Martin", "18", "229971"),
            ("SAI", "Carlos", "Sainz", "Williams", "55", "1868DB"),
            ("ALB", "Alex", "Albon", "Williams", "23", "1868DB"),
            ("GAS", "Pierre", "Gasly", "Alpine", "10", "0093CC"),
            ("DOO", "Jack", "Doohan", "Alpine", "7", "0093CC"),
            ("TSU", "Yuki", "Tsunoda", "Racing Bulls", "22", "6692FF"),
            ("HAD", "Isack", "Hadjar", "Racing Bulls", "6", "6692FF"),
            ("BEA", "Oliver", "Bearman", "Haas", "87", "B6BABD"),
            ("OCO", "Esteban", "Ocon", "Haas", "31", "B6BABD"),
            ("HUL", "Nico", "Hülkenberg", "Kick Sauber", "27", "52E252"),
            ("BOR", "Gabriel", "Bortoleto", "Kick Sauber", "5", "52E252")
        ]

        return grid.map { item in
            RaceIntelEntryDriver(
                id: item.id,
                firstName: item.first,
                lastName: item.last,
                fullName: "\(item.first) \(item.last)",
                team: item.team,
                number: item.number,
                teamColorHex: item.hex,
                source: .localDemo
            )
        }
    }

    func demoSeededTheses() -> [RaceIntelThesis] {
        let baseDate = Date(timeIntervalSince1970: 1_773_000_000) // Deterministic reference timestamps
        return [
            RaceIntelThesis(
                id: UUID(uuidString: "A1111111-1111-1111-1111-111111111101")!,
                raceId: "AUS",
                round: 1,
                raceName: "Australian Grand Prix",
                circuitPlace: "Albert Park · Melbourne",
                p1DriverId: "NOR",
                p2DriverId: "VER",
                p3DriverId: "LEC",
                confidence: .high,
                raceCall: RaceIntelCallSelection(winnerPitStopCount: "2 Stops", winnerFinishingTyre: "Hard"),
                notes: "McLaren race pace advantage in medium-speed sectors.",
                submittedAt: baseDate,
                lockedAt: baseDate,
                status: .analyzed,
                isDemoSeeded: true
            ),
            RaceIntelThesis(
                id: UUID(uuidString: "A1111111-1111-1111-1111-111111111102")!,
                raceId: "CHN",
                round: 2,
                raceName: "Chinese Grand Prix",
                circuitPlace: "Shanghai International · China",
                p1DriverId: "PIA",
                p2DriverId: "NOR",
                p3DriverId: "VER",
                confidence: .confident,
                raceCall: RaceIntelCallSelection(winnerPitStopCount: "2 Stops", winnerFinishingTyre: "Hard"),
                notes: "Front-limited circuit suits McLaren front-axle stability.",
                submittedAt: baseDate.addingTimeInterval(7 * 86_400),
                lockedAt: baseDate.addingTimeInterval(7 * 86_400),
                status: .analyzed,
                isDemoSeeded: true
            ),
            RaceIntelThesis(
                id: UUID(uuidString: "A1111111-1111-1111-1111-111111111103")!,
                raceId: "JPN",
                round: 3,
                raceName: "Japanese Grand Prix",
                circuitPlace: "Suzuka · Japan",
                p1DriverId: "VER",
                p2DriverId: "NOR",
                p3DriverId: "PIA",
                confidence: .conviction,
                raceCall: RaceIntelCallSelection(winnerPitStopCount: "1 Stop", winnerFinishingTyre: "Hard"),
                notes: "High-speed Sector 1 efficiency favours Red Bull & McLaren.",
                submittedAt: baseDate.addingTimeInterval(21 * 86_400),
                lockedAt: baseDate.addingTimeInterval(21 * 86_400),
                status: .analyzed,
                isDemoSeeded: true
            )
        ]
    }

    func demoSimulatedClassification(for raceId: String, entryList: [RaceIntelEntryDriver]) -> RaceIntelOfficialClassification? {
        // Deterministic simulated classification for Demo Upcoming GP + 2026 catalog races
        let strategyByRace: [String: (stops: String, tyre: String)] = [
            "DEMO_AUS": ("2 Stops", "Hard"),
            "AUS": ("2 Stops", "Hard"),
            "CHN": ("2 Stops", "Hard"),
            "JPN": ("1 Stop", "Hard"),
            "BHR": ("2 Stops", "Medium"),
            "KSA": ("1 Stop", "Hard"),
            "MIA": ("1 Stop", "Hard"),
            "CAN": ("2 Stops", "Medium"),
            "MON": ("1 Stop", "Hard")
        ]

        if raceId == "DEMO_AUS" {
            return RaceIntelOfficialClassification(
                raceId: raceId,
                podiumDriverIds: ["NOR", "LEC", "VER"],
                simulatedWinnerPitStops: "2 Stops",
                simulatedWinnerTyre: "Hard",
                sourceLabel: RaceIntelDataSource.localDemo.rawValue,
                finalizedAt: nil,
                isVerifiedOfficial: false
            )
        }

        guard let race = RaceCalendar.all.first(where: { $0.id == raceId }),
              let result = ScheduleRaceResultCatalog.result(for: race) else {
            return nil
        }

        let nameToId: (String) -> String = { name in
            if let match = entryList.first(where: { $0.fullName.caseInsensitiveCompare(name) == .orderedSame }) {
                return match.id
            }
            if let rosterMatch = GPDriver.roster.first(where: { $0.full.caseInsensitiveCompare(name) == .orderedSame }) {
                return rosterMatch.id
            }
            let parts = name.split(separator: " ")
            return String((parts.last ?? Substring(name)).prefix(3)).uppercased()
        }

        let podiumIds = result.podium
            .sorted(by: { $0.position < $1.position })
            .map { nameToId($0.driverName) }

        let strat = strategyByRace[raceId] ?? ("2 Stops", "Hard")

        return RaceIntelOfficialClassification(
            raceId: raceId,
            podiumDriverIds: podiumIds,
            simulatedWinnerPitStops: strat.stops,
            simulatedWinnerTyre: strat.tyre,
            sourceLabel: RaceIntelDataSource.staticCatalog.rawValue,
            finalizedAt: nil,
            isVerifiedOfficial: false
        )
    }

    func demoCareerProgress(
        theses: [RaceIntelThesis],
        simulatedBreakdowns: [RaceIntelScoreBreakdown],
        persistedUnlockedIds: Set<String>
    ) -> RaceIntelDemoCareerProgress {
        let count = theses.count
        let totalSimulatedPts = simulatedBreakdowns.reduce(0) { $0 + $1.totalPoints }

        let perfectPodium = simulatedBreakdowns.contains(where: { $0.exactHitCount == 3 })
        let strategyHit = simulatedBreakdowns.contains(where: { b in
            guard let t = theses.first(where: { $0.raceId == b.raceId }), let call = t.raceCall else { return false }
            let pitMatch = call.winnerPitStopCount != nil && call.winnerPitStopCount == b.simulatedWinnerPitStops
            let tyreMatch = call.winnerFinishingTyre != nil && call.winnerFinishingTyre == b.simulatedWinnerTyre
            return pitMatch || tyreMatch
        })
        let consistencyCount = simulatedBreakdowns.filter { $0.podiumHitCount >= 1 }.count
        let monacoSpecialist = simulatedBreakdowns.contains(where: { $0.raceId == "MON" && ($0.totalPoints >= 12 || $0.podiumHitCount >= 2) })
        let exactWinnerUnlocked = simulatedBreakdowns.contains(where: { breakdown in
            guard let p1 = breakdown.rows.first(where: { $0.slot == .p1 }) else { return false }
            if case .exact = p1.outcome { return true }
            return false
        })

        let rawAchievements: [(id: String, title: String, detail: String, icon: String, cond: Bool, xp: Int, credits: Int, req: String)] = [
            ("ach_first_prediction", "First Prediction", "Submitted your first P1–P3 Grand Prix forecast.", "doc.text.fill", count >= 1, 120, 50, "Submit 1 Race Thesis"),
            ("ach_perfect_podium", "Perfect Podium", "Matched P1, P2, and P3 in exact order.", "trophy.fill", perfectPodium, 300, 150, "Hit all 3 podium positions exact"),
            ("ach_strategy_genius", "Strategy Genius", "Matched a simulated winner's pit-stop count or tyre.", "wrench.and.screwdriver.fill", strategyHit, 160, 90, "Match a Race Call strategy read"),
            ("ach_consistency_king", "Consistency King", "Scored podium points across 3+ events.", "waveform.path.ecg", consistencyCount >= 3, 200, 110, "Score podium points in 3+ events"),
            ("ach_monaco_specialist", "Monaco Specialist", "Scored 12+ pts or 2+ podium hits at Monaco.", "crown.fill", monacoSpecialist, 220, 120, "Excel at Monaco Grand Prix"),
            ("ach_season_analyst", "Season Analyst", "Submitted 5+ Grand Prix Race Theses.", "calendar.badge.checkmark", count >= 5, 250, 140, "Submit 5 Race Theses")
        ]

        let achievements: [RaceIntelAchievement] = rawAchievements.map { item in
            let unlocked = item.cond || persistedUnlockedIds.contains(item.id)
            return RaceIntelAchievement(
                id: item.id,
                title: item.title,
                detail: item.detail,
                icon: item.icon,
                isUnlocked: unlocked,
                rewardXP: item.xp,
                rewardCredits: item.credits,
                unlockConditionText: item.req
            )
        }

        let achievementXP = achievements.filter(\.isUnlocked).reduce(0) { $0 + $1.rewardXP }
        let achievementCredits = achievements.filter(\.isUnlocked).reduce(0) { $0 + $1.rewardCredits }

        let xp = (count * 70) + (totalSimulatedPts * 4) + achievementXP
        let credits = (count * 25) + (totalSimulatedPts * 5) + achievementCredits

        let rank = RaceIntelAnalystRank.rank(for: xp)
        let nextXP = rank.nextRank?.minXP ?? rank.minXP

        let milestones = [
            RaceIntelCareerMilestone(
                id: "m_first_thesis",
                title: "First Prediction",
                detail: "Submit a P1–P3 podium forecast",
                isCompleted: count >= 1,
                rewardLabel: "+120 Analyst XP"
            ),
            RaceIntelCareerMilestone(
                id: "m_three_theses",
                title: "Consistency King",
                detail: "Score podium points in 3+ events",
                isCompleted: consistencyCount >= 3,
                rewardLabel: "+200 Analyst XP"
            ),
            RaceIntelCareerMilestone(
                id: "m_high_accuracy",
                title: "Exact Winner Call",
                detail: "Correctly forecast P1 in a scored race",
                isCompleted: exactWinnerUnlocked,
                rewardLabel: "+150 Analyst XP"
            )
        ]

        return RaceIntelDemoCareerProgress(
            rank: rank,
            demoTier: "\(rank.title) (Demo)",
            demoCredits: credits,
            demoXP: xp,
            nextTierXP: nextXP,
            thesesSubmitted: count,
            milestones: milestones,
            achievements: achievements
        )
    }

    func advancedInsights(
        rank: RaceIntelAnalystRank,
        breakdowns: [RaceIntelScoreBreakdown],
        theses: [RaceIntelThesis]
    ) -> [RaceIntelAdvancedInsight] {
        let slotHitRate: (PodiumSlot) -> String = { slot in
            guard !breakdowns.isEmpty else { return "—" }
            let hits = breakdowns.filter { b in
                guard let row = b.rows.first(where: { $0.slot == slot }) else { return false }
                if case .miss = row.outcome { return false }
                return true
            }.count
            return "\(Int((Double(hits) / Double(breakdowns.count) * 100).rounded()))%"
        }

        let topTeam: String = {
            let counts = Dictionary(grouping: theses, by: { $0.p1DriverId }).mapValues(\.count)
            guard let topId = counts.max(by: { $0.value < $1.value })?.key,
                  let driver = demoEntryList().first(where: { $0.id == topId }) else {
                return "—"
            }
            return driver.team
        }()

        let patternSummary: String = {
            let exact = breakdowns.reduce(0) { $0 + $1.exactHitCount }
            let totalPodium = breakdowns.reduce(0) { $0 + $1.podiumHitCount }
            let partial = max(0, totalPodium - exact)
            let misses = max(0, (breakdowns.count * 3) - totalPodium)
            return "\(exact) Exact · \(partial) Partial · \(misses) Miss"
        }()

        return [
            RaceIntelAdvancedInsight(
                id: "ins_slot_p1_p3",
                title: "Slot Hit Profile (P1 / P2 / P3)",
                detail: "Shows which podium slot you predict most accurately, highlighting strengths and weaknesses.",
                metricValue: "P1 \(slotHitRate(.p1)) · P2 \(slotHitRate(.p2)) · P3 \(slotHitRate(.p3))",
                requiredRank: .rookieAnalyst,
                isUnlocked: true
            ),
            RaceIntelAdvancedInsight(
                id: "ins_constructor_lean",
                title: "Driver & Constructor Trends",
                detail: "Reveals the constructor you back most often for P1 race wins.",
                metricValue: topTeam,
                requiredRank: .raceObserver,
                isUnlocked: rank >= .raceObserver
            ),
            RaceIntelAdvancedInsight(
                id: "ins_high_conviction_roi",
                title: "High-Conviction Yield",
                detail: "Average Race Points earned when you log Strong (L4) or Conviction (L5) confidence.",
                metricValue: {
                    let high = breakdowns.filter { $0.confidence.rawValue >= 4 }
                    guard !high.isEmpty else { return "No L4–L5 events" }
                    let avg = Double(high.reduce(0) { $0 + $1.totalPoints }) / Double(high.count)
                    return String(format: "%.1f pts/race", avg)
                }(),
                requiredRank: .gridStrategist,
                isUnlocked: rank >= .gridStrategist
            ),
            RaceIntelAdvancedInsight(
                id: "ins_strategy_correlation",
                title: "Strategy Prediction Performance",
                detail: "Tracks pit-stop and finishing tyre Race Call reads across your Theses.",
                metricValue: {
                    let withCalls = theses.filter { $0.raceCall?.hasAnySelection == true }
                    return "\(withCalls.count) strategy calls logged"
                }(),
                requiredRank: .raceMaster,
                isUnlocked: rank >= .raceMaster
            ),
            RaceIntelAdvancedInsight(
                id: "ins_podium_patterns",
                title: "Historical Podium Patterns",
                detail: "Full distribution of exact hits, partial podiums, and misses across all scored events.",
                metricValue: patternSummary,
                requiredRank: .apexLegend,
                isUnlocked: rank >= .apexLegend
            )
        ]
    }

    func circuitTrends(from breakdowns: [RaceIntelScoreBreakdown]) -> [RaceIntelCircuitTrend] {
        breakdowns.map { b in
            RaceIntelCircuitTrend(
                id: b.raceId,
                raceName: b.raceName,
                points: b.totalPoints,
                podiumHits: b.podiumHitCount,
                exactHits: b.exactHitCount
            )
        }
    }

    func driverTrends(from theses: [RaceIntelThesis]) -> [RaceIntelDriverTrend] {
        let roster = Dictionary(uniqueKeysWithValues: demoEntryList().map { ($0.id, $0) })
        var counts: [String: (total: Int, p1: Int)] = [:]
        for t in theses {
            counts[t.p1DriverId, default: (0, 0)].total += 1
            counts[t.p1DriverId, default: (0, 0)].p1 += 1
            counts[t.p2DriverId, default: (0, 0)].total += 1
            counts[t.p3DriverId, default: (0, 0)].total += 1
        }
        return counts.compactMap { id, stats in
            let info = roster[id]
            return RaceIntelDriverTrend(
                id: id,
                driverName: info?.fullName ?? id,
                team: info?.team ?? "Constructor",
                selectionsCount: stats.total,
                p1Backings: stats.p1
            )
        }
        .sorted {
            if $0.selectionsCount != $1.selectionsCount { return $0.selectionsCount > $1.selectionsCount }
            return $0.p1Backings > $1.p1Backings
        }
    }

    func initialDemoLeagues(
        profile: RaceIntelAnalystProfile,
        userPoints: Int,
        rank: RaceIntelAnalystRank
    ) -> [RaceIntelDemoLeague] {
        let you = RaceIntelLeagueMember(
            id: "user_you",
            callsign: profile.callsign,
            team: profile.favoriteTeam,
            rankTitle: rank.title,
            totalPoints: userPoints,
            movementDelta: 1,
            isCurrentUser: true
        )

        return [
            RaceIntelDemoLeague(
                id: "dlg_weekly_sprint",
                name: "Weekly Sprint Analysts",
                inviteCode: "WEEK26",
                cadence: .weekly,
                description: "Weekly demo standings scored from your latest Grand Prix Race Points.",
                members: [
                    RaceIntelLeagueMember(id: "dl_w1", callsign: "M.SainzOps", team: "Williams", rankTitle: "Race Master", totalPoints: 24, movementDelta: 2, isCurrentUser: false),
                    RaceIntelLeagueMember(id: "dl_w2", callsign: "A.BrawnLab", team: "Mercedes", rankTitle: "Grid Strategist", totalPoints: 18, movementDelta: -1, isCurrentUser: false),
                    you
                ]
            ),
            RaceIntelDemoLeague(
                id: "dlg_paddock",
                name: "APEX GP Paddock Analysts",
                inviteCode: "APEX26",
                cadence: .season,
                description: "Season-long demo analyst benchmark across simulated 2026 Grands Prix.",
                members: [
                    RaceIntelLeagueMember(id: "dl_1", callsign: "K.Vettel-99", team: "Red Bull", rankTitle: "Apex Legend", totalPoints: 62, movementDelta: 0, isCurrentUser: false),
                    RaceIntelLeagueMember(id: "dl_2", callsign: "M.SainzOps", team: "Williams", rankTitle: "Race Master", totalPoints: 54, movementDelta: 1, isCurrentUser: false),
                    RaceIntelLeagueMember(id: "dl_3", callsign: "A.BrawnLab", team: "Mercedes", rankTitle: "Grid Strategist", totalPoints: 46, movementDelta: -1, isCurrentUser: false),
                    you
                ]
            ),
            RaceIntelDemoLeague(
                id: "dlg_pitwall",
                name: "Pit Wall Strategy Lab",
                inviteCode: "PITWLL",
                cadence: .season,
                description: "Season demo league focused on podium accuracy and race-pace reads.",
                members: [
                    RaceIntelLeagueMember(id: "dl_4", callsign: "R.NeweySim", team: "Aston Martin", rankTitle: "Apex Legend", totalPoints: 68, movementDelta: 1, isCurrentUser: false),
                    RaceIntelLeagueMember(id: "dl_5", callsign: "L.VasseurIQ", team: "Ferrari", rankTitle: "Grid Strategist", totalPoints: 49, movementDelta: -1, isCurrentUser: false),
                    you
                ]
            )
        ]
    }

    func joinableDemoLeague(forCode code: String) -> RaceIntelDemoLeague? {
        switch code.uppercased() {
        case "MONZA1":
            return RaceIntelDemoLeague(
                id: "dlg_monza",
                name: "Monza Telemetry Club",
                inviteCode: "MONZA1",
                cadence: .season,
                description: "High-speed circuit analysts (Demo League).",
                members: [
                    RaceIntelLeagueMember(id: "dl_m1", callsign: "TifosiTelemetry", team: "Ferrari", rankTitle: "Race Master", totalPoints: 58, movementDelta: 1, isCurrentUser: false),
                    RaceIntelLeagueMember(id: "dl_m2", callsign: "ParabolicaSim", team: "McLaren", rankTitle: "Grid Strategist", totalPoints: 44, movementDelta: 0, isCurrentUser: false)
                ]
            )
        case "SUZUKA":
            return RaceIntelDemoLeague(
                id: "dlg_suzuka",
                name: "Suzuka Sector 1",
                inviteCode: "SUZUKA",
                cadence: .weekly,
                description: "Weekly technical track analysts (Demo League).",
                members: [
                    RaceIntelLeagueMember(id: "dl_s1", callsign: "DegnerCurve", team: "Red Bull", rankTitle: "Race Master", totalPoints: 21, movementDelta: 1, isCurrentUser: false),
                    RaceIntelLeagueMember(id: "dl_s2", callsign: "SpoonApex", team: "Mercedes", rankTitle: "Race Observer", totalPoints: 14, movementDelta: -1, isCurrentUser: false)
                ]
            )
        default:
            return nil
        }
    }
}
