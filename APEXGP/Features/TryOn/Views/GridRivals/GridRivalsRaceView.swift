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
