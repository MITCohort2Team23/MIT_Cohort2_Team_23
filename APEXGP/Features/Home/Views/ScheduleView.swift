<<<<<<< HEAD
import SwiftUI

// MARK: - 3b. SCHEDULE

struct ScheduleView: View {
    enum Filter: String, CaseIterable {
        case upcoming = "Upcoming"
        case completed = "Completed"
    }

    @Environment(\.dismiss) private var dismiss
    @State private var filter: Filter = .upcoming
    @State private var expanded: String? = RaceCalendar.next?.id
    @State private var selectedResultRace: Race? = nil
    @State private var appeared = false
    @Namespace private var ns

    private var upcomingRaces: [Race] {
        RaceCalendar.all.filter { !$0.isPast }
    }

    private var completedRaces: [Race] {
        RaceCalendar.all.filter(\.isPast).reversed()
    }

    var body: some View {
        ZStack {
            Backdrop()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top) {
                        ScreenTitle(
                            eyebrow: "2026 SEASON",
                            title: "SCHEDULE",
                            subtitle: "All session times shown in IST – GMT+5:30"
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
                    .reveal(appeared, 0)

                    filterTabs.reveal(appeared, 1)

                    if filter == .upcoming {
                        sectionHeader(title: "UPCOMING RACES", count: upcomingRaces.count)
                        if upcomingRaces.isEmpty {
                            emptyText("No upcoming races remaining in this calendar.")
                        } else {
                            LazyVStack(spacing: 10) {
                                ForEach(upcomingRaces) { race in
                                    raceCard(race)
                                }
                            }
                        }
                    }

                    if filter == .completed {
                        sectionHeader(title: "COMPLETED RACES", count: completedRaces.count)
                        if completedRaces.isEmpty {
                            emptyText("No completed races yet.")
                        } else {
                            LazyVStack(spacing: 10) {
                                ForEach(completedRaces) { race in
                                    raceCard(race)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
        }
        .onAppear { appeared = true }
        .fullScreenCover(item: $selectedResultRace) { race in
            ScheduleRaceResultView(race: race)
        }
    }

    private func raceCard(_ race: Race) -> some View {
        RaceRow(
            race: race,
            isOpen: expanded == race.id,
            isNext: race.id == RaceCalendar.next?.id,
            onTap: {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                    expanded = expanded == race.id ? nil : race.id
                }
            },
            onSeeResult: race.isPast ? {
                selectedResultRace = race
            } : nil
        )
    }

    private func sectionHeader(title: String, count: Int) -> some View {
        HStack {
            SectionTitle(title)
            Spacer()
            Text("\(count)")
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .foregroundStyle(F1.muted)
        }
        .padding(.top, 4)
    }

    private func emptyText(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(F1.muted)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 22)
            .flowCard(radius: 16)
    }

    private var filterTabs: some View {
        HStack(spacing: 4) {
            ForEach(Filter.allCases, id: \.self) { f in
                HButton(feedback: .selection, action: {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { filter = f }
                }) {
                    Text(f.rawValue).font(.system(size: 13, weight: .bold))
                        .foregroundStyle(filter == f ? .white : F1.muted)
                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                        .background {
                            if filter == f {
                                Capsule().fill(F1.redGradient)
                                    .shadow(color: F1.red.opacity(0.5), radius: 8, y: 2)
                                    .matchedGeometryEffect(id: "filter", in: ns)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(F1.background.opacity(0.7), in: Capsule())
        .overlay(Capsule().stroke(.white.opacity(0.08), lineWidth: 1))
    }
}

struct RaceRow: View {
    let race: Race
    let isOpen: Bool
    let isNext: Bool
    let onTap: () -> Void
    var onSeeResult: (() -> Void)? = nil

    private static let istTimeZone = TimeZone(identifier: "Asia/Kolkata") ?? TimeZone(secondsFromGMT: 19_800)!

    private static let istDayFormatter: DateFormatter = {
        let df = DateFormatter()
        df.timeZone = istTimeZone
        df.dateFormat = "d"
        return df
    }()

    private static let istMonthFormatter: DateFormatter = {
        let df = DateFormatter()
        df.timeZone = istTimeZone
        df.dateFormat = "MMM"
        return df
    }()

    private static let istSessionFormatter: DateFormatter = {
        let df = DateFormatter()
        df.timeZone = istTimeZone
        df.dateFormat = "EEE, d MMM · HH:mm"
        return df
    }()

    var body: some View {
        VStack(spacing: 0) {
            HButton(feedback: .selection, action: onTap) {
                HStack(spacing: 12) {
                    VStack(spacing: 0) {
                        Text(Self.istDayFormatter.string(from: race.date))
                            .font(.system(size: 20, weight: .black)).foregroundStyle(.white)
                        Text(Self.istMonthFormatter.string(from: race.date).uppercased())
                            .font(.system(size: 9, weight: .black)).foregroundStyle(F1.red)
                    }
                    .frame(width: 50, height: 50)
                    .background(F1.red.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))

                    VStack(alignment: .leading, spacing: 3) {
                        Text("ROUND \(race.round)").font(.system(size: 9, weight: .black))
                            .tracking(1).foregroundStyle(F1.muted)
                        Text(race.circuit.name).font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                            .lineLimit(1).minimumScaleFactor(0.8)
                        Text("\(race.circuit.flag) \(race.circuit.place)")
                            .font(.system(size: 10, weight: .medium)).foregroundStyle(F1.muted)
                    }
                    Spacer(minLength: 4)

                    if isNext {
                        Text("NEXT").font(.system(size: 8, weight: .black)).tracking(1)
                            .foregroundStyle(.black).padding(.horizontal, 8).padding(.vertical, 4)
                            .background(F1.yellow, in: Capsule())
                    } else if race.isPast {
                        Text("DONE").font(.system(size: 8, weight: .black)).tracking(0.8)
                            .foregroundStyle(F1.green)
                            .padding(.horizontal, 7).padding(.vertical, 4)
                            .background(F1.green.opacity(0.14), in: Capsule())
                    }
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
                        .foregroundStyle(F1.muted).rotationEffect(.degrees(isOpen ? 180 : 0))
                }
                .padding(12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isOpen {
                VStack(spacing: 8) {
                    Divider().overlay(.white.opacity(0.08))
                    ForEach(race.sessions) { s in
                        HStack {
                            Text(s.name).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                            Spacer()
                            Text("\(Self.istSessionFormatter.string(from: s.date)) IST")
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(F1.muted)
                        }
                    }

                    if let onSeeResult, race.isPast {
                        HButton(feedback: .selection, action: onSeeResult) {
                            HStack {
                                Text("See Result")
                                    .font(.system(size: 12, weight: .bold))
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(F1.red.opacity(0.18), in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(F1.red.opacity(0.45), lineWidth: 1))
                        }
                        .buttonStyle(PressStyle())
                        .padding(.top, 4)
                    }
                }
                .padding(.horizontal, 14).padding(.bottom, 14)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .flowCard(radius: 18, stroke: isNext ? F1.yellow.opacity(0.5) : nil)
    }
}
=======
import SwiftUI

// MARK: - 3b. SCHEDULE

struct ScheduleView: View {
    enum Filter: String, CaseIterable {
        case upcoming = "Upcoming"
        case completed = "Completed"
    }

    @Environment(\.dismiss) private var dismiss
    @State private var filter: Filter = .upcoming
    @State private var expanded: String? = RaceCalendar.next?.id
    @State private var selectedResultRace: Race? = nil
    @State private var appeared = false
    @Namespace private var ns

    private var upcomingRaces: [Race] {
        RaceCalendar.all.filter { !$0.isPast }
    }

    private var completedRaces: [Race] {
        RaceCalendar.all.filter(\.isPast).reversed()
    }

    var body: some View {
        ZStack {
            Backdrop()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .top) {
                        ScreenTitle(
                            eyebrow: "2026 SEASON",
                            title: "SCHEDULE",
                            subtitle: "All session times shown in IST – GMT+5:30"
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
                    .reveal(appeared, 0)

                    filterTabs.reveal(appeared, 1)

                    if filter == .upcoming {
                        sectionHeader(title: "UPCOMING RACES", count: upcomingRaces.count)
                        if upcomingRaces.isEmpty {
                            emptyText("No upcoming races remaining in this calendar.")
                        } else {
                            LazyVStack(spacing: 10) {
                                ForEach(upcomingRaces) { race in
                                    raceCard(race)
                                }
                            }
                        }
                    }

                    if filter == .completed {
                        sectionHeader(title: "COMPLETED RACES", count: completedRaces.count)
                        if completedRaces.isEmpty {
                            emptyText("No completed races yet.")
                        } else {
                            LazyVStack(spacing: 10) {
                                ForEach(completedRaces) { race in
                                    raceCard(race)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
        }
        .onAppear { appeared = true }
        .fullScreenCover(item: $selectedResultRace) { race in
            ScheduleRaceResultView(race: race)
        }
    }

    private func raceCard(_ race: Race) -> some View {
        RaceRow(
            race: race,
            isOpen: expanded == race.id,
            isNext: race.id == RaceCalendar.next?.id,
            onTap: {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
                    expanded = expanded == race.id ? nil : race.id
                }
            },
            onSeeResult: race.isPast ? {
                selectedResultRace = race
            } : nil
        )
    }

    private func sectionHeader(title: String, count: Int) -> some View {
        HStack {
            SectionTitle(title)
            Spacer()
            Text("\(count)")
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .foregroundStyle(F1.muted)
        }
        .padding(.top, 4)
    }

    private func emptyText(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(F1.muted)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 22)
            .flowCard(radius: 16)
    }

    private var filterTabs: some View {
        HStack(spacing: 4) {
            ForEach(Filter.allCases, id: \.self) { f in
                HButton(feedback: .selection, action: {
                    withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { filter = f }
                }) {
                    Text(f.rawValue).font(.system(size: 13, weight: .bold))
                        .foregroundStyle(filter == f ? .white : F1.muted)
                        .frame(maxWidth: .infinity).padding(.vertical, 10)
                        .background {
                            if filter == f {
                                Capsule().fill(F1.redGradient)
                                    .shadow(color: F1.red.opacity(0.5), radius: 8, y: 2)
                                    .matchedGeometryEffect(id: "filter", in: ns)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(F1.background.opacity(0.7), in: Capsule())
        .overlay(Capsule().stroke(.white.opacity(0.08), lineWidth: 1))
    }
}

struct RaceRow: View {
    let race: Race
    let isOpen: Bool
    let isNext: Bool
    let onTap: () -> Void
    var onSeeResult: (() -> Void)? = nil

    private static let istTimeZone = TimeZone(identifier: "Asia/Kolkata") ?? TimeZone(secondsFromGMT: 19_800)!

    private static let istDayFormatter: DateFormatter = {
        let df = DateFormatter()
        df.timeZone = istTimeZone
        df.dateFormat = "d"
        return df
    }()

    private static let istMonthFormatter: DateFormatter = {
        let df = DateFormatter()
        df.timeZone = istTimeZone
        df.dateFormat = "MMM"
        return df
    }()

    private static let istSessionFormatter: DateFormatter = {
        let df = DateFormatter()
        df.timeZone = istTimeZone
        df.dateFormat = "EEE, d MMM · HH:mm"
        return df
    }()

    var body: some View {
        VStack(spacing: 0) {
            HButton(feedback: .selection, action: onTap) {
                HStack(spacing: 12) {
                    VStack(spacing: 0) {
                        Text(Self.istDayFormatter.string(from: race.date))
                            .font(.system(size: 20, weight: .black)).foregroundStyle(.white)
                        Text(Self.istMonthFormatter.string(from: race.date).uppercased())
                            .font(.system(size: 9, weight: .black)).foregroundStyle(F1.red)
                    }
                    .frame(width: 50, height: 50)
                    .background(F1.red.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))

                    VStack(alignment: .leading, spacing: 3) {
                        Text("ROUND \(race.round)").font(.system(size: 9, weight: .black))
                            .tracking(1).foregroundStyle(F1.muted)
                        Text(race.circuit.name).font(.system(size: 14, weight: .bold)).foregroundStyle(.white)
                            .lineLimit(1).minimumScaleFactor(0.8)
                        Text("\(race.circuit.flag) \(race.circuit.place)")
                            .font(.system(size: 10, weight: .medium)).foregroundStyle(F1.muted)
                    }
                    Spacer(minLength: 4)

                    if isNext {
                        Text("NEXT").font(.system(size: 8, weight: .black)).tracking(1)
                            .foregroundStyle(.black).padding(.horizontal, 8).padding(.vertical, 4)
                            .background(F1.yellow, in: Capsule())
                    } else if race.isPast {
                        Text("DONE").font(.system(size: 8, weight: .black)).tracking(0.8)
                            .foregroundStyle(F1.green)
                            .padding(.horizontal, 7).padding(.vertical, 4)
                            .background(F1.green.opacity(0.14), in: Capsule())
                    }
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .bold))
                        .foregroundStyle(F1.muted).rotationEffect(.degrees(isOpen ? 180 : 0))
                }
                .padding(12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isOpen {
                VStack(spacing: 8) {
                    Divider().overlay(.white.opacity(0.08))
                    ForEach(race.sessions) { s in
                        HStack {
                            Text(s.name).font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                            Spacer()
                            Text("\(Self.istSessionFormatter.string(from: s.date)) IST")
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(F1.muted)
                        }
                    }

                    if let onSeeResult, race.isPast {
                        HButton(feedback: .selection, action: onSeeResult) {
                            HStack {
                                Text("See Result")
                                    .font(.system(size: 12, weight: .bold))
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 11, weight: .bold))
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(F1.red.opacity(0.18), in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(F1.red.opacity(0.45), lineWidth: 1))
                        }
                        .buttonStyle(PressStyle())
                        .padding(.top, 4)
                    }
                }
                .padding(.horizontal, 14).padding(.bottom, 14)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .flowCard(radius: 18, stroke: isNext ? F1.yellow.opacity(0.5) : nil)
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
