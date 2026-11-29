import SwiftUI

struct DriverSelectView: View {
    let circuit: GPCircuit
    @Binding var you: GPDriver?
    @Binding var rival: GPDriver?
    let onBack: () -> Void
    let onCompare: () -> Void

    @State private var query = ""
    @State private var teamFilter: String?
    @State private var appeared = false

    private var filtered: [GPDriver] {
        GPDriver.roster.filter { d in
            (teamFilter == nil || d.team == teamFilter) &&
            (query.isEmpty || d.full.localizedCaseInsensitiveContains(query) || d.team.localizedCaseInsensitiveContains(query))
        }
    }
    private var canCompare: Bool { you != nil && rival != nil }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                header.reveal(appeared, 0)
                searchRow.reveal(appeared, 1)
                slots.reveal(appeared, 2)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(Array(filtered.enumerated()), id: \.element.id) { i, d in
                        HButton(feedback: .impact(weight: .light), action: { tap(d) }) { driverCard(d) }
                            .buttonStyle(PressStyle())
                            .reveal(appeared, i / 2 + 3)
                    }
                }
            }
            .padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 24)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { cta }
        .onAppear { appeared = true }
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
            Text("Pick your main character, then your rival. We'll pull the receipts 🧾")
                .font(.system(size: 11, weight: .medium)).foregroundStyle(F1.muted)

            HStack(spacing: 6) {
                Image(systemName: "mappin.and.ellipse").font(.system(size: 9, weight: .bold))
                Text(circuit.name.uppercased()).font(.system(size: 9, weight: .black)).tracking(0.8)
            }
            .foregroundStyle(circuit.tint)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(circuit.tint.opacity(0.14), in: Capsule())
            .overlay(Capsule().stroke(circuit.tint.opacity(0.4), lineWidth: 1))
        }
    }

    private var searchRow: some View {
        HStack(spacing: 10) {
            CapsuleSearchField(prompt: "Search drivers...", text: $query)
            Menu {
                Button("All teams") { teamFilter = nil }
                ForEach(GPDriver.teams, id: \.self) { t in Button(t) { teamFilter = t } }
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
