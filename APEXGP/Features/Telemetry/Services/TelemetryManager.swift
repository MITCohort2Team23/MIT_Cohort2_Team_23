<<<<<<< HEAD
import Foundation
import SwiftUI

/// Central telemetry orchestrator that automatically chooses between OpenF1 and FastF1,
/// handles seamless provider fallback, and persists historical driver telemetry as local JSON files.
@MainActor
final class TelemetryManager {
    static let shared = TelemetryManager()

    private let openF1 = OpenF1Service()
    private let fastF1 = FastF1Service()
    private let localCache = TelemetryLocalCache.shared

    // Short-lived in-memory caches for the active app session only.
    private var sessionsMemoryCache: [String: [TelemetrySessionOption]] = [:]
    private var driversMemoryCache: [String: [GPDriver]] = [:]
    private var liveMatchupMemoryCache: [String: Matchup] = [:]

    private init() {}

    func clearInMemoryCache() {
        sessionsMemoryCache.removeAll()
        driversMemoryCache.removeAll()
        liveMatchupMemoryCache.removeAll()
    }

    // MARK: - 1. Automatic Session Discovery (No manual provider selection)

    func loadSessions(for circuit: GPCircuit, year: Int) async throws -> [TelemetrySessionOption] {
        let memKey = "\(year)|\(circuit.id)"
        if let cached = sessionsMemoryCache[memKey], !cached.isEmpty {
            return cached
        }

        let currentYear = Calendar.current.component(.year, from: Date())
        let preferOpenF1First = year >= currentYear

        var fastF1Options: [TelemetrySessionOption] = []
        var openF1Options: [TelemetrySessionOption] = []
        var lastError: Error?

        if preferOpenF1First {
            do {
                openF1Options = try await fetchOpenF1Sessions(for: circuit, year: year)
            } catch {
                lastError = error
            }
            if let ff1 = try? await fetchFastF1Sessions(for: circuit, year: year) {
                fastF1Options = ff1
            }
        } else {
            do {
                fastF1Options = try await fetchFastF1Sessions(for: circuit, year: year)
            } catch {
                lastError = error
            }
            if fastF1Options.isEmpty {
                do {
                    openF1Options = try await fetchOpenF1Sessions(for: circuit, year: year)
                } catch {
                    lastError = lastError ?? error
                }
            }
        }

        let merged = mergeSessions(fastF1: fastF1Options, openF1: openF1Options)
        if !merged.isEmpty {
            sessionsMemoryCache[memKey] = merged
            return merged
        }

        throw lastError ?? TelemetryError.emptyResponse("No sessions available for \(circuit.name) in \(year).")
    }

    // MARK: - 2. Automatic Driver Discovery

    func loadDrivers(for circuit: GPCircuit, session: TelemetrySessionOption) async throws -> [GPDriver] {
        let memKey = "\(session.year)|\(circuit.id)|\(session.code)"
        if let cached = driversMemoryCache[memKey], !cached.isEmpty {
            return cached
        }

        let preferOpenF1 = isSessionLiveOrCurrent(session)
        let drivers: [GPDriver]

        if preferOpenF1 {
            if let openF1Drivers = try? await fetchOpenF1Drivers(for: circuit, session: session), !openF1Drivers.isEmpty {
                drivers = openF1Drivers
            } else if let ff1Drivers = try? await fetchFastF1Drivers(for: circuit, session: session), !ff1Drivers.isEmpty {
                drivers = ff1Drivers
            } else {
                drivers = GPDriver.roster
            }
        } else {
            if let ff1Drivers = try? await fetchFastF1Drivers(for: circuit, session: session), !ff1Drivers.isEmpty {
                drivers = ff1Drivers
            } else if let openF1Drivers = try? await fetchOpenF1Drivers(for: circuit, session: session), !openF1Drivers.isEmpty {
                drivers = openF1Drivers
            } else {
                drivers = GPDriver.roster
            }
        }

        driversMemoryCache[memKey] = drivers
        return drivers
    }

    // MARK: - 3. Automatic Comparison Fetch (Cache -> Primary Provider -> Fallback Provider)

    func loadComparison(
        circuit: GPCircuit,
        driverA: GPDriver,
        driverB: GPDriver,
        session: TelemetrySessionOption,
        lapA: Int? = nil,
        lapB: Int? = nil,
        forceRefresh: Bool = false
    ) async throws -> Matchup {
        let isLive = isSessionLiveOrCurrent(session)

        // Guard against future sessions that haven't started yet
        if let startStr = session.dateStart, let startDate = Self.parseDate(startStr),
           startDate.timeIntervalSinceNow > 900 {
            throw TelemetryError.emptyResponse("\(session.name) for \(circuit.name) (\(session.year)) has not started yet.")
        }

        // Step A: Historical JSON Cache lookup (only when not live and not forcing refresh)
        if !isLive && !forceRefresh {
            if let cachedMatchup = await loadFromLocalJSONCache(
                circuit: circuit,
                driverA: driverA,
                driverB: driverB,
                session: session,
                lapA: lapA,
                lapB: lapB
            ) {
                return cachedMatchup
            }
        }

        // Step B: In-memory live cache when re-opening same live pair without forceRefresh
        let memKey = "\(session.year)|\(circuit.id)|\(session.code)|\(driverA.id)|\(driverB.id)|\(lapA ?? -1)|\(lapB ?? -1)"
        if isLive && !forceRefresh, let memHit = liveMatchupMemoryCache[memKey] {
            return memHit
        }

        // Step C: Provider Priority & Automatic Fallback
        // Live/current sessions -> OpenF1 first (never fall back to presenting historical as live)
        // Historical sessions   -> FastF1 first, automatic fallback to OpenF1 for the exact same session
        var primaryError: Error?
        var fallbackError: Error?

        if isLive {
            do {
                let openF1Matchup = try await fetchFromOpenF1(
                    circuit: circuit,
                    driverA: driverA,
                    driverB: driverB,
                    session: session,
                    lapA: lapA,
                    lapB: lapB,
                    treatAsLive: true
                )
                liveMatchupMemoryCache[memKey] = openF1Matchup
                return openF1Matchup
            } catch {
                primaryError = error
            }

            // Only fall back to FastF1 if session has already ended or FastF1 holds completed archive for this exact session;
            // FastF1 data is ALWAYS marked `.historical` (never presented as live).
            do {
                let ff1Matchup = try await fetchFromFastF1(
                    circuit: circuit,
                    driverA: driverA,
                    driverB: driverB,
                    session: session,
                    lapA: lapA,
                    lapB: lapB
                )
                if !isSessionOngoingOrFuture(session) {
                    await saveToLocalJSONCache(matchup: ff1Matchup, session: session, lapA: lapA, lapB: lapB)
                }
                return ff1Matchup
            } catch {
                fallbackError = error
            }
        } else {
            // Historical session: FastF1 primary -> OpenF1 automatic fallback
            do {
                let ff1Matchup = try await fetchFromFastF1(
                    circuit: circuit,
                    driverA: driverA,
                    driverB: driverB,
                    session: session,
                    lapA: lapA,
                    lapB: lapB
                )
                await saveToLocalJSONCache(matchup: ff1Matchup, session: session, lapA: lapA, lapB: lapB)
                return ff1Matchup
            } catch {
                primaryError = error
            }

            do {
                let openF1Matchup = try await fetchFromOpenF1(
                    circuit: circuit,
                    driverA: driverA,
                    driverB: driverB,
                    session: session,
                    lapA: lapA,
                    lapB: lapB,
                    treatAsLive: false
                )
                await saveToLocalJSONCache(matchup: openF1Matchup, session: session, lapA: lapA, lapB: lapB)
                return openF1Matchup
            } catch {
                fallbackError = error
            }
        }

        // Both providers failed
        let pMsg = primaryError?.localizedDescription ?? "Primary telemetry unavailable."
        let fMsg = fallbackError?.localizedDescription ?? "Fallback telemetry unavailable."
        throw TelemetryError.allProvidersFailed(
            "Unable to load \(session.name) telemetry for \(driverA.id) vs \(driverB.id). \(pMsg) Fallback: \(fMsg)"
        )
    }

    // MARK: - 4. OpenF1 Live Poll Tick (In-memory only)

    func fetchOpenF1LiveTick(
        sessionKey: Int,
        driverNumberA: Int,
        driverNumberB: Int,
        sinceDate: String?
    ) async throws -> (a: LiveCarStatus?, b: LiveCarStatus?, latestTimestamp: String?) {
        let carA = try await openF1.fetchCarData(sessionKey: sessionKey, driverNumber: driverNumberA, dateAfter: sinceDate)
        let carB = try await openF1.fetchCarData(sessionKey: sessionKey, driverNumber: driverNumberB, dateAfter: sinceDate)
        let posA = (try? await openF1.fetchPositions(sessionKey: sessionKey, driverNumber: driverNumberA)) ?? []
        let posB = (try? await openF1.fetchPositions(sessionKey: sessionKey, driverNumber: driverNumberB)) ?? []

        let latestA = carA.sorted(by: { $0.date < $1.date }).last
        let latestB = carB.sorted(by: { $0.date < $1.date }).last

        let statusA = latestA.map {
            LiveCarStatus(
                driverNumber: driverNumberA,
                position: posA.last?.position,
                sample: CarTelemetrySample(
                    speed: $0.speed ?? 0,
                    rpm: $0.rpm ?? 0,
                    throttle: $0.throttle ?? 0,
                    brake: min(100, max(0, $0.brake ?? 0)),
                    gear: Double($0.nGear ?? 0),
                    drs: ($0.drs ?? 0) >= 10 ? 100 : 0
                ),
                timestamp: $0.date
            )
        }

        let statusB = latestB.map {
            LiveCarStatus(
                driverNumber: driverNumberB,
                position: posB.last?.position,
                sample: CarTelemetrySample(
                    speed: $0.speed ?? 0,
                    rpm: $0.rpm ?? 0,
                    throttle: $0.throttle ?? 0,
                    brake: min(100, max(0, $0.brake ?? 0)),
                    gear: Double($0.nGear ?? 0),
                    drs: ($0.drs ?? 0) >= 10 ? 100 : 0
                ),
                timestamp: $0.date
            )
        }

        let newestDate = [latestA?.date, latestB?.date].compactMap { $0 }.max()
        return (statusA, statusB, newestDate)
    }

    // MARK: - Local JSON Cache Load / Save

    private func loadFromLocalJSONCache(
        circuit: GPCircuit,
        driverA: GPDriver,
        driverB: GPDriver,
        session: TelemetrySessionOption,
        lapA: Int?,
        lapB: Int?
    ) async -> Matchup? {
        let gpName = session.eventName ?? circuit.name
        async let entryATask = localCache.loadDriver(
            year: session.year,
            grandPrix: gpName,
            circuitId: circuit.id,
            sessionCode: session.code,
            driverCode: driverA.id,
            requestedLap: lapA
        )
        async let entryBTask = localCache.loadDriver(
            year: session.year,
            grandPrix: gpName,
            circuitId: circuit.id,
            sessionCode: session.code,
            driverCode: driverB.id,
            requestedLap: lapB
        )

        guard let cachedA = await entryATask, let cachedB = await entryBTask else {
            return nil
        }

        // Validate both drivers belong to the exact same session
        guard cachedA.year == cachedB.year,
              cachedA.circuitId == cachedB.circuitId,
              cachedA.sessionCode == cachedB.sessionCode else {
            return nil
        }

        let oldestCacheDate = min(cachedA.cachedAt, cachedB.cachedAt)
        return buildMatchupFromCache(
            circuit: circuit,
            driverA: driverA,
            driverB: driverB,
            cachedA: cachedA,
            cachedB: cachedB,
            cachedAt: oldestCacheDate
        )
    }

    private func saveToLocalJSONCache(
        matchup: Matchup,
        session: TelemetrySessionOption,
        lapA: Int?,
        lapB: Int?
    ) async {
        // Never persist live or ongoing session telemetry
        guard !matchup.isLive && !isSessionOngoingOrFuture(session) else { return }

        let now = Date()
        let gpName = session.eventName ?? matchup.circuit.name

        if let entryA = makeCacheEntry(
            matchup: matchup,
            driverIndex: 0,
            gpName: gpName,
            session: session,
            cachedAt: now
        ) {
            await localCache.saveDriver(entryA, requestedLap: lapA)
        }

        if let entryB = makeCacheEntry(
            matchup: matchup,
            driverIndex: 1,
            gpName: gpName,
            session: session,
            cachedAt: now
        ) {
            await localCache.saveDriver(entryB, requestedLap: lapB)
        }
    }

