import SwiftUI

struct GridRivalsCircuitSelectView: View {
    @Bindable var store: GridRivalsStore
    @State private var query = ""
    @State private var appeared = false

    private var filtered: [Circuit] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return Circuit.all }
        return Circuit.all.filter {
            $0.name.localizedCaseInsensitiveContains(trimmed) || $0.place.localizedCaseInsensitiveContains(trimmed)
        }
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                FlowBackBar(title: "Room Lobby") {
                    store.resetToRoomSetup()
                }
                .reveal(appeared, 0)

                ScreenTitle(
                    eyebrow: "GRID RIVALS · STEP 1",
                    title: "SELECT CIRCUIT",
                    subtitle: "Choose the track for your \(store.playerCount)-player multiplayer race"
                )
                .reveal(appeared, 0)

                CapsuleSearchField(prompt: "Search circuits or Grand Prix", text: $query)
                    .reveal(appeared, 1)

                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                    spacing: 12
                ) {
                    ForEach(Array(filtered.enumerated()), id: \.element.id) { index, circuit in
                        HButton(action: {
                            store.selectCircuitAndProceed(circuit)
                        }) {
                            circuitCard(circuit)
                        }
                        .buttonStyle(PressStyle())
                        .reveal(appeared, index + 2)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .onAppear { appeared = true }
    }

    private func circuitCard(_ circuit: Circuit) -> some View {
        let isSelected = store.selectedCircuit.id == circuit.id
        return ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: [F1.surfaceHi, F1.surface, Color(hex: "0B0A10")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            CircuitShape(pts: circuit.pts)
                .stroke(.white.opacity(0.92), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                .shadow(color: F1.red.opacity(0.4), radius: 5)
                .padding(.horizontal, 24)
                .padding(.top, 22)
                .padding(.bottom, 52)

            LinearGradient(colors: [.black.opacity(0.84), .clear], startPoint: .bottom, endPoint: .center)

            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(isSelected ? F1.red : .white.opacity(0.15), in: Circle())
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(10)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(circuit.flag).font(.system(size: 11))
                    Text(circuit.place)
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(F1.muted)
                        .lineLimit(1)
                }
                Text(circuit.name)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(circuit.distanceLabel)
                    .font(.system(size: 9, weight: .semibold, design: .monospaced))
                    .foregroundStyle(F1.red)
            }
            .padding(10)
        }
        .frame(height: 158)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(isSelected ? F1.red.opacity(0.75) : .white.opacity(0.12), lineWidth: isSelected ? 1.5 : 1)
        )
    }
}
