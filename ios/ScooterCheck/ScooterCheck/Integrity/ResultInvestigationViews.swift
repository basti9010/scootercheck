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

// MARK: - Ebene 1: Übersicht

/// Dreistufige Untersuchungs-UI (UX Redesign 3.1 / M3).
/// Ebene 1 = Viewport; Ebene 2/3 per NavigationLink — Zustand bleibt in ContentView.
/// UI 5.0: ScootPageHeader + matte Theme.card / Theme.line (Analyse chrome).
struct ResultOverviewView<Banners: View, Telemetry: View>: View {
    let result: IntegrityResult
    let document: ProtocolReportDocument
    var photosEntryId: UUID?
    @ViewBuilder var banners: () -> Banners
    @ViewBuilder var telemetry: () -> Telemetry

    private var topFindings: [ProtocolReportDocument.FindingBlock] {
        Array(document.findings.prefix(5))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.section) {
            ScootPageHeader(
                title: "Analyse",
                subtitle: "Prüfung und Evidenz — fehlende Daten ≠ 0"
            )
            Text("Abweichung allein ist kein Manipulationsbeweis. Fehlende oder nicht gelesene Werte werden nicht als 0 dargestellt.")
                .font(Theme.meta)
                .foregroundStyle(Theme.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            headerBlock
            banners()
            telemetry()
            qualityBlock
            findingsPreview
            navigationLinks
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var headerBlock: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            HStack(alignment: .center, spacing: Theme.Space.lg) {
                ScoreRing(score: result.score, color: Theme.verdict(result.verdict))
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    // Chrome uses badge titles — no unsupported “Manipuliert” wording.
                    Text(Theme.verdictBadgeTitle(result.verdict))
                        .font(Theme.sectionTitle)
                        .foregroundStyle(Theme.verdict(result.verdict))
                        .accessibilityAddTraits(.isHeader)
                    Text(document.overall.scoreNote)
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    if let model = document.identification.model {
                        Text(modelLabel(model))
                            .font(Theme.secondary)
                            .foregroundStyle(Theme.accent)
                            .lineLimit(2)
                    }
                    Text("Prüfung \(document.overview.investigationId)")
                        .font(Theme.meta)
                        .foregroundStyle(Theme.textMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }

            Text(document.overview.summary)
                .font(Theme.body)
                .foregroundStyle(Theme.textBody)
                .fixedSize(horizontal: false, vertical: true)

            if !document.overview.limitationHints.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Text("Einschränkungen")
                        .font(Theme.caption.weight(.semibold))
                        .foregroundStyle(Theme.warn)
                    ForEach(Array(document.overview.limitationHints.prefix(3).enumerated()), id: \.offset) { _, hint in
                        Text("• \(hint)")
                            .font(Theme.caption)
                            .foregroundStyle(Theme.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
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
        .accessibilityElement(children: .contain)
    }

    private var qualityBlock: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("Untersuchungsqualität")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
            ForEach(Array(document.dataQuality.prefix(6).enumerated()), id: \.offset) { _, item in
                HStack(alignment: .top, spacing: Theme.Space.sm) {
                    Image(systemName: qualityIcon(item.status))
                        .font(.system(size: Theme.Icon.compact, weight: .semibold))
                        .foregroundStyle(qualityColor(item.status))
                        .frame(width: 18)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
                            Text(item.topic)
                                .font(Theme.caption.weight(.semibold))
                                .foregroundStyle(Theme.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            DataQualityBadge(status: item.status)
                        }
                        Text(item.detail)
                            .font(Theme.meta)
                            .foregroundStyle(Theme.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .accessibilityElement(children: .combine)
            }
            if document.dataQuality.count > 6 {
                Text("+\(document.dataQuality.count - 6) weitere Qualitätsangaben unter Erweiterte Daten")
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
            }
        }
    }

    private var findingsPreview: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            HStack {
                Text("Wichtigste Befunde")
                    .font(Theme.sectionTitle)
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: 0)
                Text("\(document.findings.count)")
                    .font(Theme.meta.weight(.semibold))
                    .foregroundStyle(Theme.textMuted)
                    .accessibilityLabel("\(document.findings.count) Befunde")
            }

            if document.findings.isEmpty {
                Text("Keine urteilsrelevanten Befunde dokumentiert.")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textSecondary)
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
        }
    }

    private var navigationLinks: some View {
        VStack(spacing: Theme.Space.sm) {
            NavigationLink {
                ResultFindingsListView(findings: document.findings)
            } label: {
                scootNavRow(
                    title: "Alle technischen Befunde",
                    subtitle: document.findings.isEmpty
                        ? "Keine Befunde"
                        : "\(document.findings.count) Befunde · Report-IDs F-01…",
                    systemImage: "list.bullet.rectangle"
                )
            }
            .buttonStyle(.plain)

            NavigationLink {
                ResultExtendedHubView(
                    result: result,
                    document: document,
                    photosEntryId: photosEntryId
                )
            } label: {
                scootNavRow(
                    title: "Erweiterte technische Daten",
                    subtitle: "Identifikation, Firmware, Konfiguration, Rohdaten, Fotos",
                    systemImage: "wrench.and.screwdriver"
                )
            }
            .buttonStyle(.plain)
        }
    }

    private func scootNavRow(title: String, subtitle: String, systemImage: String) -> some View {
        HStack(spacing: Theme.Space.md) {
            Image(systemName: systemImage)
                .font(.system(size: Theme.Icon.standard, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: Theme.Icon.standard, height: Theme.Icon.standard)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text(subtitle)
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: Theme.Icon.chevron, weight: .semibold))
                .foregroundStyle(Theme.textMuted)
        }
        .padding(Theme.Space.cardPadding)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                .stroke(Theme.line, lineWidth: Theme.Control.hairline)
        )
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    private func modelLabel(_ model: String) -> String {
        var parts = [model]
        if let variant = document.identification.modelVariant, !variant.isEmpty {
            parts.append(variant)
        }
        return parts.joined(separator: " · ")
    }