    private func makeCacheEntry(
        matchup: Matchup,
        driverIndex i: Int,
        gpName: String,
        session: TelemetrySessionOption,
        cachedAt: Date
    ) -> CachedDriverTelemetryDTO? {
        let speed = matchup.series(.speed, i)
        let throttle = matchup.series(.throttle, i)
        let rpm = matchup.series(.rpm, i)
        let brake = matchup.series(.brake, i)
        let gear = matchup.series(.gear, i)
        let drs = matchup.series(.drs, i)
        guard !speed.isEmpty,
              throttle.count == speed.count,
              rpm.count == speed.count,
              brake.count == speed.count,
              gear.count == speed.count,
              drs.count == speed.count else {
            return nil
        }

        let d = matchup.driver(i)
        let prof = matchup.profile(i)
        let num = i == 0 ? matchup.driverNumbers.0 : matchup.driverNumbers.1

        let payload = CachedDriverPayloadDTO(
            code: d.id,
            driverNumber: num.map(String.init) ?? d.number,
            fullName: d.full,
            teamName: d.team,
            teamColor: nil,
            position: matchup.driverPositions[i],
            lapNumber: matchup.lapNumbers[i],
            lapTimeS: prof.lap,
            sector1S: matchup.sectorTime(i, 0) > 0 ? matchup.sectorTime(i, 0) : nil,
            sector2S: matchup.sectorTime(i, 1) > 0 ? matchup.sectorTime(i, 1) : nil,
            sector3S: matchup.sectorTime(i, 2) > 0 ? matchup.sectorTime(i, 2) : nil,
            compound: matchup.compounds[i],
            tyreLife: matchup.tyreLives[i],
            zoneMetrics: CachedZoneMetricsDTO(
                top: prof.top,
                t11Brake: prof.t11Brake,
                t11Apex: prof.t11Apex,
                t11Exit: prof.t11Exit,
                t12Exit: prof.t12Exit,
                t12P50: prof.t12p50,
                t12P100: prof.t12p100
            ),
            telemetry: CachedTelemetryChannelsDTO(
                speed: speed,
                throttle: throttle,
                rpm: rpm,
                brake: brake,
                gear: gear,
                drs: drs
            ),
            timestamps: matchup.rawTimestamps[i],
            stints: matchup.tyreStints[i].map {
                CachedTyreStintDTO(
                    stintNumber: $0.stintNumber,
                    compound: $0.compound,
                    lapStart: $0.lapStart,
                    lapEnd: $0.lapEnd,
                    lapsCount: $0.lapsCount,
                    tyreAge: $0.tyreAge,
                    freshTyre: $0.freshTyre
                )
            },
            laps: matchup.lapSummaries[i].map {
                CachedLapSummaryDTO(
                    lapNumber: $0.lapNumber,
                    lapTimeS: $0.lapTimeS,
                    sector1S: $0.sector1S,
                    sector2S: $0.sector2S,
                    sector3S: $0.sector3S,
                    compound: $0.compound,
                    tyreLife: $0.tyreLife,
                    isPersonalBest: $0.isPersonalBest
                )
            }
        )

        return CachedDriverTelemetryDTO(
            schemaVersion: TelemetryLocalCache.currentSchemaVersion,
            cachedAt: cachedAt,
            year: session.year,
            circuitId: matchup.circuit.id,
            eventName: gpName,
            sessionCode: session.code,
            sessionName: session.name,
            sessionDateStart: session.dateStart,
            sessionDateEnd: session.dateEnd,
            provider: matchup.provider,
            telemetryOrigin: matchup.statusSummary,
            circuitLengthM: matchup.circuitLengthM,
            driver: payload
        )
    }

    private func buildMatchupFromCache(
        circuit: GPCircuit,
        driverA: GPDriver,
        driverB: GPDriver,
        cachedA: CachedDriverTelemetryDTO,
        cachedB: CachedDriverTelemetryDTO,
        cachedAt: Date
    ) -> Matchup {
        func makeSeries(_ p: CachedDriverPayloadDTO) -> [FlowMetric: [Double]] {
            [
                .speed: p.telemetry.speed,
                .brake: p.telemetry.brake,
                .throttle: p.telemetry.throttle,
                .drs: p.telemetry.drs,
                .rpm: p.telemetry.rpm,
                .gear: p.telemetry.gear,
                .tyrePerformance: Self.tyreConditionTrace(
                    speed: p.telemetry.speed,
                    brake: p.telemetry.brake,
                    compound: p.compound,
                    tyreLife: p.tyreLife
                )
            ]
        }

        func makeProfile(_ p: CachedDriverPayloadDTO) -> GPProfile {
            GPProfile(
                top: p.zoneMetrics.top,
                t11Brake: p.zoneMetrics.t11Brake,
                t11Apex: p.zoneMetrics.t11Apex,
                t11Exit: p.zoneMetrics.t11Exit,
                t12Exit: p.zoneMetrics.t12Exit,
                t12p50: p.zoneMetrics.t12P50,
                t12p100: p.zoneMetrics.t12P100,
                cornerK: 1.0,
                lap: p.lapTimeS
            )
        }

        let da = cachedA.driver, db = cachedB.driver
        let stintsA = da.stints.map {
            TyreStintInfo(stintNumber: $0.stintNumber, compound: $0.compound, lapStart: $0.lapStart, lapEnd: $0.lapEnd, lapsCount: $0.lapsCount, tyreAge: $0.tyreAge, freshTyre: $0.freshTyre)
        }
        let stintsB = db.stints.map {
            TyreStintInfo(stintNumber: $0.stintNumber, compound: $0.compound, lapStart: $0.lapStart, lapEnd: $0.lapEnd, lapsCount: $0.lapsCount, tyreAge: $0.tyreAge, freshTyre: $0.freshTyre)
        }
        let lapsA = da.laps.map {
            LapSummaryInfo(lapNumber: $0.lapNumber, lapTimeS: $0.lapTimeS, sector1S: $0.sector1S, sector2S: $0.sector2S, sector3S: $0.sector3S, compound: $0.compound, tyreLife: $0.tyreLife, isPersonalBest: $0.isPersonalBest)
        }
        let lapsB = db.laps.map {
            LapSummaryInfo(lapNumber: $0.lapNumber, lapTimeS: $0.lapTimeS, sector1S: $0.sector1S, sector2S: $0.sector2S, sector3S: $0.sector3S, compound: $0.compound, tyreLife: $0.tyreLife, isPersonalBest: $0.isPersonalBest)
        }

        let formattedAge = Self.relativeTimeDescription(from: cachedAt)

        return Matchup(
            circuit: circuit,
            a: driverA,
            b: driverB,
            provider: cachedA.provider,
            dataStatus: .cached,
            cachedAt: cachedAt,
            sessionTitle: "\(cachedA.year) \(cachedA.sessionName)",
            sessionCode: cachedA.sessionCode,
            seasonYear: cachedA.year,
            openF1SessionKey: nil,
            driverNumbers: (Int(da.driverNumber), Int(db.driverNumber)),
            isLive: false,
            circuitLengthM: max(cachedA.circuitLengthM, cachedB.circuitLengthM),
            pa: makeProfile(da),
            pb: makeProfile(db),
            seriesA: makeSeries(da),
            seriesB: makeSeries(db),
            realSectors: [[da.sector1S, da.sector2S, da.sector3S], [db.sector1S, db.sector2S, db.sector3S]],
            lapNumbers: [da.lapNumber, db.lapNumber],
            driverPositions: [da.position, db.position],
            compounds: [da.compound, db.compound],
            tyreLives: [da.tyreLife, db.tyreLife],
            tyreStints: [stintsA, stintsB],
            lapSummaries: [lapsA, lapsB],
            rawTimestamps: [da.timestamps, db.timestamps],
            statusSummary: "Cached telemetry · \(formattedAge)"
        )
    }

    // MARK: - Provider Fetchers (FastF1 & OpenF1)

    private func fetchFastF1Sessions(for circuit: GPCircuit, year: Int) async throws -> [TelemetrySessionOption] {
        let resp = try await fastF1.fetchSessions(year: year, event: circuit.name)
        guard let event = resp.events.first else {
            throw TelemetryError.emptyResponse("No sessions found for \(circuit.name) (\(year)).")
        }
        return event.sessions.map { item in
            let isLive = Self.isSessionCurrentlyLive(dateStart: item.dateUtc, dateEnd: nil, assumeTwoHours: true)
            return TelemetrySessionOption(
                id: "\(year)-\(circuit.id)-\(item.code)",
                year: year,
                code: item.code,
                name: item.name,
                dateStart: item.dateUtc,
                dateEnd: nil,
                openF1SessionKey: nil,
                eventName: event.eventName,
                isLiveAvailable: isLive
            )
        }
    }

    private func fetchOpenF1Sessions(for circuit: GPCircuit, year: Int) async throws -> [TelemetrySessionOption] {
        let allYear = try await openF1.fetchSessions(year: year, countryOrLocation: nil)
        let tokens = circuitSearchTokens(for: circuit)
        let matching = allYear.filter { s in
            let hay = "\(s.countryName ?? "") \(s.location ?? "") \(s.circuitShortName ?? "")".lowercased()
            return tokens.contains { hay.contains($0) }
        }
        guard !matching.isEmpty else {
            throw TelemetryError.emptyResponse("No sessions found for \(circuit.name) in \(year).")
        }
        return matching.map { s in
            let code = sessionCode(from: s.sessionName ?? s.sessionType ?? "Q")
            let isLive = Self.isSessionCurrentlyLive(dateStart: s.dateStart, dateEnd: s.dateEnd, assumeTwoHours: false)
            return TelemetrySessionOption(
                id: "\(year)-\(circuit.id)-\(code)",
                year: s.year ?? year,
                code: code,
                name: s.sessionName ?? s.sessionType ?? "Session",
                dateStart: s.dateStart,
                dateEnd: s.dateEnd,
                openF1SessionKey: s.sessionKey,
                eventName: circuit.name,
                isLiveAvailable: isLive
            )
        }
    }

    private func mergeSessions(
        fastF1: [TelemetrySessionOption],
        openF1: [TelemetrySessionOption]
    ) -> [TelemetrySessionOption] {
        if fastF1.isEmpty { return openF1 }
        if openF1.isEmpty { return fastF1 }

        let openMap = Dictionary(uniqueKeysWithValues: openF1.map { ($0.code.uppercased(), $0) })
        var merged = fastF1.map { f -> TelemetrySessionOption in
            if let o = openMap[f.code.uppercased()] {
                return TelemetrySessionOption(
                    id: f.id,
                    year: f.year,
                    code: f.code,
                    name: f.name,
                    dateStart: o.dateStart ?? f.dateStart,
                    dateEnd: o.dateEnd ?? f.dateEnd,
                    openF1SessionKey: o.openF1SessionKey,
                    eventName: f.eventName,
                    isLiveAvailable: o.isLiveAvailable
                )
            }
            return f
        }
        let existingCodes = Set(merged.map { $0.code.uppercased() })
        for o in openF1 where !existingCodes.contains(o.code.uppercased()) {
            merged.append(o)
        }
        return merged
    }

    private func fetchFastF1Drivers(for circuit: GPCircuit, session: TelemetrySessionOption) async throws -> [GPDriver] {
        let resp = try await fastF1.fetchDrivers(
            year: session.year,
            event: session.eventName ?? circuit.name,
            sessionCode: session.code
        )
        return resp.drivers.map { d in
            mergeWithLocalRoster(
                code: d.code,
                first: d.firstName,
                last: d.lastName,
                team: d.teamName,
                number: d.driverNumber,
                hexColor: d.teamColor
            )
        }
    }

    private func fetchOpenF1Drivers(for circuit: GPCircuit, session: TelemetrySessionOption) async throws -> [GPDriver] {
        let sk: Int
        if let existingKey = session.openF1SessionKey {
            sk = existingKey
        } else {
            let candidates = try await fetchOpenF1Sessions(for: circuit, year: session.year)
            guard let matched = candidates.first(where: { $0.code.uppercased() == session.code.uppercased() }),
                  let resolvedKey = matched.openF1SessionKey else {
                return []
            }
            sk = resolvedKey
        }

        let raw = try await openF1.fetchDrivers(sessionKey: sk)
        var seen = Set<String>()
        var out: [GPDriver] = []
        for d in raw {
            let code = (d.nameAcronym ?? "").uppercased()
            guard !code.isEmpty, seen.insert(code).inserted else { continue }
            let full = (d.fullName ?? d.broadcastName ?? code).trimmingCharacters(in: .whitespaces)
            let parts = full.split(separator: " ", maxSplits: 1).map(String.init)
            let first = parts.first ?? code
            let last = parts.count > 1 ? parts[1] : first
            out.append(
                mergeWithLocalRoster(
                    code: code,
                    first: first,
                    last: last,
                    team: d.teamName ?? "Formula 1",
                    number: String(d.driverNumber),
                    hexColor: d.teamColour
                )
            )
        }
        return out
    }

