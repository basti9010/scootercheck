import SwiftUI

/// Live / Gerät / Daten / Analyse / Details — matte UI 5.0 chrome (vehicle-tabs-matte).
/// APPROVED surfaces: no DesignPendingBanner. Battery remains IN_REVIEW (caption only).
/// Honesty: missing values render as "—", never fabricated 0.

struct VehicleLiveDashboardView: View {
    let telemetry: LiveTelemetrySnapshot
    let isLive: Bool
    let isStale: Bool
    let configuration: DashboardConfiguration

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.section) {
                ScootPageHeader(title: "Live", subtitle: isLive ? "Live-Telemetrie" : "Keine aktive Live-Session")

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
            .padding(.bottom, Theme.Space.section)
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
                .foregroundStyle(Theme.textSecondary)
            Text(value ?? "—")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Space.cardPadding)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                .stroke(Theme.line, lineWidth: Theme.Control.hairline)
        )
    }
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
                .padding(Theme.Space.cardPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.card)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                        .stroke(Theme.line, lineWidth: Theme.Control.hairline)
                )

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
                }

                Text(FactoryIntelligence.versionIsNotStockProof)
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

    private func identityRow(_ title: String, _ value: String?) -> some View {
        HStack {
            Text(title).font(Theme.caption).foregroundStyle(Theme.textSecondary)
            Spacer()
            Text(value?.isEmpty == false ? value! : "—")
                .font(Theme.body)
                .foregroundStyle(Theme.textPrimary)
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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.section) {
                ScootPageHeader(title: "Daten", subtitle: "Roh- und Messdaten")

                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Text("Roh-/Messdaten")
                        .font(Theme.sectionTitle)
                        .foregroundStyle(Theme.textPrimary)
                    Text("\(reading.rawRegisters.count) Rohregister · Boards: \(reading.liveBoards.joined(separator: ", ").ifEmpty("—"))")
                        .font(Theme.secondary)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(Theme.Space.cardPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Theme.card)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                        .stroke(Theme.line, lineWidth: Theme.Control.hairline)
                )

                ScootEmptyStateCard(
                    title: "Daten-Ansicht",
                    message: "Fact-Gruppen und Registerlisten bleiben im bestehenden Ergebnis-Flow; dieses Tab ist ein technisches Scaffold."
                )
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
            .padding(.bottom, Theme.Space.section)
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
