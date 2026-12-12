<<<<<<< HEAD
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
    private let circuitSelection: SharedCircuitSelection

    var step: TelemetryStep = .circuit
    var selectedCircuitData: CircuitData { circuitSelection.selectedCircuit }
    var circuit: GPCircuit
    var circuitReturnStep: TelemetryStep?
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
    var sessionDrivers: [GPDriver] = GPDriver.roster
    var driversLoading: Bool = false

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

    let supportedYears = [2026, 2025, 2024, 2023]

    init(circuitSelection: SharedCircuitSelection = SharedCircuitSelection()) {
        self.circuitSelection = circuitSelection
        self.circuit = circuitSelection.selectedCircuit.gpCircuit
    }

    func selectCircuit(_ data: CircuitData) {
        loadTask?.cancel()
        stopLivePolling()
        circuitSelection.select(data)
        circuit = data.gpCircuit
        circuitReturnStep = nil
        step = .drivers
        selectedLapA = nil
        selectedLapB = nil
        loadSessionsForCurrentCircuit()
    }

    func selectCircuit(_ c: GPCircuit) {
        loadTask?.cancel()
        stopLivePolling()
        circuitSelection.select(CircuitData.matching(c))
        circuit = c
        circuitReturnStep = nil
        step = .drivers
        selectedLapA = nil
        selectedLapB = nil
        loadSessionsForCurrentCircuit()
    }

    func openCircuitSelector(from origin: TelemetryStep) {
        cancelActiveLoads()
        circuitReturnStep = origin
        step = .circuit
    }

    func setYear(_ year: Int) {
        guard selectedYear != year else { return }
        loadTask?.cancel()
        selectedYear = year
        selectedLapA = nil
        selectedLapB = nil
        loadSessionsForCurrentCircuit()
    }

    func selectSession(_ session: TelemetrySessionOption) {
        loadTask?.cancel()
        selectedSession = session
        selectedLapA = nil
        selectedLapB = nil
        loadDriversForSelectedSession()
    }

    func loadSessionsForCurrentCircuit() {
        sessionsTask?.cancel()
        driversTask?.cancel()
        sessionsLoading = true
        sessionsError = nil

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
                sessionsError = error.localizedDescription
                let fallback = TelemetrySessionOption.defaultOptions(year: targetYear, circuit: targetCircuit)
                availableSessions = fallback
                if selectedSession == nil {
                    selectedSession = fallback.first
                }
                sessionDrivers = GPDriver.roster
            }
        }
    }

    func loadDriversForSelectedSession() {
        guard let session = selectedSession else { return }
        driversTask?.cancel()
        driversLoading = true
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
                }
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                sessionDrivers = GPDriver.roster
            }
            driversLoading = false
        }
    }

    func startCompare() {
        guard let y = you, let r = rival else { return }
        stopLivePolling()
        let activeSession = selectedSession
            ?? TelemetrySessionOption.defaultOptions(year: selectedYear, circuit: circuit).first!
        selectedSession = activeSession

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
        guard let y = you, let r = rival else { return }
        let activeSession = selectedSession
            ?? TelemetrySessionOption.defaultOptions(year: selectedYear, circuit: circuit).first!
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
        circuitSelection.select(CircuitData.matching(m.circuit))
        circuit = m.circuit
        circuitReturnStep = nil
        you = m.a
        rival = m.b
        matchup = m
        step = .results
        if m.isPlaceholder {
            let session = TelemetrySessionOption.defaultOptions(year: selectedYear, circuit: m.circuit)[0]
            selectedSession = session
            performComparisonFetch(
                circuit: m.circuit,
                driverA: m.a,
                driverB: m.b,
                session: session,
                lapA: nil,
                lapB: nil,
                forceRefresh: false,
                transitionToResultsOnDone: true
            )
        } else {
            loadState = .loaded
        }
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
=======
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
    private let circuitSelection: SharedCircuitSelection

    var step: TelemetryStep = .circuit
    var selectedCircuitData: CircuitData { circuitSelection.selectedCircuit }
    var circuit: GPCircuit
    var circuitReturnStep: TelemetryStep?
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
    var sessionDrivers: [GPDriver] = GPDriver.roster
    var driversLoading: Bool = false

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

    let supportedYears = [2026, 2025, 2024, 2023]

    init(circuitSelection: SharedCircuitSelection = SharedCircuitSelection()) {
        self.circuitSelection = circuitSelection
        self.circuit = circuitSelection.selectedCircuit.gpCircuit
    }

    func selectCircuit(_ data: CircuitData) {
        loadTask?.cancel()
        stopLivePolling()
        circuitSelection.select(data)
        circuit = data.gpCircuit
        circuitReturnStep = nil
        step = .drivers
        selectedLapA = nil
        selectedLapB = nil
        loadSessionsForCurrentCircuit()
    }

    func selectCircuit(_ c: GPCircuit) {
        loadTask?.cancel()
        stopLivePolling()
        circuitSelection.select(CircuitData.matching(c))
        circuit = c
        circuitReturnStep = nil
        step = .drivers
        selectedLapA = nil
        selectedLapB = nil
        loadSessionsForCurrentCircuit()
    }

    func openCircuitSelector(from origin: TelemetryStep) {
        cancelActiveLoads()
        circuitReturnStep = origin
        step = .circuit
    }

    func setYear(_ year: Int) {
        guard selectedYear != year else { return }
        loadTask?.cancel()
        selectedYear = year
        selectedLapA = nil
        selectedLapB = nil
        loadSessionsForCurrentCircuit()
    }

    func selectSession(_ session: TelemetrySessionOption) {
        loadTask?.cancel()
        selectedSession = session
        selectedLapA = nil
        selectedLapB = nil
        loadDriversForSelectedSession()
    }

    func loadSessionsForCurrentCircuit() {
        sessionsTask?.cancel()
        driversTask?.cancel()
        sessionsLoading = true
        sessionsError = nil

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
                sessionsError = error.localizedDescription
                let fallback = TelemetrySessionOption.defaultOptions(year: targetYear, circuit: targetCircuit)
                availableSessions = fallback
                if selectedSession == nil {
                    selectedSession = fallback.first
                }
                sessionDrivers = GPDriver.roster
            }
        }
    }

    func loadDriversForSelectedSession() {
        guard let session = selectedSession else { return }
        driversTask?.cancel()
        driversLoading = true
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
                }
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                sessionDrivers = GPDriver.roster
            }
            driversLoading = false
        }
    }

    func startCompare() {
        guard let y = you, let r = rival else { return }
        stopLivePolling()
        let activeSession = selectedSession
            ?? TelemetrySessionOption.defaultOptions(year: selectedYear, circuit: circuit).first!
        selectedSession = activeSession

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
        guard let y = you, let r = rival else { return }
        let activeSession = selectedSession
            ?? TelemetrySessionOption.defaultOptions(year: selectedYear, circuit: circuit).first!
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
        circuitSelection.select(CircuitData.matching(m.circuit))
        circuit = m.circuit
        circuitReturnStep = nil
        you = m.a
        rival = m.b
        matchup = m
        step = .results
        if m.isPlaceholder {
            let session = TelemetrySessionOption.defaultOptions(year: selectedYear, circuit: m.circuit)[0]
            selectedSession = session
            performComparisonFetch(
                circuit: m.circuit,
                driverA: m.a,
                driverB: m.b,
                session: session,
                lapA: nil,
                lapB: nil,
                forceRefresh: false,
                transitionToResultsOnDone: true
            )
        } else {
            loadState = .loaded
        }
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
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
