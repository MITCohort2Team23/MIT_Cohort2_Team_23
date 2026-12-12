<<<<<<< HEAD
import SwiftUI

struct GridRivalsFlowView: View {
    @Bindable var tryOnStore: TryOnStore
    @Bindable var store: GridRivalsStore

    var body: some View {
        ZStack {
            switch store.step {
            case .roomSetup:
                GridRivalsView(tryOnStore: tryOnStore, store: store).flowTransition()
            case .circuitSelect:
                SelectCircuitView(
                    initialSelectionID: store.selectedCircuit.id,
                    eyebrow: "GRID RIVALS · STEP 1",
                    subtitle: "Choose the track for your \(store.playerCount)-player multiplayer race",
                    backTitle: "Room Lobby",
                    onBack: { store.resetToRoomSetup() },
                    onSelect: { store.selectCircuitAndProceed($0) }
                ).flowTransition()
            case .strategySetup:
                GridRivalsStrategyView(store: store).flowTransition()
            case .gridFormation:
                GridRivalsFormationView(store: store).flowTransition()
            case .reactionRush:
                GridRivalsReactionView(store: store).flowTransition()
            case .raceSimulation:
                GridRivalsRaceView(store: store)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 1.06)),
                        removal: .opacity
                    ))
            case .finalClassification:
                GridRivalsResultsView(tryOnStore: tryOnStore, store: store).flowTransition()
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.88), value: store.step)
    }
}

struct GridRivalsView: View {
    @Bindable var tryOnStore: TryOnStore
    @Bindable var store: GridRivalsStore

    @State private var playerCount: Int = 4
    @State private var joinCodeInput: String = ""
    @State private var joinFeedback: String?
    @State private var appeared = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                FlowBackBar(title: "TRY-ON") {
                    store.stopSimulationLoop()
                    tryOnStore.backToHome()
                }
                .reveal(appeared, 0)

                ScreenTitle(
                    eyebrow: "TRY-ON · MULTIPLAYER",
                    title: "GRID RIVALS",
                    subtitle: "Two or four drivers. One circuit. Reaction sets the grid; strategy wins the race."
                )
                .reveal(appeared, 0)

                createRoomCard
                    .reveal(appeared, 1)

                joinRoomCard
                    .reveal(appeared, 2)
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .onAppear {
            playerCount = store.playerCount
            appeared = true
        }
    }

    private var createRoomCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("CREATE A ROOM")

            Text("Selected Circuit: \(store.selectedCircuit.grandPrixName)")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(F1.muted)

            HStack(spacing: 8) {
                ForEach([2, 4], id: \.self) { count in
                    let selected = playerCount == count
                    HButton(feedback: .selection) {
                        playerCount = count
                    } label: {
                        Text("\(count) Players")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(selected ? .white : F1.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(selected ? F1.purple.opacity(0.24) : F1.background.opacity(0.6),
                                        in: RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(selected ? F1.purple : .white.opacity(0.08), lineWidth: 1)
                            )
                    }
                    .buttonStyle(PressStyle())
                }
            }

            if let code = store.roomCode, store.isHost {
                VStack(alignment: .leading, spacing: 8) {
                    Text("ROOM CODE READY (LOCAL PREVIEW)")
                        .font(.system(size: 9, weight: .black))
                        .tracking(1.2)
                        .foregroundStyle(F1.purple)
                    HStack {
                        Text(code)
                            .font(.system(size: 24, weight: .black, design: .monospaced))
                            .foregroundStyle(.white)
                        Spacer()
                        Text("\(store.drivers.count) / \(store.playerCount) Ready")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(F1.green)
                    }
                    Text("No remote backend is connected yet. Proceed to race setup with simulated rivals.")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(F1.muted)
                }
                .padding(12)
                .background(F1.background.opacity(0.65), in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(F1.purple.opacity(0.45), lineWidth: 1))

                RedPillButton(label: "Select Circuit & Setup", icon: "arrow.right") {
                    store.proceedToCircuitSelect()
                }
            } else {
                RedPillButton(label: "Create Room", icon: "plus.circle.fill") {
                    store.createRoom(playerCount: playerCount, circuit: store.selectedCircuit)
                }
            }
        }
        .padding(16)
        .flowCard(radius: 20, stroke: F1.purple.opacity(0.30))
    }

    private var joinRoomCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("JOIN WITH CODE")

            TextField("", text: $joinCodeInput, prompt: Text("Enter room code (e.g. APX742)").foregroundStyle(F1.muted))
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(F1.background.opacity(0.75), in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.12), lineWidth: 1))

            if let joinFeedback {
                Text(joinFeedback)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(F1.yellow)
            }

            HButton(feedback: .impact(weight: .medium)) {
                if store.joinRoom(code: joinCodeInput, circuit: store.selectedCircuit) {
                    joinFeedback = nil
                    store.proceedToCircuitSelect()
                } else {
                    joinFeedback = "Enter a valid room code (at least 4 characters) to join."
                }
            } label: {
                Text("Join Room")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(F1.surfaceHi, in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.16), lineWidth: 1))
            }
            .buttonStyle(PressStyle())
        }
        .padding(16)
        .flowCard(radius: 20)
    }
}
=======
import SwiftUI

struct GridRivalsFlowView: View {
    @Bindable var tryOnStore: TryOnStore
    @Bindable var store: GridRivalsStore

