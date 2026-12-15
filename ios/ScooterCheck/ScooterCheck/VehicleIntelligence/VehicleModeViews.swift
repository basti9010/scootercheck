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
                        preset: .overview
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

// MARK: - 5.2 Live-Reiter im Prüfbericht

/// Live-Ansicht als Reiter im Prüfbericht (ersetzt die Kachelwand des Fahrzeugmodus).
/// Eine große Hauptzahl (Tempo) mit Serien- und eingestelltem Limit, darunter vier Werte.
struct ResultLiveView: View {
    let telemetry: LiveTelemetrySnapshot
    let isLive: Bool
    let isStale: Bool
    let result: IntegrityResult?
    @ObservedObject var recorder: TelemetryRecorder
    /// SHFW / Security / UID aus der Tiefenauslese (falls vorhanden).
    var deepStatusLines: [String] = []
    /// Demo-Modus: Export und Anzeige als DEMO kennzeichnen.
    var isDemo: Bool = false
    var onOpenReport: () -> Void = {}
    /// Geführter Aufbock-Test (nil = Eintrag ausblenden).
    var onOpenStandTest: (() -> Void)? = nil

    /// Zulässiges Limit (DE: 22 km/h), nicht die Typschild-Zahl.
    private var ratedKmh: Double? { result.map { ReportKeyFactsBuilder.allowedSpeedKmh($0.profile) } }
    private var configuredKmh: Double? {
        result.flatMap { ReportKeyFactsBuilder.configuredSpeedKmh($0.reading) }
    }

    /// Höchstwert der laufenden Aufzeichnung (nur echte Messpunkte).
    private var sessionPeakKmh: Double? {
        let recorded = recorder.activeSession?.samples.compactMap { $0.snapshot?.speedKmh } ?? []
        let values = recorded + [telemetry.speedKmh].compactMap { $0 }
        return values.max()
    }

