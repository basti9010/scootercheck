import SwiftUI

enum AktenDetailTab: String, CaseIterable, Identifiable {
    case overview
    case bericht
    case rohdaten

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "Übersicht"
        case .bericht: return "Prüfbericht"
        case .rohdaten: return "Rohdaten"
        }
    }
}

/// Aktenansicht für ein gespeichertes Protokoll — offline, ohne BLE.
struct AktenDetailView: View {
    @ObservedObject private var history = ProtocolHistoryStore.shared
    let entry: ProtocolHistoryStore.Entry
    var onDismiss: () -> Void
    var onOpenClassicResult: ((ProtocolHistoryStore.Entry) -> Void)?

    @State private var tab: AktenDetailTab = .overview
    @State private var integrityStatus: AktenIntegrityStatus = .notPossible
    @State private var verifyBusy = false
    @State private var versionBusy = false
    @State private var statusMessage: String?
    /// `sheet(item:)` statt `isPresented` + separatem State: sonst rendert SwiftUI das
    /// Share-Sheet beim ersten Öffnen mit dem alten Wert (nil) und es bleibt leer.
    @State private var sharePayload: SharePayload?

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    private var session: CheckSession? { history.loadSession(id: entry.id) }
    private var inventory: AktenPackInventory {
        history.artifactInventory(for: entry)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()
                VStack(spacing: 0) {
                    ScootCompactNavHeader(
                        title: entry.protocolNumber,
                        subtitle: entry.profile.family.title,
                        leading: {
                            ScootNavIconButton(systemName: "chevron.down", accessibilityLabel: "Schließen") {
                                onDismiss()
                            }
                        },
                        trailing: { EmptyView() }
                    )
                    Picker("Bereich", selection: $tab) {
                        ForEach(AktenDetailTab.allCases) { t in
                            Text(t.title).tag(t)
                        }
                    }
                    .scootSegmented()
                    .padding(.horizontal, Theme.Space.page)
                    .padding(.vertical, Theme.Space.sm)

                    TabView(selection: $tab) {
                        overviewTab.tag(AktenDetailTab.overview)
                        berichtTab.tag(AktenDetailTab.bericht)
                        rohdatenTab.tag(AktenDetailTab.rohdaten)
                    }
                    .tabViewStyle(.page(indexDisplayMode: .never))
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .preferredColorScheme(.dark)
            .onAppear {
                integrityStatus = history.verifyPackIntegrity(for: entry)
            }
            .sheet(item: $sharePayload) { payload in
                ActivityShare(items: payload.items, subject: payload.subject)
            }
            .overlay(alignment: .bottom) {
                if let statusMessage {
                    Text(statusMessage)
                        .font(Theme.meta.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Theme.accent.opacity(0.95))
                        .clipShape(Capsule())
                        .padding(.bottom, 24)
                }
            }
        }
    }

    // MARK: - Tabs

