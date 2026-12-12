<<<<<<< HEAD
//
//  GridRivalsRaceView.swift
//  f1
//
//  Full-screen RealityKit 3D Multiplayer Race View for Grid Rivals.
//

import RealityKit
import SwiftUI
import UIKit

struct GridRivalsRaceView: View {
    @Bindable var store: GridRivalsStore
    @Environment(\.scenePhase) private var scenePhase

    @State private var sceneController = RaceSceneController()
    @State private var sceneReady = false
    @State private var loadTimedOut = false
    @State private var reloadToken = 0
    @State private var cameraSlot = CGRect.zero

    private var circuit: CircuitData { store.selectedCircuit }
    private var state: GridRivalsRaceState { store.raceState }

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
                        onExit: {
                            store.stopSimulationLoop()
                            store.step = .strategySetup
                        }
                    )
                } else {
                    if isEngineer {
                        LiveRaceOverlay {
                            RaceEngineerView(
                                adapter: .multiplayer(store),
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
                                LiveCameraMonitorBezel(
                                    cameraMode: store.cameraMode,
                                    onSelectCamera: { store.setCameraMode($0) },
                                    onResetCamera: sceneController.resetChaseCamera,
                                    onExpandToRace: { store.setSimulationViewMode(.race) }
                                )
                            }
                        }
                        .modifier(RaceViewportDock(isDocked: isEngineer, slot: cameraSlot))

                    if !isEngineer {
                        vignetteOverlay(isLandscape: isLandscape)
                        LiveRaceOverlay {
                            hudOverlay(isLandscape: isLandscape)
                        }
                        LiveRaceOverlay {

                            if state.isFinished {
                                chequeredFlagOverlay(isLandscape: isLandscape)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                            }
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
                                onExit: {
                                    store.stopSimulationLoop()
                                    store.step = .strategySetup
                                }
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
            if store.step == .raceSimulation, sceneReady, !state.isPaused, !state.isFinished {
                store.togglePause()
            }
            reloadToken += 1
            sceneReady = false
            sceneController.teardown()
        }
        .onChange(of: sceneReady && scenePhase == .active) { _, canRun in
            guard store.step == .raceSimulation, sceneReady else { return }
            if canRun {
                store.sceneDidLoad()
            } else if !state.isPaused && !state.isFinished {
                store.togglePause()
            }
        }
        .task(id: reloadToken) {
            guard !sceneReady, store.trackSpline.isUsable else { return }
            try? await Task.sleep(for: .seconds(8))
            if !Task.isCancelled && !sceneReady {
                loadTimedOut = true
            }
        }
    }

    // MARK: - 3D Viewport

    private func fullScreenViewport(isLandscape: Bool) -> some View {
        let request = reloadToken
        return RealityView { content in
            content.camera = .virtual
            await RaceSceneController.prepareLighting(store.lightingStyle)
            guard !Task.isCancelled, request == reloadToken else { return }
            await CarRig.preload(multiplayer: true)
            guard !Task.isCancelled, request == reloadToken, store.step == .raceSimulation else { return }
            sceneController.setupMultiplayerScene(
                in: content,
                circuit: circuit,
                spline: store.trackSpline,
                drivers: store.drivers,
                initialState: state,
                lightingStyle: store.lightingStyle
            )
            sceneController.updateMultiplayer(
                state: store.raceState,
                cameraMode: store.cameraMode,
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
            sceneController.updateMultiplayer(
                state: store.raceState,
                cameraMode: store.cameraMode,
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

    // MARK: - HUD Overlay

    private func hudOverlay(isLandscape: Bool) -> some View {
        RaceSessionHUD(
            isLandscape: isLandscape,
            header: RaceModeHeader(
                mode: store.simulationViewMode,
                timing: RaceTimingReadout(
                    lap: state.currentLap,
                    totalLaps: state.totalLaps,
                    position: state.userPosition,
                    gap: state.userCar?.gapToLeader ?? 0
                ),
                onMode: { store.setSimulationViewMode($0) },
                onExit: {
                    store.stopSimulationLoop()
                    store.step = .strategySetup
                }
            ),
            cameraMode: store.cameraMode,
            lightingStyle: store.lightingStyle,
            isPaused: state.isPaused,
            canPause: !state.isFinished,
            isFinished: state.isFinished,
            playbackRate: state.speedMultiplier,
            carSpeed: state.userCar?.speedKmh ?? 0,
            tyre: state.userCar?.compound ?? .medium,
            tyreAge: store.userStrategy.compound(
                forLap: state.userCar?.currentLap ?? state.currentLap,
                totalLaps: state.totalLaps
            ).tyreAge,
            notice: raceNotice,
            pitAction: nil,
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
        guard let banner = state.statusBanner else { return nil }
        let prefix = ["BOX", "PIT", "BOT IN PITS", "SAFETY", "CRASH", "FRONT WING", "PENALTY"]
        return prefix.contains { banner.uppercased().hasPrefix($0) } ? banner : nil
    }

    private func midHUDRow(compact: Bool) -> some View {
        let spline = store.trackSpline
        let mapPoints = TrackMiniMapCache.normalizedPoints(for: circuit.id, spline: spline)
        let markers: [TrackMiniMapMarker] = state.cars.map { car in
            let pt = TrackMiniMapCache.normalizedPoint(at: Float(car.trackProgress), circuitID: circuit.id, spline: spline)
            return TrackMiniMapMarker(
                point: pt,
                color: car.driver.isUser ? F1.racingRed : car.driver.color,
                isUser: car.driver.isUser
            )
        }

        return VStack(alignment: .center, spacing: 12) {
            TrackMiniMap(points: mapPoints, markers: markers, size: 148)
            leaderboardCard(compact: compact)
        }
    }

    private func leaderboardCard(compact: Bool) -> some View {
        VStack(spacing: compact ? 2.5 : 4) {
            ForEach(state.cars) { car in
                let isLeader = car.position == 1
                HStack(spacing: compact ? 5 : 6) {
                    Text("P\(car.position)")
                        .font(.system(size: compact ? 9.5 : 10.5, weight: .black, design: .monospaced))
                        .foregroundStyle(isLeader ? F1.yellow : .white)
                        .frame(width: compact ? 17 : 19, alignment: .leading)

                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(car.driver.isUser ? F1.racingRed : car.driver.color)
                        .frame(width: 2.5, height: compact ? 13 : 16)

                    Text(car.driver.isUser ? "YOU" : car.driver.shortCode)
                        .font(.system(size: compact ? 9.5 : 10.5, weight: .black))
                        .foregroundStyle(.white)

                    Text("\(car.pitsCompleted)P")
                        .font(.system(size: 8, weight: .semibold, design: .monospaced))
                        .foregroundStyle(F1.muted)

                    Spacer(minLength: 4)

                    TyreCompoundBadge(compound: car.compound, size: compact ? 15 : 18)

                    Text(isLeader ? "LDR" : String(format: "+%.1fs", car.gapToLeader))
                        .font(.system(size: compact ? 9 : 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(isLeader ? F1.green : F1.muted)
                        .frame(width: compact ? 38 : 42, alignment: .trailing)
                }
                .padding(.horizontal, compact ? 6 : 7)
                .padding(.vertical, compact ? 2.5 : 4)
                .background(
                    car.driver.isUser ? F1.racingRed.opacity(0.16) : Color.black.opacity(0.25),
                    in: RoundedRectangle(cornerRadius: 7)
                )
            }
        }
        .padding(compact ? 5 : 7)
        .frame(width: compact ? 172 : 192)
        .hudPanel(cornerRadius: compact ? 12 : 14)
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
            Text("Preparing Classification…")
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
//  GridRivalsRaceView.swift
//  f1
//
//  Full-screen RealityKit 3D Multiplayer Race View for Grid Rivals.
//

import RealityKit
import SwiftUI
import UIKit

struct GridRivalsRaceView: View {
    @Bindable var store: GridRivalsStore
    @Environment(\.scenePhase) private var scenePhase

    @State private var sceneController = RaceSceneController()
    @State private var sceneReady = false
    @State private var loadTimedOut = false
    @State private var reloadToken = 0

    private var circuit: CircuitData { store.selectedCircuit }
    private var state: GridRivalsRaceState { store.raceState }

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
                        onExit: {
                            store.stopSimulationLoop()
                            store.step = .strategySetup
                        }
                    )
                } else {
                    if isEngineer {
                        RaceEngineerView(
                            adapter: .multiplayer(store),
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

                        if state.isFinished {
                            chequeredFlagOverlay(isLandscape: isLandscape)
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
                                onExit: {
                                    store.stopSimulationLoop()
                                    store.step = .strategySetup
                                }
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
            if newPhase != .active && !state.isPaused && !state.isFinished {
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
    }

    // MARK: - 3D Viewport

    private func fullScreenViewport(isLandscape: Bool) -> some View {
        RealityView { content in
            sceneController.setupMultiplayerScene(
                in: content,
                circuit: circuit,
                spline: store.trackSpline,
                drivers: store.drivers,
                initialState: state,
                lightingStyle: store.lightingStyle
            )
            sceneController.updateMultiplayer(
                state: store.raceState,
                cameraMode: store.cameraMode,
                isLandscape: isLandscape,
                lightingStyle: store.lightingStyle
            )
            Task { @MainActor in
                sceneReady = true
                loadTimedOut = false
            }
        } update: { _ in
            sceneController.updateMultiplayer(
                state: store.raceState,
                cameraMode: store.cameraMode,
                isLandscape: isLandscape,
                lightingStyle: store.lightingStyle
            )
        }
        .id(reloadToken)
        .onChange(of: store.raceState) { _, newState in
            sceneController.updateMultiplayer(
                state: newState,
                cameraMode: store.cameraMode,
                isLandscape: isLandscape,
                lightingStyle: store.lightingStyle
            )
        }
        .onChange(of: store.cameraMode) { _, newMode in
            sceneController.updateMultiplayer(
                state: store.raceState,
                cameraMode: newMode,
                isLandscape: isLandscape,
                lightingStyle: store.lightingStyle
            )
        }
        .onChange(of: isLandscape) { _, landscape in
            sceneController.updateMultiplayer(
                state: store.raceState,
                cameraMode: store.cameraMode,
                isLandscape: landscape,
                lightingStyle: store.lightingStyle
            )
        }
        .onChange(of: store.lightingStyle) { _, style in
            sceneController.updateMultiplayer(
                state: store.raceState,
                cameraMode: store.cameraMode,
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

    // MARK: - HUD Overlay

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

                    Text("\(circuit.grandPrixName.uppercased()) · RIVALS")
                        .font(.system(size: 9, weight: .black))
                        .tracking(1.0)
                        .foregroundStyle(F1.muted)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    Text(TryOnRaceEngine.formatRaceTime(state.elapsedTime))
                        .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(F1.muted)
                }

                let userProgress = state.userCar?.trackProgress ?? 0
                let progressFrac = state.isFinished
                    ? 1.0
                    : min(1.0, max(0.0, (Double(state.currentLap - 1) + userProgress) / Double(max(1, state.totalLaps))))
                let pitMarkers = store.userStrategy.pitLaps.map { Double($0) / Double(max(1, state.totalLaps)) }
                RaceProgressBar(fraction: progressFrac, pitMarkers: pitMarkers)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: 420)
            .hudPanel(cornerRadius: 12)

            Spacer(minLength: 4)

            HStack(spacing: 6) {
                Text("P\(state.userPosition)/\(store.drivers.count)")
                    .font(.system(size: 15, weight: .black, design: .monospaced))
                    .foregroundStyle(state.userPosition == 1 ? F1.green : F1.mclaren)
                let gap = state.userCar?.gapToLeader ?? 0
                Text(state.userPosition == 1 ? "LEADER" : String(format: "+%.2fs", gap))
                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .hudPanel(cornerRadius: 12, stroke: (state.userPosition == 1 ? F1.green : F1.mclaren).opacity(0.45))
        }
    }

    private func exitButton(compact: Bool) -> some View {
        HButton(feedback: .impact(weight: .light)) {
            store.stopSimulationLoop()
            store.step = .strategySetup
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
            exitButton(compact: false)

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

                Text("\(circuit.grandPrixName.uppercased()) · GRID RIVALS")
                    .font(.system(size: 9, weight: .black))
                    .tracking(1.1)
                    .foregroundStyle(F1.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .lineLimit(1)

                let userProgress = state.userCar?.trackProgress ?? 0
                let progressFrac = state.isFinished
                    ? 1.0
                    : min(1.0, max(0.0, (Double(state.currentLap - 1) + userProgress) / Double(max(1, state.totalLaps))))
                let pitMarkers = store.userStrategy.pitLaps.map { Double($0) / Double(max(1, state.totalLaps)) }
                RaceProgressBar(fraction: progressFrac, pitMarkers: pitMarkers)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .hudPanel(cornerRadius: 14)

            VStack(alignment: .trailing, spacing: 1) {
                Text("P\(state.userPosition)/\(store.drivers.count)")
                    .font(.system(size: 17, weight: .black, design: .monospaced))
                    .foregroundStyle(state.userPosition == 1 ? F1.green : F1.mclaren)
                let gap = state.userCar?.gapToLeader ?? 0
                Text(state.userPosition == 1 ? "LEADER" : String(format: "+%.2fs", gap))
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.85))
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .hudPanel(cornerRadius: 12, stroke: (state.userPosition == 1 ? F1.green : F1.mclaren).opacity(0.45))
        }
    }

    private var statusPill: some View {
        let isPit = state.userCar?.isInPit ?? false
        let info: (text: String, color: Color) = {
            if state.isFinished { return ("FINISHED", F1.green) }
            if state.isPaused { return ("PAUSED", F1.yellow) }
            if isPit { return ("PIT", F1.yellow) }
            return ("LIVE", F1.racingRed)
        }()

        return HStack(spacing: 4) {
            Circle()
                .fill(info.color)
                .frame(width: 5, height: 5)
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
        let markers: [TrackMiniMapMarker] = state.cars.map { car in
            let pt = TrackMiniMapCache.normalizedPoint(at: Float(car.trackProgress), circuitID: circuit.id, spline: spline)
            return TrackMiniMapMarker(
                point: pt,
                color: car.driver.isUser ? F1.racingRed : car.driver.color,
                isUser: car.driver.isUser
            )
        }

        return HStack(alignment: .top, spacing: 10) {
            TrackMiniMap(points: mapPoints, markers: markers, size: compact ? 72 : 94)
            Spacer(minLength: 8)
            leaderboardCard(compact: compact)
        }
    }

    private func leaderboardCard(compact: Bool) -> some View {
        VStack(spacing: compact ? 2.5 : 4) {
            ForEach(state.cars) { car in
                let isLeader = car.position == 1
                HStack(spacing: compact ? 5 : 6) {
                    Text("P\(car.position)")
                        .font(.system(size: compact ? 9.5 : 10.5, weight: .black, design: .monospaced))
                        .foregroundStyle(isLeader ? F1.yellow : .white)
                        .frame(width: compact ? 17 : 19, alignment: .leading)

                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(car.driver.isUser ? F1.racingRed : car.driver.color)
                        .frame(width: 2.5, height: compact ? 13 : 16)

                    Text(car.driver.isUser ? "YOU" : car.driver.shortCode)
                        .font(.system(size: compact ? 9.5 : 10.5, weight: .black))
                        .foregroundStyle(.white)

                    Text("\(car.pitsCompleted)P")
                        .font(.system(size: 8, weight: .semibold, design: .monospaced))
                        .foregroundStyle(F1.muted)

                    Spacer(minLength: 4)

                    TyreCompoundBadge(compound: car.compound, size: compact ? 15 : 18)

                    Text(isLeader ? "LDR" : String(format: "+%.1fs", car.gapToLeader))
                        .font(.system(size: compact ? 9 : 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(isLeader ? F1.green : F1.muted)
                        .frame(width: compact ? 38 : 42, alignment: .trailing)
                }
                .padding(.horizontal, compact ? 6 : 7)
                .padding(.vertical, compact ? 2.5 : 4)
                .background(
                    car.driver.isUser ? F1.racingRed.opacity(0.16) : Color.black.opacity(0.25),
                    in: RoundedRectangle(cornerRadius: 7)
                )
            }
        }
        .padding(compact ? 5 : 7)
        .frame(width: compact ? 172 : 192)
        .hudPanel(cornerRadius: compact ? 12 : 14)
    }

    // MARK: - Bottom Cluster

    private var bottomHUDCluster: some View {
        VStack(spacing: 8) {
            if let banner = state.statusBanner {
                statusBannerPill(banner, compact: false)
            }

            if let userCar = state.userCar {
                let speed = state.isPaused ? 0 : userCar.speedKmh
                VStack(spacing: 8) {
                    RevLightsStrip(speedKmh: speed)

                    HStack(spacing: 12) {
                        SpeedGauge(speedKmh: speed, inPitLane: userCar.isInPit)

                        VStack(alignment: .leading, spacing: 6) {
                            Text("YOUR TYRE")
                                .font(.system(size: 8.5, weight: .black))
                                .tracking(1.1)
                                .foregroundStyle(F1.muted)

                            HStack(spacing: 8) {
                                TyreCompoundBadge(compound: userCar.compound, size: 28)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(userCar.compound.name)
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundStyle(.white)
                                    Text("Lap \(userCar.currentLap)/\(state.totalLaps)")
                                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(F1.muted)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        Rectangle()
                            .fill(.white.opacity(0.10))
                            .frame(width: 1, height: 50)

                        VStack(alignment: .leading, spacing: 5) {
                            Text("PIT STOPS")
                                .font(.system(size: 8.5, weight: .black))
                                .tracking(1.1)
                                .foregroundStyle(F1.muted)
                            Text("\(userCar.pitsCompleted)/\(store.userStrategy.pitStopCount) Done")
                                .font(.system(size: 14, weight: .black, design: .monospaced))
                                .foregroundStyle(.white)
                            Text(userCar.isInPit ? "In Pit Lane" : "On Track")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(userCar.isInPit ? F1.yellow : F1.green)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .hudPanel(cornerRadius: 16)
            }

            controlBar(compact: false)
        }
    }

    private var landscapeBottomHUDCluster: some View {
        VStack(spacing: 6) {
            if let banner = state.statusBanner {
                statusBannerPill(banner, compact: true)
                    .frame(maxWidth: 380)
            }

            HStack(alignment: .bottom, spacing: 10) {
                if let userCar = state.userCar {
                    let speed = state.isPaused ? 0 : userCar.speedKmh
                    HStack(spacing: 10) {
                        SpeedGauge(speedKmh: speed, inPitLane: userCar.isInPit, size: 62)

                        VStack(alignment: .leading, spacing: 5) {
                            RevLightsStrip(speedKmh: speed, height: 3.5)

                            HStack(spacing: 10) {
                                HStack(spacing: 6) {
                                    TyreCompoundBadge(compound: userCar.compound, size: 22)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(userCar.compound.name)
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundStyle(.white)
                                        Text("Lap \(userCar.currentLap)/\(state.totalLaps)")
                                            .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                                            .foregroundStyle(F1.muted)
                                    }
                                }

                                Rectangle()
                                    .fill(.white.opacity(0.10))
                                    .frame(width: 1, height: 28)

                                VStack(alignment: .leading, spacing: 1) {
                                    Text("PITS \(userCar.pitsCompleted)/\(store.userStrategy.pitStopCount)")
                                        .font(.system(size: 10.5, weight: .black, design: .monospaced))
                                        .foregroundStyle(.white)
                                    Text(userCar.isInPit ? "In Pit Lane" : "On Track")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundStyle(userCar.isInPit ? F1.yellow : F1.green)
                                }
                            }
                        }
                        .frame(maxWidth: 220)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .hudPanel(cornerRadius: 14)
                }

                Spacer(minLength: 6)

                controlBar(compact: true)
            }
        }
    }

    private func statusBannerPill(_ banner: String, compact: Bool) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill((state.userCar?.isInPit ?? false) ? F1.yellow : F1.racingRed)
                .frame(width: 7, height: 7)
                .pulse()
            Text(banner)
                .font(.system(size: compact ? 10.5 : 11, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, compact ? 10 : 12)
        .padding(.vertical, compact ? 6 : 8)
        .hudPanel(cornerRadius: 12, stroke: F1.racingRed.opacity(0.35))
    }

    private func controlBar(compact: Bool) -> some View {
        HStack(spacing: compact ? 4 : 6) {
            HButton(feedback: .selection) {
                store.togglePause()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: state.isPaused ? "play.fill" : "pause.fill")
                    Text(state.isPaused ? "Resume" : "Pause")
                        .lineLimit(1)
                }
                .font(.system(size: compact ? 10 : 11, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: compact ? nil : .infinity)
                .padding(.horizontal, compact ? 8 : 0)
                .padding(.vertical, compact ? 8 : 9)
            }
            .buttonStyle(PressStyle())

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

            HButton(feedback: .selection) {
                store.cycleSpeed()
            } label: {
                Text("\(Int(state.speedMultiplier))x")
                    .font(.system(size: compact ? 10 : 11, weight: .black, design: .monospaced))
                    .foregroundStyle(.white)
                    .padding(.horizontal, compact ? 9 : 12)
                    .padding(.vertical, compact ? 7 : 9)
                    .background(.white.opacity(0.10), in: Capsule())
            }
            .buttonStyle(PressStyle())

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
                .padding(.horizontal, compact ? 10 : 14)
                .padding(.vertical, compact ? 7 : 9)
                .background(F1.racingRed, in: Capsule())
            }
            .buttonStyle(PressStyle())
        }
        .padding(.horizontal, compact ? 6 : 8)
        .padding(.vertical, compact ? 4 : 5)
        .hudPanel(cornerRadius: 24)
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
            Text("Preparing Classification…")
                .font(.system(size: isLandscape ? 10 : 11, weight: .semibold))
                .foregroundStyle(F1.muted)
        }
        .padding(.horizontal, isLandscape ? 16 : 20)
        .padding(.vertical, isLandscape ? 10 : 14)
        .hudPanel(cornerRadius: isLandscape ? 15 : 18, stroke: F1.green.opacity(0.55))
        .allowsHitTesting(false)
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
