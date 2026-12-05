import SwiftUI

/// Zentraler Einstieg „E-Scooter-Analyse“ — drei Analysewege + gespeicherte Analysen.
struct InvestigationHubView: View {
    var onScooterOnly: () -> Void
    var onFirmwareOnly: () -> Void
    var onCombined: () -> Void
    var onOpenSavedAnalyses: (() -> Void)? = nil
    var onOpenInvestigation: ((InvestigationRecord) -> Void)? = nil

    @ObservedObject private var store = InvestigationStore.shared
    @ObservedObject private var history = ProtocolHistoryStore.shared
    @State private var searchQuery = ""
    @State private var kindFilter: KindFilter = .all

    private enum KindFilter: String, CaseIterable, Identifiable {
        case all
        case scooterOnly
        case firmwareOnly
        case combined

        var id: String { rawValue }

        var title: String {
            switch self {
            case .all: return "Alle"
            case .scooterOnly: return "Scooter"
            case .firmwareOnly: return "Firmware"
            case .combined: return "Kombiniert"
            }
        }

        func matches(_ kind: InvestigationKind) -> Bool {
            switch self {
            case .all: return true
            case .scooterOnly: return kind == .scooterOnly
            case .firmwareOnly: return kind == .firmwareOnly
            case .combined: return kind == .combined
            }
        }
    }

    private var filteredResumable: [InvestigationRecord] {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return store.resumableRecords.filter { rec in
            guard kindFilter.matches(rec.kind) else { return false }
            guard !q.isEmpty else { return true }
            return rec.searchableText.contains(q)
        }
    }