    private func fetchFromFastF1(
        circuit: GPCircuit,
        driverA: GPDriver,
        driverB: GPDriver,
        session: TelemetrySessionOption,
        lapA: Int?,
        lapB: Int?
    ) async throws -> Matchup {
        let resp = try await fastF1.fetchComparison(
            year: session.year,
            event: session.eventName ?? circuit.name,
            sessionCode: session.code,
            driverA: driverA.id,
            driverB: driverB.id,
            lapA: lapA,
            lapB: lapB,
            samples: 201
        )

        guard isConsistentTelemetry(resp.driverA.telemetry),
              isConsistentTelemetry(resp.driverB.telemetry) else {
            throw TelemetryError.emptyResponse("FastF1 returned incomplete telemetry for \(driverA.id) vs \(driverB.id).")
        }

        let seriesA: [FlowMetric: [Double]] = [
            .speed: resp.driverA.telemetry.speed,
            .brake: resp.driverA.telemetry.brake,
            .throttle: resp.driverA.telemetry.throttle,
            .drs: resp.driverA.telemetry.drs,
            .rpm: resp.driverA.telemetry.rpm,
            .gear: resp.driverA.telemetry.gear,
            .tyrePerformance: Self.tyreConditionTrace(
                speed: resp.driverA.telemetry.speed,
                brake: resp.driverA.telemetry.brake,
                compound: resp.driverA.compound,
                tyreLife: resp.driverA.tyreLife
            )
        ]

        let seriesB: [FlowMetric: [Double]] = [
            .speed: resp.driverB.telemetry.speed,
            .brake: resp.driverB.telemetry.brake,
            .throttle: resp.driverB.telemetry.throttle,
            .drs: resp.driverB.telemetry.drs,
            .rpm: resp.driverB.telemetry.rpm,
            .gear: resp.driverB.telemetry.gear,
            .tyrePerformance: Self.tyreConditionTrace(
                speed: resp.driverB.telemetry.speed,
                brake: resp.driverB.telemetry.brake,
                compound: resp.driverB.compound,
                tyreLife: resp.driverB.tyreLife
            )
        ]

        let profA = GPProfile(
            top: resp.driverA.zoneMetrics.top,
            t11Brake: resp.driverA.zoneMetrics.t11Brake,
            t11Apex: resp.driverA.zoneMetrics.t11Apex,
            t11Exit: resp.driverA.zoneMetrics.t11Exit,
            t12Exit: resp.driverA.zoneMetrics.t12Exit,
            t12p50: resp.driverA.zoneMetrics.t12P50,
            t12p100: resp.driverA.zoneMetrics.t12P100,
            cornerK: 1.0,
            lap: resp.driverA.lapTimeS ?? 0
        )

        let profB = GPProfile(
            top: resp.driverB.zoneMetrics.top,
            t11Brake: resp.driverB.zoneMetrics.t11Brake,
            t11Apex: resp.driverB.zoneMetrics.t11Apex,
            t11Exit: resp.driverB.zoneMetrics.t11Exit,
            t12Exit: resp.driverB.zoneMetrics.t12Exit,
            t12p50: resp.driverB.zoneMetrics.t12P50,
            t12p100: resp.driverB.zoneMetrics.t12P100,
            cornerK: 1.0,
            lap: resp.driverB.lapTimeS ?? 0
        )

        let stintsA = resp.driverA.stints.map {
            TyreStintInfo(stintNumber: $0.stintNumber, compound: $0.compound, lapStart: $0.lapStart, lapEnd: $0.lapEnd, lapsCount: $0.lapsCount, tyreAge: $0.tyreAge, freshTyre: $0.freshTyre)
        }
        let stintsB = resp.driverB.stints.map {
            TyreStintInfo(stintNumber: $0.stintNumber, compound: $0.compound, lapStart: $0.lapStart, lapEnd: $0.lapEnd, lapsCount: $0.lapsCount, tyreAge: $0.tyreAge, freshTyre: $0.freshTyre)
        }
        let lapsA = resp.driverA.laps.map {
            LapSummaryInfo(lapNumber: $0.lapNumber, lapTimeS: $0.lapTimeS, sector1S: $0.sector1S, sector2S: $0.sector2S, sector3S: $0.sector3S, compound: $0.compound, tyreLife: $0.tyreLife, isPersonalBest: $0.isPersonalBest)
        }
        let lapsB = resp.driverB.laps.map {
            LapSummaryInfo(lapNumber: $0.lapNumber, lapTimeS: $0.lapTimeS, sector1S: $0.sector1S, sector2S: $0.sector2S, sector3S: $0.sector3S, compound: $0.compound, tyreLife: $0.tyreLife, isPersonalBest: $0.isPersonalBest)
        }

        return Matchup(
            circuit: circuit,
            a: driverA,
            b: driverB,
            provider: .fastF1,
            dataStatus: .historical,
            cachedAt: nil,
            sessionTitle: "\(resp.year) \(resp.sessionName)",
            sessionCode: resp.sessionCode,
            seasonYear: resp.year,
            openF1SessionKey: session.openF1SessionKey,
            driverNumbers: (Int(resp.driverA.driverNumber), Int(resp.driverB.driverNumber)),
            isLive: false,
            circuitLengthM: resp.circuitLengthM,
            pa: profA,
            pb: profB,
            seriesA: seriesA,
            seriesB: seriesB,
            realSectors: [
                [resp.driverA.sector1S, resp.driverA.sector2S, resp.driverA.sector3S],
                [resp.driverB.sector1S, resp.driverB.sector2S, resp.driverB.sector3S]
            ],
            lapNumbers: [resp.driverA.lapNumber, resp.driverB.lapNumber],
            driverPositions: [resp.driverA.position, resp.driverB.position],
            compounds: [resp.driverA.compound, resp.driverB.compound],
            tyreLives: [resp.driverA.tyreLife, resp.driverB.tyreLife],
            tyreStints: [stintsA, stintsB],
            lapSummaries: [lapsA, lapsB],
            rawTimestamps: [[], []],
            statusSummary: "Historical telemetry"
        )
    }

    private func fetchFromOpenF1(
        circuit: GPCircuit,
        driverA: GPDriver,
        driverB: GPDriver,
        session: TelemetrySessionOption,
        lapA: Int?,
        lapB: Int?,
        treatAsLive: Bool
    ) async throws -> Matchup {
        let resolvedSessionKey: Int
        let resolvedTitle: String
        let resolvedLive: Bool

        if let sk = session.openF1SessionKey {
            resolvedSessionKey = sk
            resolvedTitle = "\(session.year) \(session.name)"
            resolvedLive = treatAsLive && Self.isSessionCurrentlyLive(dateStart: session.dateStart, dateEnd: session.dateEnd, assumeTwoHours: false)
        } else {
            let candidates = try await fetchOpenF1Sessions(for: circuit, year: session.year)
            guard let matched = candidates.first(where: { $0.code.uppercased() == session.code.uppercased() }),
                  let sk = matched.openF1SessionKey else {
                throw TelemetryError.emptyResponse("OpenF1 has no matching \(session.name) session for \(circuit.name) (\(session.year)).")
            }
            resolvedSessionKey = sk
            resolvedTitle = "\(matched.year) \(matched.name)"
            resolvedLive = treatAsLive && matched.isLiveAvailable
        }

        let driversDTO = try await openF1.fetchDrivers(sessionKey: resolvedSessionKey)
        guard let numA = resolveDriverNumber(driver: driverA, from: driversDTO),
              let numB = resolveDriverNumber(driver: driverB, from: driversDTO) else {
            throw TelemetryError.emptyResponse("Both drivers (\(driverA.id), \(driverB.id)) must participate in the selected session.")
        }

        let aData = try await fetchOpenF1DriverLapData(
            sessionKey: resolvedSessionKey,
            driverNumber: numA,
            driverCode: driverA.id,
            requestedLap: lapA,
            fallbackCircuitLength: circuit.lengthM
        )
        let bData = try await fetchOpenF1DriverLapData(
            sessionKey: resolvedSessionKey,
            driverNumber: numB,
            driverCode: driverB.id,
            requestedLap: lapB,
            fallbackCircuitLength: circuit.lengthM
        )

        let circuitLen = max(aData.totalDistanceM, bData.totalDistanceM, circuit.lengthM)

        let seriesA: [FlowMetric: [Double]] = [
            .speed: aData.speed,
            .brake: aData.brake,
            .throttle: aData.throttle,
            .drs: aData.drs,
            .rpm: aData.rpm,
            .gear: aData.gear,
            .tyrePerformance: Self.tyreConditionTrace(speed: aData.speed, brake: aData.brake, compound: aData.compound, tyreLife: aData.tyreLife)
        ]
        let seriesB: [FlowMetric: [Double]] = [
            .speed: bData.speed,
            .brake: bData.brake,
            .throttle: bData.throttle,
            .drs: bData.drs,
            .rpm: bData.rpm,
            .gear: bData.gear,
            .tyrePerformance: Self.tyreConditionTrace(speed: bData.speed, brake: bData.brake, compound: bData.compound, tyreLife: bData.tyreLife)
        ]

        let profA = Self.profileFromSpeed(aData.speed, lapTime: aData.lapDuration)
        let profB = Self.profileFromSpeed(bData.speed, lapTime: bData.lapDuration)
        let status: TelemetryDataStatus = resolvedLive ? .live : .historical

        return Matchup(
            circuit: circuit,
            a: driverA,
            b: driverB,
            provider: .openF1,
            dataStatus: status,
            cachedAt: nil,
            sessionTitle: resolvedTitle,
            sessionCode: session.code,
            seasonYear: session.year,
            openF1SessionKey: resolvedSessionKey,
            driverNumbers: (numA, numB),
            isLive: resolvedLive,
            circuitLengthM: circuitLen,
            pa: profA,
            pb: profB,
            seriesA: seriesA,
            seriesB: seriesB,
            realSectors: [aData.sectors, bData.sectors],
            lapNumbers: [aData.lapNumber, bData.lapNumber],
            driverPositions: [aData.position, bData.position],
            compounds: [aData.compound, bData.compound],
            tyreLives: [aData.tyreLife, bData.tyreLife],
            tyreStints: [aData.stints, bData.stints],
            lapSummaries: [aData.lapSummaries, bData.lapSummaries],
            rawTimestamps: [aData.timestamps, bData.timestamps],
            statusSummary: status.rawValue
        )
    }

    private struct OpenF1DriverBundle {
        let speed: [Double]
        let throttle: [Double]
        let rpm: [Double]
        let brake: [Double]
        let gear: [Double]
        let drs: [Double]
        let timestamps: [String]
        let totalDistanceM: Double
        let lapDuration: Double
        let lapNumber: Int?
        let sectors: [Double?]
        let position: Int?
        let compound: String?
        let tyreLife: Int?
        let stints: [TyreStintInfo]
        let lapSummaries: [LapSummaryInfo]
    }

