import RealityKit
import SwiftUI

struct GridRivalsRaceView: View {
    @Bindable var store: GridRivalsStore
    @State private var sceneController = RaceSceneController()

    private var circuit: Circuit { store.selectedCircuit }
    private var state: GridRivalsRaceState { store.raceState }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                topBar

                VStack(alignment: .leading, spacing: 4) {
                    Text("APEX GP · MULTIPLAYER")
                        .font(.system(size: 11, weight: .black))
                        .tracking(2)
                        .foregroundStyle(F1.red)
                    Text("Race in Progress")
                        .font(.system(size: 28, weight: .black))
                        .foregroundStyle(.white)
                    Text("\(store.drivers.count) strategies. One racing line.")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(F1.muted)
                }

                hudRow
                realityViewportCard

                if let banner = state.statusBanner {
                    statusBannerRow(banner)
                }

                runningOrderCard
                controlsRow
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack {
            FlowBackBar(title: "Race Setup") {
                store.stopSimulationLoop()
                store.step = .strategySetup
            }
            Spacer()
            HButton(feedback: .selection) {
                store.cycleSpeed()
            } label: {
                Text("\(Int(state.speedMultiplier))x SPEED")
                    .font(.system(size: 10, weight: .black, design: .monospaced))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(F1.surfaceHi, in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.14), lineWidth: 1))
            }
            .buttonStyle(PressStyle())
        }
    }

    // MARK: - HUD Row

    private var hudRow: some View {
        HStack(spacing: 8) {
            hudTile(
                label: "LAP / TOTAL",
                value: "\(state.currentLap) / \(state.totalLaps)",
                accent: .white
            )
            hudTile(
                label: "ELAPSED",
                value: TryOnRaceEngine.formatRaceTime(state.elapsedTime),
                accent: .white
            )
            hudTile(
                label: "POSITION",
                value: "\(state.userPosition) / \(store.drivers.count)",
                accent: state.userPosition == 1 ? F1.green : F1.mclaren
            )
        }
    }

    private func hudTile(label: String, value: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label)
                .font(.system(size: 9, weight: .black))
                .tracking(1.1)
                .foregroundStyle(F1.muted)
            Text(value)
                .font(.system(size: 17, weight: .black, design: .monospaced))
                .foregroundStyle(accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .flowCard(radius: 14)
    }

    // MARK: - 3D RealityKit Viewport

    private var realityViewportCard: some View {
        VStack(spacing: 10) {
            ZStack(alignment: .topLeading) {
                RealityView { content in
                    sceneController.setupMultiplayerScene(
                        in: content,
                        circuit: circuit,
                        spline: store.trackSpline,
                        drivers: store.drivers,
                        initialState: state
                    )
                } update: { content in
                    sceneController.updateMultiplayer(
                        in: content,
                        circuit: circuit,
                        spline: store.trackSpline,
                        drivers: store.drivers,
                        state: store.raceState,
                        cameraMode: store.cameraMode
                    )
                }
                .id("GridRivals3D-\(circuit.id)")
                .frame(height: 320)
                .clipShape(RoundedRectangle(cornerRadius: 20))

                HStack {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(F1.red)
                            .frame(width: 6, height: 6)
                            .pulse()
                        Text("\(circuit.name.uppercased()) · 3D LIVE")
                            .font(.system(size: 9, weight: .black))
                            .tracking(1.1)
                            .foregroundStyle(.white)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(.black.opacity(0.62), in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.14), lineWidth: 1))

                    Spacer()

                    HStack(spacing: 8) {
                        ForEach(store.drivers) { driver in
                            LegendDot(color: driver.color, name: driver.isUser ? "YOU" : driver.shortCode)
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(.black.opacity(0.62), in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.14), lineWidth: 1))
                }
                .padding(10)
            }

            HStack(spacing: 6) {
                ForEach(RaceCameraMode.allCases) { mode in
                    let isSelected = store.cameraMode == mode
                    HButton(feedback: .selection) {
                        store.setCameraMode(mode)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: mode.icon)
                                .font(.system(size: 10, weight: .bold))
                            Text(mode.rawValue)
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundStyle(isSelected ? .white : F1.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(isSelected ? F1.red.opacity(0.24) : F1.background.opacity(0.55))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(isSelected ? F1.red : .white.opacity(0.08), lineWidth: 1)
                        )
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
        .padding(10)
        .flowCard(radius: 22)
    }

    private func statusBannerRow(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "waveform.path.ecg")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(F1.red)
            Text(text)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .flowCard(radius: 14, stroke: F1.red.opacity(0.35))
    }

    // MARK: - Running Order

    private var runningOrderCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionTitle("RUNNING ORDER")
                Spacer()
                Text("Reaction · Gap")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(F1.muted)
            }

            ForEach(state.cars) { car in
                let isLeader = car.position == 1
                HStack(spacing: 10) {
                    Text("\(car.position)")
                        .font(.system(size: 14, weight: .black, design: .monospaced))
                        .foregroundStyle(isLeader ? F1.yellow : .white)
                        .frame(width: 22, alignment: .leading)

                    RoundedRectangle(cornerRadius: 2)
                        .fill(car.driver.color)
                        .frame(width: 3, height: 28)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(car.driver.isUser ? "You" : car.driver.name)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                        Text("\(car.pitsCompleted) pit\(car.pitsCompleted == 1 ? "" : "s") · \(car.speedKmh) km/h")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(F1.muted)
                    }

                    Spacer()

                    if let ms = car.driver.reactionMs {
                        Text("\(ms) ms")
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(F1.muted)
                    }

                    Text(car.compound.shortCode)
                        .font(.system(size: 10, weight: .black))
                        .foregroundStyle(car.compound.color)
                        .frame(width: 22, height: 22)
                        .background(car.compound.color.opacity(0.16), in: Circle())
                        .overlay(Circle().stroke(car.compound.color, lineWidth: 1.5))

                    Text(isLeader ? "LEADER" : String(format: "+%.2fs", car.gapToLeader))
                        .font(.system(size: 12, weight: .heavy, design: .monospaced))
                        .foregroundStyle(isLeader ? F1.green : F1.muted)
                        .frame(width: 64, alignment: .trailing)
                }
                .padding(11)
                .background(
                    car.driver.isUser ? F1.mclaren.opacity(0.12) : F1.background.opacity(0.5),
                    in: RoundedRectangle(cornerRadius: 14)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(car.driver.isUser ? F1.mclaren.opacity(0.45) : .white.opacity(0.08), lineWidth: 1)
                )
            }
        }
        .padding(16)
        .flowCard(radius: 20)
    }

    // MARK: - Playback Controls

    private var controlsRow: some View {
        HStack(spacing: 10) {
            HButton(feedback: .selection) {
                store.togglePause()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: state.isPaused ? "play.fill" : "pause.fill")
                    Text(state.isPaused ? "Resume" : "Pause")
                }
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .flowCard(radius: 16)
            }
            .buttonStyle(PressStyle())

            HButton(feedback: .impact(weight: .medium)) {
                store.skipToFinish()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "forward.end.fill")
                    Text("Finish Race")
                }
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(F1.redGradient, in: RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(PressStyle())
        }
    }
}
