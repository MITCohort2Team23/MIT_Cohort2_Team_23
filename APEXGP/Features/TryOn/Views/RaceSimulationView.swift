<<<<<<< HEAD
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
=======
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
        GeometryReader { geo in
            let isLandscape = geo.size.width > geo.size.height
            let isEngineer = store.simulationViewMode == .engineer
            let monitorH: CGFloat = isLandscape ? min(156, max(116, geo.size.height * 0.42)) : 152
            let monitorW: CGFloat = isLandscape
                ? max(180, (geo.size.width - 30) * 0.5)
                : max(200, geo.size.width - 28)
            let monitorTop: CGFloat = isLandscape ? 46 : 92
            let monitorLeading: CGFloat = isLandscape ? 10 : 14

            ZStack(alignment: .topLeading) {
                F1.hudBackground.ignoresSafeArea()

                if !store.trackSpline.isUsable {
                    SimErrorOverlay(
                        message: "Couldn't load this circuit geometry.",
                        onRetry: { reloadToken += 1 },
                        onExit: { store.exitSimulationToSetup() }
                    )
                } else {
                    if isEngineer {
                        RaceEngineerView(
                            adapter: .solo(store),
                            isLandscape: isLandscape,
                            cameraMonitorHeight: monitorH
                        )
                        .transition(.opacity)
                    }

                    // Single structurally-stable RealityView: full-screen in Race mode, docked live camera monitor in Engineer mode
                    fullScreenViewport(isLandscape: isLandscape)
                        .frame(
                            width: isEngineer ? monitorW : nil,
                            height: isEngineer ? monitorH : nil
                        )
                        .frame(
                            maxWidth: isEngineer ? nil : .infinity,
                            maxHeight: isEngineer ? nil : .infinity
                        )
                        .clipShape(RoundedRectangle(cornerRadius: isEngineer ? 14 : 0))
                        .overlay {
                            if isEngineer {
                                LiveCameraMonitorBezel(
                                    cameraMode: store.cameraMode,
                                    lightingStyle: store.lightingStyle,
                                    onSelectCamera: { store.setCameraMode($0) },
                                    onCycleLighting: { store.cycleLightingStyle() },
                                    onExpandToRace: { store.setSimulationViewMode(.race) }
                                )
                            }
                        }
                        .padding(.top, isEngineer ? monitorTop : 0)
                        .padding(.leading, isEngineer ? monitorLeading : 0)
                        .ignoresSafeArea(isEngineer ? [] : .all)

                    if !isEngineer {
                        vignetteOverlay(isLandscape: isLandscape)
                        hudOverlay(isLandscape: isLandscape)
                        phaseOverlay(isLandscape: isLandscape)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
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
            .animation(.spring(response: 0.38, dampingFraction: 0.88), value: isLandscape)
            .animation(.spring(response: 0.32, dampingFraction: 0.90), value: store.simulationViewMode)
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

    private func fullScreenViewport(isLandscape: Bool) -> some View {
        RealityView { content in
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
                sceneReady = true
                loadTimedOut = false
            }
        } update: { _ in
            sceneController.update(
                state: store.raceState,
                cameraMode: store.cameraMode,
                introOrbit: isIntroOrbit,
                isLandscape: isLandscape,
                lightingStyle: store.lightingStyle
            )
        }
        .id(reloadToken)
        .onChange(of: store.raceState) { _, newState in
            sceneController.update(
                state: newState,
                cameraMode: store.cameraMode,
                introOrbit: isIntroOrbit,
                isLandscape: isLandscape,
                lightingStyle: store.lightingStyle
            )
        }
        .onChange(of: store.cameraMode) { _, newMode in
            sceneController.update(
                state: store.raceState,
                cameraMode: newMode,
                introOrbit: isIntroOrbit,
                isLandscape: isLandscape,
                lightingStyle: store.lightingStyle
            )
        }
        .onChange(of: store.simPhase) { _, _ in
            sceneController.update(
                state: store.raceState,
                cameraMode: store.cameraMode,
                introOrbit: isIntroOrbit,
                isLandscape: isLandscape,
                lightingStyle: store.lightingStyle
            )
        }
        .onChange(of: isLandscape) { _, landscape in
            sceneController.update(
                state: store.raceState,
                cameraMode: store.cameraMode,
                introOrbit: isIntroOrbit,
                isLandscape: landscape,
                lightingStyle: store.lightingStyle
            )
        }
        .onChange(of: store.lightingStyle) { _, style in
            sceneController.update(
                state: store.raceState,
                cameraMode: store.cameraMode,
                introOrbit: isIntroOrbit,
                isLandscape: isLandscape,
                lightingStyle: style
            )
        }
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

    @ViewBuilder
    private func hudOverlay(isLandscape: Bool) -> some View {
        if isLandscape {
            landscapeHUDOverlay
        } else {
            portraitHUDOverlay
        }
    }

    private var portraitHUDOverlay: some View {
        VStack(spacing: 8) {
            topHUDRow
            HStack(spacing: 8) {
                SimulationModeSwitcher(
                    selected: store.simulationViewMode,
                    compact: true,
                    onSelect: { store.setSimulationViewMode($0) }
                )
                LightingTogglePill(
                    style: store.lightingStyle,
                    compact: true,
                    onTap: { store.cycleLightingStyle() }
                )
            }
            midHUDRow(compact: false)
            Spacer(minLength: 8)
            bottomHUDCluster
        }
        .padding(.horizontal, 14)
        .padding(.top, 6)
        .padding(.bottom, 10)
    }

    private var landscapeHUDOverlay: some View {
        VStack(spacing: 6) {
            landscapeTopHUDRow
            midHUDRow(compact: true)
            Spacer(minLength: 4)
            landscapeBottomHUDCluster
        }
        .padding(.horizontal, 10)
        .padding(.top, 4)
        .padding(.bottom, 4)
    }

    private var landscapeTopHUDRow: some View {
        HStack(alignment: .center, spacing: 6) {
            exitButton(compact: true)

            SimulationModeSwitcher(
                selected: store.simulationViewMode,
                compact: true,
                onSelect: { store.setSimulationViewMode($0) }
            )

            LightingTogglePill(
                style: store.lightingStyle,
                compact: true,
                onTap: { store.cycleLightingStyle() }
            )

            Spacer(minLength: 4)

            VStack(spacing: 4) {
                HStack(spacing: 8) {
                    Text("LAP \(state.currentLap)/\(state.totalLaps)")
                        .font(.system(size: 12, weight: .black, design: .monospaced))
                        .foregroundStyle(.white)

                    statusPill

                    Text(circuit.grandPrixName.uppercased())
                        .font(.system(size: 9, weight: .black))
                        .tracking(1.0)
                        .foregroundStyle(F1.muted)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    Text(TryOnRaceEngine.formatRaceTime(state.elapsedTime))
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(F1.muted)
                }

                let progressFrac = state.isFinished
                    ? 1.0
                    : min(1.0, max(0.0, (Double(state.currentLap - 1) + state.userTrackProgress) / Double(max(1, state.totalLaps))))
                let pitMarkers = store.strategy.pitLaps.map { Double($0) / Double(max(1, state.totalLaps)) }
                RaceProgressBar(fraction: progressFrac, pitMarkers: pitMarkers)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: 420)
            .hudPanel(cornerRadius: 12)

            Spacer(minLength: 4)

            HStack(spacing: 6) {
                Text("P\(state.userPosition)")
                    .font(.system(size: 17, weight: .black, design: .monospaced))
                    .foregroundStyle(state.userPosition == 1 ? F1.green : F1.yellow)
                Text(state.userPosition == 1 ? "LEADER" : String(format: "+%.2fs", state.liveGapSeconds))
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .hudPanel(cornerRadius: 12, stroke: (state.userPosition == 1 ? F1.green : F1.yellow).opacity(0.45))
        }
    }

    private func exitButton(compact: Bool) -> some View {
        HButton(feedback: .impact(weight: .light)) {
            store.exitSimulationToSetup()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "chevron.left")
                    .font(.system(size: compact ? 11 : 12, weight: .bold))
                Text("EXIT")
                    .font(.system(size: compact ? 9.5 : 10, weight: .black))
                    .tracking(1.0)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, compact ? 10 : 11)
            .padding(.vertical, compact ? 8 : 10)
            .hudPanel(cornerRadius: 12)
        }
        .buttonStyle(PressStyle())
    }

    private var topHUDRow: some View {
        HStack(alignment: .center, spacing: 8) {
            // Back / Exit button
            exitButton(compact: false)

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

    private func midHUDRow(compact: Bool) -> some View {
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
                ],
                size: compact ? 72 : 94
            )

            Spacer(minLength: 8)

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

    // MARK: - Bottom Telemetry & Control Bar

    private var bottomHUDCluster: some View {
        VStack(spacing: 8) {
            if let banner = state.statusBanner {
                statusTicker(banner, compact: false)
            }

            telemetryCluster
            controlBar(compact: false)
        }
    }

    private var landscapeBottomHUDCluster: some View {
        VStack(spacing: 6) {
            if let banner = state.statusBanner {
                statusTicker(banner, compact: true)
                    .frame(maxWidth: 380)
            }

            HStack(alignment: .bottom, spacing: 10) {
                landscapeTelemetryStrip
                Spacer(minLength: 6)
                controlBar(compact: true)
            }
        }
    }

    private var landscapeTelemetryStrip: some View {
        HStack(spacing: 10) {
            SpeedGauge(
                speedKmh: state.isPaused ? 0 : state.userSpeedKmh,
                inPitLane: state.isPittingUser,
                size: 62
            )

            VStack(alignment: .leading, spacing: 5) {
                RevLightsStrip(speedKmh: state.isPaused ? 0 : state.userSpeedKmh, height: 3.5)

                HStack(spacing: 10) {
                    // Compact tyre info
                    HStack(spacing: 6) {
                        TyreCompoundBadge(compound: state.userCompound, size: 22)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 4) {
                                Text(state.userCompound.name)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(.white)
                                Text("S\(state.userStintIndex + 1)·\(state.userTyreAge)L")
                                    .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(F1.muted)
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(.white.opacity(0.12))
                                    Capsule()
                                        .fill(state.userTyreHealth > 0.45 ? state.userCompound.color : F1.racingRed)
                                        .frame(width: geo.size.width * state.userTyreHealth)
                                }
                            }
                            .frame(width: 78, height: 4)
                        }
                    }

                    Rectangle()
                        .fill(.white.opacity(0.10))
                        .frame(width: 1, height: 28)

                    // Compact pit info
                    VStack(alignment: .leading, spacing: 1) {
                        Text("PITS \(state.userPitsCompleted)/\(store.strategy.pitStopCount)")
                            .font(.system(size: 10.5, weight: .black, design: .monospaced))
                            .foregroundStyle(.white)
                        if let nextPit = state.nextPitLap {
                            Text("Next L\(nextPit)")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(F1.yellow)
                        } else {
                            Text("Final stint")
                                .font(.system(size: 9, weight: .semibold))
                                .foregroundStyle(F1.green)
                        }
                    }
                }
            }
            .frame(maxWidth: 230)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .hudPanel(cornerRadius: 14)
    }

    private func statusTicker(_ banner: String, compact: Bool) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(state.isPittingUser || state.pitPromptLap != nil ? F1.yellow : F1.racingRed)
                .frame(width: 7, height: 7)
                .pulse()

            Text(banner)
                .font(.system(size: compact ? 10.5 : 11, weight: .bold))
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
                        .padding(.vertical, compact ? 4 : 5)
                        .background(F1.yellow, in: Capsule())
                }
                .buttonStyle(PressStyle())
            }
        }
        .padding(.horizontal, compact ? 10 : 12)
        .padding(.vertical, compact ? 6 : 8)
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

    private func controlBar(compact: Bool) -> some View {
        HStack(spacing: compact ? 4 : 6) {
            // Pause / Resume
            HButton(feedback: .selection) {
                store.togglePause()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: state.isPaused ? "play.fill" : "pause.fill")
                    Text(state.isPaused ? "Resume" : "Pause")
                        .lineLimit(1)
                }
                .font(.system(size: compact ? 10 : 11, weight: .bold))
                .foregroundStyle(isActiveRacing ? .white : F1.muted)
                .frame(maxWidth: compact ? nil : .infinity)
                .padding(.horizontal, compact ? 8 : 0)
                .padding(.vertical, compact ? 8 : 9)
            }
            .buttonStyle(PressStyle())
            .disabled(!isActiveRacing)

            // Restart
            HButton(feedback: .impact(weight: .medium)) {
                store.restartSimulation()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.counterclockwise")
                    if !compact {
                        Text("Restart")
                    }
                }
                .font(.system(size: compact ? 11 : 11, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: compact ? nil : .infinity)
                .padding(.horizontal, compact ? 8 : 0)
                .padding(.vertical, compact ? 8 : 9)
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
                .font(.system(size: compact ? 10 : 11, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: compact ? nil : .infinity)
                .padding(.horizontal, compact ? 8 : 0)
                .padding(.vertical, compact ? 8 : 9)
            }
            .buttonStyle(PressStyle())

            // Speed multiplier
            HButton(feedback: .selection) {
                store.cycleSpeed()
            } label: {
                Text("\(Int(state.speedMultiplier))x")
                    .font(.system(size: compact ? 10 : 11, weight: .black, design: .monospaced))
                    .foregroundStyle(.white)
                    .padding(.horizontal, compact ? 8 : 10)
                    .padding(.vertical, compact ? 7 : 9)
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
                        .lineLimit(1)
                }
                .font(.system(size: compact ? 10 : 11, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, compact ? 10 : 12)
                .padding(.vertical, compact ? 7 : 9)
                .background(F1.racingRed, in: Capsule())
            }
            .buttonStyle(PressStyle())
        }
        .padding(.horizontal, compact ? 6 : 8)
        .padding(.vertical, compact ? 4 : 5)
        .hudPanel(cornerRadius: 24)
    }

    // MARK: - Phase Overlays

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
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
