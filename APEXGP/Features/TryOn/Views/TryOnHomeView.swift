// Created by Ameya Palamwar
//
//  TryOnHomeView.swift
//  f1
//
//  Screen 1 of TRY-ON Flow: TRY-ON Home (Strategy Lab, Grid Rivals, Reaction Rush).
//

import SwiftUI

struct TryOnHomeView: View {
    @Bindable var store: TryOnStore
    @State private var appeared = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                ScreenTitle(
                    eyebrow: "SIMULATOR · PIT WALL",
                    title: "TRY-ON",
                    subtitle: "Choose a mode: duel 1v1 vs AI, battle 2–4 cars, or practice lights-out starts"
                )
                .reveal(appeared, 0)

                strategyLabBanner
                    .reveal(appeared, 1)

                gridRivalsCard
                    .reveal(appeared, 2)

                reactionRushCard
                    .reveal(appeared, 3)
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .onAppear { appeared = true }
    }

    // MARK: - A. Strategy Lab Banner

    private var strategyLabBanner: some View {
        HButton(action: { store.openCircuitSelect() }) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    HStack(spacing: 6) {
                        Image(systemName: "flag.checkered.2.crossed")
                            .font(.caption2.weight(.bold))
                        Text("SOLO · 1V1 VS \(Driver.bot.name.uppercased())")
                            .font(.caption2.weight(.black))
                            .tracking(1.1)
                    }
                    .foregroundStyle(F1.red)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(F1.red.opacity(0.16), in: Capsule())
                    .overlay(Capsule().stroke(F1.red.opacity(0.4), lineWidth: 1))

                    Spacer()

                    HStack(spacing: 5) {
                        Text("Start")
                            .font(.caption.weight(.bold))
                        Image(systemName: "chevron.right")
                            .font(.caption2.weight(.bold))
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 34)
                    .liquidGlassControl(in: Capsule(), tint: F1.red.opacity(0.65), interactive: true, fallbackFill: F1.red)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("STRATEGY LAB")
                        .font(.title2.weight(.black))
                        .foregroundStyle(.white)
                    Text("Duel \(Driver.bot.name) 1v1. Pick a circuit, choose tyres, and watch your pit calls play out in 3D.")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.white.opacity(0.82))
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack(spacing: 8) {
                    stepTag(icon: "map", label: "Circuit")
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(F1.muted)
                    stepTag(icon: "circle.circle", label: "Tyres & Pits")
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(F1.muted)
                    stepTag(icon: "cube.transparent", label: "3D Race")
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                LinearGradient(
                    colors: [F1.red.opacity(0.30), F1.surfaceHi, F1.surface],
                    startPoint: .topTrailing,
                    endPoint: .bottomLeading
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(
                        LinearGradient(colors: [F1.red.opacity(0.55), .white.opacity(0.10)],
                                       startPoint: .topTrailing, endPoint: .bottomLeading),
                        lineWidth: 1.2
                    )
            }
            .shadow(color: F1.red.opacity(0.20), radius: 16, y: 8)
        }
        .buttonStyle(PressStyle())
    }

    private func stepTag(icon: String, label: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.caption2.weight(.bold))
                .foregroundStyle(F1.red)
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(Color.black.opacity(0.42), in: Capsule())
        .overlay(Capsule().stroke(.white.opacity(0.10), lineWidth: 1))
    }

    // MARK: - B. Grid Rivals

    private var gridRivalsCard: some View {
        HButton(action: { store.openGridRivals() }) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Image(systemName: "person.2.fill")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(F1.purple)
                            Text("MULTI-CAR · 2 OR 4 DRIVERS")
                                .font(.caption2.weight(.black))
                                .tracking(1.1)
                                .foregroundStyle(F1.purple)
                        }
                        Text("GRID RIVALS")
                            .font(.title3.weight(.black))
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .liquidGlassControl(in: Circle(), interactive: true, fallbackFill: F1.surfaceHi)
                }

                Text("Battle 1 or 3 AI rivals in a simulated multiplayer room. Your lights-out reaction sets the grid; strategy wins the race.")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(F1.muted)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 10) {
                    Label("Create or Join Room", systemImage: "rectangle.stack.person.crop")
                    Text("·")
                    Text("Local AI Preview")
                }
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.white.opacity(0.75))
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                ZStack(alignment: .topTrailing) {
                    F1.surface
                    RadialGradient(
                        colors: [F1.purple.opacity(0.20), .clear],
                        center: .topTrailing,
                        startRadius: 0,
                        endRadius: 190
                    )
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(F1.purple.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(PressStyle())
    }

    // MARK: - C. Reaction Rush

    private var reactionRushCard: some View {
        HButton(action: { store.openReactionRush() }) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Image(systemName: "bolt.fill")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(F1.red)
                            Text("LIGHTS OUT PRACTICE")
                                .font(.caption2.weight(.black))
                                .tracking(1.1)
                                .foregroundStyle(F1.red)
                        }
                        Text("REACTION RUSH")
                            .font(.title3.weight(.black))
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    if let best = store.reactionBestMs {
                        VStack(alignment: .trailing, spacing: 1) {
                            Text("BEST")
                                .font(.caption2.weight(.black))
                                .tracking(0.9)
                                .foregroundStyle(F1.muted)
                            Text("\(best) ms")
                                .font(.subheadline.weight(.black).monospaced())
                                .foregroundStyle(F1.green)
                        }
                    } else {
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(width: 34, height: 34)
                            .liquidGlassControl(in: Circle(), interactive: true, fallbackFill: F1.surfaceHi)
                    }
                }

                // Five red starting lights gantry preview
                HStack(spacing: 10) {
                    ForEach(0..<5, id: \.self) { _ in
                        VStack(spacing: 4) {
                            Circle()
                                .fill(Color.white.opacity(0.08))
                                .frame(width: 16, height: 16)
                            Circle()
                                .fill(F1.red)
                                .frame(width: 20, height: 20)
                                .shadow(color: F1.red.opacity(0.85), radius: 8)
                        }
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .background(Color.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 10))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(.white.opacity(0.08), lineWidth: 1))
                    }
                }

                Text("Standalone mini-game: tap as soon as all five red lights go out.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(F1.muted)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .flowCard(radius: 22, stroke: F1.red.opacity(0.28))
        }
        .buttonStyle(PressStyle())
    }
}