    private func qualityIcon(_ status: ReportDataAvailability) -> String {
        switch status {
        case .available: return "checkmark.circle.fill"
        case .contradictory: return "exclamationmark.triangle.fill"
        case .notVerified: return "questionmark.circle"
        case .notRead, .notAvailable, .notSupported: return "minus.circle"
        }
    }

    private func qualityColor(_ status: ReportDataAvailability) -> Color {
        switch status {
        case .available: return Theme.accent
        case .contradictory: return Theme.danger
        case .notVerified: return Theme.warn
        case .notRead, .notAvailable, .notSupported: return Theme.textMuted
        }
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
                Text(FindingChrome.strengthLabel(for: block))
                    .font(Theme.badgeFont)
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(FindingChrome.strengthColor(for: block).opacity(0.85))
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
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                .stroke(Theme.line, lineWidth: Theme.Control.hairline)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(block.findingId) \(block.title) \(FindingChrome.strengthLabel(for: block)) \(block.evidenceTier.rawValue)")
    }
}

struct ResultFindingsListView: View {
    let findings: [ProtocolReportDocument.FindingBlock]

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.Space.sm) {
                // Nav-Titel bleibt; kein zweites ScootPageHeader (Header-Überlagerung).
                Text(findings.isEmpty
                     ? "Keine urteilsrelevanten Befunde."
                     : "IDs entsprechen Prüfbericht 2.0 (F-01…). Tippen öffnet die Begründung.")
                    .font(Theme.secondary)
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
        .navigationTitle("Technische Befunde")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.dark)
    }
}

struct ResultFindingDetailView: View {
    let block: ProtocolReportDocument.FindingBlock

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.lg) {
                ScootPageHeader(title: block.title, subtitle: block.findingId)

                Text("Marker \(block.markerId) · Evidenz nachvollziehbar — keine erfundenen Nachweise.")
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)

                metaRow("Bewertungsstatus", FindingChrome.strengthLabel(for: block))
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
        .navigationTitle(block.findingId)
        .navigationBarTitleDisplayMode(.inline)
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
                // Nav-Titel bleibt; Honesty-Hinweis statt PageTitle/großem Icon.
                Text("Alle vorhandenen Messwerte und Metadaten. Fehlende Daten werden nicht erfunden.")
                    .font(Theme.secondary)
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
        .navigationTitle("Erweiterte technische Daten")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.dark)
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
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                .stroke(Theme.line, lineWidth: Theme.Control.hairline)
        )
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
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                .stroke(Theme.line, lineWidth: Theme.Control.hairline)
        )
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
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                            .stroke(Theme.line, lineWidth: Theme.Control.hairline)
                    )
                }
            }
            .scootPagePadding()
            .padding(.bottom, Theme.Space.xxl)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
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
                    if index > 0 {
                        Rectangle()
                            .fill(Theme.line.opacity(0.55))
                            .frame(height: Theme.Control.hairline)
                    }
                    FactRow(fact: fact)
                }
            }
            .padding(.horizontal, Theme.Space.cardPadding)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                    .stroke(Theme.line, lineWidth: Theme.Control.hairline)
            )
            .scootPagePadding()
            .padding(.bottom, Theme.Space.xxl)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle(group.rawValue)
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.dark)
    }
}

struct ResultDataQualityListView: View {
    let items: [ProtocolReportDocument.DataQualityItem]

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: Theme.Space.sm) {
                Text("Fehlende oder nicht gelesene Werte werden nicht als 0 dargestellt.")
                    .font(Theme.secondary)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
                            Text(item.topic)
                                .font(Theme.cardTitle)
                                .foregroundStyle(Theme.textPrimary)
                            DataQualityBadge(status: item.status)
                        }
                        Text(item.detail)
                            .font(Theme.caption)
                            .foregroundStyle(Theme.textMuted)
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
                }
            }
            .scootPagePadding()
            .padding(.bottom, Theme.Space.xxl)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("Datenqualität")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.dark)
    }
}

struct ResultMethodologyView: View {
    let document: ProtocolReportDocument

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.lg) {
                Text("Nachweise und Grenzen — keine erfundenen Befunde.")
                    .font(Theme.secondary)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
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
        .navigationTitle("Methodik & Integrität")
        .navigationBarTitleDisplayMode(.inline)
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
