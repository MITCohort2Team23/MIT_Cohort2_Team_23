//
//  RaceSimulationView.swift
//  f1
//
//  Full-screen RealityKit 3D F1 Race Simulation with live motorsport HUD,
//  starting grid countdown, camera perspectives, pit crew animations, and playback controls.
//

import RealityKit
import SwiftUI
import UIKit

struct RaceSimulationView: View {
    @Bindable var store: TryOnStore
    @Environment(\.scenePhase) private var scenePhase

    @State private var sceneController = RaceSceneController()
    @State private var sceneReady = false
    @State private var loadTimedOut = false
    @State private var reloadToken = 0

    private var circuit: CircuitData { store.selectedCircuit }
    private var state: RaceState { store.raceState }

    private var isIntroOrbit: Bool {
        if case .ready = store.simPhase { return true }
        if case .countdown = store.simPhase { return true }
        return false
    }

    private var isActiveRacing: Bool {
        store.simPhase == .running || store.simPhase == .lightsOut
    }

    var body: some View {
        ZStack {
            F1.hudBackground.ignoresSafeArea()

            if !store.trackSpline.isUsable {
                SimErrorOverlay(
                    message: "Couldn't load this circuit geometry.",
                    onRetry: { reloadToken += 1 },
                    onExit: { store.exitSimulationToSetup() }
                )
            } else {
                fullScreenViewport
                vignetteOverlay
                hudOverlay
                phaseOverlay

                if !sceneReady {
                    if loadTimedOut {
                        SimErrorOverlay(
                            message: "Taking longer than expected to build the 3D circuit.",
                            onRetry: {
                                loadTimedOut = false
                                sceneReady = false
                                reloadToken += 1
                            },
                            onExit: { store.exitSimulationToSetup() }
                        )
                    } else {
                        SimLoadingOverlay(circuitName: circuit.grandPrixName)
                    }
                }
            }
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            sceneController.teardown()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active && isActiveRacing && !state.isPaused {
                store.togglePause()
            }
        }
        .task(id: reloadToken) {
            guard !sceneReady else { return }
            try? await Task.sleep(for: .seconds(8))
            if !Task.isCancelled && !sceneReady {
                loadTimedOut = true
            }
        }
        .sensoryFeedback(.impact(weight: .heavy), trigger: store.simPhase == .lightsOut)
        .sensoryFeedback(.selection, trigger: store.simPhase)
    }

    // MARK: - 3D Viewport

    private var fullScreenViewport: some View {
        RealityView { content in
            sceneController.setupScene(
                in: content,
                circuit: circuit,
                spline: store.trackSpline,
                initialState: state
            )
            Task { @MainActor in
                sceneReady = true
                loadTimedOut = false
            }
        } update: { _ in
            sceneController.update(state: store.raceState, cameraMode: store.cameraMode, introOrbit: isIntroOrbit)
        }
        .id(reloadToken)
        .ignoresSafeArea()
        .onChange(of: store.raceState) { _, newState in
            sceneController.update(state: newState, cameraMode: store.cameraMode, introOrbit: isIntroOrbit)
        }
        .onChange(of: store.cameraMode) { _, newMode in
            sceneController.update(state: store.raceState, cameraMode: newMode, introOrbit: isIntroOrbit)
        }
        .onChange(of: store.simPhase) { _, _ in
            sceneController.update(state: store.raceState, cameraMode: store.cameraMode, introOrbit: isIntroOrbit)
        }
    }

    private var vignetteOverlay: some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [F1.hudBackground.opacity(0.78), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 170)

            Spacer()

            LinearGradient(
                colors: [.clear, F1.hudBackground.opacity(0.88)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 240)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    // MARK: - Full-Screen HUD Overlay

    private var hudOverlay: some View {
        VStack(spacing: 10) {
            topHUDRow
            midHUDRow
            Spacer(minLength: 8)
            bottomHUDCluster
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 10)
    }

    private var topHUDRow: some View {
        HStack(alignment: .center, spacing: 8) {
            // Back / Exit button
            HButton(feedback: .impact(weight: .light)) {
                store.exitSimulationToSetup()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 12, weight: .bold))
                    Text("EXIT")
                        .font(.system(size: 10, weight: .black))
                        .tracking(1.0)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 11)
                .padding(.vertical, 10)
                .hudPanel(cornerRadius: 12)
            }
            .buttonStyle(PressStyle())