    private var scaleMaxKmh: Double {
        let candidates = [ratedKmh, configuredKmh, sessionPeakKmh, telemetry.speedKmh].compactMap { $0 }
        let top = max(candidates.max() ?? 30, 25)
        return (top / 10).rounded(.up) * 10 + 5
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.section) {
                if let result {
                    verdictLink(result)
                }
                speedHero
                metricsGrid
                recordingLine
                if let onOpenStandTest {
                    standTestEntry(onOpenStandTest)
                }
                if !deepStatusLines.isEmpty {
                    deepStatusBlock
                }
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
            .padding(.bottom, Theme.Space.xxl)
        }
        .background(Theme.bg.ignoresSafeArea())
    }

    private func verdictLink(_ result: IntegrityResult) -> some View {
        Button(action: onOpenReport) {
            HStack(spacing: Theme.Space.sm) {
                Text(Theme.verdictBadgeTitle(result.verdict).uppercased())
                    .font(Theme.badgeFont)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Theme.verdict(result.verdict))
                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                Text(ReportKeyFactsBuilder.headline(result: result))
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: Theme.Icon.chevron, weight: .semibold))
                    .foregroundStyle(Theme.textMuted)
            }
            .padding(.horizontal, Theme.Space.md)
            .frame(minHeight: Theme.Control.buttonMinHeight)
            .background(Theme.verdict(result.verdict).opacity(0.10))
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Zurück zum Prüfbericht")
    }

    private var statusText: String {
        if isDemo { return "DEMO · simulierte Fahrt" }
        if isStale { return "Verbindung unterbrochen · Werte veraltet" }
        if isLive { return "Live" }
        return telemetry.hasAnyValue ? "Zuletzt empfangen" : "Warte auf Livedaten"
    }

    private var speedHero: some View {
        VStack(spacing: Theme.Space.sm) {
            HStack(spacing: 6) {
                Circle()
                    .fill(isLive && !isStale ? Theme.accent : (isStale ? Theme.warn : Theme.textMuted))
                    .frame(width: 7, height: 7)
                    .accessibilityHidden(true)
                Text(statusText)
                    .font(Theme.caption)
                    .foregroundStyle(isStale ? Theme.warn : Theme.textSecondary)
            }
            Text(telemetry.speedKmh.map { String(format: "%.1f", $0).replacingOccurrences(of: ".", with: ",") } ?? "—")
                .font(Theme.liveHero)
                .foregroundStyle(isStale ? Theme.textSecondary : Theme.textPrimary)
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .accessibilityLabel(telemetry.speedKmh.map { String(format: "%.1f Kilometer pro Stunde", $0) } ?? "Keine Geschwindigkeit")
            Text("km/h")
                .font(Theme.body)
                .foregroundStyle(Theme.textBody)
            limitScale
                .padding(.top, Theme.Space.md)
        }
        .padding(Theme.Space.hero)
        .frame(maxWidth: .infinity)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
    }

    private var limitScale: some View {
        let maxKmh = scaleMaxKmh
        let current = min(telemetry.speedKmh ?? 0, maxKmh)
        return VStack(spacing: 6) {
            GeometryReader { geo in
                let w = geo.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(Theme.accent)
                        .frame(width: max(0, w * current / maxKmh))
                    if let rated = ratedKmh {
                        Rectangle()
                            .fill(Theme.textPrimary)
                            .frame(width: 2, height: 16)
                            .offset(x: w * min(rated, maxKmh) / maxKmh - 1)
                    }
                    if let configured = configuredKmh, let rated = ratedKmh, configured > rated + 0.5 {
                        Rectangle()
                            .fill(Theme.danger)
                            .frame(width: 2, height: 16)
                            .offset(x: w * min(configured, maxKmh) / maxKmh - 1)
                    }
                }
                .frame(height: 16)
            }
            .frame(height: 16)
            .accessibilityHidden(true)
            HStack {
                if let rated = ratedKmh {
                    Text(String(format: "Zulässig %.0f km/h", rated))
                        .foregroundStyle(Theme.textPrimary)
                }
                Spacer(minLength: Theme.Space.sm)
                if let configured = configuredKmh {
                    let tuned = (ratedKmh.map { configured > $0 + 0.5 } ?? false)
                    Text(String(format: "Eingestellt %.0f km/h", configured))
                        .foregroundStyle(tuned ? Theme.danger : Theme.textSecondary)
                }
            }
            .font(Theme.meta)
        }
    }

    private var metricsGrid: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: Theme.Space.md), GridItem(.flexible(), spacing: Theme.Space.md)],
            spacing: Theme.Space.md
        ) {
            metric(
                "Akku",
                telemetry.batteryPercent.map { "\($0) %" },
                telemetry.voltageV.map { String(format: "%.1f V", $0) }
            )
            metric(
                "Leistung",
                telemetry.powerW.map { String(format: "%.0f W", $0) },
                telemetry.currentA.map { String(format: "%.1f A", $0) }
            )
            metric(
                "Temperatur",
                (telemetry.controllerTempC ?? telemetry.batteryTempC).map { String(format: "%.0f °C", $0) },
                telemetry.controllerTempC != nil ? "Controller" : (telemetry.batteryTempC != nil ? "Akku" : nil)
            )
            metric(
                "Höchstwert",
                sessionPeakKmh.map { String(format: "%.1f km/h", $0) },
                "in dieser Sitzung",
                alert: {
                    guard let peak = sessionPeakKmh, let rated = ratedKmh else { return false }
                    return peak > rated + 0.5
                }()
            )
        }
    }

    private func metric(_ title: String, _ value: String?, _ detail: String?, alert: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(title)
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
            Text(value ?? "—")
                .font(Theme.verdictHeadline)
                .foregroundStyle(alert ? Theme.danger : (value == nil ? Theme.textSecondary : Theme.textPrimary))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(detail ?? " ")
                .font(Theme.meta)
                .foregroundStyle(Theme.textMuted)
        }
        .padding(Theme.Space.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private var deepStatusBlock: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text("Erweitert (SHFW / Security / UID)")
                .font(Theme.caption.weight(.semibold))
                .foregroundStyle(Theme.textMuted)
            ForEach(deepStatusLines, id: \.self) { line in
                Text(line)
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textBody)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Theme.Space.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surfaceSecondary)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
    }

    /// Fahrzeugname/SN und zulässiges Tempo für die CSV-Kopfzeilen.
    private var csvContext: TelemetryCSVContext {
        TelemetryCSVContext(
            vehicleName: result?.profile.label,
            serialNumber: result?.reading.serialDisplay,
            allowedSpeedKmh: ratedKmh,
            isDemo: isDemo
        )
    }

    private var recordingLine: some View {
        HStack(spacing: Theme.Space.sm) {
            Circle()
                .fill(recorder.isRecording ? Theme.danger : Theme.textMuted)
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(recorder.isRecording
                 ? "Aufzeichnung läuft · \(recorder.sampleCount) Messpunkte"
                 : "Keine Aufzeichnung aktiv")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: 0)
            Button(action: exportCSV) {
                Label("Als CSV teilen", systemImage: "square.and.arrow.up")
                    .font(Theme.caption.weight(.semibold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(recorder.exportableSession == nil ? Theme.textMuted : Theme.accent)
            .disabled(recorder.exportableSession == nil)
            .frame(minHeight: Theme.Control.buttonMinHeight)
            .accessibilityHint("Teilt die Fahrtaufzeichnung als Tabelle für Excel oder Numbers")
        }
    }

    private func exportCSV() {
        guard let session = recorder.exportableSession,
              let url = TelemetryCSVExporter.writeTemporaryFile(session: session, context: csvContext)
        else { return }
        FirmwareExportSharePresenter.present(items: [url])
    }

    /// Einstieg in den Aufbock-Test; zeigt ein schon gemessenes Ergebnis an.
    private func standTestEntry(_ action: @escaping () -> Void) -> some View {
        let done = result?.reading.standTest
        return Button(action: action) {
            HStack(spacing: Theme.Space.md) {
                Image(systemName: "gauge.with.dots.needle.67percent")
                    .font(.system(size: Theme.Icon.standard, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(done == nil ? "Aufbock-Test starten" : "Aufbock-Test wiederholen")
                        .font(Theme.cardTitle)
                        .foregroundStyle(Theme.textPrimary)
                    Text(done.map { StandTestCheck.sentence(for: $0) }
                         ?? "30 s Vollgas bei frei drehendem Rad, Spitze kommt in den Bericht")
                        .font(Theme.caption)
                        .foregroundStyle(done?.exceedsAllowed == true ? Theme.warn : Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: Theme.Icon.chevron, weight: .semibold))
                    .foregroundStyle(Theme.textMuted)
            }
            .padding(Theme.Space.lg)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
