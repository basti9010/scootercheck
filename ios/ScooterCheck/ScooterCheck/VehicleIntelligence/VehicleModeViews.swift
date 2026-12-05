import SwiftUI

/// Live / Gerät / Daten / Analyse / Details — matte UI 5.0 chrome (vehicle-tabs-matte).
/// APPROVED surfaces: no DesignPendingBanner. Battery remains IN_REVIEW (caption only).
/// Honesty: missing values render as "—", never fabricated 0.

struct VehicleLiveDashboardView: View {
    let telemetry: LiveTelemetrySnapshot
    let isLive: Bool
    let isStale: Bool
    let configuration: DashboardConfiguration
    let profile: ScooterProfile
    var vehicleName: String? = nil
    var reading: IntegrityReading? = nil
    var isRecording: Bool = false
    var recordingSampleCount: Int = 0
    var recordingGapCount: Int = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.section) {
                ScootPageHeader(title: "Live", subtitle: liveSubtitle)

                vehicleHeaderCard
                speedometerHero
                metricTiles

                if isRecording {
                    recordingStatusCard
                }

                if !isLive && !telemetry.hasAnyValue {
                    ScootEmptyStateCard(
                        title: "Keine Livedaten",
                        message: "Sobald die Verbindung steht, erscheinen Speed, Batterie und Leistung hier."
                    )
                }
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
            .padding(.bottom, Theme.Space.section)
        }
        .background(Theme.bg.ignoresSafeArea())
    }

    private var liveSubtitle: String {
        if isStale { return "Telemetrie veraltet" }
        if isLive { return "Live-Telemetrie" }
        return "Keine aktive Live-Session"
    }

    private var vehicleHeaderCard: some View {
        HStack(alignment: .center, spacing: Theme.Space.lg) {
            ScooterModelThumbnail(
                assetName: ScooterThumbnailAsset.name(for: profile),
                width: 88,
                height: 76
            )
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(profile.shortLabel)
                    .font(Theme.sectionTitle)
                    .foregroundStyle(Theme.textPrimary)
                if let vehicleName, !vehicleName.isEmpty {
                    Text(vehicleName)
                        .font(Theme.body)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                } else {
                    Text(profile.family.manufacturer)
                        .font(Theme.body)
                        .foregroundStyle(Theme.textSecondary)
                }
                connectionPill
            }
            Spacer(minLength: 0)
        }
        .padding(Theme.Space.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                .stroke(Theme.line, lineWidth: Theme.Control.hairline)
        )
    }

    private var connectionPill: some View {
        let (label, tint): (String, Color) = {
            if isStale { return ("Veraltet", Theme.warn) }
            if isLive { return ("Verbunden", Theme.success) }
            return ("Getrennt", Theme.textMuted)
        }()
        return HStack(spacing: 6) {
            Circle()
                .fill(tint)
                .frame(width: 7, height: 7)
            Text(label)
                .font(Theme.meta)
                .foregroundStyle(tint)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(tint.opacity(0.12), in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Verbindungsstatus \(label)")
    }

    private var speedometerHero: some View {
        VStack(spacing: Theme.Space.sm) {
            Text(speedDisplay)
                .font(Theme.speedometer)
                .foregroundStyle(Theme.textPrimary)
                .monospacedDigit()
                .accessibilityLabel(speedAccessibility)
            Text("km/h")
                .font(Theme.meta)
                .foregroundStyle(Theme.textSecondary)
            if !VehicleCapabilityRegistry.isUsable(.liveSpeed, for: profile) {
                Text("Geschwindigkeit für dieses Profil nicht unterstützt")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textMuted)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Theme.Space.lg)
    }

    /// Missing speed must never render as 0.
    private var speedDisplay: String {
        guard VehicleCapabilityRegistry.isUsable(.liveSpeed, for: profile) else { return "—" }
        guard let speed = telemetry.speedKmh else { return "—" }
        if speed < 10 {
            return String(format: "%.1f", speed)
        }
        return String(format: "%.0f", speed)
    }

    private var speedAccessibility: String {
        if let speed = telemetry.speedKmh, VehicleCapabilityRegistry.isUsable(.liveSpeed, for: profile) {
            return "Geschwindigkeit \(String(format: "%.1f", speed)) Kilometer pro Stunde"
        }
        return "Geschwindigkeit nicht verfügbar"
    }

    private var metricTiles: some View {
        let tiles = capabilityGatedTiles
        return Group {
            if tiles.isEmpty {
                EmptyView()
            } else {
                LazyVGrid(
                    columns: [GridItem(.flexible()), GridItem(.flexible())],
                    spacing: Theme.Space.md
                ) {
                    ForEach(tiles) { tile in
                        metricTile(tile)
                    }
                }
            }
        }
    }

    private func metricTile(_ tile: LiveMetricTile) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(tile.title)
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
            Text(tile.value)
                .font(Theme.measurement)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .monospacedDigit()
            if let note = tile.note {
                Text(note)
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Space.cardPadding)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                .stroke(Theme.line, lineWidth: Theme.Control.hairline)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(tile.title): \(tile.value)")
    }

    private var recordingStatusCard: some View {
        HStack(spacing: Theme.Space.md) {
            Circle()
                .fill(Theme.danger)
                .frame(width: 8, height: 8)
            VStack(alignment: .leading, spacing: 2) {
                Text("Aufzeichnung aktiv")
                    .font(Theme.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text("\(recordingSampleCount) Samples · \(recordingGapCount) Lücken")
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
        }
        .padding(Theme.Space.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                .stroke(Theme.line, lineWidth: Theme.Control.hairline)
        )
    }

    /// Capability-gated tiles from real telemetry / reading — no invented metrics.
    private var capabilityGatedTiles: [LiveMetricTile] {
        var tiles: [LiveMetricTile] = []
        let wanted = configuration.visibleCards

        func wants(_ id: DashboardCardID) -> Bool {
            wanted.contains(id)
        }

        if wants(.battery), VehicleCapabilityRegistry.isUsable(.liveBattery, for: profile) {
            tiles.append(LiveMetricTile(
                id: "battery",
                title: "Batterie",
                value: telemetry.batteryPercent.map { "\($0) %" } ?? "—",
                note: nil
            ))
        }

        if wants(.power) {
            let powerValue = telemetry.powerW.map { String(format: "%.0f W", $0) } ?? "—"
            tiles.append(LiveMetricTile(
                id: "power",
                title: "Leistung",
                value: powerValue,
                note: telemetry.powerW != nil && telemetry.powerIsComputed ? "Berechnet (U×I)" : nil
            ))
        }

        if wants(.trip), VehicleCapabilityRegistry.isUsable(.odometer, for: profile) {
            tiles.append(LiveMetricTile(
                id: "trip",
                title: "Trip",
                value: telemetry.tripKm.map { String(format: "%.2f km", $0) } ?? "—",
                note: nil
            ))
        }

        if wants(.temperature) {
            let temp = telemetry.batteryTempC ?? telemetry.controllerTempC
            tiles.append(LiveMetricTile(
                id: "temp",
                title: "Temp.",
                value: temp.map { String(format: "%.0f °C", $0) } ?? "—",
                note: telemetry.batteryTempC != nil ? "Batterie" : (telemetry.controllerTempC != nil ? "Controller" : nil)
            ))
        }

        // Always-available live extras when present (not fake).
        if let voltage = telemetry.voltageV {
            tiles.append(LiveMetricTile(
                id: "voltage",
                title: "Spannung",
                value: String(format: "%.1f V", voltage),
                note: nil
            ))
        }

        if let remain = telemetry.remainKm {
            tiles.append(LiveMetricTile(
                id: "remain",
                title: "Restreichweite",
                value: String(format: "%.1f km", remain),
                note: nil
            ))
        }

        if let odo = reading?.odometerKm, VehicleCapabilityRegistry.isUsable(.odometer, for: profile) {
            tiles.append(LiveMetricTile(
                id: "odo",
                title: "Gesamt",
                value: String(format: "%.1f km", odo),
                note: "Fahrzeug"
            ))
        }

        // Cap grid to a sensible Live layout (mock is 2×3).
        return Array(tiles.prefix(6))
    }
}

private struct LiveMetricTile: Identifiable {
    let id: String
    let title: String
    let value: String
    let note: String?
}

struct VehicleBatteryView: View {
    let snapshot: BatteryIntelligenceSnapshot

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.section) {
                ScootPageHeader(title: "Batterie", subtitle: "Pack- und Zelldaten")
                // Batterie module is IN_REVIEW — small caption only (no DesignPendingBanner).
                Text("IN_REVIEW — Design noch nicht freigegeben")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textMuted)

                metric("SoC", snapshot.stateOfChargePercent)
                metric("Spannung", snapshot.packVoltageV)
                metric("Strom", snapshot.packCurrentA)
                metric("Temperatur", snapshot.temperatureC)
                metric("Zyklen", snapshot.chargeCycles)
                metric("SoH", snapshot.stateOfHealthPercent)
                metric("Zellen", cellSummary)
                ForEach(snapshot.notes, id: \.self) { note in
                    Text(note)
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textSecondary)
                }
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
            .padding(.bottom, Theme.Space.section)
        }
        .background(Theme.bg.ignoresSafeArea())
    }

    private var cellSummary: DiagnosticValue<String> {
        if let cells = snapshot.cellMillivolts.value, !cells.isEmpty {
            let preview = cells.prefix(4).map(String.init).joined(separator: "/")
            return DiagnosticValue(
                value: "\(cells.count) Zellen · \(preview)… mV",
                quality: snapshot.cellMillivolts.quality,
                provenance: snapshot.cellMillivolts.provenance,
                updatedAt: snapshot.cellMillivolts.updatedAt,
                unit: nil,
                sourceId: snapshot.cellMillivolts.sourceId,
                board: snapshot.cellMillivolts.board,
                note: snapshot.cellMillivolts.note
            )
        }
        return DiagnosticValue(
            value: nil,
            quality: snapshot.cellMillivolts.quality,
            provenance: snapshot.cellMillivolts.provenance,
            updatedAt: snapshot.cellMillivolts.updatedAt,
            unit: snapshot.cellMillivolts.unit,
            sourceId: snapshot.cellMillivolts.sourceId,
            board: snapshot.cellMillivolts.board,
            note: snapshot.cellMillivolts.note
        )
    }

    private func metric<T: Hashable & Sendable>(_ title: String, _ value: DiagnosticValue<T>) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.caption).foregroundStyle(Theme.textSecondary)
                Text(value.displayText).font(Theme.body).foregroundStyle(Theme.textPrimary)
            }
            Spacer()
            Text(value.quality.germanLabel)
                .font(Theme.meta)
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(Theme.Space.cardPadding)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                .stroke(Theme.line, lineWidth: Theme.Control.hairline)
        )
    }
}

