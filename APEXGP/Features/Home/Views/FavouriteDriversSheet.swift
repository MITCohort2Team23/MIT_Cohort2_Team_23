<<<<<<< HEAD
//
//  FavouriteDriversSheet.swift
//  f1
//
//  Multi-driver favourites picker & order manager for the Home screen's
//  swipeable Favourite Drivers cards. Keeps the app's original F1 Red theme intact.
//

import SwiftUI

struct FavouriteDriversSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var favouriteDriverIDsRaw: String
    @State private var searchText = ""

    private var favouriteDrivers: [GPDriver] {
        var seen = Set<String>()
        let ids = favouriteDriverIDsRaw
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let drivers = ids.map { GPDriver.named($0) }.filter { seen.insert($0.id).inserted }
        return drivers.isEmpty ? [.named("LEC")] : drivers
    }

    private var filteredRoster: [GPDriver] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return GPDriver.roster }
        return GPDriver.roster.filter {
            $0.full.lowercased().contains(query) ||
            $0.team.lowercased().contains(query) ||
            $0.id.lowercased().contains(query) ||
            $0.number.contains(query)
        }
    }

    private func isFavourite(_ driver: GPDriver) -> Bool {
        favouriteDrivers.contains { $0.id == driver.id }
    }

    private func toggleFavourite(_ driver: GPDriver) {
        var ids = favouriteDrivers.map(\.id)
        if let idx = ids.firstIndex(of: driver.id) {
            guard ids.count > 1 else { return }
            ids.remove(at: idx)
        } else {
            ids.append(driver.id)
        }
        favouriteDriverIDsRaw = ids.joined(separator: ",")
    }

    private func moveToFirst(_ driver: GPDriver) {
        var ids = favouriteDrivers.map(\.id)
        ids.removeAll { $0 == driver.id }
        ids.insert(driver.id, at: 0)
        favouriteDriverIDsRaw = ids.joined(separator: ",")
    }

    private func removeFavourite(_ driver: GPDriver) {
        var ids = favouriteDrivers.map(\.id)
        guard ids.count > 1 else { return }
        ids.removeAll { $0 == driver.id }
        favouriteDriverIDsRaw = ids.joined(separator: ",")
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Backdrop()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        orderedFavouritesSection
                        gridRosterSection
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Favourite Drivers")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HButton(feedback: .selection) {
                        dismiss()
                    } label: {
                        Text("Done")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(F1.red)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Ordered Favourites

    private var orderedFavouritesSection: some View {
        let favs = favouriteDrivers

        return VStack(alignment: .leading, spacing: 10) {
            Text("YOUR FAVOURITES (\(favs.count))")
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .tracking(1.4)
                .foregroundStyle(F1.muted)

            VStack(spacing: 8) {
                ForEach(Array(favs.enumerated()), id: \.element.id) { index, driver in
                    let accent = driver.teamPalette.accent

                    HStack(spacing: 10) {
                        Text("\(index + 1)")
                            .font(.system(size: 12, weight: .black, design: .monospaced))
                            .foregroundStyle(index == 0 ? F1.red : F1.muted)
                            .frame(width: 18)

                        RoundedRectangle(cornerRadius: 2)
                            .fill(accent)
                            .frame(width: 3.5, height: 28)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(driver.full)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                            Text("#\(driver.number) · \(driver.team)")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(F1.muted)
                        }

                        Spacer(minLength: 4)

                        if index > 0 {
                            HButton(feedback: .selection) {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                    moveToFirst(driver)
                                }
                            } label: {
                                HStack(spacing: 3) {
                                    Image(systemName: "arrow.up.to.line")
                                        .font(.system(size: 9.5, weight: .bold))
                                    Text("#1")
                                        .font(.system(size: 10, weight: .black, design: .monospaced))
                                }
                                .foregroundStyle(.white.opacity(0.85))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(Color.white.opacity(0.10), in: Capsule())
                            }
                            .buttonStyle(PressStyle())
                        }

                        if favs.count > 1 {
                            HButton(feedback: .impact(weight: .light)) {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                    removeFavourite(driver)
                                }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(F1.muted)
                                    .frame(width: 26, height: 26)
                                    .background(Color.white.opacity(0.08), in: Circle())
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(F1.surface, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(accent.opacity(index == 0 ? 0.45 : 0.16), lineWidth: 1)
                    )
                }
            }
        }
    }

    // MARK: - Full Grid Multi-Select Picker

    private var gridRosterSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ALL DRIVERS · TAP TO ADD OR REMOVE")
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .tracking(1.4)
                .foregroundStyle(F1.muted)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(F1.muted)
                TextField("Search driver or team…", text: $searchText)
                    .font(.system(size: 14))
                    .foregroundStyle(.white)
                    .autocorrectionDisabled()
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(F1.muted)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(F1.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.10), lineWidth: 1))

            LazyVStack(spacing: 7) {
                ForEach(filteredRoster) { driver in
                    let fav = isFavourite(driver)
                    let accent = driver.teamPalette.accent

                    HButton(feedback: .selection) {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            toggleFavourite(driver)
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Text("#\(driver.number)")
                                .font(.system(size: 13, weight: .black, design: .monospaced))
                                .foregroundStyle(accent)
                                .frame(width: 34, alignment: .leading)

                            RoundedRectangle(cornerRadius: 2)
                                .fill(accent)
                                .frame(width: 3, height: 24)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(driver.full)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(.white)
                                Text(driver.team)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(F1.muted)
                            }

                            Spacer()

                            Image(systemName: fav ? "star.fill" : "plus.circle")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(fav ? accent : F1.muted)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            fav ? accent.opacity(0.12) : F1.surface.opacity(0.75),
                            in: RoundedRectangle(cornerRadius: 13)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 13)
                                .stroke(fav ? accent.opacity(0.45) : .white.opacity(0.07), lineWidth: 1)
                        )
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
    }
}
=======
//
//  FavouriteDriversSheet.swift
//  f1
//
//  Multi-driver favourites picker & order manager for the Home screen's
//  swipeable Favourite Drivers cards. Keeps the app's original F1 Red theme intact.
//

