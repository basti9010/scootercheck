import SwiftUI

/// Fahrzeugdatenbank aus Prüfprotokollen — Suche, Filter, Sortierung.
struct FahrzeugeOverviewView: View {
    var onOpenAkte: (ProtocolHistoryStore.Entry) -> Void

    @ObservedObject private var history = ProtocolHistoryStore.shared
    @State private var searchText = ""
    @State private var sort: VehicleSortOption = .lastInvestigated
    @State private var filter = VehicleListFilter.default
    @State private var selectedVehicle: DocumentedVehicle?

    private var allVehicles: [DocumentedVehicle] {
        VehicleCatalog.build(from: history.entries)
    }

    private var visibleVehicles: [DocumentedVehicle] {
        let searched = allVehicles.filter { vehicle in
            VehicleSearch.matches(
                vehicle: vehicle,
                entries: entries(for: vehicle),
                query: searchText,
                loadSession: { history.loadSession(id: $0) }
            )
        }
        return VehicleSearch.apply(sort: sort, filter: filter, to: searched)
    }

    private var manufacturers: [String] {
        Array(Set(allVehicles.map(\.manufacturerLabel))).sorted()
    }

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        NavigationStack {
            List {
                headerSection
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 8, trailing: 0))
                    .listRowSeparator(.hidden)

                if visibleVehicles.isEmpty {
                    emptyState
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(visibleVehicles) { vehicle in
                        Button {
                            selectedVehicle = vehicle
                        } label: {
                            vehicleRow(vehicle)
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Theme.card)
                        .listRowSeparatorTint(Theme.border)
                    }
                }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
            .navigationDestination(item: $selectedVehicle) { vehicle in
                VehicleDetailView(vehicle: vehicle, onOpenAkte: onOpenAkte)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: Theme.Space.md) {
            Image(systemName: "bicycle")
                .font(.system(size: 36))
                .foregroundStyle(Theme.textMuted)
            Text(searchText.isEmpty ? "Noch keine Fahrzeuge" : "Kein Treffer")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
            Text(
                searchText.isEmpty
                    ? "Nach einer erfolgreichen Scooter-Auslese erscheinen Fahrzeuge hier."
                    : "Suchbegriff oder Filter anpassen."
            )
            .font(Theme.secondary)
            .foregroundStyle(Theme.textSecondary)
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Space.section)
        .padding(.horizontal, Theme.Space.page)
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            PageTitle(text: "Fahrzeuge")
            Text("Aus gespeicherten Prüfprotokollen — keine separate Datenbank.")
                .font(Theme.secondary)
                .foregroundStyle(Theme.textSecondary)

            HStack(spacing: Theme.Space.sm) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Theme.textMuted)
                TextField("Suche (Name, Kennzeichen, SN, VIN, Modell …)", text: $searchText)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .foregroundStyle(Theme.textPrimary)
            }
            .padding(Theme.Space.md)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                    .stroke(Theme.border, lineWidth: Theme.Control.hairline)
            )

            HStack(spacing: Theme.Space.sm) {
                Menu {
                    Picker("Sortierung", selection: $sort) {
                        ForEach(VehicleSortOption.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                } label: {
                    Label(sort.title, systemImage: "arrow.up.arrow.down")
                        .font(Theme.buttonSecondary)
                        .foregroundStyle(Theme.accent)
                }

                Menu {
                    Section("Hersteller") {
                        Button("Alle Hersteller") { filter.manufacturer = nil }
                        ForEach(manufacturers, id: \.self) { m in
                            Button(m) { filter.manufacturer = m }
                        }
                    }
                    Section("Modellfamilie") {
                        Button("Alle Modelle") { filter.modelFamily = nil }
                        ForEach(ScooterFamily.allCases, id: \.self) { family in
                            Button(family.title) { filter.modelFamily = family }
                        }
                    }
                    Section("Letztes Urteil") {
                        Button("Alle Urteile") { filter.lastVerdict = nil }
                        ForEach(VerdictLevel.allCases, id: \.self) { v in
                            Button(v.label) { filter.lastVerdict = v }
                        }
                    }
                    Section("Mindestanzahl") {
                        Button("≥ 1") { filter.minimumInvestigationCount = 1 }
                        Button("≥ 2") { filter.minimumInvestigationCount = 2 }
                        Button("≥ 3") { filter.minimumInvestigationCount = 3 }
                    }
                } label: {
                    Label("Filter", systemImage: "line.3.horizontal.decrease.circle")
                        .font(Theme.buttonSecondary)
                        .foregroundStyle(Theme.accent)
                }

                Spacer(minLength: 0)
                Text("\(visibleVehicles.count)")
                    .font(Theme.meta.weight(.semibold))
                    .foregroundStyle(Theme.textMuted)
            }
        }
        .padding(.horizontal, Theme.Space.page)
        .padding(.top, Theme.Space.sm)
    }

    private func vehicleRow(_ vehicle: DocumentedVehicle) -> some View {
        HStack(alignment: .center, spacing: Theme.Space.md) {
            VehicleHeroThumbnail(
                vehicle: vehicle,
                entries: entries(for: vehicle),
                preset: .akten
            )
            VStack(alignment: .leading, spacing: 4) {
                Text(vehicle.modelLabel)
                    .font(Theme.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                Text(vehicle.manufacturerLabel)
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textSecondary)
                if let assignment = vehicle.knownLabel ?? vehicle.subjectSummary, !assignment.isEmpty {
                    Text(assignment)
                        .font(Theme.meta)
                        .foregroundStyle(Theme.textMuted)
                        .lineLimit(1)
                }
                HStack(spacing: Theme.Space.sm) {
                    if let plate = vehicle.licensePlate {
                        Text(plate)
                            .font(Theme.meta.weight(.semibold))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    if let sn = vehicle.serial {
                        Text(sn)
                            .font(Theme.meta)
                            .foregroundStyle(Theme.textMuted)
                            .lineLimit(1)
                    }
                }
                HStack(spacing: Theme.Space.sm) {
                    if let verdict = vehicle.lastVerdict {
                        Text(verdict.label)
                            .font(Theme.meta.weight(.semibold))
                            .foregroundStyle(Theme.verdict(verdict))
                    }
                    Text("\(vehicle.investigationCount)×")
                        .font(Theme.meta)
                        .foregroundStyle(Theme.textMuted)
                    Text(Self.dateFormatter.string(from: vehicle.lastInvestigatedAt))
                        .font(Theme.meta)
                        .foregroundStyle(Theme.textMuted)
                        .lineLimit(1)
                }
                if vehicle.identityConflict {
                    Text("Identität unsicher — getrennt geführt")
                        .font(Theme.meta.weight(.semibold))
                        .foregroundStyle(Theme.warn)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: Theme.Icon.chevron, weight: .semibold))
                .foregroundStyle(Theme.textMuted)
        }
        .padding(.vertical, Theme.Space.sm)
    }

    private func entries(for vehicle: DocumentedVehicle) -> [ProtocolHistoryStore.Entry] {
        vehicle.entryIds.compactMap { id in history.entries.first { $0.id == id } }
    }
}