    private var isFiltering: Bool {
        !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || kindFilter != .all
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.section) {
                ScootPageHeader(
                    title: "E-Scooter-Analyse",
                    subtitle: "Auslesen, Firmware und kombinierte Untersuchungen an einem Ort."
                )

                VStack(alignment: .leading, spacing: Theme.Space.sm) {
                    Text("Neue Analyse")
                        .font(Theme.sectionTitle)
                        .foregroundStyle(Theme.textPrimary)

                    VStack(spacing: Theme.Space.listGap) {
                        ScootFunctionCard(
                            title: "E-Scooter auslesen",
                            subtitle: "E-Scooter über Bluetooth erkennen und technisch auslesen.",
                            systemImage: "antenna.radiowaves.left.and.right",
                            action: onScooterOnly
                        )

                        ScootFunctionCard(
                            title: "Firmware analysieren",
                            subtitle: "Firmwaredateien technisch und forensisch untersuchen.",
                            systemImage: "doc.text.magnifyingglass",
                            action: onFirmwareOnly
                        )

                        ScootFunctionCard(
                            title: "Kombinierte Analyse",
                            subtitle: "Bluetooth-Auslesung und Firmwareanalyse gemeinsam auswerten.",
                            systemImage: "link",
                            action: onCombined
                        )
                    }
                }

                savedAnalysesSection

                if !store.resumableRecords.isEmpty {
                    VStack(alignment: .leading, spacing: Theme.Space.sm) {
                        Text("Untersuchung fortsetzen")
                            .font(Theme.sectionTitle)
                            .foregroundStyle(Theme.textPrimary)

                        resumeSearchField
                        resumeFilterBar

                        if filteredResumable.isEmpty {
                            Text(
                                isFiltering
                                    ? "Keine Treffer — Suche oder Filter anpassen."
                                    : "Keine fortsetzbaren Untersuchungen."
                            )
                            .font(Theme.caption)
                            .foregroundStyle(Theme.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                        } else {
                            ForEach(filteredResumable.prefix(8)) { rec in
                                Button {
                                    onOpenInvestigation?(rec)
                                } label: {
                                    HStack(alignment: .center, spacing: Theme.Space.md) {
                                        // PENDING vehicle art → always scooter_generic.
                                        ScooterModelThumbnail(
                                            assetName: ScooterThumbnailAsset.name(
                                                profile: nil,
                                                family: nil,
                                                modelLabel: rec.readout?.modelLabel
                                            ),
                                            width: 44,
                                            height: 40
                                        )
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(rec.title)
                                                .font(Theme.cardTitle)
                                                .foregroundStyle(Theme.textPrimary)
                                                .lineLimit(1)
                                            Text(rec.kind.label)
                                                .font(Theme.meta.weight(.semibold))
                                                .foregroundStyle(Theme.textSecondary)
                                            Text(rec.resumeSubtitle)
                                                .font(Theme.meta)
                                                .foregroundStyle(Theme.textMuted)
                                                .fixedSize(horizontal: false, vertical: true)
                                                .lineLimit(2)
                                        }
                                        Spacer(minLength: 0)
                                        Image(systemName: "chevron.right")
                                            .font(.system(size: Theme.Icon.chevron, weight: .semibold))
                                            .foregroundStyle(Theme.textMuted)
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
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                AppCopyrightFooter()
                    .frame(maxWidth: .infinity)
                    .padding(.top, Theme.Space.sm)
                    .padding(.bottom, Theme.Space.xxl)
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
        }
        .background(Theme.bg.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private var resumeSearchField: some View {
        HStack(spacing: Theme.Space.md) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: Theme.Icon.standard, weight: .medium))
                .foregroundStyle(Theme.textMuted)
            TextField("Untersuchungen durchsuchen …", text: $searchQuery)
                .font(Theme.fieldValue)
                .foregroundStyle(Theme.textPrimary)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !searchQuery.isEmpty {
                Button {
                    searchQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: Theme.Icon.standard))
                        .foregroundStyle(Theme.textMuted)
                        .frame(width: 36, height: 36)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Suche löschen")
            }
        }
        .padding(.horizontal, Theme.Space.md)
        .padding(.vertical, 10)
        .background(Theme.surfaceSecondary)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous)
                .stroke(Theme.border, lineWidth: Theme.Control.hairline)
        )
    }

    private var resumeFilterBar: some View {
        HStack(spacing: Theme.Space.sm) {
            Menu {
                Picker("Art", selection: $kindFilter) {
                    ForEach(KindFilter.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "line.3.horizontal.decrease.circle")
                        .font(.system(size: Theme.Icon.compact, weight: .medium))
                    Text(kindFilter == .all ? "Filter" : kindFilter.title)
                        .font(Theme.meta.weight(.medium))
                }
                .foregroundStyle(Theme.accent)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(Theme.surfaceSecondary)
                .clipShape(Capsule())
            }
            .accessibilityLabel("Untersuchungsart filtern")

            if isFiltering {
                Text("\(filteredResumable.count) Treffer")
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
            }
            Spacer(minLength: 0)
        }
    }

    private var savedAnalysesSection: some View {
        Button {
            onOpenSavedAnalyses?()
        } label: {
            HStack(spacing: Theme.Space.md) {
                Image(systemName: "list.clipboard")
                    .font(.system(size: Theme.Icon.standard, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: Theme.Icon.standard, height: Theme.Icon.standard)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Gespeicherte Analysen")
                        .font(Theme.cardTitle)
                        .foregroundStyle(Theme.textPrimary)
                    Text(savedAnalysesSubtitle)
                        .font(Theme.meta)
                        .foregroundStyle(Theme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: Theme.Icon.chevron, weight: .semibold))
                    .foregroundStyle(Theme.textMuted)
            }
            .padding(.horizontal, Theme.Space.cardPadding)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                    .stroke(Theme.line, lineWidth: Theme.Control.hairline)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Gespeicherte Analysen")
    }

    private var savedAnalysesSubtitle: String {
        let count = history.activeCount
        if count == 0 {
            return "Bisherige Untersuchungen und Prüfberichte."
        }
        return "Bisherige Untersuchungen und Prüfberichte · \(count) aktiv"
    }
}

/// Kompakte Schrittanzeige für den Combined-Flow.
struct CombinedInvestigationProgressBar: View {
    var step: CombinedInvestigationStep

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text(step.progressLabel)
                .font(Theme.meta.weight(.semibold))
                .foregroundStyle(Theme.accent)
            Text(step.title)
                .font(Theme.cardTitle)
                .foregroundStyle(Theme.textPrimary)
            VStack(alignment: .leading, spacing: 6) {
                ForEach(CombinedInvestigationStep.allCases, id: \.rawValue) { s in
                    HStack(spacing: 8) {
                        Image(systemName: icon(for: s))
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(color(for: s))
                            .frame(width: 16)
                        Text(s.title)
                            .font(Theme.caption)
                            .foregroundStyle(s == step ? Theme.textPrimary : Theme.textSecondary)
                    }
                }
            }
        }
        .padding(Theme.Space.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
    }

    private func icon(for s: CombinedInvestigationStep) -> String {
        if s.rawValue < step.rawValue { return "checkmark.circle.fill" }
        if s == step { return "largecircle.fill.circle" }
        return "circle"
    }

    private func color(for s: CombinedInvestigationStep) -> Color {
        if s.rawValue < step.rawValue { return Theme.accent }
        if s == step { return Theme.accent }
        return Theme.textMuted
    }
}