import SwiftUI

struct FavouriteDriversSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var favouriteDriverIDsRaw: String
    @State private var searchText = ""

    private var favouriteDrivers: [GPDriver] {
        var seen = Set<String>()
        let ids = favouriteDriverIDsRaw
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let drivers = ids.map { GPDriver.named($0) }.filter { seen.insert($0.id).inserted }
        return drivers.isEmpty ? [.named("LEC")] : drivers
    }

    private var filteredRoster: [GPDriver] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return GPDriver.roster }
        return GPDriver.roster.filter {
            $0.full.lowercased().contains(query) ||
            $0.team.lowercased().contains(query) ||
            $0.id.lowercased().contains(query) ||
            $0.number.contains(query)
        }
    }

    private func isFavourite(_ driver: GPDriver) -> Bool {
        favouriteDrivers.contains { $0.id == driver.id }
    }

    private func toggleFavourite(_ driver: GPDriver) {
        var ids = favouriteDrivers.map(\.id)
        if let idx = ids.firstIndex(of: driver.id) {
            guard ids.count > 1 else { return }
            ids.remove(at: idx)
        } else {
            ids.append(driver.id)
        }
        favouriteDriverIDsRaw = ids.joined(separator: ",")
    }

    private func moveToFirst(_ driver: GPDriver) {
        var ids = favouriteDrivers.map(\.id)
        ids.removeAll { $0 == driver.id }
        ids.insert(driver.id, at: 0)
        favouriteDriverIDsRaw = ids.joined(separator: ",")
    }

    private func removeFavourite(_ driver: GPDriver) {
        var ids = favouriteDrivers.map(\.id)
        guard ids.count > 1 else { return }
        ids.removeAll { $0 == driver.id }
        favouriteDriverIDsRaw = ids.joined(separator: ",")
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Backdrop()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        orderedFavouritesSection
                        gridRosterSection
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
                    .padding(.bottom, 28)
                }
            }
            .navigationTitle("Favourite Drivers")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HButton(feedback: .selection) {
                        dismiss()
                    } label: {
                        Text("Done")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(F1.red)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Ordered Favourites

    private var orderedFavouritesSection: some View {
        let favs = favouriteDrivers

        return VStack(alignment: .leading, spacing: 10) {
            Text("YOUR FAVOURITES (\(favs.count))")
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .tracking(1.4)
                .foregroundStyle(F1.muted)

            VStack(spacing: 8) {
                ForEach(Array(favs.enumerated()), id: \.element.id) { index, driver in
                    let accent = driver.teamPalette.accent

                    HStack(spacing: 10) {
                        Text("\(index + 1)")
                            .font(.system(size: 12, weight: .black, design: .monospaced))
                            .foregroundStyle(index == 0 ? F1.red : F1.muted)
                            .frame(width: 18)

                        RoundedRectangle(cornerRadius: 2)
                            .fill(accent)
                            .frame(width: 3.5, height: 28)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(driver.full)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundStyle(.white)
                            Text("#\(driver.number) · \(driver.team)")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(F1.muted)
                        }

                        Spacer(minLength: 4)

                        if index > 0 {
                            HButton(feedback: .selection) {
                                withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
                                    moveToFirst(driver)
                                }
                            } label: {
                                HStack(spacing: 3) {
                                    Image(systemName: "arrow.up.to.line")
                                        .font(.system(size: 9.5, weight: .bold))
                                    Text("#1")
                                        .font(.system(size: 10, weight: .black, design: .monospaced))
                                }
                                .foregroundStyle(.white.opacity(0.85))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(Color.white.opacity(0.10), in: Capsule())
                            }
                            .buttonStyle(PressStyle())
                        }

                        if favs.count > 1 {
                            HButton(feedback: .impact(weight: .light)) {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                    removeFavourite(driver)
                                }
                            } label: {
                                Image(systemName: "xmark")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(F1.muted)
                                    .frame(width: 26, height: 26)
                                    .background(Color.white.opacity(0.08), in: Circle())
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(F1.surface, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(accent.opacity(index == 0 ? 0.45 : 0.16), lineWidth: 1)
                    )
                }
            }
        }
    }

    // MARK: - Full Grid Multi-Select Picker

    private var gridRosterSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("ALL DRIVERS · TAP TO ADD OR REMOVE")
                .font(.system(size: 11, weight: .black, design: .monospaced))
                .tracking(1.4)
                .foregroundStyle(F1.muted)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(F1.muted)
                TextField("Search driver or team…", text: $searchText)
                    .font(.system(size: 14))
                    .foregroundStyle(.white)
                    .autocorrectionDisabled()
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(F1.muted)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(F1.surface, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.10), lineWidth: 1))

            LazyVStack(spacing: 7) {
                ForEach(filteredRoster) { driver in
                    let fav = isFavourite(driver)
                    let accent = driver.teamPalette.accent

                    HButton(feedback: .selection) {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                            toggleFavourite(driver)
                        }
                    } label: {
                        HStack(spacing: 10) {
                            Text("#\(driver.number)")
                                .font(.system(size: 13, weight: .black, design: .monospaced))
                                .foregroundStyle(accent)
                                .frame(width: 34, alignment: .leading)

                            RoundedRectangle(cornerRadius: 2)
                                .fill(accent)
                                .frame(width: 3, height: 24)

                            VStack(alignment: .leading, spacing: 1) {
                                Text(driver.full)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(.white)
                                Text(driver.team)
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(F1.muted)
                            }

                            Spacer()

                            Image(systemName: fav ? "star.fill" : "plus.circle")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(fav ? accent : F1.muted)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            fav ? accent.opacity(0.12) : F1.surface.opacity(0.75),
                            in: RoundedRectangle(cornerRadius: 13)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 13)
                                .stroke(fav ? accent.opacity(0.45) : .white.opacity(0.07), lineWidth: 1)
                        )
                    }
                    .buttonStyle(PressStyle())
                }
            }
        }
    }
}
>>>>>>> a8465e09837115a82c87016604c71738d774ef19
