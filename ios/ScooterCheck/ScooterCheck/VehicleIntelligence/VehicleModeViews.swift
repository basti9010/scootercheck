import SwiftUI

struct VehicleLiveDashboardView: View {
    let telemetry: LiveTelemetrySnapshot
    let isLive: Bool
    let isStale: Bool
    let configuration: DashboardConfiguration

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.section) {
                DesignPendingBanner()
                if isStale {
                    Text("Telemetrie veraltet")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.warn)
                }
                LazyVGrid(
                    columns: [GridItem(.flexible()), GridItem(.flexible())],
                    spacing: Theme.Space.md
                ) {
                    ForEach(configuration.visibleCards, id: \.rawValue) { card in
                        liveCard(card)
                    }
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
        }
        .background(Theme.bg.ignoresSafeArea())
    }

    @ViewBuilder
    private func liveCard(_ card: DashboardCardID) -> some View {
        let (title, value): (String, String?) = {
            switch card.rawValue {
            case DashboardCardID.speed.rawValue:
                return ("Speed", telemetry.speedKmh.map { String(format: "%.1f km/h", $0) })
            case DashboardCardID.battery.rawValue:
                return ("Batterie", telemetry.batteryPercent.map { "\($0) %" })
            case DashboardCardID.power.rawValue:
                return ("Leistung", telemetry.powerW.map { String(format: "%.0f W", $0) })
            case DashboardCardID.temperature.rawValue:
                return ("Temp.", telemetry.batteryTempC.map { String(format: "%.0f °C", $0) }
                    ?? telemetry.controllerTempC.map { String(format: "%.0f °C", $0) })
            case DashboardCardID.trip.rawValue:
                return ("Trip", telemetry.tripKm.map { String(format: "%.2f km", $0) })
            case DashboardCardID.identity.rawValue:
                return ("Identität", "Gerät-Tab")
            case DashboardCardID.cells.rawValue:
                return ("Zellen", "Batterie-Ansicht")
            case DashboardCardID.soh.rawValue:
                return ("SoH", "nur wenn Reading")
            case DashboardCardID.findings.rawValue:
                return ("Befunde", "Analyse-Tab")
            case DashboardCardID.rawDump.rawValue:
                return ("Rohdaten", "Daten-Tab")
            default:
                return (card.rawValue, nil)
            }
        }()
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(title)
                .font(Theme.caption)
                .foregroundStyle(Theme.textMuted)
            Text(value ?? "—")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Space.lg)
        .background(Theme.surfaceSecondary)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
    }
}

struct VehicleBatteryView: View {
    let snapshot: BatteryIntelligenceSnapshot

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.section) {
                DesignPendingBanner(message: "Batterie-UI: Theme-Scaffold — finales Design WAITING")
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
                Text(title).font(Theme.caption).foregroundStyle(Theme.textMuted)
                Text(value.displayText).font(Theme.body).foregroundStyle(Theme.textPrimary)
            }
            Spacer()
            Text(value.quality.germanLabel)
                .font(Theme.meta)
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(Theme.Space.md)
        .background(Theme.surfaceSecondary)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous))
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
                DesignPendingBanner()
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
                        Text(serialHint ?? reading.serialDisplay ?? "SN unbekannt")
                            .font(Theme.body)
                            .foregroundStyle(Theme.textSecondary)
                        if isStale {
                            Text("Session veraltet")
                                .font(Theme.caption)
                                .foregroundStyle(Theme.warn)
                        }
                    }
                    Spacer(minLength: 0)
                }
                identityRow("VCU", reading.serialVcu)
                identityRow("BLE", reading.serialBle)
                identityRow("BMS", reading.serialBms)
                identityRow("FW VCU", reading.fwVcu)
                identityRow("FW BLE", reading.fwBle)
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
        }
        .background(Theme.bg.ignoresSafeArea())
    }

    private func identityRow(_ title: String, _ value: String?) -> some View {
        HStack {
            Text(title).font(Theme.caption).foregroundStyle(Theme.textMuted)
            Spacer()
            Text(value?.isEmpty == false ? value! : "—")
                .font(Theme.body)
                .foregroundStyle(Theme.textPrimary)
        }
        .padding(.vertical, Theme.Space.xs)
    }
}

struct VehicleExpertInspectorView: View {
    @ObservedObject var store: ExpertInspectorStore

    var body: some View {
        VStack(spacing: 0) {
            DesignPendingBanner(message: "Expert Inspector — read-only Parameter, Design WAITING")
                .padding(.horizontal, Theme.Space.page)
                .padding(.top, Theme.Space.sm)
            TextField("Suchen", text: $store.query)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal, Theme.Space.page)
                .padding(.vertical, Theme.Space.sm)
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.section) {
                DesignPendingBanner()
                Text("Roh-/Messdaten")
                    .font(Theme.sectionTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text("\(reading.rawRegisters.count) Rohregister · Boards: \(reading.liveBoards.joined(separator: ", ").ifEmpty("—"))")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textSecondary)
                ScootEmptyStateCard(
                    title: "Daten-Ansicht",
                    message: "Fact-Gruppen und Registerlisten bleiben im bestehenden Ergebnis-Flow; dieses Tab ist ein technisches Scaffold."
                )
            }
            .scootPagePadding()
        }
        .background(Theme.bg.ignoresSafeArea())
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
                DesignPendingBanner()
                if let result {
                    Text(result.verdict.label)
                        .font(Theme.sectionTitle)
                        .foregroundStyle(Theme.textPrimary)
                    Text("Score \(result.score) · \(result.findings.count) Befunde")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textSecondary)
                } else {
                    ScootEmptyStateCard(
                        title: "Noch keine Analyse",
                        message: "Nach dem Auslesen erscheint das Urteil im bestehenden Ergebnis-Flow."
                    )
                }
                VStack(alignment: .leading, spacing: Theme.Space.sm) {
                    Text("Bestehende Prüfung")
                        .font(Theme.sectionTitle)
                        .foregroundStyle(Theme.textTitle)
                    Text("Öffnet Untersuchung/Ergebnis ohne die BLE-Verbindung zu trennen.")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Button(action: onOpenResult) {
                        Label(
                            result == nil ? "Zur Prüfung (Hub)" : "Prüfbericht öffnen",
                            systemImage: "doc.text.magnifyingglass"
                        )
                        .font(Theme.buttonSecondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(Theme.Space.lg)
                        .background(Theme.accent.opacity(0.18), in: RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.textPrimary)
                    .accessibilityHint("Bleibt verbunden")
                    Button(action: onOpenInvestigate) {
                        Label("Untersuchungs-Hub", systemImage: "magnifyingglass.circle")
                            .font(Theme.buttonSecondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(Theme.Space.lg)
                            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.textPrimary)
                }
                Text("Factory Intelligence")
                    .font(Theme.sectionTitle)
                    .foregroundStyle(Theme.textTitle)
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
                        Text("Trust: \(hit.trust.rawValue)")
                            .font(Theme.meta)
                            .foregroundStyle(Theme.textMuted)
                        if let match = hit.matchLabel {
                            Text(match)
                                .font(Theme.meta)
                                .foregroundStyle(Theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(Theme.Space.lg)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                }
            }
            .scootPagePadding()
        }
        .background(Theme.bg.ignoresSafeArea())
    }
}

private extension String {
    func ifEmpty(_ fallback: String) -> String {
        isEmpty ? fallback : self
    }
}
