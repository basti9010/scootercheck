import SwiftUI

// MARK: - M3 Report document helper

enum ResultReportDocumentFactory {
    /// Baut dieselbe ProtocolReportDocument-Projektion wie PDF/JSON (#125).
    static func make(session: CheckSession?, result: IntegrityResult) -> ProtocolReportDocument {
        if let session {
            return ProtocolReportBuilder.build(session: session, result: result)
        }
        let ephemeral = CheckSession(
            id: result.sessionId,
            profile: result.profile,
            reading: result.reading,
            result: result
        )
        return ProtocolReportBuilder.build(session: ephemeral, result: result)
    }
}

// MARK: - Kernfakten (5.2)

/// Eine Zeile der „wichtigsten Fakten“: Ist-Wert gegen Soll, mit Ampel.
struct ReportKeyFact: Identifiable, Equatable {
    enum Tone: Equatable {
        case ok
        case warn
        case alert
        case neutral
        case unknown
    }

    let id: String
    let title: String
    let value: String
    let reference: String
    let tone: Tone
}

/// Verdichtet Messfakten auf die sechs Punkte, die Prüfer zuerst brauchen:
/// Höchstgeschwindigkeit, Zero Start, Firmware, Seriennummern, Kilometerstand, Akku.
/// Nie „original bestätigt“: modifizierte Firmware kann Originalwerte vortäuschen.
enum ReportKeyFactsBuilder {
    static let notReadable = "nicht lesbar"

    static func make(result: IntegrityResult) -> [ReportKeyFact] {
        [
            speed(result),
            zeroStart(result),
            firmware(result),
            serials(result),
            odometer(result),
            battery(result)
        ]
    }

    /// Eingestellte Höchstgeschwindigkeit (Limit, sonst Speed-Max).
    static func configuredSpeedKmh(_ reading: IntegrityReading) -> Double? {
        reading.speedLimitKmh ?? reading.speedMaxKmh
    }

    /// Zulässige eingestellte Höchstgeschwindigkeit: werkseitiges Internlimit des Markts
    /// (DE: 22 km/h — Typschild 20 km/h, intern und rechtlich bis 22 km/h unauffällig).
    static func allowedSpeedKmh(_ profile: ScooterProfile) -> Double {
        profile.stockInternalLimitKmh
    }

    /// Eingestelltes Tempo liegt über dem zulässigen Wert des Profils.
    static func speedExceedsRated(_ result: IntegrityResult) -> Bool {
        guard let configured = configuredSpeedKmh(result.reading) else { return false }
        return configured > allowedSpeedKmh(result.profile) + 0.5
    }

    /// Ein Satz als Überschrift der Urteilskarte.
    static func headline(result: IntegrityResult) -> String {
        if speedExceedsRated(result) {
            return "Höchstgeschwindigkeit wurde verändert"
        }
        switch result.verdict {
        case .stock:
            return "Keine Veränderung gefunden"
        case .auffaellig:
            return "Einzelne Auffälligkeiten, kein klarer Nachweis"
        case .hinweise:
            return "Mehrere Hinweise auf eine Veränderung"
        case .eindeutig:
            return "Klare technische Abweichung vom Serienzustand"
        }
    }

    /// Ergänzender Satz unter der Überschrift, wenn das Tempo verändert ist.
    static func speedSentence(result: IntegrityResult) -> String? {
        guard speedExceedsRated(result), let configured = configuredSpeedKmh(result.reading) else { return nil }
        return String(
            format: "Eingestellt sind %.0f km/h, zulässig sind bis %.0f km/h.",
            configured,
            allowedSpeedKmh(result.profile)
        )
    }

    static func tone(for status: FactStatus) -> ReportKeyFact.Tone {
        switch status {
        case .regelkonform: return .ok
        case .abweichend: return .warn
        case .erheblichAbweichend: return .alert
        case .nichtFeststellbar: return .unknown
        }
    }