struct VehicleIdentityView: View {
    let profile: ScooterProfile
    let reading: IntegrityReading
    let serialHint: String?
    let isStale: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.section) {
                ScootPageHeader(title: "Gerät", subtitle: "Identität und Firmware")

                HStack(alignment: .center, spacing: Theme.Space.lg) {
                    ScooterModelThumbnail(
                        assetName: ScooterThumbnailAsset.name(for: profile),
                        width: 96,
                        height: 84
                    )
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        Text(profile.shortLabel)
                            .font(Theme.sectionTitle)
                            .foregroundStyle(Theme.textPrimary)
                        Text(profile.family.manufacturer)
                            .font(Theme.body)
                            .foregroundStyle(Theme.textSecondary)
                        Text(serialHint ?? reading.serialDisplay ?? "SN unbekannt")
                            .font(Theme.body.monospaced())
                            .foregroundStyle(Theme.textSecondary)
                            .textSelection(.enabled)
                        if isStale {
                            Text("Session veraltet")
                                .font(Theme.caption)
                                .foregroundStyle(Theme.warn)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(Theme.Space.cardPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.card)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                        .stroke(Theme.line, lineWidth: Theme.Control.hairline)
                )

                ScootGroupedListCard(sectionTitle: "Fahrzeug") {
                    identityRow("Modell", profile.shortLabel)
                    ScootGroupedRowDivider()
                    identityRow("Hersteller", profile.family.manufacturer)
                    ScootGroupedRowDivider()
                    identityRow("Marktprofil", marketProfileLabel)
                    ScootGroupedRowDivider()
                    identityRow(
                        "SN-Region",
                        TrackClassifier.serialRegion(for: reading.serialDisplay ?? reading.serialVcu).label
                    )
                    ScootGroupedRowDivider()
                    identityRow("Seriennummer", serialHint ?? reading.serialDisplay)
                }

                ScootGroupedListCard(sectionTitle: "Serien & Firmware") {
                    identityRow("VCU", reading.serialVcu)
                    ScootGroupedRowDivider()
                    identityRow("BLE", reading.serialBle)
                    ScootGroupedRowDivider()
                    identityRow("BMS", reading.serialBms)
                    ScootGroupedRowDivider()
                    identityRow("FW VCU", reading.fwVcu)
                    ScootGroupedRowDivider()
                    identityRow("FW BLE", reading.fwBle)
                    ScootGroupedRowDivider()
                    identityRow("FW BMS", reading.fwBms)
                    ScootGroupedRowDivider()
                    identityRow("FW MCU", reading.fwMcu)
                }

                Text(FactoryIntelligence.versionIsNotStockProof)
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                Text("SN-Region ist aus der Seriennummer abgeleitet — kein aktiver Regioncode.")
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
            .padding(.bottom, Theme.Space.section)
        }
        .background(Theme.bg.ignoresSafeArea())
    }

    private var marketProfileLabel: String {
        switch profile.market {
        case .de20: return "DE · 20 km/h"
        case .eu25: return "EU · 25 km/h"
        case .us37: return "US · ~37 km/h"
        }
    }

    private func identityRow(_ title: String, _ value: String?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(Theme.caption).foregroundStyle(Theme.textSecondary)
            Spacer(minLength: Theme.Space.sm)
            Text(value?.isEmpty == false ? value! : "—")
                .font(Theme.body)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
        .padding(.horizontal, Theme.Space.cardPadding)
        .padding(.vertical, 11)
        .frame(minHeight: Theme.Control.buttonMinHeight)
    }
}

