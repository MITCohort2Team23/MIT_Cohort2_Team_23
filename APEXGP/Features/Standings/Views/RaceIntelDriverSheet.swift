//
//  RaceIntelDriverSheet.swift
//  f1
//
//  Stage 3: Visual Pit Wall Driver Selector sheet backed by the current
//  event entry list, with constructor filter chips, duplicate prevention,
//  and explicit Confirm & Next / Continue action.
//

import SwiftUI

struct RaceIntelDriverSheet: View {
    @Bindable var store: RaceIntelStore
    let slot: PodiumSlot
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    @State private var selectedTeam: String = "All"
    @State private var pendingDriver: RaceIntelEntryDriver?

    private var teams: [String] {
        let unique = Set(store.entryList.map(\.team)).sorted()
        return ["All"] + unique
    }

    private var filteredDrivers: [RaceIntelEntryDriver] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return store.entryList.filter { driver in
            let teamMatches = selectedTeam == "All" || driver.team == selectedTeam
            guard teamMatches else { return false }
            guard !query.isEmpty else { return true }
            return driver.fullName.localizedCaseInsensitiveContains(query)
                || driver.team.localizedCaseInsensitiveContains(query)
                || driver.id.localizedCaseInsensitiveContains(query)
                || driver.number.localizedCaseInsensitiveContains(query)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if store.isLoadingEntryList && store.entryList.isEmpty {
                    ProgressView("Loading event entry list…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if store.entryList.isEmpty {
                    ContentUnavailableView(
                        "Entry List Unavailable",
                        systemImage: "person.3.slash",
                        description: Text(store.entryListError ?? "No verified drivers are available for this event.")
                    )
                } else {
                    constructorFilterBar
                    pitWallGrid
                    confirmBar
                }
            }
            .background(F1.background.ignoresSafeArea())
            .navigationTitle("Pit Wall · \(slot.label)")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $searchText, prompt: "Search driver, team, or #")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                if store.driver(for: slot) != nil {
                    ToolbarItem(placement: .destructiveAction) {
                        Button("Clear") {
                            store.clearSlot(slot)
                            dismiss()
                        }
                    }
                }
            }
            .onAppear {
                pendingDriver = store.driver(for: slot)
            }
        }
        .preferredColorScheme(.dark)
    }

    private var constructorFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(teams, id: \.self) { team in
                    let active = selectedTeam == team
                    Button {
                        selectedTeam = team
                    } label: {
                        Text(team)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(active ? .white : F1.muted)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(active ? F1.red : F1.surface, in: Capsule())
                            .overlay(Capsule().stroke(Color.white.opacity(active ? 0.25 : 0.08), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    private var pitWallGrid: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 10) {
                Text("ENTRY LIST · \(store.entryListSource.rawValue.uppercased())")
                    .font(.caption2.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(F1.muted)
                    .padding(.horizontal, 16)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    ForEach(filteredDrivers) { driver in
                        pitWallCard(driver)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
            }
        }
    }

    private func pitWallCard(_ driver: RaceIntelEntryDriver) -> some View {
        let assigned = store.assignedSlot(for: driver)
        let isUsedElsewhere = assigned != nil && assigned != slot
        let isSelected = pendingDriver?.id == driver.id

        return Button {
            pendingDriver = driver
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("#\(driver.number)")
                        .font(.caption.weight(.black).monospacedDigit())
                        .foregroundStyle(driver.color)
                    Spacer()
                    if let assigned, assigned != slot {
                        Text(assigned.label)
                            .font(.caption2.weight(.black).monospaced())
                            .foregroundStyle(F1.muted)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(F1.background, in: Capsule())
                    } else if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(F1.green)
                    } else {
                        Text(driver.id)
                            .font(.caption2.weight(.bold).monospaced())
                            .foregroundStyle(F1.muted)
                    }
                }

                RoundedRectangle(cornerRadius: 2)
                    .fill(driver.color)
                    .frame(height: 3)

                HStack(spacing: 10) {
                    driverAvatar(driver)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(driver.firstName)
                            .font(.caption)
                            .foregroundStyle(F1.muted)
                        Text(driver.lastName.isEmpty ? driver.fullName : driver.lastName)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(isUsedElsewhere ? F1.muted : .white)
                            .lineLimit(1)
                        Text(driver.team)
                            .font(.caption2)
                            .foregroundStyle(F1.muted)
                            .lineLimit(1)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isSelected ? F1.surfaceHi : F1.surface,
                in: RoundedRectangle(cornerRadius: 14, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(
                        isSelected ? driver.color : Color.white.opacity(0.08),
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
            .opacity(isUsedElsewhere ? 0.45 : 1.0)
        }
        .buttonStyle(.plain)
        .disabled(isUsedElsewhere)
    }

    @ViewBuilder
    private func driverAvatar(_ driver: RaceIntelEntryDriver) -> some View {
        ZStack {
            Circle()
                .fill(driver.color.opacity(0.18))
            Text(String(driver.id.prefix(3)))
                .font(.caption2.weight(.black).monospaced())
                .foregroundStyle(driver.color)
            Image(driver.firstName)
                .resizable()
                .scaledToFill()
        }
        .frame(width: 34, height: 34)
        .clipShape(Circle())
        .overlay(Circle().stroke(driver.color.opacity(0.65), lineWidth: 1.5))
    }

    private var confirmBar: some View {
        VStack(spacing: 0) {
            Divider().overlay(Color.white.opacity(0.08))
            Button {
                if let pendingDriver {
                    store.selectDriver(pendingDriver, for: slot)
                }
                dismiss()
            } label: {
                HStack {
                    Text(pendingDriver == nil
                         ? "Select a Driver for \(slot.label)"
                         : "Confirm \(pendingDriver!.id) for \(slot.label)")
                        .font(.subheadline.weight(.bold))
                    Spacer()
                    Image(systemName: "arrow.right")
                        .font(.subheadline.weight(.bold))
                }
                .foregroundStyle(.white)
                .padding(14)
                .background(
                    pendingDriver != nil ? F1.red : F1.surfaceHi,
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
            }
            .buttonStyle(.plain)
            .disabled(pendingDriver == nil)
            .padding(16)
        }
        .background(F1.background)
    }
}
