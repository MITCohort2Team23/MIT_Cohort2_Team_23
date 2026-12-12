<<<<<<< HEAD
import SwiftUI

struct GridRivalsReactionView: View {
    @Bindable var store: GridRivalsStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    private var compact: Bool { verticalSizeClass == .compact }

    private enum Phase {
        case lightingUp(litCount: Int)
        case waitingForLightsOut
        case lightsOut
        case gridAssigned
    }

    @State private var phase: Phase = .lightingUp(litCount: 0)
    @State private var sequenceTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            // Dark race-start environment with subtle red gantry glow
            F1.background.ignoresSafeArea()
            RadialGradient(
                colors: [glowColor.opacity(0.28), .clear],
                center: .center,
                startRadius: 20,
                endRadius: 340
            )
            .ignoresSafeArea()

            VStack(spacing: compact ? 6 : 24) {
                HStack {
                    FlowBackBar(title: "Grid Formation") {
                        sequenceTask?.cancel()
                        store.step = .gridFormation
                    }
                    Spacer()
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)

                if case .gridAssigned = phase {
                    ViewThatFits(in: .vertical) {
                        startingGridSummary
                            .fixedSize(horizontal: false, vertical: true)
                        ScrollView {
                            startingGridSummary.padding(.bottom, 16)
                        }
                    }
                    .padding(.horizontal, 18)
                    .frame(maxHeight: .infinity)
                } else {
                    Button(action: handleTap) {
                        reactionGantryStage
                            .padding(.horizontal, 18)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .onAppear {
            if store.hasSubmittedReaction {
                phase = .gridAssigned
            } else if scenePhase == .active {
                startSequence()
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            guard store.step == .reactionRush, !store.hasSubmittedReaction else { return }
            sequenceTask?.cancel()
            phase = .lightingUp(litCount: 0)
            if newPhase == .active {
                store.startReactionRush()
                startSequence()
            }
        }
        .onDisappear {
            sequenceTask?.cancel()
        }
    }

    private var glowColor: Color {
        switch phase {
        case .lightsOut: return F1.green
        case .gridAssigned: return F1.red
        default: return F1.red
        }
    }

    private var litCount: Int {
        switch phase {
        case .lightingUp(let count): return count
        case .waitingForLightsOut: return 5
        case .lightsOut, .gridAssigned: return 0
        }
    }

    private var isLightsOut: Bool {
        if case .lightsOut = phase { return true }
        return false
    }

    private var reactionGantryStage: some View {
        VStack(spacing: compact ? 8 : 26) {
            Text(store.selectedCircuit.grandPrixName.uppercased())
                .font(.system(size: 11, weight: .black))
                .tracking(2.2)
                .foregroundStyle(F1.muted)

            // Five starting lights gantry
            HStack(spacing: 10) {
                ForEach(1...5, id: \.self) { index in
                    let isRed = !isLightsOut && index <= litCount
                    let lightColor: Color = isLightsOut ? F1.green : (isRed ? F1.red : Color.white.opacity(0.09))
                    let glow: Color = isLightsOut ? F1.green.opacity(0.85) : (isRed ? F1.red.opacity(0.9) : .clear)

                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color.black.opacity(0.75))
                        .frame(height: compact ? 44 : 68)
                        .overlay(
                            Circle()
                                .fill(lightColor)
                                .frame(width: 34, height: 34)
                                .shadow(color: glow, radius: 14)
                        )
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.10), lineWidth: 1))
                }
            }

            VStack(spacing: 8) {
                Text(isLightsOut ? "Lights Out" : "HOLD YOUR NERVE.")
                    .font(.system(size: 26, weight: .black))
                    .foregroundStyle(isLightsOut ? F1.green : .white)

                Text(isLightsOut
                     ? "Tap here right now!"
                     : "Wait for all five lights to go out.\nThen tap here.")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(F1.muted)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private var startingGridSummary: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("STARTING GRID SET")
                    .font(.system(size: 11, weight: .black))
                    .tracking(2)
                    .foregroundStyle(F1.red)
                Text("Reaction Time Order")
                    .font(.system(size: 26, weight: .black))
                    .foregroundStyle(.white)
                Text("Fastest reaction earns P1. The 3D race decides the winner.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(F1.muted)
            }

            VStack(spacing: 8) {
                ForEach(store.drivers) { driver in
                    HStack(spacing: 12) {
                        Text("P\(driver.startingGridPosition)")
                            .font(.system(size: 16, weight: .black, design: .monospaced))
                            .foregroundStyle(driver.startingGridPosition == 1 ? F1.yellow : .white)
                            .frame(width: 32, alignment: .leading)

                        RoundedRectangle(cornerRadius: 2)
                            .fill(driver.color)
                            .frame(width: 3, height: 26)

                        Text(driver.isUser ? "You" : driver.name)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)

                        Spacer()

                        if driver.didJumpStart {
                            Text("JUMP START")
                                .font(.system(size: 11, weight: .black, design: .monospaced))
                                .foregroundStyle(F1.yellow)
                        } else if let ms = driver.reactionMs {
                            Text("\(ms) ms")
                                .font(.system(size: 13, weight: .black, design: .monospaced))
                                .foregroundStyle(driver.startingGridPosition == 1 ? F1.green : .white)
                        }
                    }
                    .padding(12)
                    .background(driver.isUser ? F1.red.opacity(0.10) : F1.surface, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(driver.isUser ? F1.red.opacity(0.4) : .white.opacity(0.08), lineWidth: 1)
                    )
                }
            }

            RedPillButton(label: "Launch Multiplayer Race", icon: "play.fill") {
                guard store.step == .reactionRush else { return }
                store.launchMultiplayerRace(waitForScene: true)
            }
        }
    }

    // MARK: - Logic

    private func handleTap() {
        guard scenePhase == .active, store.step == .reactionRush else { return }
        switch phase {
        case .lightingUp, .waitingForLightsOut:
            sequenceTask?.cancel()
            store.submitUserReaction(at: Date(), isJumpStart: true)
            phase = .gridAssigned
        case .lightsOut:
            store.submitUserReaction(at: Date(), isJumpStart: false)
            phase = .gridAssigned
        case .gridAssigned:
            break
        }
    }

    private func startSequence() {
        sequenceTask?.cancel()
        sequenceTask = Task { @MainActor in
            for count in 1...5 {
                guard !Task.isCancelled else { return }
                phase = .lightingUp(litCount: count)
                try? await Task.sleep(for: .milliseconds(650))
                if Task.isCancelled { return }
            }
            phase = .waitingForLightsOut
            let randomDelayMs = Int.random(in: 900...2600)
            try? await Task.sleep(for: .milliseconds(randomDelayMs))
            if Task.isCancelled { return }
            let lightsOutTime = Date()
            store.registerSharedLightsOut(at: lightsOutTime)
            phase = .lightsOut
        }
    }
}
=======
import SwiftUI

