//
//  RaceEngineerView.swift
//  f1
//
//  Professional F1 Pit-Wall Race Engineer Dashboard synchronized with the live
//  TryOn Solo and Grid Rivals Multiplayer simulations.
//  Includes a docked Live 3D Camera Monitor slot, interactive Pit Calls,
//  Driver Pace Mode, Day/Night controls, and Crash/Safety Car simulation.
//

import SwiftUI

// MARK: - Unified Adapter for Solo & Multiplayer Stores

struct RaceEngineerAdapter {
    let circuit: CircuitData
    let snapshot: RaceEngineerSnapshot
    let isMultiplayer: Bool
    let driverCount: Int
    let userPosition: Int
    let liveGapSeconds: Double
    let elapsedTime: Double
    let userTrackProgress: Double
    let userTyreAge: Int
    let userStintIndex: Int
    let userPitsCompleted: Int
    let plannedPitCount: Int
    let pitLaps: [Int]
    let pitPromptLap: Int?
    let isPittingUser: Bool
    let isPaused: Bool
    let isFinished: Bool
    let isReadyPhase: Bool
    let isActiveRacing: Bool
    let speedMultiplier: Double
    let viewMode: SimulationViewMode
    let paceMode: PaceMode

    let onSelectViewMode: (SimulationViewMode) -> Void
    let onBeginSimulation: () -> Void
    let onTogglePause: () -> Void
    let onRestart: () -> Void
    let onCycleSpeed: () -> Void
    let onTriggerPitPrompt: () -> Void
    let onCallPitThisLap: (TyreCompound) -> Void
    let onApplyAlternative: (AlternativeStrategyOption) -> Void
    let onSetPaceMode: (PaceMode) -> Void
    let onSkipToFinish: () -> Void
    let onExit: () -> Void

    static func solo(_ store: TryOnStore) -> RaceEngineerAdapter {
        let s = store.raceState
        return RaceEngineerAdapter(
            circuit: store.selectedCircuit,
            snapshot: store.engineerSnapshot,
            isMultiplayer: false,
            driverCount: 2,
            userPosition: s.userPosition,
            liveGapSeconds: s.liveGapSeconds,
            elapsedTime: s.elapsedTime,
            userTrackProgress: s.userTrackProgress,
            userTyreAge: s.userTyreAge,
            userStintIndex: s.userStintIndex,
            userPitsCompleted: s.userPitsCompleted,
            plannedPitCount: store.strategy.pitStopCount,
            pitLaps: store.strategy.pitLaps,
            pitPromptLap: s.pitPromptLap,
            isPittingUser: s.isPittingUser,
            isPaused: s.isPaused,
            isFinished: s.isFinished || store.simPhase == .finished,
            isReadyPhase: store.simPhase == .ready,
            isActiveRacing: store.simPhase == .running || store.simPhase == .lightsOut,
            speedMultiplier: s.speedMultiplier,
            viewMode: store.simulationViewMode,
            paceMode: store.paceMode,
            onSelectViewMode: { store.setSimulationViewMode($0) },
            onBeginSimulation: { store.beginSimulation() },
            onTogglePause: { store.togglePause() },
            onRestart: { store.restartSimulation() },
            onCycleSpeed: { store.cycleSpeed() },
            onTriggerPitPrompt: { store.triggerPitNow() },
            onCallPitThisLap: { store.callPitThisLap(compound: $0) },
            onApplyAlternative: { store.applyAlternativeStrategy($0) },
            onSetPaceMode: { store.setPaceMode($0) },
            onSkipToFinish: { store.skipToFinish() },
            onExit: { store.exitSimulationToSetup() }
        )
    }