    private func fetchOpenF1DriverLapData(
        sessionKey: Int,
        driverNumber: Int,
        driverCode: String,
        requestedLap: Int?,
        fallbackCircuitLength: Double
    ) async throws -> OpenF1DriverBundle {
        let lapsRaw = try await openF1.fetchLaps(sessionKey: sessionKey, driverNumber: driverNumber)
        let stintsRaw = (try? await openF1.fetchStints(sessionKey: sessionKey, driverNumber: driverNumber)) ?? []
        let posRaw = (try? await openF1.fetchPositions(sessionKey: sessionKey, driverNumber: driverNumber)) ?? []

        let stints: [TyreStintInfo] = stintsRaw
            .sorted { $0.stintNumber < $1.stintNumber }
            .map { st in
                let ls = st.lapStart ?? 1
                let le = st.lapEnd ?? ls
                return TyreStintInfo(
                    stintNumber: st.stintNumber,
                    compound: (st.compound ?? "UNKNOWN").uppercased(),
                    lapStart: ls,
                    lapEnd: le,
                    lapsCount: max(1, le - ls + 1),
                    tyreAge: st.tyreAgeAtStart,
                    freshTyre: st.tyreAgeAtStart.map { $0 == 0 }
                )
            }

        func compoundInfo(for lapNum: Int) -> (String?, Int?) {
            for st in stints where lapNum >= st.lapStart && lapNum <= st.lapEnd {
                let age = (st.tyreAge ?? 0) + (lapNum - st.lapStart)
                return (st.compound, age)
            }
            return (nil, nil)
        }

        let timedLaps = lapsRaw.filter { ($0.lapDuration ?? 0) > 20 && $0.dateStart != nil }
        let bestLapNum = timedLaps.min(by: { ($0.lapDuration ?? .infinity) < ($1.lapDuration ?? .infinity) })?.lapNumber

        let lapSummaries: [LapSummaryInfo] = timedLaps
            .sorted { $0.lapNumber < $1.lapNumber }
            .compactMap { l in
                guard let dur = l.lapDuration else { return nil }
                let (comp, age) = compoundInfo(for: l.lapNumber)
                return LapSummaryInfo(
                    lapNumber: l.lapNumber,
                    lapTimeS: dur,
                    sector1S: l.durationSector1,
                    sector2S: l.durationSector2,
                    sector3S: l.durationSector3,
                    compound: comp,
                    tyreLife: age,
                    isPersonalBest: l.lapNumber == bestLapNum
                )
            }

        let chosenLap: OpenF1LapDTO?
        if let requestedLap {
            chosenLap = timedLaps.first(where: { $0.lapNumber == requestedLap }) ?? lapsRaw.first(where: { $0.lapNumber == requestedLap })
        } else {
            chosenLap = timedLaps.min(by: { ($0.lapDuration ?? .infinity) < ($1.lapDuration ?? .infinity) }) ?? lapsRaw.last
        }

        let carDataRaw: [OpenF1CarDataDTO]
        var lapDuration = chosenLap?.lapDuration ?? 0
        var sectors: [Double?] = [chosenLap?.durationSector1, chosenLap?.durationSector2, chosenLap?.durationSector3]
        let lapNumber = chosenLap?.lapNumber

        if let lap = chosenLap, let startStr = lap.dateStart, let startDate = Self.parseDate(startStr) {
            let dur = lap.lapDuration ?? 90.0
            lapDuration = dur
            let afterStr = Self.formatISO(startDate.addingTimeInterval(-0.3))
            let beforeStr = Self.formatISO(startDate.addingTimeInterval(dur + 0.5))
            carDataRaw = try await openF1.fetchCarData(
                sessionKey: sessionKey,
                driverNumber: driverNumber,
                dateAfter: afterStr,
                dateBefore: beforeStr
            )
        } else {
            let fallbackAll = try await openF1.fetchCarData(sessionKey: sessionKey, driverNumber: driverNumber)
            carDataRaw = Array(fallbackAll.suffix(250))
            if let firstD = carDataRaw.first.flatMap({ Self.parseDate($0.date) }),
               let lastD = carDataRaw.last.flatMap({ Self.parseDate($0.date) }) {
                lapDuration = max(1, lastD.timeIntervalSince(firstD))
            }
            sectors = [nil, nil, nil]
        }

        let sorted = carDataRaw.sorted { $0.date < $1.date }
        guard sorted.count >= 5 else {
            throw TelemetryError.emptyResponse("Insufficient car telemetry for \(driverCode) (#\(driverNumber)).")
        }

        var dists = [Double](repeating: 0, count: sorted.count)
        let parsedDates = sorted.map { Self.parseDate($0.date) }
        for i in 1..<sorted.count {
            let dt: Double
            if let d0 = parsedDates[i - 1], let d1 = parsedDates[i] {
                dt = min(max(d1.timeIntervalSince(d0), 0), 2.0)
            } else {
                dt = 0.27
            }
            let vAvgMs = ((sorted[i].speed ?? 0) + (sorted[i - 1].speed ?? 0)) / 2.0 / 3.6
            dists[i] = dists[i - 1] + vAvgMs * dt
        }

        let totalDist = dists.last ?? fallbackCircuitLength
        let sampleCount = 201
        let grid = (0..<sampleCount).map { Double($0) / Double(sampleCount - 1) * max(totalDist, 100) }

        let speed = Self.resampleLinear(x: dists, y: sorted.map { $0.speed ?? 0 }, grid: grid)
        let throttle = Self.resampleLinear(x: dists, y: sorted.map { $0.throttle ?? 0 }, grid: grid)
        let rpm = Self.resampleLinear(x: dists, y: sorted.map { $0.rpm ?? 0 }, grid: grid)
        let brake = Self.resampleNearest(x: dists, y: sorted.map { min(100, max(0, $0.brake ?? 0)) }, grid: grid)
        let gear = Self.resampleNearest(x: dists, y: sorted.map { Double($0.nGear ?? 0) }, grid: grid)
        let drs = Self.resampleNearest(x: dists, y: sorted.map { ($0.drs ?? 0) >= 10 ? 100.0 : 0.0 }, grid: grid)
        let timestamps = Self.resampleStrings(x: dists, y: sorted.map(\.date), grid: grid)

        let (comp, age) = lapNumber.map { compoundInfo(for: $0) } ?? (stints.last?.compound, stints.last?.tyreAge)

        return OpenF1DriverBundle(
            speed: speed,
            throttle: throttle,
            rpm: rpm,
            brake: brake,
            gear: gear,
            drs: drs,
            timestamps: timestamps,
            totalDistanceM: totalDist,
            lapDuration: lapDuration,
            lapNumber: lapNumber,
            sectors: sectors,
            position: posRaw.last?.position,
            compound: comp,
            tyreLife: age,
            stints: stints,
            lapSummaries: lapSummaries
        )
    }

    // MARK: - Helpers & Validation

    private func isSessionLiveOrCurrent(_ session: TelemetrySessionOption) -> Bool {
        if session.isLiveAvailable { return true }
        return Self.isSessionCurrentlyLive(dateStart: session.dateStart, dateEnd: session.dateEnd, assumeTwoHours: true)
    }

    private func isSessionOngoingOrFuture(_ session: TelemetrySessionOption) -> Bool {
        if isSessionLiveOrCurrent(session) { return true }
        if let endStr = session.dateEnd, let endDate = Self.parseDate(endStr) {
            return Date() <= endDate.addingTimeInterval(600)
        }
        if let startStr = session.dateStart, let startDate = Self.parseDate(startStr) {
            return Date() <= startDate.addingTimeInterval(7800)
        }
        return false
    }

    private func isConsistentTelemetry(_ t: FastF1TelemetryArraysDTO) -> Bool {
        let n = t.speed.count
        guard n >= 5 else { return false }
        return t.throttle.count == n && t.rpm.count == n && t.brake.count == n && t.gear.count == n && t.drs.count == n
    }

    private func resolveDriverNumber(driver: GPDriver, from list: [OpenF1DriverDTO]) -> Int? {
        if let byAcronym = list.first(where: { ($0.nameAcronym ?? "").uppercased() == driver.id.uppercased() }) {
            return byAcronym.driverNumber
        }
        if let byLast = list.first(where: { ($0.fullName ?? "").localizedCaseInsensitiveContains(driver.last) }) {
            return byLast.driverNumber
        }
        return nil
    }

    private func mergeWithLocalRoster(
        code: String,
        first: String,
        last: String,
        team: String,
        number: String,
        hexColor: String?
    ) -> GPDriver {
        let upper = code.uppercased()
        if let existing = GPDriver.roster.first(where: { $0.id == upper }) {
            let resolvedNum = number.isEmpty ? existing.number : number
            return GPDriver(
                id: existing.id,
                first: existing.first,
                last: existing.last,
                team: team.isEmpty ? existing.team : team,
                number: resolvedNum,
                asset: existing.asset,
                color: existing.color
            )
        }
        let color = hexColor.map { Color(hex: $0) } ?? (F1.teamAccent(for: team) ?? F1.muted)
        return GPDriver(
            id: upper,
            first: first.isEmpty ? upper : first,
            last: last.isEmpty ? upper : last,
            team: team.isEmpty ? "Formula 1" : team,
            number: number.isEmpty ? "0" : number,
            asset: first,
            color: color
        )
    }

    private func circuitSearchTokens(for circuit: GPCircuit) -> [String] {
        if circuit.id == "IMO" {
            return ["imola", "emilia"]
        }
        return CircuitData.matching(circuit).openF1SearchTokens
    }

    private func sessionCode(from name: String) -> String {
        let low = name.lowercased()
        if low.contains("practice 1") { return "FP1" }
        if low.contains("practice 2") { return "FP2" }
        if low.contains("practice 3") { return "FP3" }
        if low.contains("sprint qualifying") { return "SQ" }
        if low.contains("sprint shootout") { return "SS" }
        if low.contains("sprint") { return "S" }
        if low.contains("qualifying") { return "Q" }
        if low.contains("race") { return "R" }
        return name
    }

    private static func isSessionCurrentlyLive(dateStart: String?, dateEnd: String?, assumeTwoHours: Bool) -> Bool {
        guard let s = dateStart.flatMap(parseDate) else { return false }
        let e = dateEnd.flatMap(parseDate) ?? (assumeTwoHours ? s.addingTimeInterval(7200) : nil)
        guard let e else { return false }
        let now = Date()
        return now >= s.addingTimeInterval(-900) && now <= e.addingTimeInterval(1200)
    }

    private static func parseDate(_ str: String) -> Date? {
        let isoFrac = ISO8601DateFormatter()
        isoFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = isoFrac.date(from: str) { return d }
        let isoPlain = ISO8601DateFormatter()
        isoPlain.formatOptions = [.withInternetDateTime]
        if let d = isoPlain.date(from: str) { return d }
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSSXXXXX"
        if let d = df.date(from: str) { return d }
        df.dateFormat = "yyyy-MM-dd'T'HH:mm:ssXXXXX"
        return df.date(from: str)
    }

    private static func formatISO(_ date: Date) -> String {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        return iso.string(from: date)
    }

    private static func relativeTimeDescription(from date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    private static func resampleLinear(x: [Double], y: [Double], grid: [Double]) -> [Double] {
        guard !x.isEmpty, x.count == y.count else { return Array(repeating: 0, count: grid.count) }
        var j = 0
        return grid.map { gx in
            while j < x.count - 2 && x[j + 1] < gx { j += 1 }
            let x0 = x[j], x1 = x[min(j + 1, x.count - 1)]
            let y0 = y[j], y1 = y[min(j + 1, y.count - 1)]
            if x1 <= x0 { return y0 }
            let t = min(max((gx - x0) / (x1 - x0), 0), 1)
            return ((y0 + (y1 - y0) * t) * 100).rounded() / 100
        }
    }

    private static func resampleNearest(x: [Double], y: [Double], grid: [Double]) -> [Double] {
        guard !x.isEmpty, x.count == y.count else { return Array(repeating: 0, count: grid.count) }
        var j = 0
        return grid.map { gx in
            while j < x.count - 1 && x[j + 1] < gx { j += 1 }
            return y[j]
        }
    }

    private static func resampleStrings(x: [Double], y: [String], grid: [Double]) -> [String] {
        guard !x.isEmpty, x.count == y.count else { return Array(repeating: "", count: grid.count) }
        var j = 0
        return grid.map { gx in
            while j < x.count - 1 && x[j + 1] < gx { j += 1 }
            return y[j]
        }
    }

    private static func profileFromSpeed(_ speed: [Double], lapTime: Double) -> GPProfile {
        let n = speed.count
        guard n > 0 else {
            return GPProfile(top: 0, t11Brake: 0, t11Apex: 0, t11Exit: 0, t12Exit: 0, t12p50: 0, t12p100: 0, cornerK: 1, lap: lapTime)
        }
        let top = speed.max() ?? 0
        let iBrake = min(n - 1, max(0, Int(0.581 * Double(n - 1))))
        let iWinLo = min(n - 1, max(0, Int(0.555 * Double(n - 1))))
        let iWinHi = min(n - 1, max(iWinLo, Int(0.675 * Double(n - 1))))
        let iExit = min(n - 1, max(0, Int(0.647 * Double(n - 1))))
        let iT12 = min(n - 1, max(0, Int(0.705 * Double(n - 1))))
        let iT12p50 = min(n - 1, max(0, Int(0.718 * Double(n - 1))))
        let iT12p100 = min(n - 1, max(0, Int(0.732 * Double(n - 1))))
        let apex = speed[iWinLo...iWinHi].min() ?? speed[iBrake]
        return GPProfile(
            top: (top * 10).rounded() / 10,
            t11Brake: (speed[iBrake] * 10).rounded() / 10,
            t11Apex: (apex * 10).rounded() / 10,
            t11Exit: (speed[iExit] * 10).rounded() / 10,
            t12Exit: (speed[iT12] * 10).rounded() / 10,
            t12p50: (speed[iT12p50] * 10).rounded() / 10,
            t12p100: (speed[iT12p100] * 10).rounded() / 10,
            cornerK: 1.0,
            lap: lapTime
        )
    }

    private static func tyreConditionTrace(
        speed: [Double],
        brake: [Double],
        compound: String?,
        tyreLife: Int?
    ) -> [Double] {
        guard !speed.isEmpty else { return [] }
        let baseWearOffset = Double(min(max(tyreLife ?? 1, 0), 30)) * 0.55
        let compoundWearRate: Double = {
            switch (compound ?? "").uppercased() {
            case "SOFT": return 1.25
            case "MEDIUM": return 0.95
            case "HARD": return 0.7
            default: return 1.0
            }
        }()
        var condition = max(65.0, 100.0 - baseWearOffset)
        var out: [Double] = []
        out.reserveCapacity(speed.count)
        for i in speed.indices {
            let b = i < brake.count ? brake[i] : 0
            let load = ((b * 0.0008) + (speed[i] > 260 ? 0.032 : 0.018)) * compoundWearRate
            condition = max(55.0, condition - load)
            out.append((condition * 10).rounded() / 10)
        }
        return out
    }
}
=======
import Foundation
import SwiftUI

/// Central telemetry orchestrator that automatically chooses between OpenF1 and FastF1,
/// handles seamless provider fallback, and persists historical driver telemetry as local JSON files.
@MainActor
final class TelemetryManager {
    static let shared = TelemetryManager()

