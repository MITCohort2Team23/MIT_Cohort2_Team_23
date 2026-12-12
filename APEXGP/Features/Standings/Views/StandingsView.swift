<<<<<<< HEAD
import SwiftUI

// MARK: - 3c. STANDINGS

struct StandingEntry {
    let driver: GPDriver
    let points: Int
}

struct StandingsView: View {
    @Bindable var store: StandingsPredictionStore

    /// Demo points – swap with real data.
    static let table: [StandingEntry] = GPDriver.roster.enumerated()
        .map { StandingEntry(driver: $1, points: Int(flowRand(Int($1.number) ?? 1, 11) * 220) + 20) }
        .sorted { $0.points > $1.points }

    @State private var appeared = false

    var body: some View {
        ZStack {
            Backdrop()
            VStack(spacing: 0) {
                modePicker
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 4)

                switch store.mode {
                case .predictor:
                    StandingsPredictorFlowView(store: store)
                case .drivers:
                    driversStandingsList
                }
            }
        }
        .onAppear { appeared = true }
    }

    private var modePicker: some View {
        HStack(spacing: 6) {
            ForEach(StandingsTabMode.allCases) { mode in
                let selected = store.mode == mode
                HButton(feedback: .impact(weight: .light)) {
                    withAnimation(.easeOut(duration: 0.2)) {
                        store.mode = mode
                    }
                } label: {
                    Text(mode.rawValue)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(selected ? .white : F1.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 11)
                                .fill(selected ? F1.surfaceHi : Color.clear)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 11)
                                .stroke(selected ? .white.opacity(0.14) : Color.clear, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .flowCard(radius: 15)
    }

    private var driversStandingsList: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                ScreenTitle(eyebrow: "DRIVERS", title: "STANDINGS",
                            subtitle: "Demo points · connect your data source").reveal(appeared, 0)
                LazyVStack(spacing: 8) {
                    ForEach(Array(Self.table.enumerated()), id: \.element.driver.id) { i, row in
                        StandingRow(row: row, position: i + 1)
                    }
                }
            }
            .padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 24)
        }
    }
}

struct StandingRow: View {
    let row: StandingEntry
    var position: Int? = nil

    var body: some View {
        let pos = position ?? ((StandingsView.table.firstIndex { $0.driver.id == row.driver.id } ?? 0) + 1)
        HStack(spacing: 12) {
            Text("\(pos)").font(.system(size: 15, weight: .black))
                .foregroundStyle(pos == 1 ? F1.yellow : .white).frame(width: 24)
            RoundedRectangle(cornerRadius: 2).fill(row.driver.color).frame(width: 3, height: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(row.driver.full).font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                Text(row.driver.team).font(.system(size: 10, weight: .medium)).foregroundStyle(F1.muted)
            }
            Spacer()
            Text("\(row.points)").font(.system(size: 16, weight: .heavy, design: .monospaced)).foregroundStyle(.white)
            Text("PTS").font(.system(size: 8, weight: .black)).foregroundStyle(F1.muted)
        }
        .padding(12)
        .flowCard(radius: 16)
    }
}
=======
import SwiftUI

// MARK: - 3c. STANDINGS

struct StandingEntry {
    let driver: GPDriver
    let points: Int
}

struct StandingsView: View {
    @Bindable var store: StandingsPredictionStore

    /// Demo points – swap with real data.
    static let table: [StandingEntry] = GPDriver.roster.enumerated()
        .map { StandingEntry(driver: $1, points: Int(flowRand(Int($1.number) ?? 1, 11) * 220) + 20) }
        .sorted { $0.points > $1.points }

    @State private var appeared = false

    var body: some View {
        ZStack {
            Backdrop()
            VStack(spacing: 0) {
                modePicker
                    .padding(.horizontal, 18)
                    .padding(.top, 8)
                    .padding(.bottom, 4)

                switch store.mode {
                case .predictor:
                    StandingsPredictorFlowView(store: store)
                case .drivers:
                    driversStandingsList
                }
            }
        }
        .onAppear { appeared = true }
    }

    private var modePicker: some View {
        HStack(spacing: 6) {
            ForEach(StandingsTabMode.allCases) { mode in
                let selected = store.mode == mode
                HButton(feedback: .impact(weight: .light)) {
                    withAnimation(.easeOut(duration: 0.2)) {
                        store.mode = mode
                    }
                } label: {
                    Text(mode.rawValue)
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(selected ? .white : F1.muted)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 11)
                                .fill(selected ? F1.surfaceHi : Color.clear)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 11)
                                .stroke(selected ? .white.opacity(0.14) : Color.clear, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .flowCard(radius: 15)
    }

    private var driversStandingsList: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                ScreenTitle(eyebrow: "DRIVERS", title: "STANDINGS",
                            subtitle: "Demo points · connect your data source").reveal(appeared, 0)
                LazyVStack(spacing: 8) {
                    ForEach(Array(Self.table.enumerated()), id: \.element.driver.id) { i, row in
                        StandingRow(row: row, position: i + 1)
                    }
                }
            }
            .padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 24)
        }
    }
}

struct StandingRow: View {
    let row: StandingEntry
    var position: Int? = nil

    var body: some View {
        let pos = position ?? ((StandingsView.table.firstIndex { $0.driver.id == row.driver.id } ?? 0) + 1)
        HStack(spacing: 12) {
            Text("\(pos)").font(.system(size: 15, weight: .black))
                .foregroundStyle(pos == 1 ? F1.yellow : .white).frame(width: 24)
            RoundedRectangle(cornerRadius: 2).fill(row.driver.color).frame(width: 3, height: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(row.driver.full).font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                Text(row.driver.team).font(.system(size: 10, weight: .medium)).foregroundStyle(F1.muted)
            }
            Spacer()
            Text("\(row.points)").font(.system(size: 16, weight: .heavy, design: .monospaced)).foregroundStyle(.white)
            Text("PTS").font(.system(size: 8, weight: .black)).foregroundStyle(F1.muted)
        }
        .padding(12)
        .flowCard(radius: 16)
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