            // Center race tower
            VStack(spacing: 5) {
                HStack(spacing: 8) {
                    Text("LAP \(state.currentLap)/\(state.totalLaps)")
                        .font(.system(size: 13, weight: .black, design: .monospaced))
                        .foregroundStyle(.white)

                    statusPill

                    Spacer(minLength: 4)

                    Text(TryOnRaceEngine.formatRaceTime(state.elapsedTime))
                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                        .foregroundStyle(F1.muted)
                }

                Text(circuit.grandPrixName.uppercased())
                    .font(.system(size: 9, weight: .black))
                    .tracking(1.2)
                    .foregroundStyle(F1.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .lineLimit(1)

                let progressFrac = state.isFinished
                    ? 1.0
                    : min(1.0, max(0.0, (Double(state.currentLap - 1) + state.userTrackProgress) / Double(max(1, state.totalLaps))))
                let pitMarkers = store.strategy.pitLaps.map { Double($0) / Double(max(1, state.totalLaps)) }
                RaceProgressBar(fraction: progressFrac, pitMarkers: pitMarkers)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .hudPanel(cornerRadius: 14)

            // Position & gap block
            VStack(alignment: .trailing, spacing: 1) {
                Text("P\(state.userPosition)")
                    .font(.system(size: 20, weight: .black, design: .monospaced))
                    .foregroundStyle(state.userPosition == 1 ? F1.green : F1.yellow)
                Text(state.userPosition == 1 ? "LEADER" : String(format: "+%.2fs", state.liveGapSeconds))
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .hudPanel(cornerRadius: 12, stroke: (state.userPosition == 1 ? F1.green : F1.yellow).opacity(0.45))
        }
    }

    private var statusPill: some View {
        let info: (text: String, color: Color, shouldPulse: Bool) = {
            if state.isFinished || store.simPhase == .finished {
                return ("FINISHED", F1.green, false)
            }
            if state.isPaused {
                return ("PAUSED", F1.yellow, false)
            }
            if state.isPittingUser {
                return ("PIT", F1.yellow, true)
            }
            switch store.simPhase {
            case .ready, .countdown:
                return ("GRID", .white.opacity(0.75), false)
            case .lightsOut, .running:
                return ("LIVE", F1.racingRed, true)
            case .finished:
                return ("FINISHED", F1.green, false)
            }
        }()

        return HStack(spacing: 4) {
            Circle()
                .fill(info.color)
                .frame(width: 5, height: 5)
                .modifier(ConditionalPulse(enabled: info.shouldPulse))
            Text(info.text)
                .font(.system(size: 8.5, weight: .black))
                .tracking(0.8)
                .foregroundStyle(info.color)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 2.5)
        .background(info.color.opacity(0.15), in: Capsule())
    }

    private var midHUDRow: some View {
        let spline = store.trackSpline
        let mapPoints = TrackMiniMapCache.normalizedPoints(for: circuit.id, spline: spline)
        let uPt = TrackMiniMapCache.normalizedPoint(at: Float(state.userTrackProgress), circuitID: circuit.id, spline: spline)
        let bPt = TrackMiniMapCache.normalizedPoint(at: Float(state.botTrackProgress), circuitID: circuit.id, spline: spline)

        return HStack(alignment: .top, spacing: 10) {
            TrackMiniMap(
                points: mapPoints,
                markers: [
                    TrackMiniMapMarker(point: bPt, color: Driver.bot.color, isUser: false),
                    TrackMiniMapMarker(point: uPt, color: F1.racingRed, isUser: true)
                ]
            )

            Spacer(minLength: 8)

            compactLeaderboard
        }
    }

    private var compactLeaderboard: some View {
        let userFirst = state.userPosition == 1
        let ordered: [(pos: Int, driver: Driver, compound: TyreCompound, pits: Int, isLeader: Bool)] = userFirst
            ? [
                (1, .user, state.userCompound, state.userPitsCompleted, true),
                (2, .bot, state.botCompound, state.botPitsCompleted, false)
            ]
            : [
                (1, .bot, state.botCompound, state.botPitsCompleted, true),
                (2, .user, state.userCompound, state.userPitsCompleted, false)
            ]

        return VStack(spacing: 5) {
            ForEach(ordered, id: \.driver.id) { entry in
                HStack(spacing: 7) {
                    Text("P\(entry.pos)")
                        .font(.system(size: 11, weight: .black, design: .monospaced))
                        .foregroundStyle(entry.pos == 1 ? F1.yellow : .white)
                        .frame(width: 20, alignment: .leading)

                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(entry.driver.isUser ? F1.racingRed : entry.driver.color)
                        .frame(width: 2.5, height: 18)

                    VStack(alignment: .leading, spacing: 0) {
                        Text(entry.driver.isUser ? "YOU" : entry.driver.shortCode)
                            .font(.system(size: 11, weight: .black))
                            .foregroundStyle(.white)
                        Text("\(entry.pits)P")
                            .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(F1.muted)
                    }

                    Spacer(minLength: 4)

                    TyreCompoundBadge(compound: entry.compound, size: 20)

                    Text(entry.isLeader ? "LDR" : String(format: "+%.1fs", state.liveGapSeconds))
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(entry.isLeader ? F1.green : F1.muted)
                        .frame(width: 44, alignment: .trailing)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(
                    entry.driver.isUser ? F1.racingRed.opacity(0.16) : Color.black.opacity(0.25),
                    in: RoundedRectangle(cornerRadius: 8)
                )
            }
        }
        .padding(7)
        .frame(width: 186)
        .hudPanel(cornerRadius: 14)
    }

    // MARK: - Bottom Telemetry & Control Bar

    private var bottomHUDCluster: some View {
        VStack(spacing: 8) {
            if let banner = state.statusBanner {
                statusTicker(banner)
            }

            telemetryCluster
            controlBar
        }
    }

    private func statusTicker(_ banner: String) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(state.isPittingUser || state.pitPromptLap != nil ? F1.yellow : F1.racingRed)
                .frame(width: 7, height: 7)
                .pulse()

            Text(banner)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)

            Spacer(minLength: 4)

            if state.pitPromptLap != nil {
                HButton(feedback: .success) {
                    store.triggerPitNow()
                } label: {
                    Text("BOX NOW")
                        .font(.system(size: 10, weight: .black))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(F1.yellow, in: Capsule())
                }
                .buttonStyle(PressStyle())
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .hudPanel(
            cornerRadius: 12,
            stroke: state.pitPromptLap != nil ? F1.yellow.opacity(0.65) : F1.racingRed.opacity(0.35)
        )
    }

    private var telemetryCluster: some View {
        VStack(spacing: 8) {
            RevLightsStrip(speedKmh: state.isPaused ? 0 : state.userSpeedKmh)

            HStack(spacing: 10) {
                SpeedGauge(
                    speedKmh: state.isPaused ? 0 : state.userSpeedKmh,
                    inPitLane: state.isPittingUser
                )

                // Tyre panel
                VStack(alignment: .leading, spacing: 6) {
                    Text("TYRE")
                        .font(.system(size: 8.5, weight: .black))
                        .tracking(1.1)
                        .foregroundStyle(F1.muted)

                    HStack(spacing: 8) {
                        TyreCompoundBadge(compound: state.userCompound, size: 28)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(state.userCompound.name)
                                .font(.system(size: 13, weight: .bold))
                                .foregroundStyle(.white)
                            Text("Stint \(state.userStintIndex + 1) · \(state.userTyreAge)L")
                                .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(F1.muted)
                        }
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(.white.opacity(0.12))
                            Capsule()
                                .fill(state.userTyreHealth > 0.45 ? state.userCompound.color : F1.racingRed)
                                .frame(width: geo.size.width * state.userTyreHealth)
                        }
                    }
                    .frame(height: 5)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Rectangle()
                    .fill(.white.opacity(0.10))
                    .frame(width: 1, height: 54)

                // Pit info panel
                VStack(alignment: .leading, spacing: 5) {
                    Text("PIT STOPS")
                        .font(.system(size: 8.5, weight: .black))
                        .tracking(1.1)
                        .foregroundStyle(F1.muted)

                    Text("\(state.userPitsCompleted)/\(store.strategy.pitStopCount) Done")
                        .font(.system(size: 14, weight: .black, design: .monospaced))
                        .foregroundStyle(.white)

                    if let nextPit = state.nextPitLap {
                        Text("Next: Lap \(nextPit)")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(F1.yellow)
                    } else {
                        Text("Final stint")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(F1.green)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .hudPanel(cornerRadius: 16)
    }

    private var controlBar: some View {
        HStack(spacing: 6) {
            // Pause / Resume
            HButton(feedback: .selection) {
                store.togglePause()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: state.isPaused ? "play.fill" : "pause.fill")
                    Text(state.isPaused ? "Resume" : "Pause")
                }
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(isActiveRacing ? .white : F1.muted)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
            }
            .buttonStyle(PressStyle())
            .disabled(!isActiveRacing)

            // Restart
            HButton(feedback: .impact(weight: .medium)) {
                store.restartSimulation()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.counterclockwise")
                    Text("Restart")
                }
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
            }
            .buttonStyle(PressStyle())

            // Camera cycle
            HButton(feedback: .selection) {
                let all = RaceCameraMode.allCases
                if let idx = all.firstIndex(of: store.cameraMode) {
                    let next = all[(idx + 1) % all.count]
                    store.setCameraMode(next)
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: store.cameraMode.icon)
                    Text(store.cameraMode.rawValue)
                        .lineLimit(1)
                }
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
            }
            .buttonStyle(PressStyle())

            // Speed multiplier
            HButton(feedback: .selection) {
                store.cycleSpeed()
            } label: {
                Text("\(Int(state.speedMultiplier))x")
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 9)
                    .background(.white.opacity(0.10), in: Capsule())
            }
            .buttonStyle(PressStyle())

            // Finish Race
            HButton(feedback: .impact(weight: .medium)) {
                store.skipToFinish()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "flag.checkered")
                    Text("Finish")
                }
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(F1.racingRed, in: Capsule())
            }
            .buttonStyle(PressStyle())
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .hudPanel(cornerRadius: 24)
    }

    // MARK: - Phase Overlays

    @ViewBuilder
    private var phaseOverlay: some View {
        switch store.simPhase {
        case .ready:
            readyGridOverlay

        case .countdown(let lit):
            StartLightsOverlay(lit: lit, lightsOut: false)

        case .lightsOut:
            StartLightsOverlay(lit: 0, lightsOut: true)

        case .running:
            if state.isUserInPitBox {
                PitStopOverlay(compound: state.userCompound, remaining: state.userPitTimerRemaining)
            }

        case .finished:
            chequeredFlagOverlay
        }
    }

    private var readyGridOverlay: some View {
        VStack(spacing: 14) {
            VStack(spacing: 4) {
                Text("ON THE STARTING GRID")
                    .font(.system(size: 10, weight: .black))
                    .tracking(1.6)
                    .foregroundStyle(F1.racingRed)
                Text(circuit.grandPrixName)
                    .font(.system(size: 20, weight: .black))
                    .foregroundStyle(.white)
                Text("\(circuit.totalLaps) Laps · \(circuit.weather)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(F1.muted)
            }

            HStack(spacing: 8) {
                ForEach(store.strategy.stints(totalLaps: circuit.totalLaps)) { stint in
                    HStack(spacing: 5) {
                        TyreCompoundBadge(compound: stint.compound, size: 22)
                        Text(stint.rangeLabel)
                            .font(.system(size: 10, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 5)
                    .background(Color.black.opacity(0.45), in: Capsule())
                }
            }

            HButton(feedback: .impact(weight: .heavy)) {
                store.beginSimulation()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "play.fill")
                    Text("START SIMULATION")
                        .tracking(0.8)
                }
                .font(.system(size: 14, weight: .black))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(F1.racingRed, in: Capsule())
                .shadow(color: F1.racingRed.opacity(0.55), radius: 12, y: 4)
            }
            .buttonStyle(PressStyle())
        }
        .padding(18)
        .frame(maxWidth: 320)
        .hudPanel(cornerRadius: 22, stroke: F1.racingRed.opacity(0.45))
    }

    private var chequeredFlagOverlay: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "flag.checkered")
                    .font(.system(size: 18, weight: .black))
                    .foregroundStyle(F1.green)
                Text("CHEQUERED FLAG · P\(state.userPosition)")
                    .font(.system(size: 16, weight: .black, design: .monospaced))
                    .foregroundStyle(.white)
            }
            Text("Preparing Race Debrief…")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(F1.muted)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .hudPanel(cornerRadius: 18, stroke: F1.green.opacity(0.55))
        .allowsHitTesting(false)
    }
}

private struct ConditionalPulse: ViewModifier {
    let enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            content.pulse()
        } else {
            content
        }
    }
}