    private let openF1 = OpenF1Service()
    private let fastF1 = FastF1Service()
    private let localCache = TelemetryLocalCache.shared

    // Short-lived in-memory caches for the active app session only.
    private var sessionsMemoryCache: [String: [TelemetrySessionOption]] = [:]
    private var driversMemoryCache: [String: [GPDriver]] = [:]
    private var liveMatchupMemoryCache: [String: Matchup] = [:]

    private init() {}

    func clearInMemoryCache() {
        sessionsMemoryCache.removeAll()
        driversMemoryCache.removeAll()
        liveMatchupMemoryCache.removeAll()
    }

    // MARK: - 1. Automatic Session Discovery (No manual provider selection)

    func loadSessions(for circuit: GPCircuit, year: Int) async throws -> [TelemetrySessionOption] {
        let memKey = "\(year)|\(circuit.id)"
        if let cached = sessionsMemoryCache[memKey], !cached.isEmpty {
            return cached
        }

        let currentYear = Calendar.current.component(.year, from: Date())
        let preferOpenF1First = year >= currentYear

        var fastF1Options: [TelemetrySessionOption] = []
        var openF1Options: [TelemetrySessionOption] = []
        var lastError: Error?

        if preferOpenF1First {
            do {
                openF1Options = try await fetchOpenF1Sessions(for: circuit, year: year)
            } catch {
                lastError = error
            }
            if let ff1 = try? await fetchFastF1Sessions(for: circuit, year: year) {
                fastF1Options = ff1
            }
        } else {
            do {
                fastF1Options = try await fetchFastF1Sessions(for: circuit, year: year)
            } catch {
                lastError = error
            }
            if fastF1Options.isEmpty {
                do {
                    openF1Options = try await fetchOpenF1Sessions(for: circuit, year: year)
                } catch {
                    lastError = lastError ?? error
                }
            }
        }

        let merged = mergeSessions(fastF1: fastF1Options, openF1: openF1Options)
        if !merged.isEmpty {
            sessionsMemoryCache[memKey] = merged
            return merged
        }

        throw lastError ?? TelemetryError.emptyResponse("No sessions available for \(circuit.name) in \(year).")
    }

    // MARK: - 2. Automatic Driver Discovery

    func loadDrivers(for circuit: GPCircuit, session: TelemetrySessionOption) async throws -> [GPDriver] {
        let memKey = "\(session.year)|\(circuit.id)|\(session.code)"
        if let cached = driversMemoryCache[memKey], !cached.isEmpty {
            return cached
        }

        let preferOpenF1 = isSessionLiveOrCurrent(session)
        let drivers: [GPDriver]

        if preferOpenF1 {
            if let openF1Drivers = try? await fetchOpenF1Drivers(for: circuit, session: session), !openF1Drivers.isEmpty {
                drivers = openF1Drivers
            } else if let ff1Drivers = try? await fetchFastF1Drivers(for: circuit, session: session), !ff1Drivers.isEmpty {
                drivers = ff1Drivers
            } else {
                drivers = GPDriver.roster
            }
        } else {
            if let ff1Drivers = try? await fetchFastF1Drivers(for: circuit, session: session), !ff1Drivers.isEmpty {
                drivers = ff1Drivers
            } else if let openF1Drivers = try? await fetchOpenF1Drivers(for: circuit, session: session), !openF1Drivers.isEmpty {
                drivers = openF1Drivers
            } else {
                drivers = GPDriver.roster
            }
        }

        driversMemoryCache[memKey] = drivers
        return drivers
    }

    // MARK: - 3. Automatic Comparison Fetch (Cache -> Primary Provider -> Fallback Provider)

    func loadComparison(
        circuit: GPCircuit,
        driverA: GPDriver,
        driverB: GPDriver,
        session: TelemetrySessionOption,
        lapA: Int? = nil,
        lapB: Int? = nil,
        forceRefresh: Bool = false
    ) async throws -> Matchup {
        let isLive = isSessionLiveOrCurrent(session)

        // Guard against future sessions that haven't started yet
        if let startStr = session.dateStart, let startDate = Self.parseDate(startStr),
           startDate.timeIntervalSinceNow > 900 {
            throw TelemetryError.emptyResponse("\(session.name) for \(circuit.name) (\(session.year)) has not started yet.")
        }

        // Step A: Historical JSON Cache lookup (only when not live and not forcing refresh)
        if !isLive && !forceRefresh {
            if let cachedMatchup = await loadFromLocalJSONCache(
                circuit: circuit,
                driverA: driverA,
                driverB: driverB,
                session: session,
                lapA: lapA,
                lapB: lapB
            ) {
                return cachedMatchup
            }
        }

        // Step B: In-memory live cache when re-opening same live pair without forceRefresh
        let memKey = "\(session.year)|\(circuit.id)|\(session.code)|\(driverA.id)|\(driverB.id)|\(lapA ?? -1)|\(lapB ?? -1)"
        if isLive && !forceRefresh, let memHit = liveMatchupMemoryCache[memKey] {
            return memHit
        }

        // Step C: Provider Priority & Automatic Fallback
        // Live/current sessions -> OpenF1 first (never fall back to presenting historical as live)
        // Historical sessions   -> FastF1 first, automatic fallback to OpenF1 for the exact same session
        var primaryError: Error?
        var fallbackError: Error?

        if isLive {
            do {
                let openF1Matchup = try await fetchFromOpenF1(
                    circuit: circuit,
                    driverA: driverA,
                    driverB: driverB,
                    session: session,
                    lapA: lapA,
                    lapB: lapB,
                    treatAsLive: true
                )
                liveMatchupMemoryCache[memKey] = openF1Matchup
                return openF1Matchup
            } catch {
                primaryError = error
            }

            // Only fall back to FastF1 if session has already ended or FastF1 holds completed archive for this exact session;
            // FastF1 data is ALWAYS marked `.historical` (never presented as live).
            do {
                let ff1Matchup = try await fetchFromFastF1(
                    circuit: circuit,
                    driverA: driverA,
                    driverB: driverB,
                    session: session,
                    lapA: lapA,
                    lapB: lapB
                )
                if !isSessionOngoingOrFuture(session) {
                    await saveToLocalJSONCache(matchup: ff1Matchup, session: session, lapA: lapA, lapB: lapB)
                }
                return ff1Matchup
            } catch {
                fallbackError = error
            }
        } else {
            // Historical session: FastF1 primary -> OpenF1 automatic fallback
            do {
                let ff1Matchup = try await fetchFromFastF1(
                    circuit: circuit,
                    driverA: driverA,
                    driverB: driverB,
                    session: session,
                    lapA: lapA,
                    lapB: lapB
                )
                await saveToLocalJSONCache(matchup: ff1Matchup, session: session, lapA: lapA, lapB: lapB)
                return ff1Matchup
            } catch {
                primaryError = error
            }

            do {
                let openF1Matchup = try await fetchFromOpenF1(
                    circuit: circuit,
                    driverA: driverA,
                    driverB: driverB,
                    session: session,
                    lapA: lapA,
                    lapB: lapB,
                    treatAsLive: false
                )
                await saveToLocalJSONCache(matchup: openF1Matchup, session: session, lapA: lapA, lapB: lapB)
                return openF1Matchup
            } catch {
                fallbackError = error
            }
        }

        // Both providers failed
        let pMsg = primaryError?.localizedDescription ?? "Primary telemetry unavailable."
        let fMsg = fallbackError?.localizedDescription ?? "Fallback telemetry unavailable."
        throw TelemetryError.allProvidersFailed(
            "Unable to load \(session.name) telemetry for \(driverA.id) vs \(driverB.id). \(pMsg) Fallback: \(fMsg)"
        )
    }

    // MARK: - 4. OpenF1 Live Poll Tick (In-memory only)

    func fetchOpenF1LiveTick(
        sessionKey: Int,
        driverNumberA: Int,
        driverNumberB: Int,
        sinceDate: String?
    ) async throws -> (a: LiveCarStatus?, b: LiveCarStatus?, latestTimestamp: String?) {
        let carA = try await openF1.fetchCarData(sessionKey: sessionKey, driverNumber: driverNumberA, dateAfter: sinceDate)
        let carB = try await openF1.fetchCarData(sessionKey: sessionKey, driverNumber: driverNumberB, dateAfter: sinceDate)
        let posA = (try? await openF1.fetchPositions(sessionKey: sessionKey, driverNumber: driverNumberA)) ?? []
        let posB = (try? await openF1.fetchPositions(sessionKey: sessionKey, driverNumber: driverNumberB)) ?? []

        let latestA = carA.sorted(by: { $0.date < $1.date }).last
        let latestB = carB.sorted(by: { $0.date < $1.date }).last

        let statusA = latestA.map {
            LiveCarStatus(
                driverNumber: driverNumberA,
                position: posA.last?.position,
                sample: CarTelemetrySample(
                    speed: $0.speed ?? 0,
                    rpm: $0.rpm ?? 0,
                    throttle: $0.throttle ?? 0,
                    brake: min(100, max(0, $0.brake ?? 0)),
                    gear: Double($0.nGear ?? 0),
                    drs: ($0.drs ?? 0) >= 10 ? 100 : 0
                ),
                timestamp: $0.date
            )
        }

        let statusB = latestB.map {
            LiveCarStatus(
                driverNumber: driverNumberB,
                position: posB.last?.position,
                sample: CarTelemetrySample(
                    speed: $0.speed ?? 0,
                    rpm: $0.rpm ?? 0,
                    throttle: $0.throttle ?? 0,
                    brake: min(100, max(0, $0.brake ?? 0)),
                    gear: Double($0.nGear ?? 0),
                    drs: ($0.drs ?? 0) >= 10 ? 100 : 0
                ),
                timestamp: $0.date
            )
        }

        let newestDate = [latestA?.date, latestB?.date].compactMap { $0 }.max()
        return (statusA, statusB, newestDate)
    }

    // MARK: - Local JSON Cache Load / Save

    private func loadFromLocalJSONCache(
        circuit: GPCircuit,
        driverA: GPDriver,
        driverB: GPDriver,
        session: TelemetrySessionOption,
        lapA: Int?,
        lapB: Int?
    ) async -> Matchup? {
        let gpName = session.eventName ?? circuit.name
        async let entryATask = localCache.loadDriver(
            year: session.year,
            grandPrix: gpName,
            circuitId: circuit.id,
            sessionCode: session.code,
            driverCode: driverA.id,
            requestedLap: lapA
        )
        async let entryBTask = localCache.loadDriver(
            year: session.year,
            grandPrix: gpName,
            circuitId: circuit.id,
            sessionCode: session.code,
            driverCode: driverB.id,
            requestedLap: lapB
        )

        guard let cachedA = await entryATask, let cachedB = await entryBTask else {
            return nil
        }

        // Validate both drivers belong to the exact same session
        guard cachedA.year == cachedB.year,
              cachedA.circuitId == cachedB.circuitId,
              cachedA.sessionCode == cachedB.sessionCode else {
            return nil
        }

        let oldestCacheDate = min(cachedA.cachedAt, cachedB.cachedAt)
        return buildMatchupFromCache(
            circuit: circuit,
            driverA: driverA,
            driverB: driverB,
            cachedA: cachedA,
            cachedB: cachedB,
            cachedAt: oldestCacheDate
        )
    }

    private func saveToLocalJSONCache(
        matchup: Matchup,
        session: TelemetrySessionOption,
        lapA: Int?,
        lapB: Int?
    ) async {
        // Never persist live or ongoing session telemetry
        guard !matchup.isLive && !isSessionOngoingOrFuture(session) else { return }

        let now = Date()
        let gpName = session.eventName ?? matchup.circuit.name

        if let entryA = makeCacheEntry(
            matchup: matchup,
            driverIndex: 0,
            gpName: gpName,
            session: session,
            cachedAt: now
        ) {
            await localCache.saveDriver(entryA, requestedLap: lapA)
        }

        if let entryB = makeCacheEntry(
            matchup: matchup,
            driverIndex: 1,
            gpName: gpName,
            session: session,
            cachedAt: now
        ) {
            await localCache.saveDriver(entryB, requestedLap: lapB)
        }
    }

