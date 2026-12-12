<<<<<<< HEAD
import SwiftUI

struct GridRivalsStrategyView: View {
    @Bindable var store: GridRivalsStore
    @State private var appeared = false

    private var circuit: CircuitData { store.selectedCircuit }
    private var stints: [StintPlan] { store.userStrategy.stints(totalLaps: circuit.totalLaps) }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                FlowBackBar(title: "Select Circuit") {
                    store.step = .circuitSelect
                }
                .reveal(appeared, 0)

                ScreenTitle(
                    eyebrow: "GRID RIVALS · PRIVATE STRATEGY",
                    title: "RACE SETUP",
                    subtitle: "Configure pit stops and tyre compounds for \(circuit.grandPrixName)"
                )
                .reveal(appeared, 0)

                circuitOverviewCard
                    .reveal(appeared, 1)

                lightingModeSection
                    .reveal(appeared, 1)

                pitStopsSection
                    .reveal(appeared, 2)

                pitLapSlidersSection
                    .reveal(appeared, 3)

                tyresByStintSection
                    .reveal(appeared, 4)

                privacyNoteCard
                    .reveal(appeared, 5)
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            footer
        }
        .onAppear { appeared = true }
    }

    private var circuitOverviewCard: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(circuit.tint.opacity(0.16))
                CircuitSVGView(fileName: circuit.svgFileName)
                    .padding(8)
            }
            .frame(width: 78, height: 78)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.10), lineWidth: 1))

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    CountryCodeBadge(code: circuit.countryCode)
                    Text(circuit.grandPrixName)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }

                HStack(spacing: 10) {
                    Text(circuit.distanceLabel)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                    Text("\(circuit.trackTempC)°C")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(F1.muted)
                }

                Text("\(store.drivers.count) Players · Room \(store.roomCode ?? "LOCAL")")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(F1.purple)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .flowCard(radius: 18)
    }

    private var lightingModeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionTitle("TRACK TIME OF DAY")
                Spacer()
                Text(store.lightingStyle.displayName.uppercased())
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(store.lightingStyle.accentColor)
            }

            HStack(spacing: 8) {
                ForEach(RaceEnvironmentStyle.allCases) { style in
                    let selected = store.lightingStyle == style
                    HButton(feedback: .selection) {
                        store.setLightingStyle(style)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: style.icon)
                                .font(.system(size: 12, weight: .bold))
                            Text(style.displayName)
                                .font(.system(size: 12, weight: .bold))
                        }
                        .foregroundStyle(selected ? .white : F1.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            selected ? style.accentColor.opacity(0.24) : F1.surface,
                            in: RoundedRectangle(cornerRadius: 12)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(selected ? style.accentColor : .white.opacity(0.08), lineWidth: 1)
                        )
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
    }

    private var pitStopsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionTitle("PIT STOPS")
                Spacer()
                Text(String(format: "~%.1fs lost per stop", circuit.pitLossSeconds))
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(F1.muted)
            }

            HStack(spacing: 8) {
                ForEach([1, 2, 3], id: \.self) { count in
                    let isSelected = store.userStrategy.pitStopCount == count
                    HButton(feedback: .selection) {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            store.setPitStopCount(count)
                        }
                    } label: {
                        VStack(spacing: 3) {
                            Text("\(count)")
                                .font(.system(size: 20, weight: .black, design: .monospaced))
                            Text(count == 1 ? "STOP" : "STOPS")
                                .font(.system(size: 9, weight: .black))
                                .tracking(1)
                        }
                        .foregroundStyle(isSelected ? .white : F1.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(isSelected ? F1.redGradient : LinearGradient(colors: [F1.background.opacity(0.6)], startPoint: .top, endPoint: .bottom))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(isSelected ? F1.red : .white.opacity(0.08), lineWidth: 1)
                        )
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
        .padding(16)
        .flowCard(radius: 20)
    }

    private var pitLapSlidersSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionTitle("PIT STOP LAPS")
                Spacer()
                Text("Valid: L2–L\(circuit.totalLaps - 1)")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(F1.muted)
            }

            ForEach(0..<store.userStrategy.pitStopCount, id: \.self) { index in
                let range = store.userStrategy.validRange(forStop: index, totalLaps: circuit.totalLaps)
                let currentLap = index < store.userStrategy.pitLaps.count ? store.userStrategy.pitLaps[index] : range.lowerBound
                let binding = Binding<Double>(
                    get: { Double(currentLap) },
                    set: { store.updatePitLap(at: index, to: Int($0.rounded())) }
                )

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("PIT STOP \(index + 1)")
                            .font(.system(size: 11, weight: .black))
                            .tracking(1)
                            .foregroundStyle(.white)
                        Spacer()
                        Text("LAP \(currentLap)")
                            .font(.system(size: 13, weight: .black, design: .monospaced))
                            .foregroundStyle(F1.red)
                    }

                    Slider(
                        value: binding,
                        in: Double(range.lowerBound)...Double(range.upperBound),
                        step: 1
                    )
                    .tint(F1.red)
                }

                if index < store.userStrategy.pitStopCount - 1 {
                    Divider().overlay(.white.opacity(0.08))
                }
            }
        }
        .padding(16)
        .flowCard(radius: 20)
    }

    private var tyresByStintSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("TYRE STINTS")

            ForEach(stints) { stint in
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("STINT \(stint.id + 1)")
                            .font(.system(size: 10, weight: .black))
                            .tracking(1)
                            .foregroundStyle(F1.muted)
                        Text(stint.rangeLabel)
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 72, alignment: .leading)

                    HStack(spacing: 6) {
                        ForEach(TyreCompound.allCases) { compound in
                            let selected = stint.compound == compound
                            HButton(feedback: .selection) {
                                store.updateCompound(at: stint.id, to: compound)
                            } label: {
                                Text(compound.name)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(selected ? .black : .white.opacity(0.8))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(selected ? compound.color : F1.background.opacity(0.6),
                                                in: RoundedRectangle(cornerRadius: 10))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(selected ? compound.color : .white.opacity(0.1), lineWidth: 1)
                                    )
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                }
            }
        }
        .padding(16)
        .flowCard(radius: 20)
    }

    private var privacyNoteCard: some View {
        HStack(spacing: 10) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(F1.purple)
            Text("Strategies remain hidden until all \(store.drivers.count) drivers lock in and reach the starting grid.")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(F1.muted)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .flowCard(radius: 16, stroke: F1.purple.opacity(0.28))
    }

    private var footer: some View {
        RedPillButton(label: "Lock Strategy & Form Grid", icon: "checkmark.circle.fill") {
            store.lockUserStrategyAndProceed()
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(
            LinearGradient(
                colors: [F1.background.opacity(0), F1.background.opacity(0.95), F1.background],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }
}
=======
import SwiftUI

struct GridRivalsStrategyView: View {
    @Bindable var store: GridRivalsStore
    @State private var appeared = false

    private var circuit: CircuitData { store.selectedCircuit }
    private var stints: [StintPlan] { store.userStrategy.stints(totalLaps: circuit.totalLaps) }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                FlowBackBar(title: "Select Circuit") {
                    store.step = .circuitSelect
                }
                .reveal(appeared, 0)

                ScreenTitle(
                    eyebrow: "GRID RIVALS · PRIVATE STRATEGY",
                    title: "RACE SETUP",
                    subtitle: "Configure pit stops and tyre compounds for \(circuit.grandPrixName)"
                )
                .reveal(appeared, 0)

                circuitOverviewCard
                    .reveal(appeared, 1)

                lightingModeSection
                    .reveal(appeared, 1)

                pitStopsSection
                    .reveal(appeared, 2)

                pitLapSlidersSection
                    .reveal(appeared, 3)

                tyresByStintSection
                    .reveal(appeared, 4)

                privacyNoteCard
                    .reveal(appeared, 5)
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            footer
        }
        .onAppear { appeared = true }
    }

    private var circuitOverviewCard: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14)
                    .fill(circuit.tint.opacity(0.16))
                CircuitSVGView(fileName: circuit.svgFileName)
                    .padding(8)
            }
            .frame(width: 78, height: 78)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.10), lineWidth: 1))

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 8) {
                    CountryCodeBadge(code: circuit.countryCode)
                    Text(circuit.grandPrixName)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }

                HStack(spacing: 10) {
                    Text(circuit.distanceLabel)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                    Text("\(circuit.trackTempC)°C")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(F1.muted)
                }

                Text("\(store.drivers.count) Players · Room \(store.roomCode ?? "LOCAL")")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(F1.purple)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .flowCard(radius: 18)
    }

    private var lightingModeSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionTitle("TRACK TIME OF DAY")
                Spacer()
                Text(store.lightingStyle.displayName.uppercased())
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(store.lightingStyle.accentColor)
            }

            HStack(spacing: 8) {
                ForEach(RaceEnvironmentStyle.allCases) { style in
                    let selected = store.lightingStyle == style
                    HButton(feedback: .selection) {
                        store.setLightingStyle(style)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: style.icon)
                                .font(.system(size: 12, weight: .bold))
                            Text(style.displayName)
                                .font(.system(size: 12, weight: .bold))
                        }
                        .foregroundStyle(selected ? .white : F1.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            selected ? style.accentColor.opacity(0.24) : F1.surface,
                            in: RoundedRectangle(cornerRadius: 12)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(selected ? style.accentColor : .white.opacity(0.08), lineWidth: 1)
                        )
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
    }

    private var pitStopsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionTitle("PIT STOPS")
                Spacer()
                Text(String(format: "~%.1fs lost per stop", circuit.pitLossSeconds))
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(F1.muted)
            }

            HStack(spacing: 8) {
                ForEach([1, 2, 3], id: \.self) { count in
                    let isSelected = store.userStrategy.pitStopCount == count
                    HButton(feedback: .selection) {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                            store.setPitStopCount(count)
                        }
                    } label: {
                        VStack(spacing: 3) {
                            Text("\(count)")
                                .font(.system(size: 20, weight: .black, design: .monospaced))
                            Text(count == 1 ? "STOP" : "STOPS")
                                .font(.system(size: 9, weight: .black))
                                .tracking(1)
                        }
                        .foregroundStyle(isSelected ? .white : F1.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(isSelected ? F1.redGradient : LinearGradient(colors: [F1.background.opacity(0.6)], startPoint: .top, endPoint: .bottom))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(isSelected ? F1.red : .white.opacity(0.08), lineWidth: 1)
                        )
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
        .padding(16)
        .flowCard(radius: 20)
    }

    private var pitLapSlidersSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                SectionTitle("PIT STOP LAPS")
                Spacer()
                Text("Valid: L2–L\(circuit.totalLaps - 1)")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundStyle(F1.muted)
            }

            ForEach(0..<store.userStrategy.pitStopCount, id: \.self) { index in
                let range = store.userStrategy.validRange(forStop: index, totalLaps: circuit.totalLaps)
                let currentLap = index < store.userStrategy.pitLaps.count ? store.userStrategy.pitLaps[index] : range.lowerBound
                let binding = Binding<Double>(
                    get: { Double(currentLap) },
                    set: { store.updatePitLap(at: index, to: Int($0.rounded())) }
                )

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("PIT STOP \(index + 1)")
                            .font(.system(size: 11, weight: .black))
                            .tracking(1)
                            .foregroundStyle(.white)
                        Spacer()
                        Text("LAP \(currentLap)")
                            .font(.system(size: 13, weight: .black, design: .monospaced))
                            .foregroundStyle(F1.red)
                    }

                    Slider(
                        value: binding,
                        in: Double(range.lowerBound)...Double(range.upperBound),
                        step: 1
                    )
                    .tint(F1.red)
                }

                if index < store.userStrategy.pitStopCount - 1 {
                    Divider().overlay(.white.opacity(0.08))
                }
            }
        }
        .padding(16)
        .flowCard(radius: 20)
    }

    private var tyresByStintSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle("TYRE STINTS")

            ForEach(stints) { stint in
                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("STINT \(stint.id + 1)")
                            .font(.system(size: 10, weight: .black))
                            .tracking(1)
                            .foregroundStyle(F1.muted)
                        Text(stint.rangeLabel)
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 72, alignment: .leading)

                    HStack(spacing: 6) {
                        ForEach(TyreCompound.allCases) { compound in
                            let selected = stint.compound == compound
                            HButton(feedback: .selection) {
                                store.updateCompound(at: stint.id, to: compound)
                            } label: {
                                Text(compound.name)
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(selected ? .black : .white.opacity(0.8))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(selected ? compound.color : F1.background.opacity(0.6),
                                                in: RoundedRectangle(cornerRadius: 10))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10)
                                            .stroke(selected ? compound.color : .white.opacity(0.1), lineWidth: 1)
                                    )
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                }
            }
        }
        .padding(16)
        .flowCard(radius: 20)
    }

    private var privacyNoteCard: some View {
        HStack(spacing: 10) {
            Image(systemName: "lock.shield.fill")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(F1.purple)
            Text("Strategies remain hidden until all \(store.drivers.count) drivers lock in and reach the starting grid.")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(F1.muted)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .flowCard(radius: 16, stroke: F1.purple.opacity(0.28))
    }

    private var footer: some View {
        RedPillButton(label: "Lock Strategy & Form Grid", icon: "checkmark.circle.fill") {
            store.lockUserStrategyAndProceed()
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 12)
        .background(
            LinearGradient(
                colors: [F1.background.opacity(0), F1.background.opacity(0.95), F1.background],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