    /// Schlechtester feststellbarer Fakt einer Gruppe (nicht feststellbar nur, wenn sonst nichts da ist).
    static func worstFact(
        in group: FactGroup,
        of result: IntegrityResult,
        excluding ids: Set<String> = []
    ) -> MeasuredFact? {
        let facts = result.facts.filter { $0.group == group && !ids.contains($0.id) }
        let decidable = facts.filter { $0.status != .nichtFeststellbar }
        let pool = decidable.isEmpty ? facts : decidable
        return pool.max { $0.status.sortOrder < $1.status.sortOrder }
    }

    private static func speed(_ result: IntegrityResult) -> ReportKeyFact {
        let rated = allowedSpeedKmh(result.profile)
        let reference = String(format: "Zulässig: bis %.0f km/h", rated)
        guard let configured = configuredSpeedKmh(result.reading) else {
            return ReportKeyFact(id: "speed", title: "Höchstgeschwindigkeit", value: notReadable, reference: reference, tone: .unknown)
        }
        // Zero Start hat einen eigenen Kernfakt und färbt die Geschwindigkeit nicht mit.
        var tone: ReportKeyFact.Tone = worstFact(in: .speed, of: result, excluding: ["zero.start"])
            .map { Self.tone(for: $0.status) } ?? .neutral
        if configured > rated + 0.5 {
            tone = .alert
        } else if tone == .unknown || tone == .neutral {
            tone = .ok
        }
        return ReportKeyFact(
            id: "speed",
            title: "Höchstgeschwindigkeit",
            value: String(format: "%.0f km/h", configured),
            reference: reference,
            tone: tone
        )
    }

    /// Zero Start (Anfahren aus dem Stand, Anfahrschwelle 0 km/h) — DE/EU-Serie hat Kickstart.
    private static func zeroStart(_ result: IntegrityResult) -> ReportKeyFact {
        let isUS = result.profile.market == .us37
        let reference = isUS ? "Serie: modellabhängig" : "Serie: Anfahren erst ab ca. 3 km/h"
        guard let start = result.reading.startSpeedKmh else {
            return ReportKeyFact(id: "zeroStart", title: "Zero Start", value: notReadable, reference: reference, tone: .unknown)
        }
        let active = ZeroStart.isActive(start)
        let fact = result.facts.first { $0.id == "zero.start" }
        let tone: ReportKeyFact.Tone
        if let fact, fact.status != .nichtFeststellbar {
            tone = Self.tone(for: fact.status)
        } else {
            tone = active && !isUS ? .alert : .ok
        }
        let value = active
            ? "aktiv"
            : String(format: "aus (ab %.0f km/h)", start)
        return ReportKeyFact(id: "zeroStart", title: "Zero Start", value: value, reference: reference, tone: tone)
    }

    private static func firmware(_ result: IntegrityResult) -> ReportKeyFact {
        guard let worst = worstFact(in: .firmware, of: result) else {
            return ReportKeyFact(id: "firmware", title: "Firmware", value: notReadable, reference: "Keine Firmware-Daten gelesen", tone: .unknown)
        }
        let tone = Self.tone(for: worst.status)
        let value: String
        switch tone {
        case .ok: value = "unauffällig"
        case .warn: value = "auffällig"
        case .alert: value = "verändert"
        case .unknown, .neutral: value = "nicht feststellbar"
        }
        let reference = tone == .ok ? "Kein Hinweis auf Fremd-Firmware" : worst.title
        return ReportKeyFact(id: "firmware", title: "Firmware", value: value, reference: reference, tone: tone)
    }

    private static func serials(_ result: IntegrityResult) -> ReportKeyFact {
        guard let worst = worstFact(in: .serial, of: result) else {
            return ReportKeyFact(id: "serial", title: "Seriennummern", value: notReadable, reference: "Keine Seriennummern gelesen", tone: .unknown)
        }
        let tone = Self.tone(for: worst.status)
        let value: String
        switch tone {
        case .ok: value = "passen zusammen"
        case .warn, .alert: value = "widersprüchlich"
        case .unknown, .neutral: value = "nicht feststellbar"
        }
        let reference = tone == .ok ? "Steuergeräte untereinander verglichen" : worst.title
        return ReportKeyFact(id: "serial", title: "Seriennummern", value: value, reference: reference, tone: tone)
    }

