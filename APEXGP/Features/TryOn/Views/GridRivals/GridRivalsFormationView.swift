<<<<<<< HEAD
import SwiftUI

struct GridRivalsFormationView: View {
    @Bindable var store: GridRivalsStore
    @State private var appeared = false

    private var circuit: CircuitData { store.selectedCircuit }
    private var readyCount: Int { store.drivers.filter(\.isReady).count }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                FlowBackBar(title: "Race Setup") {
                    store.step = .strategySetup
                }
                .reveal(appeared, 0)

                VStack(alignment: .leading, spacing: 6) {
                    Text("THE GRID IS FORMING.")
                        .font(.system(size: 28, weight: .black))
                        .foregroundStyle(.white)
                    Text("\(circuit.grandPrixName) · \(circuit.totalLaps) laps · \(store.drivers.count) players required")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(F1.muted)
                }
                .reveal(appeared, 0)

                roomCodeCard
                    .reveal(appeared, 1)

                driversCard
                    .reveal(appeared, 2)

                HStack(spacing: 8) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(F1.muted)
                    Text("Strategies stay private until everyone locks. No other device or account is needed in local preview.")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(F1.muted)
                }
                .padding(.horizontal, 4)
                .reveal(appeared, 3)

                RedPillButton(label: "Start Race", icon: "flag.checkered") {
                    store.startReactionRush()
                }
                .disabled(!store.allPlayersReady)
                .opacity(store.allPlayersReady ? 1 : 0.5)
                .reveal(appeared, 4)
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .onAppear { appeared = true }
    }

    private var roomCodeCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("ROOM CODE")
                    .font(.system(size: 9, weight: .black))
                    .tracking(1.4)
                    .foregroundStyle(F1.muted)
                Text(store.roomCode ?? "APX742")
                    .font(.system(size: 24, weight: .black, design: .monospaced))
                    .foregroundStyle(.white)
                Text("Share code with friends")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(F1.muted)
            }
            Spacer()
            Image(systemName: "doc.on.doc")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(F1.red)
                .frame(width: 36, height: 36)
                .background(F1.red.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(F1.red.opacity(0.35), lineWidth: 1))
        }
        .padding(16)
        .flowCard(radius: 18)
    }

    private var driversCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("DRIVERS · \(readyCount) / \(store.drivers.count)")
                    .font(.system(size: 10, weight: .black))
                    .tracking(1.3)
                    .foregroundStyle(F1.muted)
                Spacer()
                Text(store.allPlayersReady ? "ALL READY" : "WAITING")
                    .font(.system(size: 10, weight: .black))
                    .tracking(1.2)
                    .foregroundStyle(store.allPlayersReady ? F1.green : F1.yellow)
            }

            ForEach(store.drivers) { driver in
                HStack(spacing: 12) {
                    Text(driver.initials)
                        .font(.system(size: 11, weight: .black))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(driver.color.opacity(0.24), in: Circle())
                        .overlay(Circle().stroke(driver.color, lineWidth: 1.5))

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(driver.name)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                            if driver.isUser {
                                Text("YOU")
                                    .font(.system(size: 9, weight: .black))
                                    .foregroundStyle(F1.red)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(F1.red.opacity(0.16), in: Capsule())
                            }
                        }
                        Text(driver.hasLockedStrategy ? "Strategy locked" : "Selecting strategy...")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(F1.muted)
                    }

                    Spacer()

                    Image(systemName: driver.isReady ? "checkmark.circle.fill" : "clock.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(driver.isReady ? F1.green : F1.yellow)
                }
                .padding(.vertical, 4)

                if driver.id != store.drivers.last?.id {
                    Divider().overlay(.white.opacity(0.06))
                }
            }
        }
        .padding(16)
        .flowCard(radius: 18)
    }
}
=======
import SwiftUI

struct GridRivalsFormationView: View {
    @Bindable var store: GridRivalsStore
    @State private var appeared = false

    private var circuit: CircuitData { store.selectedCircuit }
    private var readyCount: Int { store.drivers.filter(\.isReady).count }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                FlowBackBar(title: "Race Setup") {
                    store.step = .strategySetup
                }
                .reveal(appeared, 0)

                VStack(alignment: .leading, spacing: 6) {
                    Text("THE GRID IS FORMING.")
                        .font(.system(size: 28, weight: .black))
                        .foregroundStyle(.white)
                    Text("\(circuit.grandPrixName) · \(circuit.totalLaps) laps · \(store.drivers.count) players required")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(F1.muted)
                }
                .reveal(appeared, 0)

                roomCodeCard
                    .reveal(appeared, 1)

                driversCard
                    .reveal(appeared, 2)

                HStack(spacing: 8) {
                    Image(systemName: "info.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(F1.muted)
                    Text("Strategies stay private until everyone locks. No other device or account is needed in local preview.")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(F1.muted)
                }
                .padding(.horizontal, 4)
                .reveal(appeared, 3)

                RedPillButton(label: "Start Race", icon: "flag.checkered") {
                    store.startReactionRush()
                }
                .disabled(!store.allPlayersReady)
                .opacity(store.allPlayersReady ? 1 : 0.5)
                .reveal(appeared, 4)
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .onAppear { appeared = true }
    }

    private var roomCodeCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("ROOM CODE")
                    .font(.system(size: 9, weight: .black))
                    .tracking(1.4)
                    .foregroundStyle(F1.muted)
                Text(store.roomCode ?? "APX742")
                    .font(.system(size: 24, weight: .black, design: .monospaced))
                    .foregroundStyle(.white)
                Text("Share code with friends")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(F1.muted)
            }
            Spacer()
            Image(systemName: "doc.on.doc")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(F1.red)
                .frame(width: 36, height: 36)
                .background(F1.red.opacity(0.14), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(F1.red.opacity(0.35), lineWidth: 1))
        }
        .padding(16)
        .flowCard(radius: 18)
    }

    private var driversCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("DRIVERS · \(readyCount) / \(store.drivers.count)")
                    .font(.system(size: 10, weight: .black))
                    .tracking(1.3)
                    .foregroundStyle(F1.muted)
                Spacer()
                Text(store.allPlayersReady ? "ALL READY" : "WAITING")
                    .font(.system(size: 10, weight: .black))
                    .tracking(1.2)
                    .foregroundStyle(store.allPlayersReady ? F1.green : F1.yellow)
            }

            ForEach(store.drivers) { driver in
                HStack(spacing: 12) {
                    Text(driver.initials)
                        .font(.system(size: 11, weight: .black))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
                        .background(driver.color.opacity(0.24), in: Circle())
                        .overlay(Circle().stroke(driver.color, lineWidth: 1.5))

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(driver.name)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                            if driver.isUser {
                                Text("YOU")
                                    .font(.system(size: 9, weight: .black))
                                    .foregroundStyle(F1.red)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(F1.red.opacity(0.16), in: Capsule())
                            }
                        }
                        Text(driver.hasLockedStrategy ? "Strategy locked" : "Selecting strategy...")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(F1.muted)
                    }

                    Spacer()

                    Image(systemName: driver.isReady ? "checkmark.circle.fill" : "clock.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(driver.isReady ? F1.green : F1.yellow)
                }
                .padding(.vertical, 4)

                if driver.id != store.drivers.last?.id {
                    Divider().overlay(.white.opacity(0.06))
                }
            }
        }
        .padding(16)
        .flowCard(radius: 18)
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
