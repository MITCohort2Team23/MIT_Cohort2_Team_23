<<<<<<< HEAD
//
//  SelectCircuitView.swift
//  f1
//
//  Created by Ameya Palamwar on 02/12/26.
//

import SwiftUI

struct SelectCircuitView: View {
    var circuits: [CircuitData] = CircuitData.all
    var initialSelectionID: String? = nil
    var eyebrow: String = "TELEMETRY"
    var subtitle: String = "2026 FIA Formula One World Championship"
    var backTitle: String = "TELEMETRY"
    var onBack: (() -> Void)? = nil
    var onSelect: ((CircuitData) -> Void)? = nil

    @State private var query = ""
    @State private var appeared = false
    @State private var selectedCircuitID: String?
    @State private var detailCircuit: CircuitData?

    private var filteredCircuits: [CircuitData] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return circuits }
        return circuits.filter {
            $0.grandPrixName.localizedCaseInsensitiveContains(trimmed)
                || $0.name.localizedCaseInsensitiveContains(trimmed)
                || $0.fullName.localizedCaseInsensitiveContains(trimmed)
                || $0.locationLabel.localizedCaseInsensitiveContains(trimmed)
                || $0.country.localizedCaseInsensitiveContains(trimmed)
        }
    }

    var body: some View {
        ZStack {
            Backdrop()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    if let onBack {
                        FlowBackBar(title: backTitle, action: onBack)
                            .reveal(appeared, 0)
                    }

                    ScreenTitle(
                        eyebrow: eyebrow,
                        title: "SELECT CIRCUIT",
                        subtitle: subtitle
                    )
                    .reveal(appeared, 0)

                    CapsuleSearchField(
                        prompt: "Search circuits or Grand Prix",
                        text: $query
                    )
                    .reveal(appeared, 1)

                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 10),
                            GridItem(.flexible(), spacing: 10)
                        ],
                        spacing: 10
                    ) {
                        ForEach(Array(filteredCircuits.enumerated()), id: \.element.id) { index, circuit in
                            HButton(action: { handleTap(circuit) }) {
                                SelectCircuitCard(
                                    circuit: circuit,
                                    isSelected: selectedCircuitID == circuit.id
                                )
                            }
                            .buttonStyle(PressStyle())
                            .reveal(appeared, index + 2)
                        }
                    }

                    if filteredCircuits.isEmpty {
                        Text("No circuits found. Try another search.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(F1.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 30)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
        }
        .onAppear {
            selectedCircuitID = initialSelectionID
            appeared = true
        }
        .onChange(of: initialSelectionID) { _, newValue in
            selectedCircuitID = newValue
        }
        .sheet(item: $detailCircuit) { circuit in
            CircuitDetailSheet(circuit: circuit)
                .preferredColorScheme(.dark)
        }
    }

    private func handleTap(_ circuit: CircuitData) {
        selectedCircuitID = circuit.id
        if let onSelect {
            onSelect(circuit)
        } else {
            detailCircuit = circuit
        }
    }
}

private struct SelectCircuitCard: View {
    let circuit: CircuitData
    let isSelected: Bool

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: [F1.surfaceHi, F1.surface, Color(hex: "0B0A10")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            CircuitSVGView(fileName: circuit.svgFileName)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, 24)
                .padding(.top, 18)
                .padding(.bottom, 46)

            LinearGradient(
                colors: [.black.opacity(0.75), .clear],
                startPoint: .bottom,
                endPoint: .center
            )

            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(isSelected ? F1.red : .white.opacity(0.14), in: Circle())
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(10)

            VStack(alignment: .leading, spacing: 2) {
                Text(circuit.grandPrixName)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text(circuit.locationLabel)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(F1.muted)
                    .lineLimit(1)
            }
            .padding(10)
        }
        .frame(height: 144)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(
                    isSelected ? F1.red.opacity(0.85) : .white.opacity(0.12),
                    lineWidth: isSelected ? 1.5 : 1
                )
        )
    }
}

private struct CircuitDetailSheet: View {
    let circuit: CircuitData
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Backdrop()

            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top) {
                    ScreenTitle(
                        eyebrow: circuit.countryCode,
                        title: circuit.grandPrixName.uppercased(),
                        subtitle: circuit.fullName
                    )
                    Spacer()
                    HButton(feedback: .impact(weight: .light)) {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(F1.surfaceHi, in: Circle())
                            .overlay(Circle().stroke(.white.opacity(0.14), lineWidth: 1))
                    }
                    .buttonStyle(PressStyle())
                }

                ZStack {
                    LinearGradient(
                        colors: [F1.surfaceHi, F1.surface, Color(hex: "0B0A10")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )

                    CircuitSVGView(fileName: circuit.svgFileName)
                        .padding(24)
                }
                .frame(height: 240)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(.white.opacity(0.12), lineWidth: 1)
                )

                HStack(spacing: 10) {
                    metricCard(label: "LOCATION", value: circuit.locationLabel)
                    metricCard(label: "LENGTH", value: circuit.lengthFormatted)
                    metricCard(label: "TURNS", value: "\(circuit.turns)")
                }

                Spacer()
            }
            .padding(20)
        }
    }

    private func metricCard(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .black))
                .tracking(1.2)
                .foregroundStyle(F1.muted)
            Text(value)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .flowCard(radius: 14)
    }
}

#Preview {
    SelectCircuitView()
        .preferredColorScheme(.dark)
}
=======
//
//  SelectCircuitView.swift
//  f1
//
//  Created by Ameya Palamwar on 02/12/26.
//