    private static func odometer(_ result: IntegrityResult) -> ReportKeyFact {
        guard let km = result.reading.odometerKm else {
            return ReportKeyFact(id: "odometer", title: "Kilometerstand", value: notReadable, reference: "Gesamtstrecke laut Controller", tone: .unknown)
        }
        var tone: ReportKeyFact.Tone = .neutral
        if let worst = worstFact(in: .odometer, of: result), worst.status == .abweichend || worst.status == .erheblichAbweichend {
            tone = Self.tone(for: worst.status)
        }
        let formatted = Int(km.rounded()).formatted(.number.locale(Locale(identifier: "de_DE")))
        return ReportKeyFact(id: "odometer", title: "Kilometerstand", value: "\(formatted) km", reference: "Gesamtstrecke laut Controller", tone: tone)
    }

    private static func battery(_ result: IntegrityResult) -> ReportKeyFact {
        let reading = result.reading
        var referenceParts: [String] = []
        if reading.batteryHealth != nil { referenceParts.append("Gesundheit") }
        if let cycles = reading.chargeCycles { referenceParts.append("\(cycles) Ladezyklen") }
        let reference = referenceParts.isEmpty ? "Akkudaten" : referenceParts.joined(separator: " · ")
        var tone: ReportKeyFact.Tone = worstFact(in: .battery, of: result).map { Self.tone(for: $0.status) } ?? .neutral
        if let health = reading.batteryHealth {
            if tone == .unknown { tone = .neutral }
            return ReportKeyFact(id: "battery", title: "Akku", value: "\(health) %", reference: reference, tone: tone)
        }
        if let cycles = reading.chargeCycles {
            if tone == .unknown { tone = .neutral }
            return ReportKeyFact(id: "battery", title: "Akku", value: "\(cycles) Zyklen", reference: "Ladezyklen laut BMS", tone: tone)
        }
        return ReportKeyFact(id: "battery", title: "Akku", value: notReadable, reference: reference, tone: .unknown)
    }
}

// MARK: - Ebene 1: Übersicht

/// Prüfbericht-Übersicht (5.2): Urteil in einem Satz → 6 Kernfakten → Begründung → Prüfqualität.
/// Ebene 2/3 per NavigationLink — Zustand bleibt in ContentView.
struct ResultOverviewView<Banners: View>: View {
    let result: IntegrityResult
    let document: ProtocolReportDocument
    var photosEntryId: UUID?
    @ViewBuilder var banners: () -> Banners

    private var keyFacts: [ReportKeyFact] {
        ReportKeyFactsBuilder.make(result: result)
    }