struct VehicleExpertInspectorView: View {
    @ObservedObject var store: ExpertInspectorStore

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                ScootPageHeader(title: "Details", subtitle: "Read-only Parameter")
                TextField("Suchen", text: $store.query)
                    .font(Theme.body)
                    .foregroundStyle(Theme.textPrimary)
                    .padding(.horizontal, Theme.Space.md)
                    .padding(.vertical, 8)
                    .background(Theme.card)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous)
                            .stroke(Theme.line, lineWidth: Theme.Control.hairline)
                    )
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
            .padding(.bottom, Theme.Space.sm)

            List(store.filtered) { param in
                VStack(alignment: .leading, spacing: 2) {
                    Text(param.title)
                        .font(Theme.cardTitle)
                        .foregroundStyle(Theme.textPrimary)
                    Text(param.displayValue)
                        .font(Theme.body)
                        .foregroundStyle(Theme.textSecondary)
                    HStack {
                        Text(param.group).font(Theme.meta).foregroundStyle(Theme.textMuted)
                        Spacer()
                        Text(param.quality.germanLabel).font(Theme.meta).foregroundStyle(Theme.textMuted)
                    }
                }
                .listRowBackground(Theme.card)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg)
        }
        .background(Theme.bg.ignoresSafeArea())
    }
}