    private var overviewTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.lg) {
                HStack(alignment: .top, spacing: Theme.Space.md) {
                    ScooterModelThumbnail(
                        assetName: ScooterThumbnailAsset.name(for: entry.profile),
                        preset: .akten
                    )
                    VStack(alignment: .leading, spacing: 4) {
                        Text(entry.profile.family.title)
                            .font(Theme.cardTitle)
                            .foregroundStyle(Theme.textPrimary)
                        Text("SN: \(entry.serialDisplay ?? "nicht vorhanden")")
                            .font(Theme.meta)
                            .foregroundStyle(Theme.textSecondary)
                        if let verdict = entry.verdict {
                            Text(verdict.label)
                                .font(Theme.meta.weight(.semibold))
                                .foregroundStyle(Theme.verdict(verdict))
                        }
                        Text(Self.dateFormatter.string(from: entry.createdAt))
                            .font(Theme.meta)
                            .foregroundStyle(Theme.textMuted)
                    }
                }

                findingsSummary

                Text("Artefakte")
                    .font(Theme.sectionTitle)
                    .foregroundStyle(Theme.textPrimary)
                artifactChips

                integrityCard

                if let onOpenClassicResult {
                    Button {
                        onOpenClassicResult(entry)
                    } label: {
                        Text("In Ergebnisansicht öffnen")
                            .font(Theme.button)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.ink)
                    .background(Theme.accent)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                }
            }
            .scootPagePadding()
            .padding(.bottom, Theme.Space.xxl)
        }
    }

    private var findingsSummary: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text("Befunde")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
            if let result = session?.result, !result.findings.isEmpty {
                ForEach(result.findings.prefix(6), id: \.id) { finding in
                    Text("• \(finding.title)")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if result.findings.count > 6 {
                    Text("+ \(result.findings.count - 6) weitere")
                        .font(Theme.meta)
                        .foregroundStyle(Theme.textMuted)
                }
            } else {
                Text("Keine Befundliste in der Session.")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textMuted)
            }
        }
    }

    private var artifactChips: some View {
        let kinds: [AktenArtifactKind] = [.pruefberichtPDF, .datenJSON, .rohdatenPDF, .integrityManifest]
        return FlowLayoutAkten(spacing: 8) {
            ForEach(kinds, id: \.self) { kind in
                chip(for: kind, availability: inventory.availability(for: kind))
            }
        }
    }

    private func chip(for kind: AktenArtifactKind, availability: AktenArtifactAvailability) -> some View {
        let (label, color): (String, Color) = {
            switch availability {
            case .present:
                return ("\(kind.germanLabel): vorhanden", Theme.accent.opacity(0.25))
            case .missing:
                return ("\(kind.germanLabel): fehlt", Theme.border.opacity(0.5))
            case .damaged(_, let reason):
                return ("\(kind.germanLabel): \(reason)", Theme.danger.opacity(0.2))
            }
        }()
        return Text(label)
            .font(Theme.meta.weight(.semibold))
            .foregroundStyle(Theme.textPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(color)
            .clipShape(Capsule())
    }

    private var integrityCard: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(integrityStatus.label)
                .font(Theme.cardTitle)
                .foregroundStyle(Theme.textPrimary)
            Text(integrityStatus.detail)
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
            Text(AktenIntegrityStatus.measurementDisclaimer)
                .font(Theme.meta)
                .foregroundStyle(Theme.textMuted)
                .fixedSize(horizontal: false, vertical: true)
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

    private var berichtTab: some View {
        VStack(spacing: Theme.Space.sm) {
            if let url = history.archivedBerichtURL(for: entry) {
                HStack {
                    Text(primaryBerichtLabel(url: url))
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textSecondary)
                    Spacer()
                    Button("Exportieren") {
                        sharePayload = SharePayload(items: [url], subject: "ScooterCheck \(entry.protocolNumber)")
                    }
                    .font(Theme.secondary.weight(.semibold))
                    .foregroundStyle(Theme.accent)
                }
                .padding(.horizontal, Theme.Space.page)
                AktenPDFKitView(fileURL: url, onShare: { u in
                    sharePayload = SharePayload(items: [u], subject: "ScooterCheck \(entry.protocolNumber)")
                }, onPrint: { u in
                    if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                       let root = scene.windows.first?.rootViewController {
                        AktenPDFExport.presentPrint(url: u, from: root)
                    }
                })
            } else {
                VStack(spacing: Theme.Space.md) {
                    Text("Archivierter Prüfbericht fehlt")
                        .font(Theme.cardTitle)
                        .foregroundStyle(Theme.textSecondary)
                    Text("Es wird keine PDF im Hintergrund neu erzeugt. Du kannst optional eine neue Berichtversion anlegen — die Originaldatei bleibt unangetastet.")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textMuted)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                    Button {
                        createNewBerichtVersion()
                    } label: {
                        Text(versionBusy ? "Erzeuge…" : "Neue Berichtversion erstellen")
                            .font(Theme.button)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.ink)
                    .background(Theme.accent)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                    .disabled(versionBusy)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            if history.archivedBerichtURL(for: entry) != nil {
                Button {
                    createNewBerichtVersion()
                } label: {
                    Text(versionBusy ? "Erzeuge…" : "Neue Berichtversion (Original behalten)")
                        .font(Theme.secondary.weight(.semibold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.accent)
                .disabled(versionBusy)
                .padding(.bottom, Theme.Space.md)
            }
        }
    }

    private func primaryBerichtLabel(url: URL) -> String {
        let header = AppSettings.shared.reportHeaderText.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = url.lastPathComponent
        if header.isEmpty { return "Archiviert: \(name)" }
        return "\(header) · \(name)"
    }

    private var rohdatenTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.md) {
                AktenRawDataViewer(
                    session: session,
                    jsonURL: history.archivedJSONURL(for: entry),
                    binaryRawURLs: binaryRawFileURLs
                )
                Button {
                    runIntegrityVerify()
                } label: {
                    Text(verifyBusy ? "Prüfe…" : "Integrität prüfen")
                        .font(Theme.button)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.ink)
                .background(Theme.card)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                        .stroke(Theme.accent, lineWidth: 1)
                )
                .disabled(verifyBusy)
            }
            .scootPagePadding()
            .padding(.bottom, Theme.Space.xxl)
        }
    }

    private var binaryRawFileURLs: [URL] {
        let dir = inventory.directoryURL
        return inventory.binaryRawPaths.map { dir.appendingPathComponent($0) }
    }

    private func runIntegrityVerify() {
        verifyBusy = true
        integrityStatus = history.verifyPackIntegrity(for: entry)
        verifyBusy = false
        flash("Integrität: \(integrityStatus.label)")
    }

    private func createNewBerichtVersion() {
        versionBusy = true
        defer { versionBusy = false }
        do {
            let url = try history.regenerateBerichtVersion(for: entry)
            integrityStatus = history.verifyPackIntegrity(for: entry)
            flash("Neue Version: \(url.lastPathComponent)")
            tab = .bericht
        } catch {
            flash(error.localizedDescription)
        }
    }

    private func flash(_ text: String) {
        statusMessage = text
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            statusMessage = nil
        }
    }
}

/// Einfaches Zeilen-Wrap für Chips.
private struct FlowLayoutAkten<Content: View>: View {
    var spacing: CGFloat
    @ViewBuilder var content: () -> Content

    var body: some View {
        _FlowLayoutAkten(spacing: spacing) { content() }
    }
}

private struct _FlowLayoutAkten: Layout {
    var spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let result = arrange(proposal: proposal, subviews: subviews)
        return result.size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = arrange(proposal: proposal, subviews: subviews)
        for (index, frame) in result.frames.enumerated() {
            subviews[index].place(
                at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY),
                proposal: ProposedViewSize(frame.size)
            )
        }
    }

    private func arrange(proposal: ProposedViewSize, subviews: Subviews) -> (size: CGSize, frames: [CGRect]) {
        let maxWidth = proposal.width ?? UIScreen.main.bounds.width
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var frames: [CGRect] = []
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x + size.width > maxWidth, x > 0 {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            rowHeight = max(rowHeight, size.height)
            x += size.width + spacing
        }
        return (CGSize(width: maxWidth, height: y + rowHeight), frames)
    }
}