    private var topFindings: [ProtocolReportDocument.FindingBlock] {
        Array(document.findings.prefix(3))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.section) {
            verdictCard
            banners()
            keyFactsBlock
            reasonsBlock
            qualityLine
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Urteil

    private var verdictCard: some View {
        let color = Theme.verdict(result.verdict)
        return VStack(alignment: .leading, spacing: Theme.Space.md) {
            Text(Theme.verdictBadgeTitle(result.verdict).uppercased())
                .font(Theme.badgeFont)
                .tracking(0.6)
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(color)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .accessibilityLabel("Bewertung: \(Theme.verdictBadgeTitle(result.verdict))")

            Text(ReportKeyFactsBuilder.headline(result: result))
                .font(Theme.verdictHeadline)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            if let sentence = ReportKeyFactsBuilder.speedSentence(result: result) {
                Text(sentence)
                    .font(Theme.body)
                    .foregroundStyle(Theme.textBody)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(document.overview.summary)
                .font(Theme.secondary)
                .foregroundStyle(Theme.textBody)
                .fixedSize(horizontal: false, vertical: true)

            Text(metaLine)
                .font(Theme.meta)
                .foregroundStyle(Theme.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Theme.Space.hero)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
                .stroke(color.opacity(0.35), lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
    }

    private var metaLine: String {
        var parts: [String] = []
        if let model = document.identification.model {
            parts.append(modelLabel(model))
        }
        if let sn = result.reading.serialDisplay ?? result.reading.serialVcu, !sn.isEmpty {
            parts.append("SN \(sn)")
        }
        parts.append("Prüfung \(document.overview.investigationId)")
        return parts.joined(separator: " · ")
    }

    // MARK: Kernfakten

    private var keyFactsBlock: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("Die wichtigsten Fakten")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(Array(keyFacts.enumerated()), id: \.element.id) { index, fact in
                    ReportKeyFactRow(fact: fact)
                    if index < keyFacts.count - 1 {
                        Rectangle()
                            .fill(Theme.line)
                            .frame(height: Theme.Control.hairline)
                            .padding(.leading, Theme.Space.cardPadding + 22)
                    }
                }
            }
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        }
    }

    // MARK: Begründung

    private var reasonsBlock: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("Warum diese Bewertung?")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
                .accessibilityAddTraits(.isHeader)

            if document.findings.isEmpty {
                Text("Keine urteilsrelevanten Befunde. Bewertet wurden nur die tatsächlich gelesenen Bereiche.")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach(topFindings, id: \.findingId) { block in
                    NavigationLink {
                        ResultFindingDetailView(block: block)
                    } label: {
                        ResultFindingRow(block: block, compact: true)
                    }
                    .buttonStyle(.plain)
                }
            }

            NavigationLink {
                ResultFindingsListView(findings: document.findings)
            } label: {
                HStack(spacing: Theme.Space.xs) {
                    Text(document.findings.isEmpty
                         ? "Alle Messwerte ansehen"
                         : "Alle \(document.findings.count) technischen Befunde")
                        .font(Theme.buttonSecondary)
                    Image(systemName: "chevron.right")
                        .font(.system(size: Theme.Icon.chevron, weight: .semibold))
                }
                .foregroundStyle(Theme.accent)
                .frame(minHeight: Theme.Control.buttonMinHeight)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: Prüfqualität

    private var availableQualityCount: Int {
        document.dataQuality.filter { $0.status == .available }.count
    }

    private var qualityLine: some View {
        let total = document.dataQuality.count
        let complete = total > 0 && availableQualityCount == total
        return NavigationLink {
            ResultDataQualityListView(items: document.dataQuality)
        } label: {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                HStack(spacing: Theme.Space.sm) {
                    Image(systemName: complete ? "checkmark.circle.fill" : "exclamationmark.circle")
                        .foregroundStyle(complete ? Theme.accent : Theme.warn)
                        .accessibilityHidden(true)
                    Text(complete
                         ? "Prüfung vollständig: alle \(total) Bereiche gelesen"
                         : "\(availableQualityCount) von \(total) Bereichen vollständig gelesen")
                        .font(Theme.caption.weight(.medium))
                        .foregroundStyle(Theme.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: Theme.Icon.chevron, weight: .semibold))
                        .foregroundStyle(Theme.textMuted)
                }
                ForEach(Array(document.overview.limitationHints.prefix(2).enumerated()), id: \.offset) { _, hint in
                    Text("• \(hint)")
                        .font(Theme.meta)
                        .foregroundStyle(Theme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(Theme.Space.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surfaceSecondary)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Öffnet die Datenqualität im Detail")
    }

    private func modelLabel(_ model: String) -> String {
        var parts = [model]
        if let variant = document.identification.modelVariant, !variant.isEmpty {
            parts.append(variant)
        }
        return parts.joined(separator: " · ")
    }
}

struct ReportKeyFactRow: View {
    let fact: ReportKeyFact

    private var toneColor: Color {
        switch fact.tone {
        case .ok: return Theme.accent
        case .warn: return Theme.warn
        case .alert: return Theme.danger
        case .neutral, .unknown: return Theme.textSecondary
        }
    }

    private var valueColor: Color {
        switch fact.tone {
        case .ok: return Theme.accent
        case .warn: return Theme.warn
        case .alert: return Theme.danger
        case .neutral: return Theme.textPrimary
        case .unknown: return Theme.textSecondary
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: Theme.Space.md) {
            Circle()
                .fill(toneColor)
                .frame(width: 10, height: 10)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(fact.title)
                    .font(Theme.body)
                    .foregroundStyle(Theme.textPrimary)
                Text(fact.reference)
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Theme.Space.sm)
            Text(fact.value)
                .font(Theme.keyFactValue)
                .foregroundStyle(valueColor)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, Theme.Space.cardPadding + 4)
        .padding(.vertical, Theme.Space.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(fact.title): \(fact.value). \(fact.reference)")
    }
}

// MARK: - Ebene 2: Befunde

struct ResultFindingRow: View {
    let block: ProtocolReportDocument.FindingBlock
    var compact: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
                Text(block.findingId)
                    .font(Theme.meta.weight(.bold).monospaced())
                    .foregroundStyle(Theme.accent)
                Text(block.title)
                    .font(Theme.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(compact ? 2 : 3)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            HStack(spacing: Theme.Space.sm) {
                Text(block.strengthLabel)
                    .font(Theme.badgeFont)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Theme.warn.opacity(0.85))
                    .clipShape(Capsule())
                Text(block.evidenceTier.rawValue)
                    .font(Theme.meta.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            if !compact {
                Text(block.dataBasis)
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
                    .lineLimit(2)
            }
        }
        .padding(Theme.Space.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(block.findingId) \(block.title) \(block.strengthLabel) \(block.evidenceTier.rawValue)")
    }
}

struct ResultFindingsListView: View {
    let findings: [ProtocolReportDocument.FindingBlock]

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.Space.sm) {
                // Seitentitel nur in der Nav-Bar — kein doppeltes PageTitle (Header-Überlagerung).
                Text(findings.isEmpty
                     ? "Keine urteilsrelevanten Befunde."
                     : "IDs entsprechen Prüfbericht 2.0 (F-01…). Tippen öffnet die Begründung.")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                ForEach(findings, id: \.findingId) { block in
                    NavigationLink {
                        ResultFindingDetailView(block: block)
                    } label: {
                        ResultFindingRow(block: block)
                    }
                    .buttonStyle(.plain)
                }
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
            .padding(.bottom, Theme.Space.xxl)
        }
        .background(Theme.bg.ignoresSafeArea())
        .scootCompactNavigationBar("Technische Befunde")
        .preferredColorScheme(.dark)
    }
}

struct ResultFindingDetailView: View {
    let block: ProtocolReportDocument.FindingBlock

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.lg) {
                Text(block.findingId)
                    .font(Theme.meta.weight(.bold).monospaced())
                    .foregroundStyle(Theme.accent)
                Text(block.title)
                    .font(Theme.pageTitle)
                    .foregroundStyle(Theme.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                metaRow("Bewertungsstatus", block.strengthLabel)
                metaRow("Evidenzgrad", block.evidenceTier.rawValue)
                metaRow("Datengrundlage", block.dataBasis)
                metaRow("Quelle", block.knowledgeSourceLabel)
                if let expected = block.referenceOrExpected, !expected.isEmpty {
                    metaRow("Referenz / Erwartet", expected)
                }
                metaRow("Marker-ID", block.markerId)

                VStack(alignment: .leading, spacing: Theme.Space.sm) {
                    Text("Technische Begründung")
                        .font(Theme.sectionTitle)
                        .foregroundStyle(Theme.textPrimary)
                    Text(block.technicalFinding)
                        .font(Theme.body)
                        .foregroundStyle(Theme.textBody)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if !block.limitations.isEmpty {
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        Text("Einschränkungen")
                            .font(Theme.sectionTitle)
                            .foregroundStyle(Theme.warn)
                        ForEach(Array(block.limitations.enumerated()), id: \.offset) { _, line in
                            Text("• \(line)")
                                .font(Theme.caption)
                                .foregroundStyle(Theme.textMuted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
            .padding(.bottom, Theme.Space.xxl)
        }
        .background(Theme.bg.ignoresSafeArea())
        .scootCompactNavigationBar(block.findingId)
        .preferredColorScheme(.dark)
    }

    private func metaRow(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(Theme.fieldLabel)
                .foregroundStyle(Theme.textMuted)
            Text(value)
                .font(Theme.fieldValue)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Ebene 3: Erweiterte Daten

struct ResultExtendedHubView: View {
    let result: IntegrityResult
    let document: ProtocolReportDocument
    var photosEntryId: UUID?
    /// 5.2: als Reiter „Rohdaten“ im Prüfbericht eingebettet (ohne eigene Nav-Bar).
    var embedded: Bool = false
    @ObservedObject private var history = ProtocolHistoryStore.shared

    private var nonEmptyTechGroups: [ProtocolReportDocument.TechnicalGroup] {
        document.technicalGroups.filter { !$0.rows.isEmpty }
    }

    private var nonEmptyFactGroups: [(FactGroup, [MeasuredFact])] {
        FactGroup.allCases.compactMap { group in
            let facts = result.factGroups[group] ?? []
            return facts.isEmpty ? nil : (group, facts)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.section) {
                // Titel nur via navigationTitle — vermeidet Überlagerung mit App-Brand/Chrome.
                Text("Alle vorhandenen Messwerte und Metadaten. Fehlende Daten werden nicht erfunden.")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                sectionHeader("Fahrzeugidentifikation")
                identificationCard

                if !nonEmptyTechGroups.isEmpty {
                    sectionHeader("Bericht-Technische Gruppen")
                    ForEach(Array(nonEmptyTechGroups.enumerated()), id: \.offset) { _, group in
                        NavigationLink {
                            ResultKeyValueListView(title: group.title, rows: group.rows)
                        } label: {
                            hubLink(title: group.title, count: group.rows.count)
                        }
                        .buttonStyle(.plain)
                    }
                }

                if !nonEmptyFactGroups.isEmpty {
                    sectionHeader("Gemessene Fakten (vollständig)")
                    ForEach(nonEmptyFactGroups, id: \.0) { group, facts in
                        NavigationLink {
                            ResultFactGroupView(group: group, facts: facts)
                        } label: {
                            hubLink(title: group.rawValue, count: facts.count)
                        }
                        .buttonStyle(.plain)
                    }
                }

                sectionHeader("Untersuchungsqualität (vollständig)")
                NavigationLink {
                    ResultDataQualityListView(items: document.dataQuality)
                } label: {
                    hubLink(title: "Datenqualität", count: document.dataQuality.count)
                }
                .buttonStyle(.plain)

                sectionHeader("Methodik & Integrität")
                NavigationLink {
                    ResultMethodologyView(document: document)
                } label: {
                    hubLink(title: "Methodik und Integritätsnachweise", count: nil)
                }
                .buttonStyle(.plain)

                sectionHeader("Zuordnung & Fotos")
                if let photosEntryId, history.entries.contains(where: { $0.id == photosEntryId }) {
                    CheckPhotosSection(entryId: photosEntryId)
                } else {
                    Text("Keine gespeicherten Fotos für diese Sitzung.")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textMuted)
                }
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
            .padding(.bottom, Theme.Space.xxl)
        }
        .background(Theme.bg.ignoresSafeArea())
        .modifier(ExtendedHubChrome(embedded: embedded))
        .preferredColorScheme(.dark)
    }

    private struct ExtendedHubChrome: ViewModifier {
        let embedded: Bool

        @ViewBuilder
        func body(content: Content) -> some View {
            if embedded {
                content
            } else {
                content.scootCompactNavigationBar("Erweiterte technische Daten")
            }
        }
    }

    private var identificationCard: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            if let m = document.identification.manufacturer {
                kv("Hersteller", m)
            }
            if let m = document.identification.model {
                kv("Modell", m)
            }
            if let v = document.identification.modelVariant {
                kv("Variante", v)
            }
            kv("Identifikationsmethode", document.identification.identificationMethod)
            kv("Modellkonfidenz", document.identification.modelConfidence)
            ForEach(Array(document.identification.identifiers.enumerated()), id: \.offset) { _, row in
                kv(row.key, row.value)
            }
        }
        .padding(Theme.Space.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(Theme.sectionTitle)
            .foregroundStyle(Theme.textPrimary)
    }

    private func hubLink(title: String, count: Int?) -> some View {
        HStack {
            Text(title)
                .font(Theme.cardTitle)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(2)
            Spacer(minLength: 0)
            if let count {
                Text("\(count)")
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: Theme.Icon.chevron, weight: .semibold))
                .foregroundStyle(Theme.textMuted)
        }
        .padding(Theme.Space.cardPadding)
        .background(Theme.surfaceSecondary)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous))
        .accessibilityAddTraits(.isButton)
    }

    private func kv(_ k: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(k)
                .font(Theme.meta)
                .foregroundStyle(Theme.textMuted)
            Text(v)
                .font(Theme.caption.monospaced())
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct ResultKeyValueListView: View {
    let title: String
    let rows: [ProtocolReportDocument.KeyValue]

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.Space.sm) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.key)
                            .font(Theme.fieldLabel)
                            .foregroundStyle(Theme.textMuted)
                        Text(row.value)
                            .font(Theme.fieldValue.monospaced())
                            .foregroundStyle(Theme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(row.kind)
                            .font(Theme.meta)
                            .foregroundStyle(Theme.accent)
                    }
                    .padding(Theme.Space.cardPadding)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.card)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous))
                }
            }
            .scootPagePadding()
            .padding(.bottom, Theme.Space.xxl)
        }
        .background(Theme.bg.ignoresSafeArea())
        .scootCompactNavigationBar(title)
        .preferredColorScheme(.dark)
    }
}