    private func makeCacheEntry(
        matchup: Matchup,
        driverIndex i: Int,
        gpName: String,
        session: TelemetrySessionOption,
        cachedAt: Date
    ) -> CachedDriverTelemetryDTO? {
        let speed = matchup.series(.speed, i)
        let throttle = matchup.series(.throttle, i)
        let rpm = matchup.series(.rpm, i)
        let brake = matchup.series(.brake, i)
        let gear = matchup.series(.gear, i)
        let drs = matchup.series(.drs, i)
        guard !speed.isEmpty,
              throttle.count == speed.count,
              rpm.count == speed.count,
              brake.count == speed.count,
              gear.count == speed.count,
              drs.count == speed.count else {
            return nil
        }

        let d = matchup.driver(i)
        let prof = matchup.profile(i)
        let num = i == 0 ? matchup.driverNumbers.0 : matchup.driverNumbers.1

        let payload = CachedDriverPayloadDTO(
            code: d.id,
            driverNumber: num.map(String.init) ?? d.number,
            fullName: d.full,
            teamName: d.team,
            teamColor: nil,
            position: matchup.driverPositions[i],
            lapNumber: matchup.lapNumbers[i],
            lapTimeS: prof.lap,
            sector1S: matchup.sectorTime(i, 0) > 0 ? matchup.sectorTime(i, 0) : nil,
            sector2S: matchup.sectorTime(i, 1) > 0 ? matchup.sectorTime(i, 1) : nil,
            sector3S: matchup.sectorTime(i, 2) > 0 ? matchup.sectorTime(i, 2) : nil,
            compound: matchup.compounds[i],
            tyreLife: matchup.tyreLives[i],
            zoneMetrics: CachedZoneMetricsDTO(
                top: prof.top,
                t11Brake: prof.t11Brake,
                t11Apex: prof.t11Apex,
                t11Exit: prof.t11Exit,
                t12Exit: prof.t12Exit,
                t12P50: prof.t12p50,
                t12P100: prof.t12p100
            ),
            telemetry: CachedTelemetryChannelsDTO(
                speed: speed,
                throttle: throttle,
                rpm: rpm,
                brake: brake,
                gear: gear,
                drs: drs
            ),
            timestamps: matchup.rawTimestamps[i],
            stints: matchup.tyreStints[i].map {
                CachedTyreStintDTO(
                    stintNumber: $0.stintNumber,
                    compound: $0.compound,
                    lapStart: $0.lapStart,
                    lapEnd: $0.lapEnd,
                    lapsCount: $0.lapsCount,
                    tyreAge: $0.tyreAge,
                    freshTyre: $0.freshTyre
                )
            },
            laps: matchup.lapSummaries[i].map {
                CachedLapSummaryDTO(
                    lapNumber: $0.lapNumber,
                    lapTimeS: $0.lapTimeS,
                    sector1S: $0.sector1S,
                    sector2S: $0.sector2S,
                    sector3S: $0.sector3S,
                    compound: $0.compound,
                    tyreLife: $0.tyreLife,
                    isPersonalBest: $0.isPersonalBest
                )
            }
        )

        return CachedDriverTelemetryDTO(
            schemaVersion: TelemetryLocalCache.currentSchemaVersion,
            cachedAt: cachedAt,
            year: session.year,
            circuitId: matchup.circuit.id,
            eventName: gpName,
            sessionCode: session.code,
            sessionName: session.name,
            sessionDateStart: session.dateStart,
            sessionDateEnd: session.dateEnd,
            provider: matchup.provider,
            telemetryOrigin: matchup.statusSummary,
            circuitLengthM: matchup.circuitLengthM,
            driver: payload
        )
    }

    private func buildMatchupFromCache(
        circuit: GPCircuit,
        driverA: GPDriver,
        driverB: GPDriver,
        cachedA: CachedDriverTelemetryDTO,
        cachedB: CachedDriverTelemetryDTO,
        cachedAt: Date
    ) -> Matchup {
        func makeSeries(_ p: CachedDriverPayloadDTO) -> [FlowMetric: [Double]] {
            [
                .speed: p.telemetry.speed,
                .brake: p.telemetry.brake,
                .throttle: p.telemetry.throttle,
                .drs: p.telemetry.drs,
                .rpm: p.telemetry.rpm,
                .gear: p.telemetry.gear,
                .tyrePerformance: Self.tyreConditionTrace(
                    speed: p.telemetry.speed,
                    brake: p.telemetry.brake,
                    compound: p.compound,
                    tyreLife: p.tyreLife
                )
            ]
        }

        func makeProfile(_ p: CachedDriverPayloadDTO) -> GPProfile {
            GPProfile(
                top: p.zoneMetrics.top,
                t11Brake: p.zoneMetrics.t11Brake,
                t11Apex: p.zoneMetrics.t11Apex,
                t11Exit: p.zoneMetrics.t11Exit,
                t12Exit: p.zoneMetrics.t12Exit,
                t12p50: p.zoneMetrics.t12P50,
                t12p100: p.zoneMetrics.t12P100,
                cornerK: 1.0,
                lap: p.lapTimeS
            )
        }

        let da = cachedA.driver, db = cachedB.driver
        let stintsA = da.stints.map {
            TyreStintInfo(stintNumber: $0.stintNumber, compound: $0.compound, lapStart: $0.lapStart, lapEnd: $0.lapEnd, lapsCount: $0.lapsCount, tyreAge: $0.tyreAge, freshTyre: $0.freshTyre)
        }
        let stintsB = db.stints.map {
            TyreStintInfo(stintNumber: $0.stintNumber, compound: $0.compound, lapStart: $0.lapStart, lapEnd: $0.lapEnd, lapsCount: $0.lapsCount, tyreAge: $0.tyreAge, freshTyre: $0.freshTyre)
        }
        let lapsA = da.laps.map {
            LapSummaryInfo(lapNumber: $0.lapNumber, lapTimeS: $0.lapTimeS, sector1S: $0.sector1S, sector2S: $0.sector2S, sector3S: $0.sector3S, compound: $0.compound, tyreLife: $0.tyreLife, isPersonalBest: $0.isPersonalBest)
        }
        let lapsB = db.laps.map {
            LapSummaryInfo(lapNumber: $0.lapNumber, lapTimeS: $0.lapTimeS, sector1S: $0.sector1S, sector2S: $0.sector2S, sector3S: $0.sector3S, compound: $0.compound, tyreLife: $0.tyreLife, isPersonalBest: $0.isPersonalBest)
        }

        let formattedAge = Self.relativeTimeDescription(from: cachedAt)

        return Matchup(
            circuit: circuit,
            a: driverA,
            b: driverB,
            provider: cachedA.provider,
            dataStatus: .cached,
            cachedAt: cachedAt,
            sessionTitle: "\(cachedA.year) \(cachedA.sessionName)",
            sessionCode: cachedA.sessionCode,
            seasonYear: cachedA.year,
            openF1SessionKey: nil,
            driverNumbers: (Int(da.driverNumber), Int(db.driverNumber)),
            isLive: false,
            circuitLengthM: max(cachedA.circuitLengthM, cachedB.circuitLengthM),
            pa: makeProfile(da),
            pb: makeProfile(db),
            seriesA: makeSeries(da),
            seriesB: makeSeries(db),
            realSectors: [[da.sector1S, da.sector2S, da.sector3S], [db.sector1S, db.sector2S, db.sector3S]],
            lapNumbers: [da.lapNumber, db.lapNumber],
            driverPositions: [da.position, db.position],
            compounds: [da.compound, db.compound],
            tyreLives: [da.tyreLife, db.tyreLife],
            tyreStints: [stintsA, stintsB],
            lapSummaries: [lapsA, lapsB],
            rawTimestamps: [da.timestamps, db.timestamps],
            statusSummary: "Cached telemetry · \(formattedAge)"
        )
    }

    // MARK: - Provider Fetchers (FastF1 & OpenF1)

    private func fetchFastF1Sessions(for circuit: GPCircuit, year: Int) async throws -> [TelemetrySessionOption] {
        let resp = try await fastF1.fetchSessions(year: year, event: circuit.name)
        guard let event = resp.events.first else {
            throw TelemetryError.emptyResponse("No sessions found for \(circuit.name) (\(year)).")
        }
        return event.sessions.map { item in
            let isLive = Self.isSessionCurrentlyLive(dateStart: item.dateUtc, dateEnd: nil, assumeTwoHours: true)
            return TelemetrySessionOption(
                id: "\(year)-\(circuit.id)-\(item.code)",
                year: year,
                code: item.code,
                name: item.name,
                dateStart: item.dateUtc,
                dateEnd: nil,
                openF1SessionKey: nil,
                eventName: event.eventName,
                isLiveAvailable: isLive
            )
        }
    }

    private func fetchOpenF1Sessions(for circuit: GPCircuit, year: Int) async throws -> [TelemetrySessionOption] {
        let allYear = try await openF1.fetchSessions(year: year, countryOrLocation: nil)
        let tokens = circuitSearchTokens(for: circuit)
        let matching = allYear.filter { s in
            let hay = "\(s.countryName ?? "") \(s.location ?? "") \(s.circuitShortName ?? "")".lowercased()
            return tokens.contains { hay.contains($0) }
        }
        guard !matching.isEmpty else {
            throw TelemetryError.emptyResponse("No sessions found for \(circuit.name) in \(year).")
        }
        return matching.map { s in
            let code = sessionCode(from: s.sessionName ?? s.sessionType ?? "Q")
            let isLive = Self.isSessionCurrentlyLive(dateStart: s.dateStart, dateEnd: s.dateEnd, assumeTwoHours: false)
            return TelemetrySessionOption(
                id: "\(year)-\(circuit.id)-\(code)",
                year: s.year ?? year,
                code: code,
                name: s.sessionName ?? s.sessionType ?? "Session",
                dateStart: s.dateStart,
                dateEnd: s.dateEnd,
                openF1SessionKey: s.sessionKey,
                eventName: circuit.name,
                isLiveAvailable: isLive
            )
        }
    }

    private func mergeSessions(
        fastF1: [TelemetrySessionOption],
        openF1: [TelemetrySessionOption]
    ) -> [TelemetrySessionOption] {
        if fastF1.isEmpty { return openF1 }
        if openF1.isEmpty { return fastF1 }

        let openMap = Dictionary(uniqueKeysWithValues: openF1.map { ($0.code.uppercased(), $0) })
        var merged = fastF1.map { f -> TelemetrySessionOption in
            if let o = openMap[f.code.uppercased()] {
                return TelemetrySessionOption(
                    id: f.id,
                    year: f.year,
                    code: f.code,
                    name: f.name,
                    dateStart: o.dateStart ?? f.dateStart,
                    dateEnd: o.dateEnd ?? f.dateEnd,
                    openF1SessionKey: o.openF1SessionKey,
                    eventName: f.eventName,
                    isLiveAvailable: o.isLiveAvailable
                )
            }
            return f
        }
        let existingCodes = Set(merged.map { $0.code.uppercased() })
        for o in openF1 where !existingCodes.contains(o.code.uppercased()) {
            merged.append(o)
        }
        return merged
    }

    private func fetchFastF1Drivers(for circuit: GPCircuit, session: TelemetrySessionOption) async throws -> [GPDriver] {
        let resp = try await fastF1.fetchDrivers(
            year: session.year,
            event: session.eventName ?? circuit.name,
            sessionCode: session.code
        )
        return resp.drivers.map { d in
            mergeWithLocalRoster(
                code: d.code,
                first: d.firstName,
                last: d.lastName,
                team: d.teamName,
                number: d.driverNumber,
                hexColor: d.teamColor
            )
        }
    }

    private func fetchOpenF1Drivers(for circuit: GPCircuit, session: TelemetrySessionOption) async throws -> [GPDriver] {
        let sk: Int
        if let existingKey = session.openF1SessionKey {
            sk = existingKey
        } else {
            let candidates = try await fetchOpenF1Sessions(for: circuit, year: session.year)
            guard let matched = candidates.first(where: { $0.code.uppercased() == session.code.uppercased() }),
                  let resolvedKey = matched.openF1SessionKey else {
                return []
            }
            sk = resolvedKey
        }

        let raw = try await openF1.fetchDrivers(sessionKey: sk)
        var seen = Set<String>()
        var out: [GPDriver] = []
        for d in raw {
            let code = (d.nameAcronym ?? "").uppercased()
            guard !code.isEmpty, seen.insert(code).inserted else { continue }
            let full = (d.fullName ?? d.broadcastName ?? code).trimmingCharacters(in: .whitespaces)
            let parts = full.split(separator: " ", maxSplits: 1).map(String.init)
            let first = parts.first ?? code
            let last = parts.count > 1 ? parts[1] : first
            out.append(
                mergeWithLocalRoster(
                    code: code,
                    first: first,
                    last: last,
                    team: d.teamName ?? "Formula 1",
                    number: String(d.driverNumber),
                    hexColor: d.teamColour
                )
            )
        }
        return out
    }