    static func multiplayer(_ store: GridRivalsStore) -> RaceEngineerAdapter {
        let s = store.raceState
        let snap = store.engineerSnapshot
        let userCar = s.userCar
        return RaceEngineerAdapter(
            circuit: store.selectedCircuit,
            snapshot: snap,
            isMultiplayer: true,
            driverCount: max(2, store.drivers.count),
            userPosition: s.userPosition,
            liveGapSeconds: userCar?.gapToLeader ?? 0,
            elapsedTime: s.elapsedTime,
            userTrackProgress: userCar?.trackProgress ?? 0,
            userTyreAge: store.userStrategy.compound(forLap: snap.currentLap, totalLaps: snap.totalLaps).tyreAge,
            userStintIndex: store.userStrategy.compound(forLap: snap.currentLap, totalLaps: snap.totalLaps).stintIndex,
            userPitsCompleted: userCar?.pitsCompleted ?? 0,
            plannedPitCount: store.userStrategy.pitStopCount,
            pitLaps: store.userStrategy.pitLaps,
            pitPromptLap: nil,
            isPittingUser: userCar?.isInPit ?? false,
            isPaused: s.isPaused,
            isFinished: s.isFinished,
            isReadyPhase: false,
            isActiveRacing: !s.isFinished,
            speedMultiplier: s.speedMultiplier,
            viewMode: store.simulationViewMode,
            paceMode: store.paceMode,
            onSelectViewMode: { store.setSimulationViewMode($0) },
            onBeginSimulation: {},
            onTogglePause: { store.togglePause() },
            onRestart: { store.restartSimulation() },
            onCycleSpeed: { store.cycleSpeed() },
            onTriggerPitPrompt: {},
            onCallPitThisLap: { store.callPitThisLap(compound: $0) },
            onApplyAlternative: { store.applyAlternativeStrategy($0) },
            onSetPaceMode: { store.setPaceMode($0) },
            onSkipToFinish: { store.skipToFinish() },
            onExit: {
                store.stopSimulationLoop()
                store.step = .strategySetup
            }
        )
    }
}

// MARK: - Race Engineer Workstation View

struct RaceEngineerView: View {
    let adapter: RaceEngineerAdapter
    let isLandscape: Bool
    let cameraMonitorHeight: CGFloat

    @State private var selectedBoxCompound: TyreCompound = .medium
    @State private var pitCallFeedback: String? = nil