struct VehicleDatenPlaceholderView: View {
    let reading: IntegrityReading
    var isRecording: Bool = false
    var recordingSampleCount: Int = 0
    var archivedRecordingCount: Int = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.section) {
                ScootPageHeader(title: "Daten", subtitle: "Roh- und Messdaten")

                ScootGroupedListCard(sectionTitle: "Fahrzeug") {
                    datenRow("Rohregister", "\(reading.rawRegisters.count)")
                    ScootGroupedRowDivider()
                    datenRow("Boards", reading.liveBoards.joined(separator: ", ").ifEmpty("—"))
                    ScootGroupedRowDivider()
                    datenRow(
                        "Gesamtstrecke",
                        reading.odometerKm.map { String(format: "%.1f km", $0) }
                    )
                    ScootGroupedRowDivider()
                    datenRow(
                        "Trip",
                        reading.tripKm.map { String(format: "%.2f km", $0) }
                    )
                    ScootGroupedRowDivider()
                    datenRow(
                        "Fahrzeit",
                        reading.totalRideTimeMinutes.map { formatMinutes($0) }
                            ?? reading.rideTimeMinutes.map { formatMinutes($0) }
                    )
                    ScootGroupedRowDivider()
                    datenRow(
                        "Ladezyklen",
                        reading.chargeCycles.map { "\($0)" }
                    )
                }

                ScootGroupedListCard(sectionTitle: "Aufzeichnung") {
                    if isRecording {
                        datenRow("Status", "Aktiv")
                        ScootGroupedRowDivider()
                        datenRow("Samples", "\(recordingSampleCount)")
                    } else if archivedRecordingCount > 0 {
                        datenRow("Status", "Gestoppt")
                        ScootGroupedRowDivider()
                        datenRow("Archivierte Sessions", "\(archivedRecordingCount)")
                    } else {
                        Text("Keine App-Aufzeichnung in dieser Session.")
                            .font(Theme.secondary)
                            .foregroundStyle(Theme.textSecondary)
                            .padding(.horizontal, Theme.Space.cardPadding)
                            .padding(.vertical, 11)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(minHeight: Theme.Control.buttonMinHeight)
                    }
                }

                ScootGroupedListCard(sectionTitle: "Import") {
                    Text("Keine autorisierten Importe vorhanden.")
                        .font(Theme.secondary)
                        .foregroundStyle(Theme.textSecondary)
                        .padding(.horizontal, Theme.Space.cardPadding)
                        .padding(.vertical, 11)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(minHeight: Theme.Control.buttonMinHeight)
                }

                Text("Fahrzeugwerte stammen aus der Auslese. Aufzeichnungen nur bei aktiver Telemetrie-Aufnahme. Keine erfundenen Fahrten.")
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
            .padding(.bottom, Theme.Space.section)
        }
        .background(Theme.bg.ignoresSafeArea())
    }

    private func datenRow(_ title: String, _ value: String?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(Theme.caption).foregroundStyle(Theme.textSecondary)
            Spacer(minLength: Theme.Space.sm)
            Text(value?.isEmpty == false ? value! : "—")
                .font(Theme.measurement)
                .foregroundStyle(Theme.textPrimary)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
        }
        .padding(.horizontal, Theme.Space.cardPadding)
        .padding(.vertical, 11)
        .frame(minHeight: Theme.Control.buttonMinHeight)
    }

    private func formatMinutes(_ minutes: Int) -> String {
        let h = minutes / 60
        let m = minutes % 60
        if h > 0 { return "\(h) h \(m) min" }
        return "\(m) min"
    }
}

