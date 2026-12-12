<<<<<<< HEAD
import SwiftUI

struct HomeView: View {
    @Bindable var tryOnStore: TryOnStore
    var onOpenTelemetry: () -> Void = {}
    var onStartSimulation: () -> Void = {}

    @AppStorage("userName") private var userName = "Ameya"
    @State private var showSchedule = false
    @State private var showAllNews = false
    @State private var showFavouriteSheet = false
    @State private var selectedArticle: NewsItem?

    /// Ordered favourite driver ids, persisted so the selection survives navigation and relaunches.
    /// New or removed favourites are written back as a comma-separated list.
    @AppStorage("favouriteDriverIDs") private var favouriteDriverIDsRaw = "LEC,VER,NOR,HAM"
    @State private var selectedFavourite = 0

    private let race = RaceCalendar.next ?? RaceCalendar.all[0]

    var body: some View {
        ZStack {
            Backdrop()
            if showAllNews {
                NewsView(initialArticle: selectedArticle) {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.9)) {
                        selectedArticle = nil
                        showAllNews = false
                    }
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 24) {
                        header
                        nextRaceSection
                        favouriteSection
                        newsSection
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 14)
                    .padding(.bottom, 24)
                }
                .transition(.opacity)
            }
        }
        .fullScreenCover(isPresented: $showSchedule) {
            ScheduleView()
        }
        .sheet(isPresented: $showFavouriteSheet) {
            FavouriteDriversSheet(favouriteDriverIDsRaw: $favouriteDriverIDsRaw)
        }
    }

    // MARK: header

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Welcome back,").font(.system(size: 16)).foregroundStyle(.white.opacity(0.85))
                Text(userName).font(.system(size: 38, weight: .black)).foregroundStyle(.white)
            }
            Spacer()
            ProfileAvatar(initial: String(userName.prefix(1)).uppercased(), asset: "Profile")
        }
    }

    // MARK: next race

    private var nextRaceSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Next Race")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.white)
                .padding(.leading, 20)

            ZStack(alignment: .topLeading) {
                RaceBackdrop(circuit: race.circuit)

                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text(race.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year()))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color(hex: "FF5A4D"))
                            .padding(.horizontal, 10).padding(.vertical, 3)
                            .background(Color(hex: "5A1015").opacity(0.85), in: RoundedRectangle(cornerRadius: 8))
                        Spacer()
                        HButton(feedback: .selection, action: { showSchedule = true }) {
                            HStack(spacing: 4) {
                                Text("\(race.date.formatted(.dateTime.year())) Schedule")
                                    .font(.system(size: 14, weight: .medium))
                                Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
                            }
                            .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                    }

                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(race.circuit.name)
                                .font(.system(size: 26, weight: .bold))
                                .foregroundStyle(.white)
                                .lineLimit(2)
                                .minimumScaleFactor(0.75)
                            Text(race.circuit.place)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.white.opacity(0.72))
                        }
                        Spacer(minLength: 12)
                        Text(race.circuit.flag)
                            .font(.system(size: 28))
                    }
                    .padding(.top, 18)

                    Spacer().frame(height:42)

                    // Ticks once a second. Digits change instantly, no transition.
                    TimelineView(.periodic(from: .now, by: 1)) { ctx in
                        countdown(at: ctx.date)
                    }
                }
                .padding(12)
            }
            .frame(height: 220)
            .clipShape(RoundedRectangle(cornerRadius: 26))
            .overlay { RoundedRectangle(cornerRadius: 26).stroke(.white.opacity(0.14), lineWidth: 1) }
        }
    }

    private func countdown(at now: Date) -> some View {
        let s = max(0, Int(race.date.timeIntervalSince(now)))
        return HStack(spacing: 0) {
            countUnit(s / 86_400, "Days")
            colon
            countUnit((s % 86_400) / 3_600, "Hours")
            colon
            countUnit((s % 3_600) / 60, "Minutes")
            colon
            countUnit(s % 60, "Seconds")
        }
    }

    private func countUnit(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(String(format: "%02d", value))
                .font(.system(size: 38, weight: .bold)).monospacedDigit().foregroundStyle(.white)
            Text(label).font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
        }
        .frame(maxWidth: .infinity)
    }

    private var colon: some View {
        VStack(spacing: 9) {
            Circle().fill(.white).frame(width: 5, height: 5)
            Circle().fill(.white).frame(width: 5, height: 5)
        }
        .offset(y: -9)
    }

    // MARK: favourite driver

    /// Resolves the persisted ordered ids into drivers, de-duplicated and order-preserving.
    private var favouriteDrivers: [GPDriver] {
        var seen = Set<String>()
        let ids = favouriteDriverIDsRaw
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let drivers = ids.map { GPDriver.named($0) }.filter { seen.insert($0.id).inserted }
        return drivers.isEmpty ? [.named("LEC")] : drivers
    }

    /// Points and championship position come from the existing standings data source.
    private func standing(for driver: GPDriver) -> (points: Int, position: Int) {
        let index = StandingsView.table.firstIndex { $0.driver.id == driver.id }
        guard let index else { return (0, StandingsView.table.count + 1) }
        return (StandingsView.table[index].points, index + 1)
    }

    /// Deterministic recent finishing positions derived from the driver's model and standing.
    private func recentResults(for driver: GPDriver) -> [String] {
        let position = standing(for: driver).position
        let seed = Int(driver.number) ?? 7
        return (0..<5).map { k in
            let jitter = Int(flowRand(seed, 40 + k) * 9) - 4
            return "P\(min(max(position + jitter, 1), 20))"
        }
    }

    private var favouriteSection: some View {
        let drivers = favouriteDrivers
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "star.fill").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 22, height: 22).background(F1.red, in: RoundedRectangle(cornerRadius: 6))
                Text("FAVOURITE DRIVERS").font(.system(size: 15, weight: .medium)).tracking(2).foregroundStyle(.white)
                Spacer()
                HButton(feedback: .selection) {
                    showFavouriteSheet = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 10.5, weight: .bold))
                        Text("Edit")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(F1.red)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(F1.red.opacity(0.14), in: Capsule())
                    .overlay(Capsule().stroke(F1.red.opacity(0.38), lineWidth: 1))
                }
                .buttonStyle(PressStyle())
            }

            TabView(selection: $selectedFavourite) {
                ForEach(Array(drivers.enumerated()), id: \.element.id) { index, driver in
                    favouriteCard(for: driver)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 196)
            .onAppear { clampFavourite(to: drivers.count) }
            .onChange(of: drivers.count) { _, count in clampFavourite(to: count) }

            if drivers.count > 1 {
                pageIndicator(count: drivers.count)
            }
        }
    }

    private func clampFavourite(to count: Int) {
        selectedFavourite = min(max(selectedFavourite, 0), max(count - 1, 0))
    }

    /// Subtle dot indicator shown only when there is more than one favourite.
    private func pageIndicator(count: Int) -> some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == selectedFavourite ? F1.red : Color.white.opacity(0.22))
                    .frame(width: index == selectedFavourite ? 16 : 6, height: 6)
                    .animation(.easeOut(duration: 0.2), value: selectedFavourite)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
    }

    private func favouriteCard(for driver: GPDriver) -> some View {
        let standing = standing(for: driver)
        let results = recentResults(for: driver)
        let palette = driver.teamPalette
        return ZStack(alignment: .topLeading) {
            LinearGradient(colors: [palette.backgroundTop, palette.backgroundBottom],
                           startPoint: .topTrailing, endPoint: .bottomLeading)

            Text(driver.number)
                .font(.system(size: 170, weight: .black)).foregroundStyle(palette.accent.opacity(0.16))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                .offset(x: 26, y: -4)

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("#\(driver.number)").font(.system(size: 58, weight: .black)).foregroundStyle(.white)
                    Text(driver.full).font(.system(size: 18, weight: .bold)).foregroundStyle(.white)
                    HStack(spacing: 6) {
                        ForEach(Array(results.enumerated()), id: \.offset) { _, r in resultChip(r) }
                    }
                    .padding(.top, 2)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("\(standing.points)")
                            .font(.system(size: 32, weight: .black, design: .monospaced))
                            .foregroundStyle(.white)
                        Text("PTS")
                            .font(.system(size: 12, weight: .black))
                            .tracking(1)
                            .foregroundStyle(palette.accent)
                    }

                    HStack(spacing: 6) {
                        Text("WDC STANDING")
                            .font(.system(size: 9, weight: .bold))
                            .tracking(1)
                            .foregroundStyle(F1.muted)
                        Text("P\(standing.position)")
                            .font(.system(size: 14, weight: .black, design: .monospaced))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(F1.surfaceHi, in: RoundedRectangle(cornerRadius: 6))
                    }
                }
            }
            .padding(16)
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(height: 196)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay {
            RoundedRectangle(cornerRadius: 24)
                .stroke(LinearGradient(colors: [palette.border, .white.opacity(0.08)],
                                       startPoint: .topTrailing, endPoint: .bottomLeading), lineWidth: 1)
        }
    }

    private var divider: some View {
        Rectangle().fill(.white.opacity(0.18)).frame(width: 1, height: 64)
    }

    private func stat(_ title: String, _ value: String, unit: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 9, weight: .medium)).tracking(1).foregroundStyle(F1.muted)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(.system(size: 36, weight: .bold)).foregroundStyle(.white)
                if let unit { Text(unit).font(.system(size: 13)).foregroundStyle(F1.muted) }
            }
        }
    }

    private func resultChip(_ text: String) -> some View {
        let c: Color = {
            switch text {
            case "P1": return F1.gold
            case "P2": return Color(hex: "B8B8C4")
            case "P3": return F1.bronze
            default:   return Color(hex: "8A8A96")
            }
        }()
        return Text(text)
            .font(.system(size: 11, weight: .bold)).foregroundStyle(c)
            .frame(width: 30, height: 24)
            .background(c.opacity(0.16), in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(c.opacity(0.7), lineWidth: 1))
    }

    // MARK: news

    private var newsSection: some View {
        let previewItems = Array(NewsItem.sampleFeed.prefix(3))
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "newspaper")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(F1.red)
                    Text("Latest News")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                }
                Spacer()
                HButton(feedback: .selection) {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.9)) {
                        selectedArticle = nil
                        showAllNews = true
                    }
                } label: {
                    Text("See All")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(F1.red)
                }
                .buttonStyle(.plain)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(NewsItem.sampleFeed.prefix(6)) { item in
                        HButton(feedback: .impact(weight: .light)) {
                            withAnimation(.spring(response: 0.42, dampingFraction: 0.9)) {
                                selectedArticle = item
                                showAllNews = true
                            }
                        } label: {
                            EditorialNewsCard(item: item)
                                .containerRelativeFrame(.horizontal) { length, _ in
                                    max(length - 36, 200)
                                }
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, 18)
            }
            .scrollTargetBehavior(.viewAligned)
            .padding(.horizontal, -18)
        }
    }

    private func newsRow(_ item: NewsItem) -> some View {
        HStack(spacing: 12) {
            NewsThumb(asset: item.asset, icon: item.icon, color: item.color)
                .frame(width: 62, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 3) {
                Text("\(item.source) · \(item.age) · Sample").font(.system(size: 10)).foregroundStyle(F1.muted)
                Text(item.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                    .lineLimit(2).multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.7))
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}

// MARK: Home pieces

struct ProfileAvatar: View {
    let initial: String
    let asset: String

    var body: some View {
        ZStack {
            LinearGradient(colors: [F1.red, Color(hex: "6E0A0F")], startPoint: .topLeading, endPoint: .bottomTrailing)
            Text(initial).font(.system(size: 20, weight: .black)).foregroundStyle(.white)
            Image(asset).resizable().scaledToFill()   // covers the initial when the asset exists
        }
        .frame(width: 44, height: 44)
        .clipShape(Circle())
        .overlay(Circle().stroke(.white.opacity(0.25), lineWidth: 1.5))
        .overlay(Circle().stroke(F1.red.opacity(0.55), lineWidth: 1).padding(-4))
    }
}

/// Clean red/charcoal/black gradient backdrop for the next-race countdown card.
struct RaceBackdrop: View {
    let circuit: GPCircuit

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "32090F"), Color(hex: "14141A"), Color(hex: "0C0C10")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            LinearGradient(
                colors: [.black.opacity(0.25), .clear, .black.opacity(0.55)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .drawingGroup()
    }
}

struct MiniSparkline: View {
    let data: [Double]
    let lo: Double
    let hi: Double
    let color: Color

    var body: some View {
        GeometryReader { g in
            Path { p in
                for (i, v) in data.enumerated() {
                    let pt = CGPoint(x: g.size.width * CGFloat(i) / CGFloat(max(data.count - 1, 1)),
                                     y: g.size.height * (1 - CGFloat((v - lo) / max(hi - lo, 1))))
                    if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                }
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            .shadow(color: color.opacity(0.6), radius: 4)
        }
    }
}

=======
import SwiftUI

struct HomeView: View {
    @Bindable var tryOnStore: TryOnStore
    var onOpenTelemetry: () -> Void = {}
    var onStartSimulation: () -> Void = {}

    @AppStorage("userName") private var userName = "Ameya"
    @State private var showSchedule = false
    @State private var showAllNews = false
    @State private var showFavouriteSheet = false
    @State private var selectedArticle: NewsItem?

    /// Ordered favourite driver ids, persisted so the selection survives navigation and relaunches.
    /// New or removed favourites are written back as a comma-separated list.
    @AppStorage("favouriteDriverIDs") private var favouriteDriverIDsRaw = "LEC,VER,NOR,HAM"
    @State private var selectedFavourite = 0

    private let race = RaceCalendar.next ?? RaceCalendar.all[0]

    var body: some View {
        ZStack {
            Backdrop()
            if showAllNews {
                NewsView(initialArticle: selectedArticle) {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.9)) {
                        selectedArticle = nil
                        showAllNews = false
                    }
                }
                .transition(.move(edge: .trailing).combined(with: .opacity))
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 24) {
                        header
                        nextRaceSection
                        raceSimulationWidget
                        favouriteSection
                        newsSection
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 14)
                    .padding(.bottom, 24)
                }
                .transition(.opacity)
            }
        }
        .fullScreenCover(isPresented: $showSchedule) {
            ScheduleView()
        }
        .sheet(isPresented: $showFavouriteSheet) {
            FavouriteDriversSheet(favouriteDriverIDsRaw: $favouriteDriverIDsRaw)
        }
    }

    // MARK: header

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Welcome back,").font(.system(size: 16)).foregroundStyle(.white.opacity(0.85))
                Text(userName).font(.system(size: 38, weight: .black)).foregroundStyle(.white)
            }
            Spacer()
            ProfileAvatar(initial: String(userName.prefix(1)).uppercased(), asset: "Profile")
        }
    }

    // MARK: next race

    private var nextRaceSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Next Race")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.white)
                .padding(.leading, 20)

            ZStack(alignment: .topLeading) {
                RaceBackdrop(circuit: race.circuit)

                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text(race.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).year()))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color(hex: "FF5A4D"))
                            .padding(.horizontal, 10).padding(.vertical, 3)
                            .background(Color(hex: "5A1015").opacity(0.85), in: RoundedRectangle(cornerRadius: 8))
                        Spacer()
                        HButton(feedback: .selection, action: { showSchedule = true }) {
                            HStack(spacing: 4) {
                                Text("\(race.date.formatted(.dateTime.year())) Schedule")
                                    .font(.system(size: 14, weight: .medium))
                                Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
                            }
                            .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                    }

                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(race.circuit.name)
                                .font(.system(size: 26, weight: .bold))
                                .foregroundStyle(.white)
                                .lineLimit(2)
                                .minimumScaleFactor(0.75)
                            Text(race.circuit.place)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(.white.opacity(0.72))
                        }
                        Spacer(minLength: 12)
                        Text(race.circuit.flag)
                            .font(.system(size: 28))
                    }
                    .padding(.top, 18)

                    Spacer().frame(height:42)

                    // Ticks once a second. Digits change instantly, no transition.
                    TimelineView(.periodic(from: .now, by: 1)) { ctx in
                        countdown(at: ctx.date)
                    }
                }
                .padding(12)
            }
            .frame(height: 220)
            .clipShape(RoundedRectangle(cornerRadius: 26))
            .overlay { RoundedRectangle(cornerRadius: 26).stroke(.white.opacity(0.14), lineWidth: 1) }
        }
    }

    private func countdown(at now: Date) -> some View {
        let s = max(0, Int(race.date.timeIntervalSince(now)))
        return HStack(spacing: 0) {
            countUnit(s / 86_400, "Days")
            colon
            countUnit((s % 86_400) / 3_600, "Hours")
            colon
            countUnit((s % 3_600) / 60, "Minutes")
            colon
            countUnit(s % 60, "Seconds")
        }
    }

    private func countUnit(_ value: Int, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(String(format: "%02d", value))
                .font(.system(size: 38, weight: .bold)).monospacedDigit().foregroundStyle(.white)
            Text(label).font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
        }
        .frame(maxWidth: .infinity)
    }

    private var colon: some View {
        VStack(spacing: 9) {
            Circle().fill(.white).frame(width: 5, height: 5)
            Circle().fill(.white).frame(width: 5, height: 5)
        }
        .offset(y: -9)
    }

    // MARK: race simulation widget

    private var raceSimulationWidget: some View {
        let circuit = tryOnStore.selectedCircuit
        let stints = tryOnStore.strategy.stints(totalLaps: circuit.totalLaps)

        return HButton(action: onStartSimulation) {
            ZStack(alignment: .leading) {
                F1.hudBackground

                CarShowcaseView(compound: tryOnStore.strategy.stintCompounds.first ?? .soft)
                    .frame(height: 196)
                    .offset(x: 54, y: 12)

                LinearGradient(
                    colors: [
                        F1.hudBackground.opacity(0.95),
                        F1.hudBackground.opacity(0.72),
                        F1.hudBackground.opacity(0.15)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .allowsHitTesting(false)

                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("FULL-SCREEN 3D RACE")
                            .font(.system(size: 9, weight: .black))
                            .tracking(1.4)
                    }
                    .foregroundStyle(F1.racingRed)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(F1.racingRed.opacity(0.16), in: Capsule())
                    .overlay(Capsule().stroke(F1.racingRed.opacity(0.45), lineWidth: 1))

                    VStack(alignment: .leading, spacing: 4) {
                        Text("RACE SIMULATION")
                            .font(.system(size: 22, weight: .black))
                            .foregroundStyle(.white)
                        Text("Race your current strategy at \(circuit.grandPrixName)")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.78))
                            .frame(maxWidth: 215, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: 4)

                    HStack(spacing: 10) {
                        HStack(spacing: 4) {
                            ForEach(stints) { stint in
                                TyreCompoundBadge(compound: stint.compound, size: 22)
                            }
                        }

                        Spacer()

                        HStack(spacing: 5) {
                            Image(systemName: "flag.checkered")
                                .font(.system(size: 10, weight: .bold))
                            Text("START SIMULATION")
                                .font(.system(size: 10, weight: .black))
                                .tracking(0.8)
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(F1.racingRed, in: Capsule())
                        .shadow(color: F1.racingRed.opacity(0.55), radius: 8)
                    }
                }
                .padding(18)
            }
            .frame(height: 196)
            .clipShape(RoundedRectangle(cornerRadius: 24))
            .overlay(
                RoundedRectangle(cornerRadius: 24)
                    .stroke(
                        LinearGradient(
                            colors: [F1.racingRed.opacity(0.65), .white.opacity(0.12)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1.2
                    )
            )
            .shadow(color: F1.racingRed.opacity(0.20), radius: 16, y: 6)
        }
        .buttonStyle(PressStyle())
    }

    // MARK: favourite driver

    /// Resolves the persisted ordered ids into drivers, de-duplicated and order-preserving.
    private var favouriteDrivers: [GPDriver] {
        var seen = Set<String>()
        let ids = favouriteDriverIDsRaw
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let drivers = ids.map { GPDriver.named($0) }.filter { seen.insert($0.id).inserted }
        return drivers.isEmpty ? [.named("LEC")] : drivers
    }

    /// Points and championship position come from the existing standings data source.
    private func standing(for driver: GPDriver) -> (points: Int, position: Int) {
        let index = StandingsView.table.firstIndex { $0.driver.id == driver.id }
        guard let index else { return (0, StandingsView.table.count + 1) }
        return (StandingsView.table[index].points, index + 1)
    }

    /// Deterministic recent finishing positions derived from the driver's model and standing.
    private func recentResults(for driver: GPDriver) -> [String] {
        let position = standing(for: driver).position
        let seed = Int(driver.number) ?? 7
        return (0..<5).map { k in
            let jitter = Int(flowRand(seed, 40 + k) * 9) - 4
            return "P\(min(max(position + jitter, 1), 20))"
        }
    }

    private var favouriteSection: some View {
        let drivers = favouriteDrivers
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "star.fill").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 22, height: 22).background(F1.red, in: RoundedRectangle(cornerRadius: 6))
                Text("FAVOURITE DRIVERS").font(.system(size: 15, weight: .medium)).tracking(2).foregroundStyle(.white)
                Spacer()
                HButton(feedback: .selection) {
                    showFavouriteSheet = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 10.5, weight: .bold))
                        Text("Edit")
                            .font(.system(size: 12, weight: .bold))
                    }
                    .foregroundStyle(F1.red)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(F1.red.opacity(0.14), in: Capsule())
                    .overlay(Capsule().stroke(F1.red.opacity(0.38), lineWidth: 1))
                }
                .buttonStyle(PressStyle())
            }

            TabView(selection: $selectedFavourite) {
                ForEach(Array(drivers.enumerated()), id: \.element.id) { index, driver in
                    favouriteCard(for: driver)
                        .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: 196)
            .onAppear { clampFavourite(to: drivers.count) }
            .onChange(of: drivers.count) { _, count in clampFavourite(to: count) }

            if drivers.count > 1 {
                pageIndicator(count: drivers.count)
            }
        }
    }

    private func clampFavourite(to count: Int) {
        selectedFavourite = min(max(selectedFavourite, 0), max(count - 1, 0))
    }

    /// Subtle dot indicator shown only when there is more than one favourite.
    private func pageIndicator(count: Int) -> some View {
        HStack(spacing: 6) {
            ForEach(0..<count, id: \.self) { index in
                Capsule()
                    .fill(index == selectedFavourite ? F1.red : Color.white.opacity(0.22))
                    .frame(width: index == selectedFavourite ? 16 : 6, height: 6)
                    .animation(.easeOut(duration: 0.2), value: selectedFavourite)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
    }

    private func favouriteCard(for driver: GPDriver) -> some View {
        let standing = standing(for: driver)
        let results = recentResults(for: driver)
        let palette = driver.teamPalette
        return ZStack(alignment: .topLeading) {
            LinearGradient(colors: [palette.backgroundTop, palette.backgroundBottom],
                           startPoint: .topTrailing, endPoint: .bottomLeading)

            Text(driver.number)
                .font(.system(size: 170, weight: .black)).foregroundStyle(palette.accent.opacity(0.16))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                .offset(x: 26, y: -4)

            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("#\(driver.number)").font(.system(size: 58, weight: .black)).foregroundStyle(.white)
                    Text(driver.full).font(.system(size: 18, weight: .bold)).foregroundStyle(.white)
                    HStack(spacing: 6) {
                        ForEach(Array(results.enumerated()), id: \.offset) { _, r in resultChip(r) }
                    }
                    .padding(.top, 2)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 10) {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("\(standing.points)")
                            .font(.system(size: 32, weight: .black, design: .monospaced))
                            .foregroundStyle(.white)
                        Text("PTS")
                            .font(.system(size: 12, weight: .black))
                            .tracking(1)
                            .foregroundStyle(palette.accent)
                    }

                    HStack(spacing: 6) {
                        Text("WDC STANDING")
                            .font(.system(size: 9, weight: .bold))
                            .tracking(1)
                            .foregroundStyle(F1.muted)
                        Text("P\(standing.position)")
                            .font(.system(size: 14, weight: .black, design: .monospaced))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(F1.surfaceHi, in: RoundedRectangle(cornerRadius: 6))
                    }
                }
            }
            .padding(16)
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(height: 196)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay {
            RoundedRectangle(cornerRadius: 24)
                .stroke(LinearGradient(colors: [palette.border, .white.opacity(0.08)],
                                       startPoint: .topTrailing, endPoint: .bottomLeading), lineWidth: 1)
        }
    }

    private var divider: some View {
        Rectangle().fill(.white.opacity(0.18)).frame(width: 1, height: 64)
    }

    private func stat(_ title: String, _ value: String, unit: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 9, weight: .medium)).tracking(1).foregroundStyle(F1.muted)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value).font(.system(size: 36, weight: .bold)).foregroundStyle(.white)
                if let unit { Text(unit).font(.system(size: 13)).foregroundStyle(F1.muted) }
            }
        }
    }

    private func resultChip(_ text: String) -> some View {
        let c: Color = {
            switch text {
            case "P1": return F1.gold
            case "P2": return Color(hex: "B8B8C4")
            case "P3": return F1.bronze
            default:   return Color(hex: "8A8A96")
            }
        }()
        return Text(text)
            .font(.system(size: 11, weight: .bold)).foregroundStyle(c)
            .frame(width: 30, height: 24)
            .background(c.opacity(0.16), in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(c.opacity(0.7), lineWidth: 1))
    }

    // MARK: news

    private var newsSection: some View {
        let previewItems = Array(NewsItem.sampleFeed.prefix(3))
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "newspaper")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(F1.red)
                    Text("Latest News")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(.white)
                }
                Spacer()
                HButton(feedback: .selection) {
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.9)) {
                        selectedArticle = nil
                        showAllNews = true
                    }
                } label: {
                    Text("See All")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(F1.red)
                }
                .buttonStyle(.plain)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(NewsItem.sampleFeed.prefix(6)) { item in
                        HButton(feedback: .impact(weight: .light)) {
                            withAnimation(.spring(response: 0.42, dampingFraction: 0.9)) {
                                selectedArticle = item
                                showAllNews = true
                            }
                        } label: {
                            EditorialNewsCard(item: item)
                                .containerRelativeFrame(.horizontal) { length, _ in
                                    max(length - 36, 200)
                                }
                        }
                        .buttonStyle(PressStyle())
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, 18)
            }
            .scrollTargetBehavior(.viewAligned)
            .padding(.horizontal, -18)
        }
    }

    private func newsRow(_ item: NewsItem) -> some View {
        HStack(spacing: 12) {
            NewsThumb(asset: item.asset, icon: item.icon, color: item.color)
                .frame(width: 62, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 3) {
                Text("\(item.source) · \(item.age) · Sample").font(.system(size: 10)).foregroundStyle(F1.muted)
                Text(item.title).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                    .lineLimit(2).multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.7))
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
        .contentShape(Rectangle())
    }
}