import SwiftUI

struct SelectCircuitView: View {
    var circuits: [CircuitData] = CircuitData.all
    var initialSelectionID: String? = nil
    var eyebrow: String = "TELEMETRY"
    var subtitle: String = "2026 FIA Formula One World Championship"
    var backTitle: String = "TELEMETRY"
    var onBack: (() -> Void)? = nil
    var onSelect: ((CircuitData) -> Void)? = nil

    @State private var query = ""
    @State private var appeared = false
    @State private var selectedCircuitID: String?
    @State private var detailCircuit: CircuitData?

    private var filteredCircuits: [CircuitData] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return circuits }
        return circuits.filter {
            $0.grandPrixName.localizedCaseInsensitiveContains(trimmed)
                || $0.name.localizedCaseInsensitiveContains(trimmed)
                || $0.fullName.localizedCaseInsensitiveContains(trimmed)
                || $0.locationLabel.localizedCaseInsensitiveContains(trimmed)
                || $0.country.localizedCaseInsensitiveContains(trimmed)
        }
    }

    var body: some View {
        ZStack {
            Backdrop()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    if let onBack {
                        FlowBackBar(title: backTitle, action: onBack)
                            .reveal(appeared, 0)
                    }

                    ScreenTitle(
                        eyebrow: eyebrow,
                        title: "SELECT CIRCUIT",
                        subtitle: subtitle
                    )
                    .reveal(appeared, 0)

                    CapsuleSearchField(
                        prompt: "Search circuits or Grand Prix",
                        text: $query
                    )
                    .reveal(appeared, 1)

                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 10),
                            GridItem(.flexible(), spacing: 10)
                        ],
                        spacing: 10
                    ) {
                        ForEach(Array(filteredCircuits.enumerated()), id: \.element.id) { index, circuit in
                            HButton(action: { handleTap(circuit) }) {
                                SelectCircuitCard(
                                    circuit: circuit,
                                    isSelected: selectedCircuitID == circuit.id
                                )
                            }
                            .buttonStyle(PressStyle())
                            .reveal(appeared, index + 2)
                        }
                    }

                    if filteredCircuits.isEmpty {
                        Text("No circuits found. Try another search.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(F1.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.top, 30)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 10)
                .padding(.bottom, 24)
            }
        }
        .onAppear {
            selectedCircuitID = initialSelectionID
            appeared = true
        }
        .onChange(of: initialSelectionID) { _, newValue in
            selectedCircuitID = newValue
        }
        .sheet(item: $detailCircuit) { circuit in
            CircuitDetailSheet(circuit: circuit)
                .preferredColorScheme(.dark)
        }
    }

    private func handleTap(_ circuit: CircuitData) {
        selectedCircuitID = circuit.id
        if let onSelect {
            onSelect(circuit)
        } else {
            detailCircuit = circuit
        }
    }
}

private struct SelectCircuitCard: View {
    let circuit: CircuitData
    let isSelected: Bool

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: [F1.surfaceHi, F1.surface, Color(hex: "0B0A10")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            CircuitSVGView(fileName: circuit.svgFileName)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, 24)
                .padding(.top, 18)
                .padding(.bottom, 46)

            LinearGradient(
                colors: [.black.opacity(0.75), .clear],
                startPoint: .bottom,
                endPoint: .center
            )

            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(isSelected ? F1.red : .white.opacity(0.14), in: Circle())
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(10)

            VStack(alignment: .leading, spacing: 2) {
                Text(circuit.grandPrixName)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text(circuit.locationLabel)
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(F1.muted)
                    .lineLimit(1)
            }
            .padding(10)
        }
        .frame(height: 144)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(
                    isSelected ? F1.red.opacity(0.85) : .white.opacity(0.12),
                    lineWidth: isSelected ? 1.5 : 1
                )
        )
    }
}

private struct CircuitDetailSheet: View {
    let circuit: CircuitData
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            Backdrop()

            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .top) {
                    ScreenTitle(
                        eyebrow: circuit.countryCode,
                        title: circuit.grandPrixName.uppercased(),
                        subtitle: circuit.fullName
                    )
                    Spacer()
                    HButton(feedback: .impact(weight: .light)) {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .background(F1.surfaceHi, in: Circle())
                            .overlay(Circle().stroke(.white.opacity(0.14), lineWidth: 1))
                    }
                    .buttonStyle(PressStyle())
                }

                ZStack {
                    LinearGradient(
                        colors: [F1.surfaceHi, F1.surface, Color(hex: "0B0A10")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )

                    CircuitSVGView(fileName: circuit.svgFileName)
                        .padding(24)
                }
                .frame(height: 240)
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .overlay(
                    RoundedRectangle(cornerRadius: 20)
                        .stroke(.white.opacity(0.12), lineWidth: 1)
                )

                HStack(spacing: 10) {
                    metricCard(label: "LOCATION", value: circuit.locationLabel)
                    metricCard(label: "LENGTH", value: circuit.lengthFormatted)
                    metricCard(label: "TURNS", value: "\(circuit.turns)")
                }

                Spacer()
            }
            .padding(20)
        }
    }

    private func metricCard(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.system(size: 9, weight: .black))
                .tracking(1.2)
                .foregroundStyle(F1.muted)
            Text(value)
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .flowCard(radius: 14)
    }
}

#Preview {
    SelectCircuitView()
        .preferredColorScheme(.dark)
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
