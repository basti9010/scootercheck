import SwiftUI

struct VehicleDetailView: View {
    let vehicle: DocumentedVehicle
    var onOpenAkte: (ProtocolHistoryStore.Entry) -> Void

    @ObservedObject private var history = ProtocolHistoryStore.shared
    @State private var preferModelImage: Bool

    init(vehicle: DocumentedVehicle, onOpenAkte: @escaping (ProtocolHistoryStore.Entry) -> Void) {
        self.vehicle = vehicle
        self.onOpenAkte = onOpenAkte
        _preferModelImage = State(
            initialValue: VehicleDisplayImagePreferences.prefersModelImage(vehicleId: vehicle.id)
        )
    }

    private var liveEntries: [ProtocolHistoryStore.Entry] {
        vehicle.entryIds.compactMap { id in history.entries.first { $0.id == id } }
    }

    private var photoEntryId: UUID {
        if let live = liveEntries.first(where: { $0.id == vehicle.preferredCoverEntryId }) {
            return live.id
        }
        return vehicle.preferredCoverEntryId
    }

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.section) {
                VehicleDisplayHeroImage(vehicle: vehicle, entries: liveEntries)
                    .id(preferModelImage)

                if vehicle.identityConflict {
                    conflictBanner
                }

                stammdatenSection
                investigationsSection
                photoSection
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
            .padding(.bottom, Theme.Space.section)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle(vehicle.modelLabel)
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: preferModelImage) { value in
            VehicleDisplayImagePreferences.setPrefersModelImage(value, vehicleId: vehicle.id)
        }
    }

    private var conflictBanner: some View {
        HStack(alignment: .top, spacing: Theme.Space.sm) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Theme.warn)
            Text("Widersprüchliche Identitätsdaten in der Historie — Einträge wurden nicht zusammengeführt.")
                .font(Theme.secondary)
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(Theme.Space.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.warn.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
    }

    private var stammdatenSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("Stammdaten")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
            detailRow("Hersteller", vehicle.manufacturerLabel)
            detailRow("Modell", vehicle.modelLabel)
            detailRow("Zuordnung", vehicle.knownLabel ?? vehicle.subjectSummary ?? "—")
            detailRow("Kennzeichen", vehicle.licensePlate ?? "—")
            detailRow("Seriennummer", vehicle.serial ?? "—")
            detailRow("VIN", vehicle.vin ?? "nicht vorhanden")
            detailRow("Erste Prüfung", Self.dateFormatter.string(from: vehicle.firstInvestigatedAt))
            detailRow("Letzte Prüfung", Self.dateFormatter.string(from: vehicle.lastInvestigatedAt))
            detailRow("Prüfungen gesamt", "\(vehicle.investigationCount)")
            if let verdict = vehicle.lastVerdict {
                HStack {
                    Text("Letztes Urteil")
                        .font(Theme.meta)
                        .foregroundStyle(Theme.textSecondary)
                    Spacer()
                    Text(verdict.label)
                        .font(Theme.meta.weight(.semibold))
                        .foregroundStyle(Theme.verdict(verdict))
                }
            }
        }
        .padding(Theme.Space.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                .stroke(Theme.border, lineWidth: Theme.Control.hairline)
        )
    }

    private var investigationsSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("Untersuchungen")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
            ForEach(chronologicalEntries) { entry in
                Button {
                    onOpenAkte(entry)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(entry.protocolNumber)
                                .font(Theme.cardTitle)
                                .foregroundStyle(Theme.textPrimary)
                            Text(Self.dateFormatter.string(from: entry.createdAt))
                                .font(Theme.meta)
                                .foregroundStyle(Theme.textSecondary)
                            if let verdict = entry.verdict {
                                Text(verdict.label)
                                    .font(Theme.meta.weight(.semibold))
                                    .foregroundStyle(Theme.verdict(verdict))
                            }
                        }
                        Spacer()
                        Image(systemName: "doc.text.magnifyingglass")
                            .foregroundStyle(Theme.accent)
                    }
                    .padding(Theme.Space.cardPadding)
                    .background(Theme.surfaceSecondary)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var photoSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            Toggle(isOn: $preferModelImage) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Modellbild bevorzugen")
                        .font(Theme.cardTitle)
                        .foregroundStyle(Theme.textPrimary)
                    Text("Statt eigenem Foto das Seitenprofil des Modells anzeigen.")
                        .font(Theme.meta)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .tint(Theme.accent)

            CheckPhotosSection(entryId: photoEntryId)
        }
    }

    private var chronologicalEntries: [ProtocolHistoryStore.Entry] {
        liveEntries.sorted { $0.createdAt < $1.createdAt }
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(Theme.meta)
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: Theme.Space.md)
            Text(value)
                .font(Theme.meta.weight(.medium))
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.trailing)
        }
    }
}