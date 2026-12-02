import Foundation
import SwiftUI

// MARK: - 5. TELEMETRY MATHS ENGINE & STATE STORE

/// Smooth, monotone curve through every anchor.
struct MonoCubic {
    let xs: [Double], ys: [Double], ms: [Double]

    init(_ pts: [(Double, Double)]) {
        let X = pts.map(\.0), Y = pts.map(\.1)
        let n = X.count
        precondition(n >= 2)
        var d = [Double](repeating: 0, count: n - 1)
        for i in 0..<(n - 1) { d[i] = (Y[i + 1] - Y[i]) / (X[i + 1] - X[i]) }
        var m = [Double](repeating: 0, count: n)
        m[0] = d[0]; m[n - 1] = d[n - 2]
        if n > 2 {
            for i in 1..<(n - 1) { m[i] = d[i - 1] * d[i] <= 0 ? 0 : (d[i - 1] + d[i]) / 2 }
        }
        for i in 0..<(n - 1) {
            if d[i] == 0 { m[i] = 0; m[i + 1] = 0 } else {
                let a = m[i] / d[i], b = m[i + 1] / d[i]
                let s = a * a + b * b
                if s > 9 { let tau = 3 / s.squareRoot(); m[i] = tau * a * d[i]; m[i + 1] = tau * b * d[i] }
            }
        }
        xs = X; ys = Y; ms = m
    }

    func value(_ x: Double) -> Double {
        var i = 0
        while i < xs.count - 2 && x > xs[i + 1] { i += 1 }
        let h = xs[i + 1] - xs[i]
        let t = (x - xs[i]) / h, t2 = t * t, t3 = t2 * t
        return (2 * t3 - 3 * t2 + 1) * ys[i] + (t3 - 2 * t2 + t) * h * ms[i]
             + (-2 * t3 + 3 * t2) * ys[i + 1] + (t3 - t2) * h * ms[i + 1]
    }
}

enum FlowMath {
    static let count = 201
    static let drs: [(Double, Double)] = [(0.0, 0.07), (0.49, 0.55), (0.89, 1.0)]

    static func time(_ s: [Double], lap: Double, length: Double) -> [Double] {
        let ds = length / Double(max(s.count - 1, 1))
        var raw = [Double](repeating: 0, count: s.count)
        for i in 1..<s.count { raw[i] = raw[i - 1] + ds / (max((s[i] + s[i - 1]) / 2, 30) / 3.6) }
        guard let last = raw.last, last > 0 else { return raw }
        let k = lap / last
        return raw.map { $0 * k }
    }
}

enum TelemetryLoadState: Equatable {
    case idle
    case loading(String)
    case loaded
    case failed(String)
}

/// Lives in RootTabView so switching tabs never loses your place.
@Observable
final class TelemetryModel {
    var step: TelemetryStep = .circuit
    var circuit: GPCircuit = GPCircuit.all[0]
    var availableCircuits: [GPCircuit] = GPCircuit.all
    var circuitsLoading = false
    var circuitsError: String?
    var you: GPDriver?
    var rival: GPDriver?
    var matchup: Matchup?
    var restoreToKeyMoments: Bool = false

    // Race / Year / Session selection (provider routing is fully automatic in TelemetryManager)
    var selectedYear: Int = 2025
    var availableSessions: [TelemetrySessionOption] = []
    var selectedSession: TelemetrySessionOption?
    var sessionsLoading: Bool = false
    var sessionsError: String?
    var sessionDrivers: [GPDriver] = []
    var driversLoading: Bool = false
    var driversError: String?

    // Comparison loading/error state
    var loadState: TelemetryLoadState = .idle
    var selectedLapA: Int?
    var selectedLapB: Int?

    // Live polling state (only active during live sessions)
    var isLiveStreaming: Bool = false
    var liveStatusA: LiveCarStatus?
    var liveStatusB: LiveCarStatus?
    var liveError: String?

    private var liveLastTimestamp: String?
    private var loadTask: Task<Void, Never>?
    private var sessionsTask: Task<Void, Never>?
    private var driversTask: Task<Void, Never>?
    private var livePollTask: Task<Void, Never>?
    private var circuitsTask: Task<Void, Never>?