// MARK: Home pieces

struct ProfileAvatar: View {
    let initial: String
    let asset: String

    var body: some View {
        ZStack {
            LinearGradient(colors: [F1.red, Color(hex: "6E0A0F")], startPoint: .topLeading, endPoint: .bottomTrailing)
            Text(initial).font(.system(size: 20, weight: .black)).foregroundStyle(.white)
            Image(asset).resizable().scaledToFill()   // covers the initial when the asset exists
        }
        .frame(width: 44, height: 44)
        .clipShape(Circle())
        .overlay(Circle().stroke(.white.opacity(0.25), lineWidth: 1.5))
        .overlay(Circle().stroke(F1.red.opacity(0.55), lineWidth: 1).padding(-4))
    }
}

/// Clean red/charcoal/black gradient backdrop for the next-race countdown card.
struct RaceBackdrop: View {
    let circuit: GPCircuit

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "32090F"), Color(hex: "14141A"), Color(hex: "0C0C10")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            LinearGradient(
                colors: [.black.opacity(0.25), .clear, .black.opacity(0.55)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .drawingGroup()
    }
}

struct MiniSparkline: View {
    let data: [Double]
    let lo: Double
    let hi: Double
    let color: Color

    var body: some View {
        GeometryReader { g in
            Path { p in
                for (i, v) in data.enumerated() {
                    let pt = CGPoint(x: g.size.width * CGFloat(i) / CGFloat(max(data.count - 1, 1)),
                                     y: g.size.height * (1 - CGFloat((v - lo) / max(hi - lo, 1))))
                    if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                }
            }
            .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            .shadow(color: color.opacity(0.6), radius: 4)
        }
    }
}

>>>>>>> a8465e09837115a82c87016604c71738d774ef19
