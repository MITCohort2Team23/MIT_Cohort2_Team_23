<<<<<<< HEAD
import SwiftUI

struct ScheduleRaceResultView: View {
    let race: Race
    @Environment(\.dismiss) private var dismiss

    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.timeZone = TimeZone(identifier: "Asia/Kolkata") ?? TimeZone(secondsFromGMT: 19_800)!
        df.dateFormat = "d MMMM yyyy"
        return df
    }()

    private var result: ScheduleRaceResult? {
        ScheduleRaceResultCatalog.result(for: race)
    }

    var body: some View {
        ZStack {
            Backdrop()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    header

                    if let result {
                        podiumSection(result)
                        if let gainer = result.biggestGainer, gainer.positionsGained > 0 {
                            biggestGainerSection(gainer)
                        }
                        if let dotd = result.driverOfTheDay {
                            driverOfTheDaySection(dotd)
                        }
                        fastestLapSection(result)
                        weatherSection(result.weather)
                        highlightsSection
                    } else {
                        Text("Official race results are not yet available for this Grand Prix.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(F1.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 28)
                            .flowCard(radius: 18)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
        }
    }

    // MARK: - Top Section

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("ROUND \(race.round)  ·  \(Self.dateFormatter.string(from: race.date).uppercased())")
                    .font(.system(size: 10, weight: .black))
                    .tracking(1.2)
                    .foregroundStyle(F1.red)
                Text(race.circuit.name.uppercased())
                    .font(.system(size: 24, weight: .black))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(race.circuit.flag) \(race.circuit.place)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(F1.muted)
            }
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
    }

    // MARK: - A. Podium

    private func podiumSection(_ result: ScheduleRaceResult) -> some View {
        let p1 = result.podium.first(where: { $0.position == 1 })
        let p2 = result.podium.first(where: { $0.position == 2 })
        let p3 = result.podium.first(where: { $0.position == 3 })

        return VStack(alignment: .leading, spacing: 12) {
            SectionTitle("PODIUM")
            HStack(alignment: .bottom, spacing: 10) {
                if let p2 {
                    podiumCard(p2, accent: Color(hex: "C0C0C0"), isWinner: false)
                }
                if let p1 {
                    podiumCard(p1, accent: Color(hex: "FFD700"), isWinner: true)
                }
                if let p3 {
                    podiumCard(p3, accent: Color(hex: "CD7F32"), isWinner: false)
                }
            }
        }
    }

    private func podiumCard(_ finisher: PodiumFinisher, accent: Color, isWinner: Bool) -> some View {
        VStack(spacing: 8) {
            Text(positionLabel(finisher.position))
                .font(.system(size: isWinner ? 18 : 15, weight: .black, design: .monospaced))
                .foregroundStyle(accent)

            Text(finisher.driverName)
                .font(.system(size: isWinner ? 14 : 12, weight: .bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)

            Text(finisher.teamName)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(F1.muted)
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, isWinner ? 18 : 14)
        .frame(maxWidth: .infinity)
        .frame(minHeight: isWinner ? 132 : 112)
        .background(
            LinearGradient(
                colors: [accent.opacity(isWinner ? 0.18 : 0.10), F1.surface],
                startPoint: .top,
                endPoint: .bottom
            ),
            in: RoundedRectangle(cornerRadius: 18)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(accent.opacity(isWinner ? 0.6 : 0.3), lineWidth: isWinner ? 1.5 : 1)
        )
    }

    private func positionLabel(_ pos: Int) -> String {
        switch pos {
        case 1: return "1ST"
        case 2: return "2ND"
        case 3: return "3RD"
        default: return "\(pos)TH"
        }
    }

    // MARK: - B. Biggest Position Gainer

    private func biggestGainerSection(_ gainer: PositionGainer) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("BIGGEST POSITION GAINER")
            HStack(spacing: 12) {
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(F1.green)
                    .frame(width: 38, height: 38)
                    .background(F1.green.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 2) {
                    Text(gainer.driverName)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                    Text(gainer.teamName)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(F1.muted)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("+\(gainer.positionsGained)")
                        .font(.system(size: 18, weight: .black, design: .monospaced))
                        .foregroundStyle(F1.green)
                    Text("P\(gainer.gridPosition) → P\(gainer.finishPosition)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(F1.muted)
                }
            }
            .padding(14)
            .flowCard(radius: 18)
        }
    }

    // MARK: - C. Driver of the Day

    private func driverOfTheDaySection(_ dotd: DriverOfTheDayInfo) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("DRIVER OF THE DAY")
            HStack(spacing: 12) {
                Image(systemName: "star.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(F1.yellow)
                    .frame(width: 38, height: 38)
                    .background(F1.yellow.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 2) {
                    Text(dotd.driverName)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                    Text(dotd.teamName)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(F1.muted)
                }

                Spacer()

                Text("FAN VOTE")
                    .font(.system(size: 9, weight: .black))
                    .tracking(0.8)
                    .foregroundStyle(F1.yellow)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(F1.yellow.opacity(0.14), in: Capsule())
            }
            .padding(14)
            .flowCard(radius: 18)
        }
    }

    // MARK: - D. Fastest Lap

    private func fastestLapSection(_ result: ScheduleRaceResult) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("FASTEST LAP")
            HStack(spacing: 12) {
                Image(systemName: "stopwatch.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(F1.purple)
                    .frame(width: 38, height: 38)
                    .background(F1.purple.opacity(0.16), in: RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 2) {
                    Text(result.fastestLapDriver)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Text(result.fastestLapTeam())
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(F1.muted)
                }

                Spacer()

                Text(result.fastestLapTime)
                    .font(.system(size: 18, weight: .black, design: .monospaced))
                    .foregroundStyle(F1.purple)
            }
            .padding(14)
            .flowCard(radius: 18)
        }
    }

    // MARK: - E. Weather Information

    private func weatherSection(_ weather: RaceWeatherInfo?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("WEATHER")
            if let weather {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Image(systemName: weather.symbolName)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(F1.yellow)
                        Text("\(weather.airTempC)°C Air Temperature")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                        Spacer()
                        Text(weather.condition)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(F1.muted)
                    }
                    HStack(spacing: 16) {
                        if let track = weather.trackTempC {
                            Text("Track: \(track)°C")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(F1.muted)
                        }
                        if let rain = weather.rainfallPercent {
                            Text("Rain: \(rain)%")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(F1.muted)
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .flowCard(radius: 18)
            } else {
                HStack(spacing: 10) {
                    Image(systemName: "cloud.sun")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(F1.muted)
                    Text("Historical race-day weather data unavailable for this Grand Prix.")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(F1.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .flowCard(radius: 18)
            }
        }
    }

    // MARK: - F. Race Highlights

    private var highlightsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("RACE HIGHLIGHTS")
            if let url = ScheduleRaceResultCatalog.highlightsURL(for: race) {
                Link(destination: url) {
                    HStack(spacing: 12) {
                        Image(systemName: "play.rectangle.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(F1.red)
                            .frame(width: 38, height: 38)
                            .background(F1.red.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Watch Race Highlights")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                            Text("Official Formula 1 YouTube")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(F1.muted)
                        }

                        Spacer()

                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(F1.muted)
                    }
                    .padding(14)
                    .flowCard(radius: 18)
                }
                .buttonStyle(PressStyle())
            } else {
                Text("Official race highlights unavailable.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(F1.muted)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .flowCard(radius: 18)
            }
        }
    }
}
=======
import SwiftUI

struct ScheduleRaceResultView: View {
    let race: Race
    @Environment(\.dismiss) private var dismiss

    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.timeZone = TimeZone(identifier: "Asia/Kolkata") ?? TimeZone(secondsFromGMT: 19_800)!
        df.dateFormat = "d MMMM yyyy"
        return df
    }()

    private var result: ScheduleRaceResult? {
        ScheduleRaceResultCatalog.result(for: race)
    }

    var body: some View {
        ZStack {
            Backdrop()
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 20) {
                    header

                    if let result {
                        podiumSection(result)
                        if let gainer = result.biggestGainer, gainer.positionsGained > 0 {
                            biggestGainerSection(gainer)
                        }
                        if let dotd = result.driverOfTheDay {
                            driverOfTheDaySection(dotd)
                        }
                        fastestLapSection(result)
                        weatherSection(result.weather)
                        highlightsSection
                    } else {
                        Text("Official race results are not yet available for this Grand Prix.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(F1.muted)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 28)
                            .flowCard(radius: 18)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 14)
                .padding(.bottom, 28)
            }
        }
    }

    // MARK: - Top Section

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("ROUND \(race.round)  ·  \(Self.dateFormatter.string(from: race.date).uppercased())")
                    .font(.system(size: 10, weight: .black))
                    .tracking(1.2)
                    .foregroundStyle(F1.red)
                Text(race.circuit.name.uppercased())
                    .font(.system(size: 24, weight: .black))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text("\(race.circuit.flag) \(race.circuit.place)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(F1.muted)
            }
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
    }

    // MARK: - A. Podium

    private func podiumSection(_ result: ScheduleRaceResult) -> some View {
        let p1 = result.podium.first(where: { $0.position == 1 })
        let p2 = result.podium.first(where: { $0.position == 2 })
        let p3 = result.podium.first(where: { $0.position == 3 })

        return VStack(alignment: .leading, spacing: 12) {
            SectionTitle("PODIUM")
            HStack(alignment: .bottom, spacing: 10) {
                if let p2 {
                    podiumCard(p2, accent: Color(hex: "C0C0C0"), isWinner: false)
                }
                if let p1 {
                    podiumCard(p1, accent: Color(hex: "FFD700"), isWinner: true)
                }
                if let p3 {
                    podiumCard(p3, accent: Color(hex: "CD7F32"), isWinner: false)
                }
            }
        }
    }

    private func podiumCard(_ finisher: PodiumFinisher, accent: Color, isWinner: Bool) -> some View {
        VStack(spacing: 8) {
            Text(positionLabel(finisher.position))
                .font(.system(size: isWinner ? 18 : 15, weight: .black, design: .monospaced))
                .foregroundStyle(accent)

            Text(finisher.driverName)
                .font(.system(size: isWinner ? 14 : 12, weight: .bold))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)

            Text(finisher.teamName)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(F1.muted)
                .multilineTextAlignment(.center)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, isWinner ? 18 : 14)
        .frame(maxWidth: .infinity)
        .frame(minHeight: isWinner ? 132 : 112)
        .background(
            LinearGradient(
                colors: [accent.opacity(isWinner ? 0.18 : 0.10), F1.surface],
                startPoint: .top,
                endPoint: .bottom
            ),
            in: RoundedRectangle(cornerRadius: 18)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(accent.opacity(isWinner ? 0.6 : 0.3), lineWidth: isWinner ? 1.5 : 1)
        )
    }

    private func positionLabel(_ pos: Int) -> String {
        switch pos {
        case 1: return "1ST"
        case 2: return "2ND"
        case 3: return "3RD"
        default: return "\(pos)TH"
        }
    }

    // MARK: - B. Biggest Position Gainer

    private func biggestGainerSection(_ gainer: PositionGainer) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("BIGGEST POSITION GAINER")
            HStack(spacing: 12) {
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(F1.green)
                    .frame(width: 38, height: 38)
                    .background(F1.green.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 2) {
                    Text(gainer.driverName)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                    Text(gainer.teamName)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(F1.muted)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    Text("+\(gainer.positionsGained)")
                        .font(.system(size: 18, weight: .black, design: .monospaced))
                        .foregroundStyle(F1.green)
                    Text("P\(gainer.gridPosition) → P\(gainer.finishPosition)")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundStyle(F1.muted)
                }
            }
            .padding(14)
            .flowCard(radius: 18)
        }
    }

    // MARK: - C. Driver of the Day

    private func driverOfTheDaySection(_ dotd: DriverOfTheDayInfo) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("DRIVER OF THE DAY")
            HStack(spacing: 12) {
                Image(systemName: "star.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(F1.yellow)
                    .frame(width: 38, height: 38)
                    .background(F1.yellow.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 2) {
                    Text(dotd.driverName)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                    Text(dotd.teamName)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(F1.muted)
                }

                Spacer()

                Text("FAN VOTE")
                    .font(.system(size: 9, weight: .black))
                    .tracking(0.8)
                    .foregroundStyle(F1.yellow)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(F1.yellow.opacity(0.14), in: Capsule())
            }
            .padding(14)
            .flowCard(radius: 18)
        }
    }

    // MARK: - D. Fastest Lap

    private func fastestLapSection(_ result: ScheduleRaceResult) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("FASTEST LAP")
            HStack(spacing: 12) {
                Image(systemName: "stopwatch.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(F1.purple)
                    .frame(width: 38, height: 38)
                    .background(F1.purple.opacity(0.16), in: RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 2) {
                    Text(result.fastestLapDriver)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Text(result.fastestLapTeam())
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(F1.muted)
                }

                Spacer()

                Text(result.fastestLapTime)
                    .font(.system(size: 18, weight: .black, design: .monospaced))
                    .foregroundStyle(F1.purple)
            }
            .padding(14)
            .flowCard(radius: 18)
        }
    }

    // MARK: - E. Weather Information

    private func weatherSection(_ weather: RaceWeatherInfo?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("WEATHER")
            if let weather {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Image(systemName: weather.symbolName)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(F1.yellow)
                        Text("\(weather.airTempC)°C Air Temperature")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(.white)
                        Spacer()
                        Text(weather.condition)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(F1.muted)
                    }
                    HStack(spacing: 16) {
                        if let track = weather.trackTempC {
                            Text("Track: \(track)°C")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(F1.muted)
                        }
                        if let rain = weather.rainfallPercent {
                            Text("Rain: \(rain)%")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(F1.muted)
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .flowCard(radius: 18)
            } else {
                HStack(spacing: 10) {
                    Image(systemName: "cloud.sun")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(F1.muted)
                    Text("Historical race-day weather data unavailable for this Grand Prix.")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(F1.muted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .flowCard(radius: 18)
            }
        }
    }

    // MARK: - F. Race Highlights

    private var highlightsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle("RACE HIGHLIGHTS")
            if let url = ScheduleRaceResultCatalog.highlightsURL(for: race) {
                Link(destination: url) {
                    HStack(spacing: 12) {
                        Image(systemName: "play.rectangle.fill")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(F1.red)
                            .frame(width: 38, height: 38)
                            .background(F1.red.opacity(0.15), in: RoundedRectangle(cornerRadius: 12))

                        VStack(alignment: .leading, spacing: 2) {
                            Text("Watch Race Highlights")
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                            Text("Official Formula 1 YouTube")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(F1.muted)
                        }

                        Spacer()

                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(F1.muted)
                    }
                    .padding(14)
                    .flowCard(radius: 18)
                }
                .buttonStyle(PressStyle())
            } else {
                Text("Official race highlights unavailable.")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(F1.muted)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .flowCard(radius: 18)
            }
        }
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