    let supportedYears = [2026, 2025, 2024, 2023]

    func loadCircuitsForCurrentYear() {
        guard !circuitsLoading else { return }
        circuitsTask?.cancel()
        circuitsLoading = true
        circuitsError = nil
        let targetYear = selectedYear
        circuitsTask = Task {
            do {
                let circuits = try await TelemetryManager.shared.loadCircuits(year: targetYear)
                guard !Task.isCancelled else { return }
                availableCircuits = circuits
                if let matching = circuits.first(where: { $0.id == circuit.id }) {
                    circuit = matching
                }
                circuitsLoading = false
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                circuitsLoading = false
                circuitsError = error.localizedDescription
            }
        }
    }

    func selectCircuit(_ c: GPCircuit) {
        loadTask?.cancel()
        stopLivePolling()
        circuit = c
        step = .drivers
        you = nil
        rival = nil
        selectedSession = nil
        availableSessions = []
        sessionDrivers = []
        selectedLapA = nil
        selectedLapB = nil
        loadSessionsForCurrentCircuit()
    }

    func setYear(_ year: Int) {
        guard selectedYear != year else { return }
        loadTask?.cancel()
        selectedYear = year
        you = nil
        rival = nil
        selectedSession = nil
        availableSessions = []
        sessionDrivers = []
        selectedLapA = nil
        selectedLapB = nil
        loadSessionsForCurrentCircuit()
    }

    func selectSession(_ session: TelemetrySessionOption) {
        loadTask?.cancel()
        selectedSession = session
        you = nil
        rival = nil
        selectedLapA = nil
        selectedLapB = nil
        loadDriversForSelectedSession()
    }

    func loadSessionsForCurrentCircuit() {
        sessionsTask?.cancel()
        driversTask?.cancel()
        sessionsLoading = true
        sessionsError = nil
        driversLoading = false
        availableSessions = []
        selectedSession = nil
        sessionDrivers = []
        driversError = nil

        let targetCircuit = circuit
        let targetYear = selectedYear

        sessionsTask = Task {
            do {
                let sessions = try await TelemetryManager.shared.loadSessions(
                    for: targetCircuit,
                    year: targetYear
                )
                guard !Task.isCancelled else { return }
                availableSessions = sessions
                if let prevCode = selectedSession?.code,
                   let same = sessions.first(where: { $0.code == prevCode }) {
                    selectedSession = same
                } else {
                    selectedSession = sessions.first(where: { $0.isLiveAvailable })
                        ?? sessions.first(where: { $0.code == "Q" })
                        ?? sessions.first(where: { $0.code == "R" })
                        ?? sessions.first
                }
                sessionsLoading = false
                loadDriversForSelectedSession()
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                sessionsLoading = false
                driversLoading = false
                sessionsError = error.localizedDescription
                availableSessions = []
                selectedSession = nil
                sessionDrivers = []
            }
        }
    }

    func loadDriversForSelectedSession() {
        guard let session = selectedSession else {
            driversLoading = false
            sessionDrivers = []
            return
        }
        driversTask?.cancel()
        driversLoading = true
        driversError = nil
        sessionDrivers = []
        let targetCircuit = circuit

        driversTask = Task {
            do {
                let drivers = try await TelemetryManager.shared.loadDrivers(
                    for: targetCircuit,
                    session: session
                )
                guard !Task.isCancelled else { return }
                if !drivers.isEmpty {
                    sessionDrivers = drivers
                    let driverIDs = Set(drivers.map(\.id))
                    if let you, !driverIDs.contains(you.id) { self.you = nil }
                    if let rival, !driverIDs.contains(rival.id) { self.rival = nil }
                }
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                sessionDrivers = []
                driversError = error.localizedDescription
            }
            driversLoading = false
        }
    }

    func startCompare() {
        guard let y = you, let r = rival, let activeSession = selectedSession else { return }
        stopLivePolling()

        matchup = Matchup(circuit: circuit, a: y, b: r)
        step = .versus
        performComparisonFetch(
            circuit: circuit,
            driverA: y,
            driverB: r,
            session: activeSession,
            lapA: selectedLapA,
            lapB: selectedLapB,
            forceRefresh: false,
            transitionToResultsOnDone: false
        )
    }