    var body: some View {
        ZStack {
            switch store.step {
            case .roomSetup:
                GridRivalsView(tryOnStore: tryOnStore, store: store).flowTransition()
            case .circuitSelect:
                SelectCircuitView(
                    initialSelectionID: store.selectedCircuit.id,
                    eyebrow: "GRID RIVALS · STEP 1",
                    subtitle: "Choose the track for your \(store.playerCount)-player multiplayer race",
                    backTitle: "Room Lobby",
                    onBack: { store.resetToRoomSetup() },
                    onSelect: { store.selectCircuitAndProceed($0) }
                ).flowTransition()
            case .strategySetup:
                GridRivalsStrategyView(store: store).flowTransition()
            case .gridFormation:
                GridRivalsFormationView(store: store).flowTransition()
            case .reactionRush:
                GridRivalsReactionView(store: store).flowTransition()
            case .raceSimulation:
                GridRivalsRaceView(store: store)
                    .transition(.asymmetric(
                        insertion: .opacity.combined(with: .scale(scale: 1.06)),
                        removal: .opacity
                    ))
            case .finalClassification:
                GridRivalsResultsView(tryOnStore: tryOnStore, store: store).flowTransition()
            }
        }
        .animation(.spring(response: 0.45, dampingFraction: 0.88), value: store.step)
    }
}

struct GridRivalsView: View {
    @Bindable var tryOnStore: TryOnStore
    @Bindable var store: GridRivalsStore

    @State private var playerCount: Int = 4
    @State private var joinCodeInput: String = ""
    @State private var joinFeedback: String?
    @State private var appeared = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                FlowBackBar(title: "TRY-ON") {
                    store.stopSimulationLoop()
                    tryOnStore.backToHome()
                }
                .reveal(appeared, 0)

                ScreenTitle(
                    eyebrow: "TRY-ON · MULTIPLAYER",
                    title: "GRID RIVALS",
                    subtitle: "Two or four drivers. One circuit. Reaction sets the grid; strategy wins the race."
                )
                .reveal(appeared, 0)

                createRoomCard
                    .reveal(appeared, 1)

                joinRoomCard
                    .reveal(appeared, 2)
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .onAppear {
            playerCount = store.playerCount
            appeared = true
        }
    }

    private var createRoomCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle("CREATE A ROOM")

            Text("Selected Circuit: \(store.selectedCircuit.grandPrixName)")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(F1.muted)

            HStack(spacing: 8) {
                ForEach([2, 4], id: \.self) { count in
                    let selected = playerCount == count
                    HButton(feedback: .selection) {
                        playerCount = count
                    } label: {
                        Text("\(count) Players")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(selected ? .white : F1.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(selected ? F1.purple.opacity(0.24) : F1.background.opacity(0.6),
                                        in: RoundedRectangle(cornerRadius: 12))
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(selected ? F1.purple : .white.opacity(0.08), lineWidth: 1)
                            )
                    }
                    .buttonStyle(PressStyle())
                }
            }

            if let code = store.roomCode, store.isHost {
                VStack(alignment: .leading, spacing: 8) {
                    Text("ROOM CODE READY (LOCAL PREVIEW)")
                        .font(.system(size: 9, weight: .black))
                        .tracking(1.2)
                        .foregroundStyle(F1.purple)
                    HStack {
                        Text(code)
                            .font(.system(size: 24, weight: .black, design: .monospaced))
                            .foregroundStyle(.white)
                        Spacer()
                        Text("\(store.drivers.count) / \(store.playerCount) Ready")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(F1.green)
                    }
                    Text("No remote backend is connected yet. Proceed to race setup with simulated rivals.")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(F1.muted)
                }
                .padding(12)
                .background(F1.background.opacity(0.65), in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(F1.purple.opacity(0.45), lineWidth: 1))

                RedPillButton(label: "Select Circuit & Setup", icon: "arrow.right") {
                    store.proceedToCircuitSelect()
                }
            } else {
                RedPillButton(label: "Create Room", icon: "plus.circle.fill") {
                    store.createRoom(playerCount: playerCount, circuit: store.selectedCircuit)
                }
            }
        }
        .padding(16)
        .flowCard(radius: 20, stroke: F1.purple.opacity(0.30))
    }

    private var joinRoomCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("JOIN WITH CODE")

            TextField("", text: $joinCodeInput, prompt: Text("Enter room code (e.g. APX742)").foregroundStyle(F1.muted))
                .font(.system(size: 14, weight: .bold, design: .monospaced))
                .foregroundStyle(.white)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(F1.background.opacity(0.75), in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.12), lineWidth: 1))

            if let joinFeedback {
                Text(joinFeedback)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(F1.yellow)
            }

            HButton(feedback: .impact(weight: .medium)) {
                if store.joinRoom(code: joinCodeInput, circuit: store.selectedCircuit) {
                    joinFeedback = nil
                    store.proceedToCircuitSelect()
                } else {
                    joinFeedback = "Enter a valid room code (at least 4 characters) to join."
                }
            } label: {
                Text("Join Room")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(F1.surfaceHi, in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.16), lineWidth: 1))
            }
            .buttonStyle(PressStyle())
        }
        .padding(16)
        .flowCard(radius: 20)
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