struct ResultFactGroupView: View {
    let group: FactGroup
    let facts: [MeasuredFact]

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(Array(facts.enumerated()), id: \.element.id) { index, fact in
                    if index > 0 { Divider().overlay(Theme.border) }
                    FactRow(fact: fact)
                }
            }
            .scootPagePadding()
            .padding(.bottom, Theme.Space.xxl)
        }
        .background(Theme.bg.ignoresSafeArea())
        .scootCompactNavigationBar(group.rawValue)
        .preferredColorScheme(.dark)
    }
}

struct ResultDataQualityListView: View {
    let items: [ProtocolReportDocument.DataQualityItem]

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.Space.sm) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.topic)
                            .font(Theme.cardTitle)
                            .foregroundStyle(Theme.textPrimary)
                        Text(item.status.rawValue)
                            .font(Theme.caption.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                        Text(item.detail)
                            .font(Theme.caption)
                            .foregroundStyle(Theme.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(Theme.Space.cardPadding)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.card)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                }
            }
            .scootPagePadding()
            .padding(.bottom, Theme.Space.xxl)
        }
        .background(Theme.bg.ignoresSafeArea())
        .scootCompactNavigationBar("Datenqualität")
        .preferredColorScheme(.dark)
    }
}

struct ResultMethodologyView: View {
    let document: ProtocolReportDocument

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.lg) {
                labeledList("Schnittstelle", [document.methodology.interface])
                labeledList("Schritte", document.methodology.stepsPerformed)
                labeledList("Rohdatenarten", document.methodology.rawDataKinds)
                labeledList("Parser / Referenzen", document.methodology.parsersAndReferences)
                labeledList("Grenzen", document.methodology.limits)

                Text("Integrität")
                    .font(Theme.sectionTitle)
                    .foregroundStyle(Theme.textPrimary)
                kv("Untersuchungs-ID", document.integrity.investigationId)
                kv("App-Version", document.integrity.appVersion)
                kv("Parser", document.integrity.parserVersion)
                kv("Katalog", "\(document.integrity.catalogVersion)")
                if let sha = document.integrity.sha256Evidence {
                    kv("SHA-256 Evidence", sha)
                }
                if let fp = document.integrity.sha256Fingerprint {
                    kv("SHA-256 Fingerprint", fp)
                }
                labeledList("Rohdaten-Referenzen", document.integrity.rawDataReferences)
            }
            .scootPagePadding()
            .padding(.bottom, Theme.Space.xxl)
        }
        .background(Theme.bg.ignoresSafeArea())
        .scootCompactNavigationBar("Methodik & Integrität")
        .preferredColorScheme(.dark)
    }

    private func labeledList(_ title: String, _ items: [String]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(title)
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
            if items.isEmpty {
                Text("—")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textMuted)
            } else {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    Text("• \(item)")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func kv(_ k: String, _ v: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(k).font(Theme.meta).foregroundStyle(Theme.textMuted)
            Text(v).font(Theme.caption.monospaced()).foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