    func retryCompare() {
        guard let y = you, let r = rival, let activeSession = selectedSession else { return }
        performComparisonFetch(
            circuit: circuit,
            driverA: y,
            driverB: r,
            session: activeSession,
            lapA: selectedLapA,
            lapB: selectedLapB,
            forceRefresh: true,
            transitionToResultsOnDone: false
        )
    }

    func refreshCachedTelemetry() {
        retryCompare()
    }

    func selectLaps(lapA: Int?, lapB: Int?) {
        selectedLapA = lapA
        selectedLapB = lapB
        guard let y = you, let r = rival, let session = selectedSession else { return }
        performComparisonFetch(
            circuit: circuit,
            driverA: y,
            driverB: r,
            session: session,
            lapA: lapA,
            lapB: lapB,
            forceRefresh: false,
            transitionToResultsOnDone: false
        )
    }

    /// Jump straight to a ready-made comparison (used by the Home shortcut).
    func open(_ m: Matchup) {
        circuit = m.circuit
        you = m.a
        rival = m.b
        matchup = nil
        selectedSession = nil
        step = .drivers
        loadSessionsForCurrentCircuit()
    }

    // MARK: - Live Polling (active only for live sessions)

    func toggleLiveStreaming() {
        if isLiveStreaming {
            stopLivePolling()
        } else {
            startLivePolling()
        }
    }

    func startLivePolling() {
        guard let m = matchup, m.isLive, let sk = m.openF1SessionKey,
              let numA = m.driverNumbers.0, let numB = m.driverNumbers.1 else {
            return
        }
        livePollTask?.cancel()
        isLiveStreaming = true
        liveError = nil
        liveLastTimestamp = m.rawTimestamps.first?.last

        livePollTask = Task {
            while !Task.isCancelled && isLiveStreaming {
                do {
                    let tick = try await TelemetryManager.shared.fetchOpenF1LiveTick(
                        sessionKey: sk,
                        driverNumberA: numA,
                        driverNumberB: numB,
                        sinceDate: liveLastTimestamp
                    )
                    guard !Task.isCancelled else { break }
                    if let a = tick.a { liveStatusA = a }
                    if let b = tick.b { liveStatusB = b }
                    if let ts = tick.latestTimestamp { liveLastTimestamp = ts }
                    liveError = nil
                } catch is CancellationError {
                    break
                } catch {
                    liveError = error.localizedDescription
                }
                try? await Task.sleep(for: .seconds(4))
            }
        }
    }

    func stopLivePolling() {
        isLiveStreaming = false
        livePollTask?.cancel()
        livePollTask = nil
    }

    func cancelActiveLoads() {
        loadTask?.cancel()
        sessionsTask?.cancel()
        driversTask?.cancel()
        circuitsTask?.cancel()
        stopLivePolling()
    }

    private func performComparisonFetch(
        circuit: GPCircuit,
        driverA: GPDriver,
        driverB: GPDriver,
        session: TelemetrySessionOption,
        lapA: Int?,
        lapB: Int?,
        forceRefresh: Bool,
        transitionToResultsOnDone: Bool
    ) {
        loadTask?.cancel()
        let statusText = session.isLiveAvailable
            ? "loading live telemetry..."
            : "loading telemetry..."
        loadState = .loading(statusText)

        loadTask = Task {
            do {
                let realMatchup = try await TelemetryManager.shared.loadComparison(
                    circuit: circuit,
                    driverA: driverA,
                    driverB: driverB,
                    session: session,
                    lapA: lapA,
                    lapB: lapB,
                    forceRefresh: forceRefresh
                )
                guard !Task.isCancelled else { return }
                matchup = realMatchup
                selectedLapA = realMatchup.lapNumbers[0]
                selectedLapB = realMatchup.lapNumbers[1]
                liveStatusA = nil
                liveStatusB = nil
                loadState = .loaded
                if transitionToResultsOnDone {
                    step = .results
                }
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                loadState = .failed(error.localizedDescription)
            }
        }
    }
}
