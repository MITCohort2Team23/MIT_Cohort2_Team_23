<<<<<<< HEAD
import SwiftUI

struct SharedRaceResultRow: Identifiable, Equatable {
    let id: String
    let position: Int
    let driverName: String
    let accentColor: Color
    let isHighlighted: Bool
    let strategySummary: String
    let secondaryMeta: String
    let totalTimeText: String
    let gapText: String
    let bottomLeftText: String
    let bottomRightText: String
}

struct SharedRaceResultsView: View {
    let backTitle: String
    let eyebrow: String
    let title: String
    let subtitle: String
    let winnerHeading: String
    let winnerTitle: String
    let winnerSubtitle: String
    let classificationHeading: String
    let rows: [SharedRaceResultRow]
    let insightTitle: String
    let insightBody: String
    let primaryButtonLabel: String
    let secondaryButtonLabel: String
    let onBack: () -> Void
    let onPrimaryAction: () -> Void
    let onSecondaryAction: () -> Void

    @State private var appeared = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                FlowBackBar(title: backTitle, action: onBack)
                    .reveal(appeared, 0)

                VStack(alignment: .leading, spacing: 4) {
                    Text(eyebrow)
                        .font(.system(size: 11, weight: .black))
                        .tracking(2)
                        .foregroundStyle(F1.red)
                    Text(title)
                        .font(.system(size: 28, weight: .black))
                        .foregroundStyle(.white)
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(F1.muted)
                }
                .reveal(appeared, 0)

                winnerCard
                    .reveal(appeared, 1)

                classificationCard
                    .reveal(appeared, 2)

                insightCard
                    .reveal(appeared, 3)

                actionButtons
                    .reveal(appeared, 4)
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .onAppear { appeared = true }
    }

    private var winnerCard: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(winnerHeading)
                    .font(.system(size: 10, weight: .black))
                    .tracking(1.4)
                    .foregroundStyle(F1.mclaren)
                Text(winnerTitle)
                    .font(.system(size: 22, weight: .black))
                    .foregroundStyle(.white)
                Text(winnerSubtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(F1.muted)
            }
            Spacer()
            Image(systemName: "trophy.fill")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(F1.gold)
                .frame(width: 50, height: 50)
                .background(F1.gold.opacity(0.14), in: Circle())
                .overlay(Circle().stroke(F1.gold.opacity(0.4), lineWidth: 1))
        }
        .padding(16)
        .flowCard(radius: 20, stroke: F1.gold.opacity(0.35))
    }

    private var classificationCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(classificationHeading)
                .font(.system(size: 10, weight: .black))
                .tracking(1.4)
                .foregroundStyle(F1.muted)

            ForEach(rows) { row in
                let isWinner = row.position == 1
                VStack(spacing: 6) {
                    HStack(spacing: 10) {
                        Text("\(row.position)")
                            .font(.system(size: 16, weight: .black, design: .monospaced))
                            .foregroundStyle(isWinner ? F1.gold : .white)
                            .frame(width: 24, alignment: .leading)

                        RoundedRectangle(cornerRadius: 2)
                            .fill(row.accentColor)
                            .frame(width: 3, height: 30)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.driverName)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                            Text("\(row.strategySummary) · \(row.secondaryMeta)")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(F1.muted)
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: 2) {
                            Text(row.totalTimeText)
                                .font(.system(size: 13, weight: .black, design: .monospaced))
                                .foregroundStyle(.white)
                            Text(row.gapText)
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(isWinner ? F1.green : F1.muted)
                        }
                    }

                    HStack {
                        Text(row.bottomLeftText)
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(F1.muted)
                        Spacer()
                        Text(row.bottomRightText)
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(F1.muted)
                    }
                    .padding(.leading, 37)
                }
                .padding(12)
                .background(
                    row.isHighlighted ? F1.mclaren.opacity(0.14) : F1.background.opacity(0.5),
                    in: RoundedRectangle(cornerRadius: 14)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(row.isHighlighted ? F1.mclaren.opacity(0.5) : .white.opacity(0.08), lineWidth: 1)
                )
            }
        }
        .padding(16)
        .flowCard(radius: 20)
    }

    private var insightCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(insightTitle)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
            Text(insightBody)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(F1.muted)
                .lineSpacing(3)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .flowCard(radius: 18)
    }

    private var actionButtons: some View {
        VStack(spacing: 10) {
            RedPillButton(label: primaryButtonLabel, icon: "arrow.counterclockwise", action: onPrimaryAction)

            HButton(feedback: .selection, action: onSecondaryAction) {
                Text(secondaryButtonLabel)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(F1.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .flowCard(radius: 16)
            }
            .buttonStyle(PressStyle())
        }
    }
}
=======
import SwiftUI

