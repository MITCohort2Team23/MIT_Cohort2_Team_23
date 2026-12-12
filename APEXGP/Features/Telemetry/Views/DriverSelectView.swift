<<<<<<< HEAD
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
            Button(action: onBack) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left").font(.system(size: 12, weight: .bold))
                    Text("CIRCUITS").font(.system(size: 12, weight: .black)).tracking(1)
                }.foregroundStyle(F1.red)
            }.buttonStyle(.plain)

            Text("CHOOSE YOUR DRIVER").font(.system(size: 28, weight: .black)).foregroundStyle(.white)
            Text("Select season, session, and two drivers to compare telemetry")
                .font(.system(size: 11, weight: .medium)).foregroundStyle(F1.muted)

            let selectedCircuit = model.selectedCircuitData
            HStack(spacing: 10) {
                HButton(feedback: .selection, action: onBack) {
                    HStack(spacing: 10) {
                        CircuitSVGView(fileName: selectedCircuit.svgFileName)
                            .frame(width: 40, height: 30)
                            .padding(4)
                            .background(F1.surfaceHi, in: RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.1), lineWidth: 1))

                        VStack(alignment: .leading, spacing: 2) {
                            Text(selectedCircuit.grandPrixName)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text("\(selectedCircuit.locationLabel) · \(selectedCircuit.lengthFormatted)")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(F1.muted)
                                .lineLimit(1)
                        }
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
                        Button("\(yr) Season") { model.setYear(yr) }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(String(model.selectedYear)).font(.system(size: 10, weight: .black, design: .monospaced))
                        Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .background(F1.surface, in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.14), lineWidth: 1))
                }
            }
        }
    }

    private var sessionStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            if model.sessionsLoading {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.mini).tint(F1.red)
                    Text("Loading \(model.selectedYear) sessions...")
                        .font(.system(size: 10, weight: .medium)).foregroundStyle(F1.muted)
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
                                        .font(.system(size: 11, weight: .bold))
                                        .lineLimit(1)
                                }
                                .foregroundStyle(selected ? .white : F1.muted)
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .background(selected ? F1.surfaceHi : F1.surface, in: Capsule())
                                .overlay(Capsule().stroke(selected ? F1.red : .white.opacity(0.1), lineWidth: selected ? 1.3 : 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            if let err = model.sessionsError {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 10)).foregroundStyle(F1.yellow)
                    Text(err).font(.system(size: 10, weight: .medium)).foregroundStyle(F1.muted).lineLimit(2)
                    Spacer()
                    Button("Retry") { model.loadSessionsForCurrentCircuit() }
                        .font(.system(size: 10, weight: .bold)).foregroundStyle(F1.red)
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
                    Image(systemName: "line.3.horizontal.decrease").font(.system(size: 12, weight: .bold))
                    Text(teamFilter ?? "Filter").font(.system(size: 12, weight: .semibold)).lineLimit(1)
                }
                .foregroundStyle(teamFilter == nil ? .white : F1.red)
                .padding(.horizontal, 14).padding(.vertical, 12)
                .background(F1.surface, in: Capsule())
                .overlay(Capsule().stroke(teamFilter == nil ? .white.opacity(0.1) : F1.red.opacity(0.6), lineWidth: 1))
            }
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
                Image(systemName: "arrow.left.arrow.right").font(.system(size: 12, weight: .bold))
                    .foregroundStyle(F1.muted).frame(width: 30, height: 30)
                    .background(F1.surface, in: Circle()).overlay(Circle().stroke(.white.opacity(0.1), lineWidth: 1))
            }
            .buttonStyle(PressStyle())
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
                        Text(title.uppercased()).font(.system(size: 8, weight: .black)).tracking(1).foregroundStyle(tint)
                        Text(d.full).font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                            .lineLimit(1).minimumScaleFactor(0.7)
                        Text(d.team).font(.system(size: 8, weight: .medium)).foregroundStyle(F1.muted)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.system(size: 12, weight: .bold)).foregroundStyle(tint)
                        Text("Select driver").font(.system(size: 10, weight: .medium)).foregroundStyle(F1.muted)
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
                Text(d.full).font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                    .lineLimit(1).minimumScaleFactor(0.7)
                HStack(spacing: 4) {
                    Circle().fill(d.color).frame(width: 5, height: 5)
                    Text(d.team).font(.system(size: 9, weight: .medium)).foregroundStyle(.white.opacity(0.75))
                }
            }.padding(10)

            Image(systemName: picked ? "checkmark" : "chevron.right")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(picked ? ring : Color.white.opacity(0.18), in: Circle())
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

    private var cta: some View {
        HButton(feedback: .success, action: { if canCompare { onCompare() } }) {
            HStack(spacing: 8) {
                if canCompare { Image(systemName: "bolt.fill").font(.system(size: 13, weight: .bold)) }
                Text(ctaText).font(.system(size: 15, weight: .bold))
            }
            .foregroundStyle(canCompare ? .white : F1.muted)
            .frame(maxWidth: .infinity).padding(.vertical, 15)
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

    private var ctaText: String {
        if let y = you, let r = rival { return "Compare \(y.last) vs \(r.last)" }
        return "Compare [You] vs [Rival]"
    }
}

// MARK: 4.3 Versus loader
=======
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
            Button(action: onBack) {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left").font(.system(size: 12, weight: .bold))
                    Text("CIRCUITS").font(.system(size: 12, weight: .black)).tracking(1)
                }.foregroundStyle(F1.red)
            }.buttonStyle(.plain)

            Text("CHOOSE YOUR DRIVER").font(.system(size: 28, weight: .black)).foregroundStyle(.white)
            Text("Select season, session, and two drivers to compare telemetry")
                .font(.system(size: 11, weight: .medium)).foregroundStyle(F1.muted)

            let selectedCircuit = model.selectedCircuitData
            HStack(spacing: 10) {
                HButton(feedback: .selection, action: onBack) {
                    HStack(spacing: 10) {
                        CircuitSVGView(fileName: selectedCircuit.svgFileName)
                            .frame(width: 40, height: 30)
                            .padding(4)
                            .background(F1.surfaceHi, in: RoundedRectangle(cornerRadius: 10))
                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.1), lineWidth: 1))

                        VStack(alignment: .leading, spacing: 2) {
                            Text(selectedCircuit.grandPrixName)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text("\(selectedCircuit.locationLabel) · \(selectedCircuit.lengthFormatted)")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(F1.muted)
                                .lineLimit(1)
                        }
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
                        Button("\(yr) Season") { model.setYear(yr) }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(String(model.selectedYear)).font(.system(size: 10, weight: .black, design: .monospaced))
                        Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10).padding(.vertical, 8)
                    .background(F1.surface, in: Capsule())
                    .overlay(Capsule().stroke(.white.opacity(0.14), lineWidth: 1))
                }
            }
        }
    }

    private var sessionStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            if model.sessionsLoading {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.mini).tint(F1.red)
                    Text("Loading \(model.selectedYear) sessions...")
                        .font(.system(size: 10, weight: .medium)).foregroundStyle(F1.muted)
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
                                        .font(.system(size: 11, weight: .bold))
                                        .lineLimit(1)
                                }
                                .foregroundStyle(selected ? .white : F1.muted)
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .background(selected ? F1.surfaceHi : F1.surface, in: Capsule())
                                .overlay(Capsule().stroke(selected ? F1.red : .white.opacity(0.1), lineWidth: selected ? 1.3 : 1))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            if let err = model.sessionsError {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 10)).foregroundStyle(F1.yellow)
                    Text(err).font(.system(size: 10, weight: .medium)).foregroundStyle(F1.muted).lineLimit(2)
                    Spacer()
                    Button("Retry") { model.loadSessionsForCurrentCircuit() }
                        .font(.system(size: 10, weight: .bold)).foregroundStyle(F1.red)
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
                    Image(systemName: "line.3.horizontal.decrease").font(.system(size: 12, weight: .bold))
                    Text(teamFilter ?? "Filter").font(.system(size: 12, weight: .semibold)).lineLimit(1)
                }
                .foregroundStyle(teamFilter == nil ? .white : F1.red)
                .padding(.horizontal, 14).padding(.vertical, 12)
                .background(F1.surface, in: Capsule())
                .overlay(Capsule().stroke(teamFilter == nil ? .white.opacity(0.1) : F1.red.opacity(0.6), lineWidth: 1))
            }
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
                Image(systemName: "arrow.left.arrow.right").font(.system(size: 12, weight: .bold))
                    .foregroundStyle(F1.muted).frame(width: 30, height: 30)
                    .background(F1.surface, in: Circle()).overlay(Circle().stroke(.white.opacity(0.1), lineWidth: 1))
            }
            .buttonStyle(PressStyle())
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
                        Text(title.uppercased()).font(.system(size: 8, weight: .black)).tracking(1).foregroundStyle(tint)
                        Text(d.full).font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                            .lineLimit(1).minimumScaleFactor(0.7)
                        Text(d.team).font(.system(size: 8, weight: .medium)).foregroundStyle(F1.muted)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.system(size: 12, weight: .bold)).foregroundStyle(tint)
                        Text("Select driver").font(.system(size: 10, weight: .medium)).foregroundStyle(F1.muted)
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
                Text(d.full).font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                    .lineLimit(1).minimumScaleFactor(0.7)
                HStack(spacing: 4) {
                    Circle().fill(d.color).frame(width: 5, height: 5)
                    Text(d.team).font(.system(size: 9, weight: .medium)).foregroundStyle(.white.opacity(0.75))
                }
            }.padding(10)

            Image(systemName: picked ? "checkmark" : "chevron.right")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(picked ? ring : Color.white.opacity(0.18), in: Circle())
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

    private var cta: some View {
        HButton(feedback: .success, action: { if canCompare { onCompare() } }) {
            HStack(spacing: 8) {
                if canCompare { Image(systemName: "bolt.fill").font(.system(size: 13, weight: .bold)) }
                Text(ctaText).font(.system(size: 15, weight: .bold))
            }
            .foregroundStyle(canCompare ? .white : F1.muted)
            .frame(maxWidth: .infinity).padding(.vertical, 15)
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

    private var ctaText: String {
        if let y = you, let r = rival { return "Compare \(y.last) vs \(r.last)" }
        return "Compare [You] vs [Rival]"
    }
}

// MARK: 4.3 Versus loader
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