    private func fetchFromFastF1(
        circuit: GPCircuit,
        driverA: GPDriver,
        driverB: GPDriver,
        session: TelemetrySessionOption,
        lapA: Int?,
        lapB: Int?
    ) async throws -> Matchup {
        let resp = try await fastF1.fetchComparison(
            year: session.year,
            event: session.eventName ?? circuit.name,
            sessionCode: session.code,
            driverA: driverA.id,
            driverB: driverB.id,
            lapA: lapA,
            lapB: lapB,
            samples: 201
        )

        guard isConsistentTelemetry(resp.driverA.telemetry),
              isConsistentTelemetry(resp.driverB.telemetry) else {
            throw TelemetryError.emptyResponse("FastF1 returned incomplete telemetry for \(driverA.id) vs \(driverB.id).")
        }

        let seriesA: [FlowMetric: [Double]] = [
            .speed: resp.driverA.telemetry.speed,
            .brake: resp.driverA.telemetry.brake,
            .throttle: resp.driverA.telemetry.throttle,
            .drs: resp.driverA.telemetry.drs,
            .rpm: resp.driverA.telemetry.rpm,
            .gear: resp.driverA.telemetry.gear,
            .tyrePerformance: Self.tyreConditionTrace(
                speed: resp.driverA.telemetry.speed,
                brake: resp.driverA.telemetry.brake,
                compound: resp.driverA.compound,
                tyreLife: resp.driverA.tyreLife
            )
        ]

        let seriesB: [FlowMetric: [Double]] = [
            .speed: resp.driverB.telemetry.speed,
            .brake: resp.driverB.telemetry.brake,
            .throttle: resp.driverB.telemetry.throttle,
            .drs: resp.driverB.telemetry.drs,
            .rpm: resp.driverB.telemetry.rpm,
            .gear: resp.driverB.telemetry.gear,
            .tyrePerformance: Self.tyreConditionTrace(
                speed: resp.driverB.telemetry.speed,
                brake: resp.driverB.telemetry.brake,
                compound: resp.driverB.compound,
                tyreLife: resp.driverB.tyreLife
            )
        ]

        let profA = GPProfile(
            top: resp.driverA.zoneMetrics.top,
            t11Brake: resp.driverA.zoneMetrics.t11Brake,
            t11Apex: resp.driverA.zoneMetrics.t11Apex,
            t11Exit: resp.driverA.zoneMetrics.t11Exit,
            t12Exit: resp.driverA.zoneMetrics.t12Exit,
            t12p50: resp.driverA.zoneMetrics.t12P50,
            t12p100: resp.driverA.zoneMetrics.t12P100,
            cornerK: 1.0,
            lap: resp.driverA.lapTimeS ?? 0
        )

        let profB = GPProfile(
            top: resp.driverB.zoneMetrics.top,
            t11Brake: resp.driverB.zoneMetrics.t11Brake,
            t11Apex: resp.driverB.zoneMetrics.t11Apex,
            t11Exit: resp.driverB.zoneMetrics.t11Exit,
            t12Exit: resp.driverB.zoneMetrics.t12Exit,
            t12p50: resp.driverB.zoneMetrics.t12P50,
            t12p100: resp.driverB.zoneMetrics.t12P100,
            cornerK: 1.0,
            lap: resp.driverB.lapTimeS ?? 0
        )

        let stintsA = resp.driverA.stints.map {
            TyreStintInfo(stintNumber: $0.stintNumber, compound: $0.compound, lapStart: $0.lapStart, lapEnd: $0.lapEnd, lapsCount: $0.lapsCount, tyreAge: $0.tyreAge, freshTyre: $0.freshTyre)
        }
        let stintsB = resp.driverB.stints.map {
            TyreStintInfo(stintNumber: $0.stintNumber, compound: $0.compound, lapStart: $0.lapStart, lapEnd: $0.lapEnd, lapsCount: $0.lapsCount, tyreAge: $0.tyreAge, freshTyre: $0.freshTyre)
        }
        let lapsA = resp.driverA.laps.map {
            LapSummaryInfo(lapNumber: $0.lapNumber, lapTimeS: $0.lapTimeS, sector1S: $0.sector1S, sector2S: $0.sector2S, sector3S: $0.sector3S, compound: $0.compound, tyreLife: $0.tyreLife, isPersonalBest: $0.isPersonalBest)
        }
        let lapsB = resp.driverB.laps.map {
            LapSummaryInfo(lapNumber: $0.lapNumber, lapTimeS: $0.lapTimeS, sector1S: $0.sector1S, sector2S: $0.sector2S, sector3S: $0.sector3S, compound: $0.compound, tyreLife: $0.tyreLife, isPersonalBest: $0.isPersonalBest)
        }

        return Matchup(
            circuit: circuit,
            a: driverA,
            b: driverB,
            provider: .fastF1,
            dataStatus: .historical,
            cachedAt: nil,
            sessionTitle: "\(resp.year) \(resp.sessionName)",
            sessionCode: resp.sessionCode,
            seasonYear: resp.year,
            openF1SessionKey: session.openF1SessionKey,
            driverNumbers: (Int(resp.driverA.driverNumber), Int(resp.driverB.driverNumber)),
            isLive: false,
            circuitLengthM: resp.circuitLengthM,
            pa: profA,
            pb: profB,
            seriesA: seriesA,
            seriesB: seriesB,
            realSectors: [
                [resp.driverA.sector1S, resp.driverA.sector2S, resp.driverA.sector3S],
                [resp.driverB.sector1S, resp.driverB.sector2S, resp.driverB.sector3S]
            ],
            lapNumbers: [resp.driverA.lapNumber, resp.driverB.lapNumber],
            driverPositions: [resp.driverA.position, resp.driverB.position],
            compounds: [resp.driverA.compound, resp.driverB.compound],
            tyreLives: [resp.driverA.tyreLife, resp.driverB.tyreLife],
            tyreStints: [stintsA, stintsB],
            lapSummaries: [lapsA, lapsB],
            rawTimestamps: [[], []],
            statusSummary: "Historical telemetry"
        )
    }

    private func fetchFromOpenF1(
        circuit: GPCircuit,
        driverA: GPDriver,
        driverB: GPDriver,
        session: TelemetrySessionOption,
        lapA: Int?,
        lapB: Int?,
        treatAsLive: Bool
    ) async throws -> Matchup {
        let resolvedSessionKey: Int
        let resolvedTitle: String
        let resolvedLive: Bool

        if let sk = session.openF1SessionKey {
            resolvedSessionKey = sk
            resolvedTitle = "\(session.year) \(session.name)"
            resolvedLive = treatAsLive && Self.isSessionCurrentlyLive(dateStart: session.dateStart, dateEnd: session.dateEnd, assumeTwoHours: false)
        } else {
            let candidates = try await fetchOpenF1Sessions(for: circuit, year: session.year)
            guard let matched = candidates.first(where: { $0.code.uppercased() == session.code.uppercased() }),
                  let sk = matched.openF1SessionKey else {
                throw TelemetryError.emptyResponse("OpenF1 has no matching \(session.name) session for \(circuit.name) (\(session.year)).")
            }
            resolvedSessionKey = sk
            resolvedTitle = "\(matched.year) \(matched.name)"
            resolvedLive = treatAsLive && matched.isLiveAvailable
        }

        let driversDTO = try await openF1.fetchDrivers(sessionKey: resolvedSessionKey)
        guard let numA = resolveDriverNumber(driver: driverA, from: driversDTO),
              let numB = resolveDriverNumber(driver: driverB, from: driversDTO) else {
            throw TelemetryError.emptyResponse("Both drivers (\(driverA.id), \(driverB.id)) must participate in the selected session.")
        }

        let aData = try await fetchOpenF1DriverLapData(
            sessionKey: resolvedSessionKey,
            driverNumber: numA,
            driverCode: driverA.id,
            requestedLap: lapA,
            fallbackCircuitLength: circuit.lengthM
        )
        let bData = try await fetchOpenF1DriverLapData(
            sessionKey: resolvedSessionKey,
            driverNumber: numB,
            driverCode: driverB.id,
            requestedLap: lapB,
            fallbackCircuitLength: circuit.lengthM
        )

        let circuitLen = max(aData.totalDistanceM, bData.totalDistanceM, circuit.lengthM)

        let seriesA: [FlowMetric: [Double]] = [
            .speed: aData.speed,
            .brake: aData.brake,
            .throttle: aData.throttle,
            .drs: aData.drs,
            .rpm: aData.rpm,
            .gear: aData.gear,
            .tyrePerformance: Self.tyreConditionTrace(speed: aData.speed, brake: aData.brake, compound: aData.compound, tyreLife: aData.tyreLife)
        ]
        let seriesB: [FlowMetric: [Double]] = [
            .speed: bData.speed,
            .brake: bData.brake,
            .throttle: bData.throttle,
            .drs: bData.drs,
            .rpm: bData.rpm,
            .gear: bData.gear,
            .tyrePerformance: Self.tyreConditionTrace(speed: bData.speed, brake: bData.brake, compound: bData.compound, tyreLife: bData.tyreLife)
        ]

        let profA = Self.profileFromSpeed(aData.speed, lapTime: aData.lapDuration)
        let profB = Self.profileFromSpeed(bData.speed, lapTime: bData.lapDuration)
        let status: TelemetryDataStatus = resolvedLive ? .live : .historical

        return Matchup(
            circuit: circuit,
            a: driverA,
            b: driverB,
            provider: .openF1,
            dataStatus: status,
            cachedAt: nil,
            sessionTitle: resolvedTitle,
            sessionCode: session.code,
            seasonYear: session.year,
            openF1SessionKey: resolvedSessionKey,
            driverNumbers: (numA, numB),
            isLive: resolvedLive,
            circuitLengthM: circuitLen,
            pa: profA,
            pb: profB,
            seriesA: seriesA,
            seriesB: seriesB,
            realSectors: [aData.sectors, bData.sectors],
            lapNumbers: [aData.lapNumber, bData.lapNumber],
            driverPositions: [aData.position, bData.position],
            compounds: [aData.compound, bData.compound],
            tyreLives: [aData.tyreLife, bData.tyreLife],
            tyreStints: [aData.stints, bData.stints],
            lapSummaries: [aData.lapSummaries, bData.lapSummaries],
            rawTimestamps: [aData.timestamps, bData.timestamps],
            statusSummary: status.rawValue
        )
    }

    private struct OpenF1DriverBundle {
        let speed: [Double]
        let throttle: [Double]
        let rpm: [Double]
        let brake: [Double]
        let gear: [Double]
        let drs: [Double]
        let timestamps: [String]
        let totalDistanceM: Double
        let lapDuration: Double
        let lapNumber: Int?
        let sectors: [Double?]
        let position: Int?
        let compound: String?
        let tyreLife: Int?
        let stints: [TyreStintInfo]
        let lapSummaries: [LapSummaryInfo]
    }

