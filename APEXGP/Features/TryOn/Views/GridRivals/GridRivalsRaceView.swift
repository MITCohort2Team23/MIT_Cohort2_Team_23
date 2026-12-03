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
        ZStack {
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
                fullScreenViewport
                vignetteOverlay
                hudOverlay

                if state.isFinished {
                    chequeredFlagOverlay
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

    private var fullScreenViewport: some View {
        RealityView { content in
            sceneController.setupMultiplayerScene(
                in: content,
                circuit: circuit,
                spline: store.trackSpline,
                drivers: store.drivers,
                initialState: state
            )
            Task { @MainActor in
                sceneReady = true
                loadTimedOut = false
            }
        } update: { _ in
            sceneController.updateMultiplayer(state: store.raceState, cameraMode: store.cameraMode)
        }
        .id(reloadToken)
        .ignoresSafeArea()
        .onChange(of: store.raceState) { _, newState in
            sceneController.updateMultiplayer(state: newState, cameraMode: store.cameraMode)
        }
        .onChange(of: store.cameraMode) { _, newMode in
            sceneController.updateMultiplayer(state: store.raceState, cameraMode: newMode)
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

    // MARK: - HUD Overlay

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
            HButton(feedback: .impact(weight: .light)) {
                store.stopSimulationLoop()
                store.step = .strategySetup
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

    private var midHUDRow: some View {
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
            TrackMiniMap(points: mapPoints, markers: markers)
            Spacer(minLength: 8)
            leaderboardCard
        }
    }

    private var leaderboardCard: some View {
        VStack(spacing: 4) {
            ForEach(state.cars) { car in
                let isLeader = car.position == 1
                HStack(spacing: 6) {
                    Text("P\(car.position)")
                        .font(.system(size: 10.5, weight: .black, design: .monospaced))
                        .foregroundStyle(isLeader ? F1.yellow : .white)
                        .frame(width: 19, alignment: .leading)

                    RoundedRectangle(cornerRadius: 1.5)
                        .fill(car.driver.isUser ? F1.racingRed : car.driver.color)
                        .frame(width: 2.5, height: 16)

                    Text(car.driver.isUser ? "YOU" : car.driver.shortCode)
                        .font(.system(size: 10.5, weight: .black))
                        .foregroundStyle(.white)

                    Text("\(car.pitsCompleted)P")
                        .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(F1.muted)

                    Spacer(minLength: 4)

                    TyreCompoundBadge(compound: car.compound, size: 18)

                    Text(isLeader ? "LDR" : String(format: "+%.1fs", car.gapToLeader))
                        .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(isLeader ? F1.green : F1.muted)
                        .frame(width: 42, alignment: .trailing)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(
                    car.driver.isUser ? F1.racingRed.opacity(0.16) : Color.black.opacity(0.25),
                    in: RoundedRectangle(cornerRadius: 7)
                )
            }
        }
        .padding(7)
        .frame(width: 192)
        .hudPanel(cornerRadius: 14)
    }

    // MARK: - Bottom Cluster

    private var bottomHUDCluster: some View {
        VStack(spacing: 8) {
            if let banner = state.statusBanner {
                HStack(spacing: 8) {
                    Circle()
                        .fill((state.userCar?.isInPit ?? false) ? F1.yellow : F1.racingRed)
                        .frame(width: 7, height: 7)
                        .pulse()
                    Text(banner)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Spacer()
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .hudPanel(cornerRadius: 12, stroke: F1.racingRed.opacity(0.35))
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

            controlBar
        }
    }

    private var controlBar: some View {
        HStack(spacing: 6) {
            HButton(feedback: .selection) {
                store.togglePause()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: state.isPaused ? "play.fill" : "pause.fill")
                    Text(state.isPaused ? "Resume" : "Pause")
                }
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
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
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
            }
            .buttonStyle(PressStyle())

            HButton(feedback: .selection) {
                store.cycleSpeed()
            } label: {
                Text("\(Int(state.speedMultiplier))x")
                    .font(.system(size: 11, weight: .black, design: .monospaced))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .background(.white.opacity(0.10), in: Capsule())
            }
            .buttonStyle(PressStyle())

            HButton(feedback: .impact(weight: .medium)) {
                store.skipToFinish()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "flag.checkered")
                    Text("Finish")
                }
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 9)
                .background(F1.racingRed, in: Capsule())
            }
            .buttonStyle(PressStyle())
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .hudPanel(cornerRadius: 24)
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
            Text("Preparing Classification…")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(F1.muted)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .hudPanel(cornerRadius: 18, stroke: F1.green.opacity(0.55))
        .allowsHitTesting(false)
    }
}
