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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.section) {
                VStack(alignment: .leading, spacing: Theme.Space.titleStack) {
                    PageTitle(text: "Prüfen")
                    Text(
                        AppFeatureFlags.firmwareLabVisible
                            ? "Auslesen, Firmware und kombinierte Untersuchungen an einem Ort."
                            : "Fahrzeuge auslesen und Untersuchungen dokumentieren."
                    )
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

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

                        if AppFeatureFlags.firmwareLabVisible {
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
                }

                savedAnalysesSection

                if !store.resumableRecords.isEmpty {
                    VStack(alignment: .leading, spacing: Theme.Space.sm) {
                        Text("Untersuchung fortsetzen")
                            .font(Theme.sectionTitle)
                            .foregroundStyle(Theme.textPrimary)
                        ForEach(store.resumableRecords.prefix(4)) { rec in
                            Button {
                                onOpenInvestigation?(rec)
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(rec.title)
                                        .font(Theme.cardTitle)
                                        .foregroundStyle(Theme.textPrimary)
                                        .lineLimit(1)
                                    Text(rec.resumeSubtitle)
                                        .font(Theme.meta)
                                        .foregroundStyle(Theme.textSecondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .padding(Theme.Space.cardPadding)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Theme.card)
                                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                            }
                            .buttonStyle(.plain)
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

    private var savedAnalysesSection: some View {
        Button {
            onOpenSavedAnalyses?()
        } label: {
            HStack(spacing: Theme.Space.md) {
                Image(systemName: "list.clipboard")
                    .font(.system(size: Theme.Icon.standard, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 22)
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
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Theme.textMuted)
            }
            .padding(.horizontal, Theme.Space.cardPadding)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surfaceSecondary)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                    .stroke(Theme.border, lineWidth: Theme.Control.hairline)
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