    private func fetchOpenF1DriverLapData(
        sessionKey: Int,
        driverNumber: Int,
        driverCode: String,
        requestedLap: Int?,
        fallbackCircuitLength: Double
    ) async throws -> OpenF1DriverBundle {
        let lapsRaw = try await openF1.fetchLaps(sessionKey: sessionKey, driverNumber: driverNumber)
        let stintsRaw = (try? await openF1.fetchStints(sessionKey: sessionKey, driverNumber: driverNumber)) ?? []
        let posRaw = (try? await openF1.fetchPositions(sessionKey: sessionKey, driverNumber: driverNumber)) ?? []

        let stints: [TyreStintInfo] = stintsRaw
            .sorted { $0.stintNumber < $1.stintNumber }
            .map { st in
                let ls = st.lapStart ?? 1
                let le = st.lapEnd ?? ls
                return TyreStintInfo(
                    stintNumber: st.stintNumber,
                    compound: (st.compound ?? "UNKNOWN").uppercased(),
                    lapStart: ls,
                    lapEnd: le,
                    lapsCount: max(1, le - ls + 1),
                    tyreAge: st.tyreAgeAtStart,
                    freshTyre: st.tyreAgeAtStart.map { $0 == 0 }
                )
            }

        func compoundInfo(for lapNum: Int) -> (String?, Int?) {
            for st in stints where lapNum >= st.lapStart && lapNum <= st.lapEnd {
                let age = (st.tyreAge ?? 0) + (lapNum - st.lapStart)
                return (st.compound, age)
            }
            return (nil, nil)
        }

        let timedLaps = lapsRaw.filter { ($0.lapDuration ?? 0) > 20 && $0.dateStart != nil }
        let bestLapNum = timedLaps.min(by: { ($0.lapDuration ?? .infinity) < ($1.lapDuration ?? .infinity) })?.lapNumber

        let lapSummaries: [LapSummaryInfo] = timedLaps
            .sorted { $0.lapNumber < $1.lapNumber }
            .compactMap { l in
                guard let dur = l.lapDuration else { return nil }
                let (comp, age) = compoundInfo(for: l.lapNumber)
                return LapSummaryInfo(
                    lapNumber: l.lapNumber,
                    lapTimeS: dur,
                    sector1S: l.durationSector1,
                    sector2S: l.durationSector2,
                    sector3S: l.durationSector3,
                    compound: comp,
                    tyreLife: age,
                    isPersonalBest: l.lapNumber == bestLapNum
                )
            }

        let chosenLap: OpenF1LapDTO?
        if let requestedLap {
            chosenLap = timedLaps.first(where: { $0.lapNumber == requestedLap }) ?? lapsRaw.first(where: { $0.lapNumber == requestedLap })
        } else {
            chosenLap = timedLaps.min(by: { ($0.lapDuration ?? .infinity) < ($1.lapDuration ?? .infinity) }) ?? lapsRaw.last
        }

        let carDataRaw: [OpenF1CarDataDTO]
        var lapDuration = chosenLap?.lapDuration ?? 0
        var sectors: [Double?] = [chosenLap?.durationSector1, chosenLap?.durationSector2, chosenLap?.durationSector3]
        let lapNumber = chosenLap?.lapNumber

        if let lap = chosenLap, let startStr = lap.dateStart, let startDate = Self.parseDate(startStr) {
            let dur = lap.lapDuration ?? 90.0
            lapDuration = dur
            let afterStr = Self.formatISO(startDate.addingTimeInterval(-0.3))
            let beforeStr = Self.formatISO(startDate.addingTimeInterval(dur + 0.5))
            carDataRaw = try await openF1.fetchCarData(
                sessionKey: sessionKey,
                driverNumber: driverNumber,
                dateAfter: afterStr,
                dateBefore: beforeStr
            )
        } else {
            let fallbackAll = try await openF1.fetchCarData(sessionKey: sessionKey, driverNumber: driverNumber)
            carDataRaw = Array(fallbackAll.suffix(250))
            if let firstD = carDataRaw.first.flatMap({ Self.parseDate($0.date) }),
               let lastD = carDataRaw.last.flatMap({ Self.parseDate($0.date) }) {
                lapDuration = max(1, lastD.timeIntervalSince(firstD))
            }
            sectors = [nil, nil, nil]
        }

        let sorted = carDataRaw.sorted { $0.date < $1.date }
        guard sorted.count >= 5 else {
            throw TelemetryError.emptyResponse("Insufficient car telemetry for \(driverCode) (#\(driverNumber)).")
        }

        var dists = [Double](repeating: 0, count: sorted.count)
        let parsedDates = sorted.map { Self.parseDate($0.date) }
        for i in 1..<sorted.count {
            let dt: Double
            if let d0 = parsedDates[i - 1], let d1 = parsedDates[i] {
                dt = min(max(d1.timeIntervalSince(d0), 0), 2.0)
            } else {
                dt = 0.27
            }
            let vAvgMs = ((sorted[i].speed ?? 0) + (sorted[i - 1].speed ?? 0)) / 2.0 / 3.6
            dists[i] = dists[i - 1] + vAvgMs * dt
        }

        let totalDist = dists.last ?? fallbackCircuitLength
        let sampleCount = 201
        let grid = (0..<sampleCount).map { Double($0) / Double(sampleCount - 1) * max(totalDist, 100) }

        let speed = Self.resampleLinear(x: dists, y: sorted.map { $0.speed ?? 0 }, grid: grid)
        let throttle = Self.resampleLinear(x: dists, y: sorted.map { $0.throttle ?? 0 }, grid: grid)
        let rpm = Self.resampleLinear(x: dists, y: sorted.map { $0.rpm ?? 0 }, grid: grid)
        let brake = Self.resampleNearest(x: dists, y: sorted.map { min(100, max(0, $0.brake ?? 0)) }, grid: grid)
        let gear = Self.resampleNearest(x: dists, y: sorted.map { Double($0.nGear ?? 0) }, grid: grid)
        let drs = Self.resampleNearest(x: dists, y: sorted.map { ($0.drs ?? 0) >= 10 ? 100.0 : 0.0 }, grid: grid)
        let timestamps = Self.resampleStrings(x: dists, y: sorted.map(\.date), grid: grid)

        let (comp, age) = lapNumber.map { compoundInfo(for: $0) } ?? (stints.last?.compound, stints.last?.tyreAge)

        return OpenF1DriverBundle(
            speed: speed,
            throttle: throttle,
            rpm: rpm,
            brake: brake,
            gear: gear,
            drs: drs,
            timestamps: timestamps,
            totalDistanceM: totalDist,
            lapDuration: lapDuration,
            lapNumber: lapNumber,
            sectors: sectors,
            position: posRaw.last?.position,
            compound: comp,
            tyreLife: age,
            stints: stints,
            lapSummaries: lapSummaries
        )
    }

    // MARK: - Helpers & Validation

    private func isSessionLiveOrCurrent(_ session: TelemetrySessionOption) -> Bool {
        if session.isLiveAvailable { return true }
        return Self.isSessionCurrentlyLive(dateStart: session.dateStart, dateEnd: session.dateEnd, assumeTwoHours: true)
    }

    private func isSessionOngoingOrFuture(_ session: TelemetrySessionOption) -> Bool {
        if isSessionLiveOrCurrent(session) { return true }
        if let endStr = session.dateEnd, let endDate = Self.parseDate(endStr) {
            return Date() <= endDate.addingTimeInterval(600)
        }
        if let startStr = session.dateStart, let startDate = Self.parseDate(startStr) {
            return Date() <= startDate.addingTimeInterval(7800)
        }
        return false
    }

    private func isConsistentTelemetry(_ t: FastF1TelemetryArraysDTO) -> Bool {
        let n = t.speed.count
        guard n >= 5 else { return false }
        return t.throttle.count == n && t.rpm.count == n && t.brake.count == n && t.gear.count == n && t.drs.count == n
    }

    private func resolveDriverNumber(driver: GPDriver, from list: [OpenF1DriverDTO]) -> Int? {
        if let byAcronym = list.first(where: { ($0.nameAcronym ?? "").uppercased() == driver.id.uppercased() }) {
            return byAcronym.driverNumber
        }
        if let byLast = list.first(where: { ($0.fullName ?? "").localizedCaseInsensitiveContains(driver.last) }) {
            return byLast.driverNumber
        }
        return nil
    }

    private func mergeWithLocalRoster(
        code: String,
        first: String,
        last: String,
        team: String,
        number: String,
        hexColor: String?
    ) -> GPDriver {
        let upper = code.uppercased()
        if let existing = GPDriver.roster.first(where: { $0.id == upper }) {
            let resolvedNum = number.isEmpty ? existing.number : number
            return GPDriver(
                id: existing.id,
                first: existing.first,
                last: existing.last,
                team: team.isEmpty ? existing.team : team,
                number: resolvedNum,
                asset: existing.asset,
                color: existing.color
            )
        }
        let color = hexColor.map { Color(hex: $0) } ?? (F1.teamAccent(for: team) ?? F1.muted)
        return GPDriver(
            id: upper,
            first: first.isEmpty ? upper : first,
            last: last.isEmpty ? upper : last,
            team: team.isEmpty ? "Formula 1" : team,
            number: number.isEmpty ? "0" : number,
            asset: first,
            color: color
        )
    }

    private func circuitSearchTokens(for circuit: GPCircuit) -> [String] {
        if circuit.id == "IMO" {
            return ["imola", "emilia"]
        }
        return CircuitData.matching(circuit).openF1SearchTokens
    }

    private func sessionCode(from name: String) -> String {
        let low = name.lowercased()
        if low.contains("practice 1") { return "FP1" }
        if low.contains("practice 2") { return "FP2" }
        if low.contains("practice 3") { return "FP3" }
        if low.contains("sprint qualifying") { return "SQ" }
        if low.contains("sprint shootout") { return "SS" }
        if low.contains("sprint") { return "S" }
        if low.contains("qualifying") { return "Q" }
        if low.contains("race") { return "R" }
        return name
    }

    private static func isSessionCurrentlyLive(dateStart: String?, dateEnd: String?, assumeTwoHours: Bool) -> Bool {
        guard let s = dateStart.flatMap(parseDate) else { return false }
        let e = dateEnd.flatMap(parseDate) ?? (assumeTwoHours ? s.addingTimeInterval(7200) : nil)
        guard let e else { return false }
        let now = Date()
        return now >= s.addingTimeInterval(-900) && now <= e.addingTimeInterval(1200)
    }

    private static func parseDate(_ str: String) -> Date? {
        let isoFrac = ISO8601DateFormatter()
        isoFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = isoFrac.date(from: str) { return d }
        let isoPlain = ISO8601DateFormatter()
        isoPlain.formatOptions = [.withInternetDateTime]
        if let d = isoPlain.date(from: str) { return d }
        let df = DateFormatter()
        df.locale = Locale(identifier: "en_US_POSIX")
        df.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSSSSSXXXXX"
        if let d = df.date(from: str) { return d }
        df.dateFormat = "yyyy-MM-dd'T'HH:mm:ssXXXXX"
        return df.date(from: str)
    }

    private static func formatISO(_ date: Date) -> String {
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]
        return iso.string(from: date)
    }

    private static func relativeTimeDescription(from date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    private static func resampleLinear(x: [Double], y: [Double], grid: [Double]) -> [Double] {
        guard !x.isEmpty, x.count == y.count else { return Array(repeating: 0, count: grid.count) }
        var j = 0
        return grid.map { gx in
            while j < x.count - 2 && x[j + 1] < gx { j += 1 }
            let x0 = x[j], x1 = x[min(j + 1, x.count - 1)]
            let y0 = y[j], y1 = y[min(j + 1, y.count - 1)]
            if x1 <= x0 { return y0 }
            let t = min(max((gx - x0) / (x1 - x0), 0), 1)
            return ((y0 + (y1 - y0) * t) * 100).rounded() / 100
        }
    }

    private static func resampleNearest(x: [Double], y: [Double], grid: [Double]) -> [Double] {
        guard !x.isEmpty, x.count == y.count else { return Array(repeating: 0, count: grid.count) }
        var j = 0
        return grid.map { gx in
            while j < x.count - 1 && x[j + 1] < gx { j += 1 }
            return y[j]
        }
    }

    private static func resampleStrings(x: [Double], y: [String], grid: [Double]) -> [String] {
        guard !x.isEmpty, x.count == y.count else { return Array(repeating: "", count: grid.count) }
        var j = 0
        return grid.map { gx in
            while j < x.count - 1 && x[j + 1] < gx { j += 1 }
            return y[j]
        }
    }

    private static func profileFromSpeed(_ speed: [Double], lapTime: Double) -> GPProfile {
        let n = speed.count
        guard n > 0 else {
            return GPProfile(top: 0, t11Brake: 0, t11Apex: 0, t11Exit: 0, t12Exit: 0, t12p50: 0, t12p100: 0, cornerK: 1, lap: lapTime)
        }
        let top = speed.max() ?? 0
        let iBrake = min(n - 1, max(0, Int(0.581 * Double(n - 1))))
        let iWinLo = min(n - 1, max(0, Int(0.555 * Double(n - 1))))
        let iWinHi = min(n - 1, max(iWinLo, Int(0.675 * Double(n - 1))))
        let iExit = min(n - 1, max(0, Int(0.647 * Double(n - 1))))
        let iT12 = min(n - 1, max(0, Int(0.705 * Double(n - 1))))
        let iT12p50 = min(n - 1, max(0, Int(0.718 * Double(n - 1))))
        let iT12p100 = min(n - 1, max(0, Int(0.732 * Double(n - 1))))
        let apex = speed[iWinLo...iWinHi].min() ?? speed[iBrake]
        return GPProfile(
            top: (top * 10).rounded() / 10,
            t11Brake: (speed[iBrake] * 10).rounded() / 10,
            t11Apex: (apex * 10).rounded() / 10,
            t11Exit: (speed[iExit] * 10).rounded() / 10,
            t12Exit: (speed[iT12] * 10).rounded() / 10,
            t12p50: (speed[iT12p50] * 10).rounded() / 10,
            t12p100: (speed[iT12p100] * 10).rounded() / 10,
            cornerK: 1.0,
            lap: lapTime
        )
    }

    private static func tyreConditionTrace(
        speed: [Double],
        brake: [Double],
        compound: String?,
        tyreLife: Int?
    ) -> [Double] {
        guard !speed.isEmpty else { return [] }
        let baseWearOffset = Double(min(max(tyreLife ?? 1, 0), 30)) * 0.55
        let compoundWearRate: Double = {
            switch (compound ?? "").uppercased() {
            case "SOFT": return 1.25
            case "MEDIUM": return 0.95
            case "HARD": return 0.7
            default: return 1.0
            }
        }()
        var condition = max(65.0, 100.0 - baseWearOffset)
        var out: [Double] = []
        out.reserveCapacity(speed.count)
        for i in speed.indices {
            let b = i < brake.count ? brake[i] : 0
            let load = ((b * 0.0008) + (speed[i] > 260 ? 0.032 : 0.018)) * compoundWearRate
            condition = max(55.0, condition - load)
            out.append((condition * 10).rounded() / 10)
        }
        return out
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