struct SharedRaceResultRow: Identifiable, Equatable {
    let id: String
    let position: Int
    let driverName: String
    let accentColor: Color
    let isHighlighted: Bool
    let strategySummary: String
    let secondaryMeta: String
    let totalTimeText: String
    let gapText: String
    let bottomLeftText: String
    let bottomRightText: String
}

struct SharedRaceResultsView: View {
    let backTitle: String
    let eyebrow: String
    let title: String
    let subtitle: String
    let winnerHeading: String
    let winnerTitle: String
    let winnerSubtitle: String
    let classificationHeading: String
    let rows: [SharedRaceResultRow]
    let insightTitle: String
    let insightBody: String
    let primaryButtonLabel: String
    let secondaryButtonLabel: String
    let onBack: () -> Void
    let onPrimaryAction: () -> Void
    let onSecondaryAction: () -> Void

    @State private var appeared = false

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                FlowBackBar(title: backTitle, action: onBack)
                    .reveal(appeared, 0)

                VStack(alignment: .leading, spacing: 4) {
                    Text(eyebrow)
                        .font(.system(size: 11, weight: .black))
                        .tracking(2)
                        .foregroundStyle(F1.red)
                    Text(title)
                        .font(.system(size: 28, weight: .black))
                        .foregroundStyle(.white)
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(F1.muted)
                }
                .reveal(appeared, 0)

                winnerCard
                    .reveal(appeared, 1)

                classificationCard
                    .reveal(appeared, 2)

                insightCard
                    .reveal(appeared, 3)

                actionButtons
                    .reveal(appeared, 4)
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .onAppear { appeared = true }
    }

    private var winnerCard: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(winnerHeading)
                    .font(.system(size: 10, weight: .black))
                    .tracking(1.4)
                    .foregroundStyle(F1.mclaren)
                Text(winnerTitle)
                    .font(.system(size: 22, weight: .black))
                    .foregroundStyle(.white)
                Text(winnerSubtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(F1.muted)
            }
            Spacer()
            Image(systemName: "trophy.fill")
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(F1.gold)
                .frame(width: 50, height: 50)
                .background(F1.gold.opacity(0.14), in: Circle())
                .overlay(Circle().stroke(F1.gold.opacity(0.4), lineWidth: 1))
        }
        .padding(16)
        .flowCard(radius: 20, stroke: F1.gold.opacity(0.35))
    }

    private var classificationCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(classificationHeading)
                .font(.system(size: 10, weight: .black))
                .tracking(1.4)
                .foregroundStyle(F1.muted)

            ForEach(rows) { row in
                let isWinner = row.position == 1
                VStack(spacing: 6) {
                    HStack(spacing: 10) {
                        Text("\(row.position)")
                            .font(.system(size: 16, weight: .black, design: .monospaced))
                            .foregroundStyle(isWinner ? F1.gold : .white)
                            .frame(width: 24, alignment: .leading)

                        RoundedRectangle(cornerRadius: 2)
                            .fill(row.accentColor)
                            .frame(width: 3, height: 30)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(row.driverName)
                                .font(.system(size: 15, weight: .bold))
                                .foregroundStyle(.white)
                            Text("\(row.strategySummary) · \(row.secondaryMeta)")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(F1.muted)
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: 2) {
                            Text(row.totalTimeText)
                                .font(.system(size: 13, weight: .black, design: .monospaced))
                                .foregroundStyle(.white)
                            Text(row.gapText)
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(isWinner ? F1.green : F1.muted)
                        }
                    }

                    HStack {
                        Text(row.bottomLeftText)
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(F1.muted)
                        Spacer()
                        Text(row.bottomRightText)
                            .font(.system(size: 10, weight: .semibold, design: .monospaced))
                            .foregroundStyle(F1.muted)
                    }
                    .padding(.leading, 37)
                }
                .padding(12)
                .background(
                    row.isHighlighted ? F1.mclaren.opacity(0.14) : F1.background.opacity(0.5),
                    in: RoundedRectangle(cornerRadius: 14)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(row.isHighlighted ? F1.mclaren.opacity(0.5) : .white.opacity(0.08), lineWidth: 1)
                )
            }
        }
        .padding(16)
        .flowCard(radius: 20)
    }

    private var insightCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(insightTitle)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(.white)
            Text(insightBody)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(F1.muted)
                .lineSpacing(3)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .flowCard(radius: 18)
    }

    private var actionButtons: some View {
        VStack(spacing: 10) {
            RedPillButton(label: primaryButtonLabel, icon: "arrow.counterclockwise", action: onPrimaryAction)

            HButton(feedback: .selection, action: onSecondaryAction) {
                Text(secondaryButtonLabel)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(F1.muted)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .flowCard(radius: 16)
            }
            .buttonStyle(PressStyle())
        }
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
