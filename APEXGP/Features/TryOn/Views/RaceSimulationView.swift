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
    @State private var cameraSlot = CGRect.zero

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
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            let isEngineer = store.simulationViewMode == .engineer
            let portraitMonitorHeight = min(240, max(104, geo.size.height * 0.26))

            ZStack(alignment: .topLeading) {
                RaceChrome.shell.ignoresSafeArea()

                if !store.trackSpline.isUsable {
                    SimErrorOverlay(
                        message: "Couldn't load this circuit geometry.",
                        onRetry: {
                            store.retryTrackGeometry()
                            loadTimedOut = false
                            reloadToken += 1
                        },
                        onExit: { store.exitSimulationToSetup() }
                    )
                } else {
                    if isEngineer {
                        LiveRaceOverlay {
                            RaceEngineerView(
                                adapter: .solo(store),
                                isLandscape: isLandscape,
                                cameraMonitorHeight: portraitMonitorHeight
                            )
                        }
                        .transition(.opacity)
                    }

                    fullScreenViewport(isLandscape: isLandscape)
                        // The surface is display-only. Keep the camera controls above it interactive.
                        .allowsHitTesting(false)
                        .frame(
                            width: isEngineer ? max(1, cameraSlot.width) : nil,
                            height: isEngineer ? max(1, cameraSlot.height) : nil
                        )
                        .overlay {
                            if sceneReady && store.cameraMode.isChaseStyle {
                                RaceCameraGestureSurface(controller: sceneController)
                            }
                        }
                        .overlay {
                            if isEngineer {
                                ZStack {
                                    LiveCameraMonitorBezel(
                                        cameraMode: store.cameraMode,
                                        onSelectCamera: { store.setCameraMode($0) },
                                        onResetCamera: sceneController.resetChaseCamera,
                                        onExpandToRace: { store.setSimulationViewMode(.race) }
                                    )
                                    if case .countdown(let lit) = store.simPhase {
                                        StartLightsOverlay(lit: lit, lightsOut: false, compact: true)
                                    } else if store.simPhase == .lightsOut {
                                        StartLightsOverlay(lit: 0, lightsOut: true, compact: true)
                                    }
                                }
                            }
                        }
                        .modifier(RaceViewportDock(isDocked: isEngineer, slot: cameraSlot))

                    if !isEngineer {
                        vignetteOverlay(isLandscape: isLandscape)
                        LiveRaceOverlay {
                            hudOverlay(isLandscape: isLandscape)
                        }
                        LiveRaceOverlay {
                            phaseOverlay(isLandscape: isLandscape)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                        }
                    }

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
            .coordinateSpace(name: RaceCameraSlot.coordinateSpace)
            .onPreferenceChange(RaceCameraSlotFrameKey.self) { cameraSlot = $0 }
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
            if store.step == .raceSimulation { store.suspendSimulation() }
            reloadToken += 1
            sceneReady = false
            sceneController.teardown()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase != .active { store.suspendSimulation() }
        }
        .task(id: reloadToken) {
            guard !sceneReady, store.trackSpline.isUsable else { return }
            try? await Task.sleep(for: .seconds(8))
            if !Task.isCancelled && !sceneReady {
                loadTimedOut = true
            }
        }
        .sensoryFeedback(.impact(weight: .heavy), trigger: store.simPhase == .lightsOut)
        .sensoryFeedback(.selection, trigger: store.simPhase)
    }

    // MARK: - 3D Viewport

    private func fullScreenViewport(isLandscape: Bool) -> some View {
        let request = reloadToken
        return RealityView { content in
            content.camera = .virtual
            await RaceSceneController.prepareLighting(store.lightingStyle)
            guard !Task.isCancelled, request == reloadToken else { return }
            await CarRig.preload(multiplayer: false)
            guard !Task.isCancelled, request == reloadToken, store.step == .raceSimulation else { return }
            sceneController.setupScene(
                in: content,
                circuit: circuit,
                spline: store.trackSpline,
                initialState: state,
                lightingStyle: store.lightingStyle
            )
            sceneController.update(
                state: store.raceState,
                cameraMode: store.cameraMode,
                introOrbit: isIntroOrbit,
                isLandscape: isLandscape,
                lightingStyle: store.lightingStyle
            )
            Task { @MainActor in
                guard request == reloadToken, store.step == .raceSimulation else { return }
                sceneReady = true
                loadTimedOut = false
            }
        } update: { _ in
            // One observation path for race ticks, camera, lighting and orientation.
            sceneController.update(
                state: store.raceState,
                cameraMode: store.cameraMode,
                introOrbit: isIntroOrbit,
                isLandscape: isLandscape,
                lightingStyle: store.lightingStyle
            )
        }
        .id(request)
    }

    private func vignetteOverlay(isLandscape: Bool) -> some View {
        VStack(spacing: 0) {
            LinearGradient(
                colors: [F1.hudBackground.opacity(isLandscape ? 0.70 : 0.78), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: isLandscape ? 68 : 170)

            Spacer()

            LinearGradient(
                colors: [.clear, F1.hudBackground.opacity(isLandscape ? 0.80 : 0.88)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: isLandscape ? 96 : 240)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    // MARK: - Full-Screen HUD Overlay

    private func hudOverlay(isLandscape: Bool) -> some View {
        RaceSessionHUD(
            isLandscape: isLandscape,
            header: RaceModeHeader(
                mode: store.simulationViewMode,
                timing: RaceTimingReadout(
                    lap: state.currentLap,
                    totalLaps: state.totalLaps,
                    position: state.userPosition,
                    gap: state.liveGapSeconds
                ),
                onMode: { store.setSimulationViewMode($0) },
                onExit: store.exitSimulationToSetup
            ),
            cameraMode: store.cameraMode,
            lightingStyle: store.lightingStyle,
            isPaused: state.isPaused,
            canPause: isActiveRacing,
            isFinished: state.isFinished,
            playbackRate: state.speedMultiplier,
            carSpeed: state.userSpeedKmh,
            tyre: state.userCompound,
            tyreAge: state.userTyreAge,
            notice: raceNotice,
            pitAction: state.pitPromptLap == nil ? nil : { store.triggerPitNow() },
            onCamera: { store.setCameraMode($0) },
            onResetCamera: sceneController.resetChaseCamera,
            onLighting: { store.setLightingStyle($0) },
            onPause: { store.togglePause() },
            onRate: { store.setSpeed($0) },
            onRestart: { store.restartSimulation() },
            onFinish: { store.skipToFinish() }
        ) {
            VStack(spacing: 12) {
                Text(circuit.grandPrixName)
                    .font(.headline)
                Text(TryOnRaceEngine.formatRaceTime(state.elapsedTime))
                    .font(.subheadline.monospacedDigit())
                    .accessibilityLabel("Elapsed race time")
                    .accessibilityValue(TryOnRaceEngine.formatRaceTime(state.elapsedTime))
                midHUDRow(compact: false)
            }
            .foregroundStyle(.white)
        }
    }

    private var raceNotice: String? {
        guard let banner = isActiveRacing ? state.statusBanner : nil else { return nil }
        let prefix = ["BOX", "PIT", "BOT IN PITS", "SAFETY", "CRASH", "FRONT WING", "PENALTY"]
        return prefix.contains { banner.uppercased().hasPrefix($0) } ? banner : nil
    }

    private func midHUDRow(compact: Bool) -> some View {
        let spline = store.trackSpline
        let mapPoints = TrackMiniMapCache.normalizedPoints(for: circuit.id, spline: spline)
        let uPt = TrackMiniMapCache.normalizedPoint(at: Float(state.userTrackProgress), circuitID: circuit.id, spline: spline)
        let bPt = TrackMiniMapCache.normalizedPoint(at: Float(state.botTrackProgress), circuitID: circuit.id, spline: spline)

        return VStack(alignment: .center, spacing: 12) {
            TrackMiniMap(
                points: mapPoints,
                markers: [
                    TrackMiniMapMarker(point: bPt, color: Driver.bot.color, isUser: false),
                    TrackMiniMapMarker(point: uPt, color: F1.racingRed, isUser: true)
                ],
                size: 148
            )


            compactLeaderboard(compact: compact)
        }
    }

    private func compactLeaderboard(compact: Bool) -> some View {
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

        return VStack(spacing: compact ? 3.5 : 5) {
            ForEach(ordered, id: \.driver.id) { entry in
                HStack(spacing: compact ? 5 : 7) {
                    Text("P\(entry.pos)")
                        .font(.system(size: compact ? 10 : 11, weight: .black, design: .monospaced))
                        .foregroundStyle(entry.pos == 1 ? F1.yellow : .white)
                        .frame(width: compact ? 18 : 20, alignment: .leading)

                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(entry.driver.isUser ? F1.racingRed : entry.driver.color)
                        .frame(width: 2.5, height: compact ? 15 : 18)

                    VStack(alignment: .leading, spacing: 0) {
                        Text(entry.driver.isUser ? "YOU" : entry.driver.shortCode)
                            .font(.system(size: compact ? 10 : 11, weight: .black))
                            .foregroundStyle(.white)
                        Text("\(entry.pits)P")
                            .font(.system(size: 8, weight: .semibold, design: .monospaced))
                            .foregroundStyle(F1.muted)
                    }

                    Spacer(minLength: 4)

                    TyreCompoundBadge(compound: entry.compound, size: compact ? 17 : 20)

                    Text(entry.isLeader ? "LDR" : String(format: "+%.1fs", state.liveGapSeconds))
                        .font(.system(size: compact ? 9.5 : 10, weight: .bold, design: .monospaced))
                        .foregroundStyle(entry.isLeader ? F1.green : F1.muted)
                        .frame(width: compact ? 40 : 44, alignment: .trailing)
                }
                .padding(.horizontal, compact ? 6 : 8)
                .padding(.vertical, compact ? 3.5 : 5)
                .background(
                    entry.driver.isUser ? F1.racingRed.opacity(0.16) : Color.black.opacity(0.25),
                    in: RoundedRectangle(cornerRadius: 8)
                )
            }
        }
        .padding(compact ? 5 : 7)
        .frame(width: compact ? 164 : 186)
        .hudPanel(cornerRadius: compact ? 12 : 14)
    }

    @ViewBuilder
    private func phaseOverlay(isLandscape: Bool) -> some View {
        switch store.simPhase {
        case .ready:
            readyGridOverlay(isLandscape: isLandscape)

        case .countdown(let lit):
            StartLightsOverlay(lit: lit, lightsOut: false, compact: isLandscape)

        case .lightsOut:
            StartLightsOverlay(lit: 0, lightsOut: true, compact: isLandscape)

        case .running:
            if state.isUserInPitBox {
                PitStopOverlay(compound: state.userCompound, remaining: state.userPitTimerRemaining, compact: isLandscape)
            }

        case .finished:
            chequeredFlagOverlay(isLandscape: isLandscape)
        }
    }

    @ViewBuilder
    private func readyGridOverlay(isLandscape: Bool) -> some View {
        if isLandscape {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("ON THE STARTING GRID")
                        .font(.system(size: 9, weight: .black))
                        .tracking(1.5)
                        .foregroundStyle(F1.racingRed)
                    Text(circuit.grandPrixName)
                        .font(.system(size: 17, weight: .black))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("\(circuit.totalLaps) Laps · \(circuit.weather)")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(F1.muted)

                    HStack(spacing: 6) {
                        ForEach(store.strategy.stints(totalLaps: circuit.totalLaps)) { stint in
                            HStack(spacing: 4) {
                                TyreCompoundBadge(compound: stint.compound, size: 18)
                                Text(stint.rangeLabel)
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(.white)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 4)
                            .background(Color.black.opacity(0.45), in: Capsule())
                        }
                    }
                }

                HButton(feedback: .impact(weight: .heavy)) {
                    store.beginSimulation()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill")
                        Text("START")
                            .tracking(0.8)
                    }
                    .font(.system(size: 13, weight: .black))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 13)
                    .background(F1.racingRed, in: Capsule())
                    .shadow(color: F1.racingRed.opacity(0.55), radius: 10, y: 3)
                }
                .buttonStyle(PressStyle())
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: 460)
            .hudPanel(cornerRadius: 18, stroke: F1.racingRed.opacity(0.45))
        } else {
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
    }

    private func chequeredFlagOverlay(isLandscape: Bool) -> some View {
        VStack(spacing: isLandscape ? 4 : 6) {
            HStack(spacing: 8) {
                Image(systemName: "flag.checkered")
                    .font(.system(size: isLandscape ? 16 : 18, weight: .black))
                    .foregroundStyle(F1.green)
                Text("CHEQUERED FLAG · P\(state.userPosition)")
                    .font(.system(size: isLandscape ? 14 : 16, weight: .black, design: .monospaced))
                    .foregroundStyle(.white)
            }
            Text("Preparing Race Debrief…")
                .font(.system(size: isLandscape ? 10 : 11, weight: .semibold))
                .foregroundStyle(F1.muted)
        }
        .padding(.horizontal, isLandscape ? 16 : 20)
        .padding(.vertical, isLandscape ? 10 : 14)
        .hudPanel(cornerRadius: isLandscape ? 15 : 18, stroke: F1.green.opacity(0.55))
        .allowsHitTesting(false)
    }
}