struct VehicleAnalysePlaceholderView: View {
    let result: IntegrityResult?
    let reading: IntegrityReading
    let profile: ScooterProfile
    var onOpenResult: () -> Void = {}
    var onOpenInvestigate: () -> Void = {}

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.section) {
                ScootPageHeader(title: "Analyse", subtitle: "Prüfung und Factory Intelligence")

                if let result {
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        Text(result.verdict.label)
                            .font(Theme.sectionTitle)
                            .foregroundStyle(Theme.textPrimary)
                        Text("Score \(result.score) · \(result.findings.count) Befunde")
                            .font(Theme.secondary)
                            .foregroundStyle(Theme.textSecondary)
                    }
                    .padding(Theme.Space.cardPadding)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.card)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                            .stroke(Theme.line, lineWidth: Theme.Control.hairline)
                    )
                } else {
                    ScootEmptyStateCard(
                        title: "Noch keine Analyse",
                        message: "Nach dem Auslesen erscheint das Urteil im bestehenden Ergebnis-Flow."
                    )
                }

                ScootGroupedListCard(sectionTitle: "Bestehende Prüfung") {
                    ScootNavRow(
                        icon: "doc.text.magnifyingglass",
                        title: result == nil ? "Zur Prüfung (Hub)" : "Prüfbericht öffnen",
                        subtitle: "Bleibt verbunden — öffnet Untersuchung/Ergebnis",
                        action: onOpenResult
                    )
                    ScootGroupedRowDivider()
                    ScootNavRow(
                        icon: "magnifyingglass.circle",
                        title: "Untersuchungs-Hub",
                        subtitle: "Akten und Nachbewertung",
                        action: onOpenInvestigate
                    )
                }

                VStack(alignment: .leading, spacing: Theme.Space.sm) {
                    Text("Factory Intelligence")
                        .font(Theme.sectionTitle)
                        .foregroundStyle(Theme.textPrimary)
                    Text(FactoryIntelligence.versionIsNotStockProof)
                        .font(Theme.meta)
                        .foregroundStyle(Theme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    ForEach(FactoryIntelligence.stockHits(reading: reading, profile: profile)) { hit in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(hit.title)
                                .font(Theme.cardTitle)
                                .foregroundStyle(Theme.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            if let fw = hit.firmwareHint {
                                Text(fw)
                                    .font(Theme.body.monospacedDigit())
                                    .foregroundStyle(Theme.textSecondary)
                                    .textSelection(.enabled)
                            }
                            Text("Vertrauen: \(hit.trust.germanLabel)")
                                .font(Theme.meta)
                                .foregroundStyle(Theme.textMuted)
                            if let match = hit.matchLabel {
                                Text(match)
                                    .font(Theme.meta)
                                    .foregroundStyle(Theme.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            ForEach(hit.notes.filter { !$0.hasPrefix("Raw ") }, id: \.self) { note in
                                Text(note)
                                    .font(Theme.meta)
                                    .foregroundStyle(Theme.textMuted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(Theme.Space.cardPadding)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.card)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                                .stroke(Theme.line, lineWidth: Theme.Control.hairline)
                        )
                    }
                }
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
            .padding(.bottom, Theme.Space.section)
        }
        .background(Theme.bg.ignoresSafeArea())
    }
}

private extension String {
    func ifEmpty(_ fallback: String) -> String {
        isEmpty ? fallback : self
    }
}