struct GridRivalsReactionView: View {
    @Bindable var store: GridRivalsStore

    private enum Phase {
        case lightingUp(litCount: Int)
        case waitingForLightsOut
        case lightsOut
        case gridAssigned
    }

    @State private var phase: Phase = .lightingUp(litCount: 0)
    @State private var sequenceTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            // Dark race-start environment with subtle red gantry glow
            F1.background.ignoresSafeArea()
            RadialGradient(
                colors: [glowColor.opacity(0.28), .clear],
                center: .center,
                startRadius: 20,
                endRadius: 340
            )
            .ignoresSafeArea()

            VStack(spacing: 24) {
                HStack {
                    FlowBackBar(title: "Grid Formation") {
                        sequenceTask?.cancel()
                        store.step = .gridFormation
                    }
                    Spacer()
                }
                .padding(.horizontal, 18)
                .padding(.top, 8)

                Spacer()

                if case .gridAssigned = phase {
                    startingGridSummary
                        .padding(.horizontal, 18)
                } else {
                    reactionGantryStage
                        .padding(.horizontal, 18)
                }

                Spacer()
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            handleTap()
        }
        .onAppear {
            startSequence()
        }
        .onDisappear {
            sequenceTask?.cancel()
        }
    }

    private var glowColor: Color {
        switch phase {
        case .lightsOut: return F1.green
        case .gridAssigned: return F1.red
        default: return F1.red
        }
    }

    private var litCount: Int {
        switch phase {
        case .lightingUp(let count): return count
        case .waitingForLightsOut: return 5
        case .lightsOut, .gridAssigned: return 0
        }
    }

    private var isLightsOut: Bool {
        if case .lightsOut = phase { return true }
        return false
    }

    private var reactionGantryStage: some View {
        VStack(spacing: 26) {
            Text(store.selectedCircuit.grandPrixName.uppercased())
                .font(.system(size: 11, weight: .black))
                .tracking(2.2)
                .foregroundStyle(F1.muted)

            // Five starting lights gantry
            HStack(spacing: 10) {
                ForEach(1...5, id: \.self) { index in
                    let isRed = !isLightsOut && index <= litCount
                    let lightColor: Color = isLightsOut ? F1.green : (isRed ? F1.red : Color.white.opacity(0.09))
                    let glow: Color = isLightsOut ? F1.green.opacity(0.85) : (isRed ? F1.red.opacity(0.9) : .clear)

                    RoundedRectangle(cornerRadius: 14)
                        .fill(Color.black.opacity(0.75))
                        .frame(height: 68)
                        .overlay(
                            Circle()
                                .fill(lightColor)
                                .frame(width: 34, height: 34)
                                .shadow(color: glow, radius: 14)
                        )
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.10), lineWidth: 1))
                }
            }

            VStack(spacing: 8) {
                Text(isLightsOut ? "Lights Out" : "HOLD YOUR NERVE.")
                    .font(.system(size: 26, weight: .black))
                    .foregroundStyle(isLightsOut ? F1.green : .white)

                Text(isLightsOut
                     ? "Tap anywhere right now!"
                     : "Wait for all five lights to go out.\nThen tap anywhere.")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(F1.muted)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private var startingGridSummary: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("STARTING GRID SET")
                    .font(.system(size: 11, weight: .black))
                    .tracking(2)
                    .foregroundStyle(F1.red)
                Text("Reaction Time Order")
                    .font(.system(size: 26, weight: .black))
                    .foregroundStyle(.white)
                Text("Fastest reaction earns P1. The 3D race decides the winner.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(F1.muted)
            }

            VStack(spacing: 8) {
                ForEach(store.drivers) { driver in
                    HStack(spacing: 12) {
                        Text("P\(driver.startingGridPosition)")
                            .font(.system(size: 16, weight: .black, design: .monospaced))
                            .foregroundStyle(driver.startingGridPosition == 1 ? F1.yellow : .white)
                            .frame(width: 32, alignment: .leading)

                        RoundedRectangle(cornerRadius: 2)
                            .fill(driver.color)
                            .frame(width: 3, height: 26)

                        Text(driver.isUser ? "You" : driver.name)
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)

                        Spacer()

                        if driver.didJumpStart {
                            Text("JUMP START")
                                .font(.system(size: 11, weight: .black, design: .monospaced))
                                .foregroundStyle(F1.yellow)
                        } else if let ms = driver.reactionMs {
                            Text("\(ms) ms")
                                .font(.system(size: 13, weight: .black, design: .monospaced))
                                .foregroundStyle(driver.startingGridPosition == 1 ? F1.green : .white)
                        }
                    }
                    .padding(12)
                    .background(driver.isUser ? F1.red.opacity(0.10) : F1.surface, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(driver.isUser ? F1.red.opacity(0.4) : .white.opacity(0.08), lineWidth: 1)
                    )
                }
            }

            RedPillButton(label: "Launch Multiplayer Race", icon: "play.fill") {
                store.launchMultiplayerRace()
            }
        }
    }

    // MARK: - Logic

    private func handleTap() {
        switch phase {
        case .lightingUp, .waitingForLightsOut:
            sequenceTask?.cancel()
            store.submitUserReaction(at: Date(), isJumpStart: true)
            phase = .gridAssigned
        case .lightsOut:
            store.submitUserReaction(at: Date(), isJumpStart: false)
            phase = .gridAssigned
        case .gridAssigned:
            break
        }
    }

    private func startSequence() {
        sequenceTask?.cancel()
        sequenceTask = Task { @MainActor in
            for count in 1...5 {
                phase = .lightingUp(litCount: count)
                try? await Task.sleep(for: .milliseconds(650))
                if Task.isCancelled { return }
            }
            phase = .waitingForLightsOut
            let randomDelayMs = Int.random(in: 900...2600)
            try? await Task.sleep(for: .milliseconds(randomDelayMs))
            if Task.isCancelled { return }
            let lightsOutTime = Date()
            store.registerSharedLightsOut(at: lightsOutTime)
            phase = .lightsOut
        }
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
