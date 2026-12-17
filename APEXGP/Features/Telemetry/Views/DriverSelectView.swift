// Created by Ameya Palamwar
import SwiftUI

struct DriverSelectView: View {
    @Bindable var model: TelemetryModel
    let circuit: GPCircuit
    @Binding var you: GPDriver?
    @Binding var rival: GPDriver?
    let onBack: () -> Void
    let onCompare: () -> Void

    @State private var query = ""
    @State private var teamFilter: String?
    @State private var appeared = false

    private var activeRoster: [GPDriver] {
        model.sessionDrivers.isEmpty ? GPDriver.roster : model.sessionDrivers
    }

    private var availableTeams: [String] {
        Array(Set(activeRoster.map(\.team))).sorted()
    }

    private var filtered: [GPDriver] {
        activeRoster.filter { d in
            (teamFilter == nil || d.team == teamFilter) &&
            (query.isEmpty || d.full.localizedCaseInsensitiveContains(query) || d.team.localizedCaseInsensitiveContains(query) || d.id.localizedCaseInsensitiveContains(query))
        }
    }
    private var canCompare: Bool { you != nil && rival != nil && you?.id != rival?.id }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                header.reveal(appeared, 0)
                sessionStrip.reveal(appeared, 1)
                searchRow.reveal(appeared, 2)
                slots.reveal(appeared, 3)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(Array(filtered.enumerated()), id: \.element.id) { i, d in
                        HButton(feedback: .impact(weight: .light), action: { tap(d) }) { driverCard(d) }
                            .buttonStyle(PressStyle())
                            .reveal(appeared, i / 2 + 4)
                    }
                }
            }
            .padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { cta }
        .onAppear {
            appeared = true
            if model.availableSessions.isEmpty && !model.sessionsLoading {
                model.loadSessionsForCurrentCircuit()
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            FlowBackBar(title: "Circuits", action: onBack)

            Text("CHOOSE DRIVERS").font(.title.weight(.black)).foregroundStyle(.white)

            let selectedCircuit = model.selectedCircuitData
            HStack(spacing: 10) {
                HButton(feedback: .selection, action: onBack) {
                    HStack(spacing: 8) {
                        CircuitSVGView(fileName: selectedCircuit.svgFileName)
                            .frame(width: 34, height: 26)
                            .padding(4)
                            .background(F1.surfaceHi, in: RoundedRectangle(cornerRadius: 8))
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(.white.opacity(0.1), lineWidth: 1))

                        Text(selectedCircuit.grandPrixName)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(F1.surface, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(.white.opacity(0.12), lineWidth: 1))
                }
                .buttonStyle(PressStyle())

                Spacer(minLength: 4)

                Menu {
                    ForEach(model.supportedYears, id: \.self) { yr in
                        Button("\(String(yr)) Season") { model.setYear(yr) }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(String(model.selectedYear))
                            .font(.caption2.weight(.black).monospaced())
                        Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .frame(minWidth: 44, minHeight: 44)
                    .liquidGlassControl(in: Capsule(), interactive: true)
                }
                .accessibilityLabel("Season \(String(model.selectedYear))")
            }
        }
    }

    private var sessionStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            if model.sessionsLoading {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.mini).tint(F1.red)
                    Text("Loading \(String(model.selectedYear)) sessions...")
                        .font(.caption2.weight(.medium)).foregroundStyle(F1.muted)
                }
                .padding(.vertical, 4)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(model.availableSessions) { s in
                            let selected = model.selectedSession?.id == s.id
                            HButton(feedback: .selection, action: { model.selectSession(s) }) {
                                HStack(spacing: 5) {
                                    if s.isLiveAvailable {
                                        Circle().fill(F1.green).frame(width: 6, height: 6)
                                    }
                                    Text(s.name)
                                        .font(.caption2.weight(.bold))
                                        .lineLimit(1)
                                }
                                .foregroundStyle(selected ? .white : F1.muted)
                                .padding(.horizontal, 14)
                                .frame(minWidth: 44, minHeight: 44)
                                .liquidGlassControl(
                                    in: Capsule(),
                                    tint: selected ? F1.red.opacity(0.35) : nil,
                                    interactive: true,
                                    fallbackFill: selected ? F1.surfaceHi : F1.surface
                                )
                            }
                            .buttonStyle(PressStyle())
                            .accessibilityAddTraits(selected ? .isSelected : [])
                            .accessibilityLabel(s.isLiveAvailable ? "\(s.name), live" : s.name)
                        }
                    }
                }
            }

            if let err = model.sessionsError {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill").font(.caption2).foregroundStyle(F1.yellow)
                    Text(err).font(.caption2.weight(.medium)).foregroundStyle(F1.muted).lineLimit(2)
                    Spacer()
                    Button("Retry") { model.loadSessionsForCurrentCircuit() }
                        .font(.caption2.weight(.bold)).foregroundStyle(F1.red)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .padding(8)
                .background(F1.surface, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(F1.yellow.opacity(0.35), lineWidth: 1))
            }
        }
    }

    private var searchRow: some View {
        HStack(spacing: 10) {
            CapsuleSearchField(prompt: "Search drivers...", text: $query)
            Menu {
                Button("All teams") { teamFilter = nil }
                ForEach(availableTeams, id: \.self) { t in Button(t) { teamFilter = t } }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "line.3.horizontal.decrease").font(.caption.weight(.bold))
                    Text(teamFilter ?? "Filter").font(.caption.weight(.semibold)).lineLimit(1)
                }
                .foregroundStyle(teamFilter == nil ? .white : F1.red)
                .padding(.horizontal, 14)
                .frame(minWidth: 44, minHeight: 44)
                .liquidGlassControl(
                    in: Capsule(),
                    tint: teamFilter == nil ? nil : F1.red.opacity(0.28),
                    interactive: true
                )
            }
            .accessibilityLabel("Filter by team: \(teamFilter ?? "All teams")")
        }
    }

    private var slots: some View {
        HStack(spacing: 8) {
            slot(title: "Driver 1", tint: F1.red, driver: you) {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { you = nil }
            }
            HButton(feedback: .impact(weight: .light), action: {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.7)) { swap(&you, &rival) }
            }) {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(F1.muted)
                    .frame(width: 44, height: 44)
                    .liquidGlassControl(in: Circle(), interactive: true)
                    .contentShape(Circle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Swap Driver 1 and Driver 2")
            slot(title: "Driver 2", tint: F1.purple, driver: rival) {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { rival = nil }
            }
        }
    }

    private func slot(title: String, tint: Color, driver: GPDriver?, onClear: @escaping () -> Void) -> some View {
        Button(action: onClear) {
            HStack(spacing: 8) {
                if let d = driver {
                    SafePhoto(asset: d.asset).frame(width: 32, height: 32)
                        .background(d.color.opacity(0.3)).clipShape(Circle())
                    VStack(alignment: .leading, spacing: 1) {
                        Text(title.uppercased()).font(.caption2.weight(.black)).tracking(0.8).foregroundStyle(tint)
                        Text(d.full).font(.caption2.weight(.bold)).foregroundStyle(.white)
                            .lineLimit(1).minimumScaleFactor(0.75)
                        Text(d.team).font(.caption2.weight(.medium)).foregroundStyle(F1.muted)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.caption.weight(.bold)).foregroundStyle(tint)
                        Text("Select driver").font(.caption2.weight(.medium)).foregroundStyle(F1.muted)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
            .background(tint.opacity(driver == nil ? 0.06 : 0.14), in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                if driver == nil {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(tint.opacity(0.6), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                } else {
                    RoundedRectangle(cornerRadius: 12).stroke(tint.opacity(0.7), lineWidth: 1.2)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func tap(_ d: GPDriver) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            if you?.id == d.id { you = nil }
            else if rival?.id == d.id { rival = nil }
            else if you == nil { you = d }
            else { rival = d }
        }
    }

    @ViewBuilder
    private func driverCard(_ d: GPDriver) -> some View {
        let isYou = you?.id == d.id
        let picked = isYou || rival?.id == d.id
        let ring: Color = isYou ? F1.red : F1.purple

        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [d.color.opacity(0.6), d.color.opacity(0.14), F1.surface],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Text(d.number).font(.system(size: 82, weight: .black, design: .rounded))
                .foregroundStyle(d.color.opacity(0.5))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.leading, 8).offset(y: -6)
            SafePhoto(asset: d.asset).frame(width: 112, height: 150)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            LinearGradient(colors: [.black.opacity(0.8), .clear], startPoint: .bottom, endPoint: .center)

            VStack(alignment: .leading, spacing: 2) {
                Text(d.full).font(.caption.weight(.bold)).foregroundStyle(.white)
                    .lineLimit(1).minimumScaleFactor(0.75)
                HStack(spacing: 4) {
                    Circle().fill(d.color).frame(width: 5, height: 5)
                    Text(d.team).font(.caption2.weight(.medium)).foregroundStyle(.white.opacity(0.78))
                }
            }.padding(10)

            HStack(spacing: 4) {
                if picked {
                    Text(isYou ? "D1" : "D2")
                        .font(.caption2.weight(.black).monospaced())
                        .foregroundStyle(.white)
                }
                Image(systemName: picked ? "checkmark" : "chevron.right")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, picked ? 8 : 0)
            .frame(minWidth: 26, minHeight: 26)
            .background(picked ? ring : Color.white.opacity(0.18), in: Capsule())
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            .padding(10)
        }
        .frame(height: 168)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay {
            RoundedRectangle(cornerRadius: 18)
                .stroke(picked ? ring : Color.white.opacity(0.1), lineWidth: picked ? 2.5 : 1)
        }
        .shadow(color: picked ? ring.opacity(0.45) : .clear, radius: 14, y: 6)
    }

    @ViewBuilder
    private var cta: some View {
        if #available(iOS 26.0, *), canCompare {
            HButton(feedback: .success, action: { onCompare() }) {
                HStack(spacing: 8) {
                    Image(systemName: "bolt.fill").font(.footnote.weight(.bold))
                    Text(ctaText).font(.subheadline.weight(.bold))
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 44)
                .padding(.vertical, 6)
            }
            .buttonStyle(.glassProminent)
            .tint(F1.red)
            .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 4)
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: canCompare)
        } else {
            HButton(feedback: .success, action: { if canCompare { onCompare() } }) {
                HStack(spacing: 8) {
                    if canCompare { Image(systemName: "bolt.fill").font(.footnote.weight(.bold)) }
                    Text(ctaText).font(.subheadline.weight(.bold))
                }
                .foregroundStyle(canCompare ? .white : F1.muted)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 44)
                .padding(.vertical, 6)
                .background {
                    if canCompare {
                        Capsule().fill(F1.redGradient).shadow(color: F1.red.opacity(0.6), radius: 14, y: 4)
                    } else { Capsule().fill(F1.surfaceHi) }
                }
            }
            .buttonStyle(PressStyle())
            .disabled(!canCompare)
            .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 4)
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: canCompare)
        }
    }

    private var ctaText: String {
        if let y = you, let r = rival { return "Compare \(y.last) vs \(r.last)" }
        return "Compare [You] vs [Rival]"
    }
}

// MARK: 4.3 Versus loader