    private var snap: RaceEngineerSnapshot { adapter.snapshot }
    private var circuit: CircuitData { adapter.circuit }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(hex: "08090D"),
                    F1.hudBackground,
                    Color(hex: "0C0E14")
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: isLandscape ? 6 : 8) {
                topPitWallHeader

                if isLandscape {
                    HStack(alignment: .top, spacing: 10) {
                        // Left column: Reserved live 3D camera monitor slot + Telemetry & Fuel below
                        VStack(spacing: 8) {
                            Color.clear
                                .frame(height: cameraMonitorHeight)

                            ScrollView(showsIndicators: false) {
                                VStack(spacing: 8) {
                                    carTelemetrySection
                                    fuelManagementSection
                                }
                                .padding(.bottom, 6)
                            }
                        }
                        .frame(maxWidth: .infinity)

                        // Right column: Radio, Timing, Tyre Management & Pit Calls
                        ScrollView(showsIndicators: false) {
                            VStack(spacing: 8) {
                                engineerRadioSection
                                pitStrategySection
                                liveTimingSection
                                tyreManagementSection
                            }
                            .padding(.bottom, 6)
                        }
                        .frame(maxWidth: .infinity)
                    }
                } else {
                    // Portrait: Reserved Live 3D Camera Monitor slot pinned under header
                    Color.clear
                        .frame(height: cameraMonitorHeight)

                    ScrollView(showsIndicators: false) {
                        VStack(spacing: 10) {
                            engineerRadioSection
                            pitStrategySection
                            liveTimingSection
                            carTelemetrySection
                            tyreManagementSection
                            fuelManagementSection
                        }
                        .padding(.bottom, 8)
                    }
                }

                bottomControlBar
            }
            .padding(.horizontal, isLandscape ? 10 : 14)
            .padding(.top, isLandscape ? 4 : 6)
            .padding(.bottom, isLandscape ? 4 : 10)
        }
        .onAppear {
            selectedBoxCompound = snap.recommendedNextCompound ?? (snap.tyreCompound == .soft ? .medium : .hard)
        }
    }

    // MARK: - Top Pit-Wall Header

    @ViewBuilder
    private var topPitWallHeader: some View {
        if isLandscape {
            HStack(spacing: 8) {
                exitButton(compact: true)

                SimulationModeSwitcher(
                    selected: adapter.viewMode,
                    compact: true,
                    onSelect: adapter.onSelectViewMode
                )

                HStack(spacing: 8) {
                    Text("LAP \(snap.currentLap)/\(snap.totalLaps)")
                        .font(.system(size: 11.5, weight: .black, design: .monospaced))
                        .foregroundStyle(.white)
                    statusBadge
                    Text(adapter.isMultiplayer ? "\(circuit.grandPrixName.uppercased()) · RIVALS" : circuit.grandPrixName.uppercased())
                        .font(.system(size: 9, weight: .black))
                        .tracking(1.0)
                        .foregroundStyle(F1.muted)
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text(TryOnRaceEngine.formatRaceTime(adapter.elapsedTime))
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.8))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .hudPanel(cornerRadius: 12)

                positionPill(compact: true)
            }
        } else {
            VStack(spacing: 6) {
                HStack(spacing: 8) {
                    exitButton(compact: false)
                    Spacer(minLength: 4)
                    SimulationModeSwitcher(
                        selected: adapter.viewMode,
                        compact: false,
                        onSelect: adapter.onSelectViewMode
                    )
                    Spacer(minLength: 4)
                    positionPill(compact: false)
                }

                VStack(spacing: 4) {
                    HStack(spacing: 8) {
                        Text(adapter.isMultiplayer ? "PIT WALL · GRID RIVALS" : "PIT WALL · \(circuit.grandPrixName.uppercased())")
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .tracking(1.1)
                            .foregroundStyle(F1.muted)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        statusBadge
                        Text("L\(snap.currentLap)/\(snap.totalLaps)")
                            .font(.system(size: 11, weight: .black, design: .monospaced))
                            .foregroundStyle(.white)
                        Text(TryOnRaceEngine.formatRaceTime(adapter.elapsedTime))
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(F1.muted)
                    }

                    let progressFrac = adapter.isFinished
                        ? 1.0
                        : min(1.0, max(0.0, (Double(snap.currentLap - 1) + adapter.userTrackProgress) / Double(max(1, snap.totalLaps))))
                    let pitMarkers = adapter.pitLaps.map { Double($0) / Double(max(1, snap.totalLaps)) }
                    RaceProgressBar(fraction: progressFrac, pitMarkers: pitMarkers)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .hudPanel(cornerRadius: 11)
            }
        }
    }

    private func exitButton(compact: Bool) -> some View {
        HButton(feedback: .impact(weight: .light), action: adapter.onExit) {
            HStack(spacing: 4) {
                Image(systemName: "chevron.left")
                    .font(.system(size: compact ? 11 : 12, weight: .bold))
                Text("EXIT")
                    .font(.system(size: compact ? 9.5 : 10, weight: .black))
                    .tracking(1.0)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, compact ? 9 : 11)
            .padding(.vertical, compact ? 8 : 9)
            .hudPanel(cornerRadius: 12)
        }
        .buttonStyle(PressStyle())
    }

    private func positionPill(compact: Bool) -> some View {
        let posLabel = adapter.isMultiplayer ? "P\(adapter.userPosition)/\(adapter.driverCount)" : "P\(adapter.userPosition)"
        return HStack(spacing: 5) {
            Text(posLabel)
                .font(.system(size: compact ? 13 : 14, weight: .black, design: .monospaced))
                .foregroundStyle(adapter.userPosition == 1 ? F1.green : F1.yellow)
            if compact {
                Text(adapter.userPosition == 1 ? "LDR" : String(format: "+%.2fs", adapter.liveGapSeconds))
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.8))
            }
        }
        .padding(.horizontal, compact ? 9 : 10)
        .padding(.vertical, compact ? 7 : 8)
        .hudPanel(cornerRadius: 12, stroke: (adapter.userPosition == 1 ? F1.green : F1.yellow).opacity(0.45))
    }

    private var statusBadge: some View {
        let info: (text: String, color: Color) = {
            if adapter.isFinished { return ("FINISHED", F1.green) }
            if adapter.isPaused { return ("PAUSED", F1.yellow) }
            if adapter.isPittingUser { return ("PIT", F1.yellow) }
            if adapter.isReadyPhase { return ("GRID", .white.opacity(0.75)) }
            return ("LIVE", F1.racingRed)
        }()

        return HStack(spacing: 4) {
            Circle().fill(info.color).frame(width: 5, height: 5)
            Text(info.text)
                .font(.system(size: 8.5, weight: .black, design: .monospaced))
                .tracking(0.8)
                .foregroundStyle(info.color)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2.5)
        .background(info.color.opacity(0.15), in: Capsule())
    }

    // MARK: - 1. Engineer Radio + Incident Simulator

    private var engineerRadioSection: some View {
        let active = snap.activeRadio
        return EngineerPanelCard(
            title: "Engineer Radio",
            icon: "waveform",
            accent: active.urgency.color
        ) {
            HStack(spacing: 6) {
                if adapter.pitPromptLap != nil {
                    HButton(feedback: .success, action: adapter.onTriggerPitPrompt) {
                        Text("BOX NOW")
                            .font(.system(size: 9, weight: .black, design: .monospaced))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(F1.yellow, in: Capsule())
                    }
                    .buttonStyle(PressStyle())
                }

                Text(active.urgency.badge)
                    .font(.system(size: 8.5, weight: .black, design: .monospaced))
                    .tracking(0.9)
                    .foregroundStyle(active.urgency.color)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(active.urgency.color.opacity(0.16), in: Capsule())
            }
        } content: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 9) {
                    Circle()
                        .fill(active.urgency.color)
                        .frame(width: 8, height: 8)
                        .padding(.top, 4)
                        .pulse()

                    VStack(alignment: .leading, spacing: 3) {
                        Text("L\(active.lap) · \(active.clockLabel)")
                            .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(F1.muted)
                        Text(active.text)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(active.urgency.color.opacity(0.11), in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(active.urgency.color.opacity(0.40), lineWidth: 1)
                )

                if snap.radioFeed.count > 1 {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(snap.radioFeed.dropFirst().prefix(2)) { msg in
                            HStack(alignment: .top, spacing: 7) {
                                Circle()
                                    .fill(msg.urgency.color)
                                    .frame(width: 5, height: 5)
                                    .padding(.top, 5)
                                Text(msg.text)
                                    .font(.system(size: 10.5, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.76))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(.horizontal, 4)
                }
            }
        }
    }

    // MARK: - 2. Pit Strategy + Live Pit-Wall Controls

    private var pitStrategySection: some View {
        EngineerPanelCard(
            title: "Pit Wall & Strategy",
            icon: "wrench.and.screwdriver.fill",
            accent: F1.yellow
        ) {
            Text("\(adapter.userPitsCompleted)/\(adapter.plannedPitCount) STOPS")
                .font(.system(size: 9.5, weight: .black, design: .monospaced))
                .foregroundStyle(F1.yellow)
        } content: {
            VStack(alignment: .leading, spacing: 9) {
                // Interactive Pit Call Console: choose compound + BOX THIS LAP
                if !adapter.isFinished {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("LIVE PIT CALL")
                                .font(.system(size: 8.5, weight: .black, design: .monospaced))
                                .tracking(0.9)
                                .foregroundStyle(F1.yellow)
                            Spacer()
                            if let feedback = pitCallFeedback {
                                Text(feedback)
                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                    .foregroundStyle(F1.green)
                            }
                        }

                        HStack(spacing: 6) {
                            ForEach(TyreCompound.allCases) { compound in
                                let selected = selectedBoxCompound == compound
                                HButton(feedback: .selection) {
                                    selectedBoxCompound = compound
                                } label: {
                                    HStack(spacing: 4) {
                                        TyreCompoundBadge(compound: compound, size: 18)
                                        Text(compound.shortCode)
                                            .font(.system(size: 10, weight: .black, design: .monospaced))
                                            .foregroundStyle(selected ? .white : F1.muted)
                                    }
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 6)
                                    .background(
                                        selected ? compound.color.opacity(0.24) : Color.black.opacity(0.35),
                                        in: RoundedRectangle(cornerRadius: 8)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(selected ? compound.color : .white.opacity(0.08), lineWidth: 1)
                                    )
                                }
                                .buttonStyle(PressStyle())
                            }

                            HButton(feedback: .success) {
                                adapter.onCallPitThisLap(selectedBoxCompound)
                                pitCallFeedback = "BOX L\(snap.currentLap) → \(selectedBoxCompound.shortCode)"
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "arrow.turn.down.right")
                                        .font(.system(size: 10, weight: .black))
                                    Text("BOX THIS LAP")
                                        .font(.system(size: 10, weight: .black, design: .monospaced))
                                        .lineLimit(1)
                                }
                                .foregroundStyle(.black)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background(
                                    adapter.isPittingUser ? F1.muted : F1.yellow,
                                    in: RoundedRectangle(cornerRadius: 9)
                                )
                            }
                            .buttonStyle(PressStyle())
                            .disabled(adapter.isPittingUser || snap.currentLap >= snap.totalLaps)
                        }
                    }
                    .padding(9)
                    .background(F1.yellow.opacity(0.07), in: RoundedRectangle(cornerRadius: 10))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(F1.yellow.opacity(0.28), lineWidth: 1))
                }

                HStack(spacing: 6) {
                    EngineerMetricTile(
                        label: "Pit Window",
                        value: snap.recommendedPitWindow,
                        valueColor: snap.nextPitLap != nil ? F1.yellow : F1.green
                    )
                    EngineerMetricTile(
                        label: "Est. Pit Loss",
                        value: String(format: "%.1f", snap.estimatedPitLossSeconds),
                        unit: "sec",
                        valueColor: .white
                    )
                    if let nextComp = snap.recommendedNextCompound {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("NEXT TYRE")
                                .font(.system(size: 8.5, weight: .black, design: .monospaced))
                                .tracking(0.9)
                                .foregroundStyle(F1.muted)
                            HStack(spacing: 5) {
                                TyreCompoundBadge(compound: nextComp, size: 19)
                                Text(nextComp.name)
                                    .font(.system(size: 11.5, weight: .black))
                                    .foregroundStyle(nextComp.color)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 7)
                        .background(Color.black.opacity(0.32), in: RoundedRectangle(cornerRadius: 9))
                        .overlay(RoundedRectangle(cornerRadius: 9).stroke(.white.opacity(0.06), lineWidth: 1))
                    } else {
                        EngineerMetricTile(
                            label: "Next Tyre",
                            value: "NONE",
                            sublabel: "To finish",
                            valueColor: F1.green
                        )
                    }
                }

                // Planned stints strip
                HStack(spacing: 6) {
                    ForEach(snap.stints) { stint in
                        let isActive = stint.id == adapter.userStintIndex
                        HStack(spacing: 5) {
                            TyreCompoundBadge(compound: stint.compound, size: 16)
                            Text(stint.rangeLabel)
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundStyle(isActive ? .white : .white.opacity(0.65))
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 5)
                        .frame(maxWidth: .infinity)
                        .background(
                            isActive ? stint.compound.color.opacity(0.18) : Color.black.opacity(0.32),
                            in: RoundedRectangle(cornerRadius: 8)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(isActive ? stint.compound.color.opacity(0.6) : .white.opacity(0.06), lineWidth: 1)
                        )
                    }
                }

                // Tappable Alternative Strategies
                if !snap.alternatives.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("ALTERNATIVE STRATEGIES (TAP TO APPLY)")
                            .font(.system(size: 8, weight: .black, design: .monospaced))
                            .tracking(0.9)
                            .foregroundStyle(F1.muted)

                        ForEach(snap.alternatives) { alt in
                            let isFaster = alt.deltaSeconds < 0
                            HButton(feedback: .selection) {
                                adapter.onApplyAlternative(alt)
                                pitCallFeedback = "APPLIED: \(alt.title.uppercased())"
                            } label: {
                                HStack(spacing: 8) {
                                    TyreCompoundBadge(compound: alt.recommendedCompound, size: 18)

                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(alt.title)
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(.white)
                                        Text(alt.detail)
                                            .font(.system(size: 9, weight: .medium))
                                            .foregroundStyle(F1.muted)
                                            .lineLimit(1)
                                    }

                                    Spacer(minLength: 4)

                                    Text(TryOnRaceEngine.formatDelta(alt.deltaSeconds))
                                        .font(.system(size: 10.5, weight: .black, design: .monospaced))
                                        .foregroundStyle(isFaster ? F1.green : F1.yellow)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background((isFaster ? F1.green : F1.yellow).opacity(0.14), in: Capsule())
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .background(Color.black.opacity(0.32), in: RoundedRectangle(cornerRadius: 9))
                                .overlay(RoundedRectangle(cornerRadius: 9).stroke(.white.opacity(0.08), lineWidth: 1))
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                }
            }
        }
    }

    // MARK: - 3. Live Race Timing

    private var liveTimingSection: some View {
        EngineerPanelCard(
            title: "Live Race Timing",
            icon: "stopwatch.fill",
            accent: F1.racingRed
        ) {
            Text("LAP \(snap.currentLap)/\(snap.totalLaps)")
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .foregroundStyle(.white)
        } content: {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    EngineerMetricTile(
                        label: "Current Lap",
                        value: TryOnRaceEngine.formatRaceTime(snap.currentLapTime),
                        valueColor: .white
                    )
                    EngineerMetricTile(
                        label: "Best Lap",
                        value: snap.bestLapTime.map { TryOnRaceEngine.formatRaceTime($0) } ?? "--:--.--",
                        valueColor: snap.bestLapTime != nil ? F1.purple : F1.muted
                    )
                }

                SectorTimingGrid(sectors: snap.sectors)

                HStack(spacing: 6) {
                    EngineerMetricTile(
                        label: "Gap Ahead",
                        value: snap.gapAheadText,
                        valueColor: adapter.userPosition == 1 ? F1.green : F1.yellow
                    )
                    EngineerMetricTile(
                        label: "Gap Behind",
                        value: snap.gapBehindText,
                        valueColor: adapter.userPosition == 1 ? .white : F1.muted
                    )
                }
            }
        }
    }

    // MARK: - 4. Car Telemetry + Pace Mode

    private var carTelemetrySection: some View {
        EngineerPanelCard(
            title: "Car Telemetry",
            icon: "gauge.with.dots.needle.67percent",
            accent: Color(hex: "38BDF8")
        ) {
            Text(adapter.isPittingUser ? "PIT LIMITER" : adapter.paceMode.shortLabel)
                .font(.system(size: 8.5, weight: .black, design: .monospaced))
                .tracking(0.8)
                .foregroundStyle(adapter.isPittingUser ? F1.yellow : adapter.paceMode.color)
        } content: {
            VStack(spacing: 8) {
                // Driver Pace / Push Mode Selector
                HStack(spacing: 5) {
                    ForEach(PaceMode.allCases) { mode in
                        let active = adapter.paceMode == mode
                        HButton(feedback: .selection) {
                            adapter.onSetPaceMode(mode)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: mode.icon)
                                    .font(.system(size: 9, weight: .bold))
                                Text(mode.rawValue.uppercased())
                                    .font(.system(size: 9, weight: .black, design: .monospaced))
                            }
                            .foregroundStyle(active ? .white : F1.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(active ? mode.color.opacity(0.28) : Color.black.opacity(0.32), in: RoundedRectangle(cornerRadius: 8))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(active ? mode.color : .white.opacity(0.06), lineWidth: 1))
                        }
                        .buttonStyle(PressStyle())
                    }
                }

                RevLightsStrip(speedKmh: snap.speedKmh, height: 4.5)

                HStack(spacing: 6) {
                    EngineerMetricTile(label: "Speed", value: "\(snap.speedKmh)", unit: "KM/H")
                    EngineerMetricTile(
                        label: "Gear",
                        value: snap.gearDisplay,
                        valueColor: adapter.isPittingUser ? F1.yellow : F1.racingRed
                    )
                    EngineerMetricTile(
                        label: "RPM",
                        value: "\(snap.rpm)",
                        valueColor: snap.rpm > 11_600 ? F1.purple : .white
                    )
                }

                HStack(spacing: 10) {
                    PedalTelemetryBar(label: "THROTTLE", percent: snap.throttlePercent, color: F1.green)
                    PedalTelemetryBar(label: "BRAKE", percent: snap.brakePercent, color: F1.racingRed)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 7)
                .background(Color.black.opacity(0.32), in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(.white.opacity(0.06), lineWidth: 1))
            }
        }
    }

    // MARK: - 5. Tyre Management

    private var tyreManagementSection: some View {
        EngineerPanelCard(
            title: "Tyre Management",
            icon: "circle.circle.fill",
            accent: snap.tyreCompound.color
        ) {
            HStack(spacing: 6) {
                TyreCompoundBadge(compound: snap.tyreCompound, size: 20)
                Text(snap.tyreCompound.name.uppercased())
                    .font(.system(size: 9.5, weight: .black, design: .monospaced))
                    .foregroundStyle(snap.tyreCompound.color)
            }
        } content: {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    EngineerMetricTile(
                        label: "Health",
                        value: "\(Int(snap.tyreHealthPercent.rounded()))%",
                        sublabel: "Age \(adapter.userTyreAge)L",
                        valueColor: snap.tyreHealthPercent < 38 ? F1.racingRed : (snap.tyreHealthPercent < 62 ? F1.yellow : F1.green)
                    )
                    EngineerMetricTile(
                        label: "Degradation",
                        value: String(format: "+%.2f", snap.degRateSecondsPerLap),
                        unit: "s/L",
                        sublabel: "\(Int(snap.tyreDegradationPercent.rounded()))% worn",
                        valueColor: snap.degRateSecondsPerLap >= 0.25 ? F1.yellow : .white
                    )
                }

                HStack(spacing: 6) {
                    EngineerMetricTile(
                        label: "Tyre Temp",
                        value: "\(Int(snap.tyreTemperatureC.rounded()))°C",
                        sublabel: snap.tyreTempStatusLabel,
                        valueColor: snap.tyreTempStatusColor
                    )
                    EngineerMetricTile(
                        label: "Est. Life",
                        value: String(format: "%.1f", snap.estimatedRemainingTyreLaps),
                        unit: "LAPS",
                        sublabel: "Cliff ~L\(snap.tyreCliffLap)",
                        valueColor: snap.estimatedRemainingTyreLaps < 2.5 ? F1.racingRed : .white
                    )
                }

                TyreDegradationChart(
                    points: snap.tyreHistory,
                    totalLaps: snap.totalLaps,
                    currentCompound: snap.tyreCompound
                )
            }
        }
    }

    // MARK: - 6. Fuel Management

    private var fuelManagementSection: some View {
        let marginColor: Color = snap.fuelMarginLaps < 0.35 ? F1.racingRed : (snap.fuelMarginLaps < 0.8 ? F1.yellow : F1.green)
        let marginSign = snap.fuelMarginLaps >= 0 ? "+" : ""

        return EngineerPanelCard(
            title: "Fuel Management",
            icon: "fuelpump.fill",
            accent: marginColor
        ) {
            Text(String(format: "%@%.1f LAPS", marginSign, snap.fuelMarginLaps))
                .font(.system(size: 9.5, weight: .black, design: .monospaced))
                .foregroundStyle(marginColor)
        } content: {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    EngineerMetricTile(
                        label: "Fuel Left",
                        value: String(format: "%.1f", snap.fuelRemainingKg),
                        unit: "kg",
                        sublabel: "\(Int(snap.fuelPercent.rounded()))% tank"
                    )
                    EngineerMetricTile(
                        label: "Burn Rate",
                        value: String(format: "%.2f", snap.fuelConsumptionPerLapKg),
                        unit: "kg/L"
                    )
                    EngineerMetricTile(
                        label: "Est. Range",
                        value: String(format: "%.1f", snap.estimatedFuelLapsRemaining),
                        unit: "LAPS",
                        valueColor: marginColor
                    )
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(.white.opacity(0.10))
                        Capsule()
                            .fill(marginColor)
                            .frame(width: geo.size.width * CGFloat(flowClamp(snap.fuelPercent / 100.0)))
                    }
                }
                .frame(height: 6)
            }
        }
    }

    // MARK: - Bottom Control Bar

    private var bottomControlBar: some View {
        HStack(spacing: 6) {
            if adapter.isReadyPhase {
                HButton(feedback: .impact(weight: .heavy), action: adapter.onBeginSimulation) {
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill")
                        Text("START SIMULATION")
                            .tracking(0.8)
                    }
                    .font(.system(size: 12, weight: .black))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, isLandscape ? 8 : 10)
                    .background(F1.racingRed, in: Capsule())
                }
                .buttonStyle(PressStyle())
            } else {
                HButton(feedback: .selection, action: adapter.onTogglePause) {
                    HStack(spacing: 4) {
                        Image(systemName: adapter.isPaused ? "play.fill" : "pause.fill")
                        Text(adapter.isPaused ? "Resume" : "Pause")
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(adapter.isActiveRacing ? .white : F1.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, isLandscape ? 7 : 9)
                }
                .buttonStyle(PressStyle())
                .disabled(!adapter.isActiveRacing)

                HButton(feedback: .impact(weight: .medium), action: adapter.onRestart) {
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.counterclockwise")
                        Text("Restart")
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, isLandscape ? 7 : 9)
                }
                .buttonStyle(PressStyle())

                HButton(feedback: .selection, action: adapter.onCycleSpeed) {
                    Text("\(Int(adapter.speedMultiplier))x")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 11)
                        .padding(.vertical, isLandscape ? 7 : 9)
                        .background(.white.opacity(0.10), in: Capsule())
                }
                .buttonStyle(PressStyle())

                HButton(feedback: .impact(weight: .medium), action: adapter.onSkipToFinish) {
                    HStack(spacing: 4) {
                        Image(systemName: "flag.checkered")
                        Text("Finish")
                    }
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, isLandscape ? 7 : 9)
                    .background(F1.racingRed, in: Capsule())
                }
                .buttonStyle(PressStyle())
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, isLandscape ? 4 : 5)
        .hudPanel(cornerRadius: 24)
    }
}
