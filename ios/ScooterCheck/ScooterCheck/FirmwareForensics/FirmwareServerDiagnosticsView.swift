import SwiftUI
import UniformTypeIdentifiers

/// Settings → Administration → Serverdiagnose (Admin only).
/// Leichtgewichtiger Status vs. vollständige Funktionsdiagnose — Flags ≠ VERIFIED.
struct FirmwareServerDiagnosticsView: View {
    @ObservedObject private var settings = AppSettings.shared
    @EnvironmentObject private var auth: AuthSessionStore

    @State private var status: FirmwareDiagnosticsStatus?
    @State private var authOutcome: DiagnosticsAuthOutcome?
    @State private var lastSelftest: FirmwareDiagnosticsSelftest?
    @State private var isRefreshing = false
    @State private var isRunningFullDiagnostics = false
    @State private var banner: String?
    @State private var bannerIsError = false
    @State private var authHint: String?
    @State private var exportDocument = DiagnosticsJSONDocument(data: Data())
    @State private var showExporter = false
    @State private var expandedComponent: FirmwareDiagnosticsComponent?
    @State private var lastSuccessfulFunctionalTestAt: Date?
    @State private var pollTask: Task<Void, Never>?

    private var clientSnapshot: FirmwareServerAnalysisClient {
        FirmwareServerAnalysisClient.fromAppSettings()
    }

    /// Admin UI: Settings-ADMIN_API_TOKEN oder JWT-Rolle admin (Server prüft erneut).
    private var isAdmin: Bool {
        settings.isFirmwareDiagnosticsAdmin || (auth.isAdmin && auth.hasBearerToken)
    }

    private var displayRows: [FirmwareDiagnosticsComponentStatus] {
        if let selftestRows = lastSelftest?.components, !selftestRows.isEmpty,
           isRunningFullDiagnostics || lastSelftest?.state == "completed" || lastSelftest?.overallGrade != nil {
            // Prefer selftest component grades when a full run exists / is running.
            let normalized = FirmwareDiagnosticsStatusMapper.normalizedComponents(
                from: FirmwareDiagnosticsStatus(components: selftestRows)
            )
            // During early progress selftest may only have server — merge with status.
            if normalized.contains(where: { $0.grade != .unknown }) {
                return mergeRows(
                    base: FirmwareDiagnosticsStatusMapper.normalizedComponents(from: status ?? FirmwareDiagnosticsStatus()),
                    overlay: selftestRows
                )
            }
        }
        return FirmwareDiagnosticsStatusMapper.normalizedComponents(
            from: status ?? FirmwareDiagnosticsStatus()
        )
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.xxl) {
                    intro
                    if isRunningFullDiagnostics {
                        progressCard
                    }
                    componentSection
                    actionsSection
                    lastSelftestSection
                    exportSection
                    footnote
                }
                .scootPagePadding()
                .padding(.top, Theme.Space.sm)
                .padding(.bottom, Theme.Space.xxl)
            }
        }
        .toolbar(.visible, for: .navigationBar)
        .navigationTitle("Serverdiagnose")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.dark)
        .task { await refreshStatus(showBanner: false) }
        .onDisappear { pollTask?.cancel() }
        .fileExporter(
            isPresented: $showExporter,
            document: exportDocument,
            contentType: .json,
            defaultFilename: "scootercheck-serverdiagnose.json"
        ) { result in
            switch result {
            case .success:
                banner = "Lokaler Diagnosebericht exportiert."
                bannerIsError = false
            case .failure(let err):
                banner = err.localizedDescription
                bannerIsError = true
            }
        }
    }

    // MARK: - Sections

    private var intro: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("Leichtgewichtiger Status aus Flags. Grün nur nach bestandenem Funktionstest — Installation oder /health allein reichen nicht.")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if let overall = lastSelftest?.overallGrade ?? status?.overallGrade {
                gradeBadge(overall, label: "Gesamt")
            }

            if let authOutcome {
                Text(authOutcome.labelDE)
                    .font(Theme.caption.weight(.semibold))
                    .foregroundStyle(
                        authOutcome == .diagnosticsAuthorized ? Theme.accent : Theme.warn
                    )
            }

            if let authHint {
                Text(authHint)
                    .font(Theme.caption)
                    .foregroundStyle(Theme.warn)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let lastSuccessfulFunctionalTestAt {
                Text("Letzter erfolgreicher Funktionstest: \(Self.dateFormatter.string(from: lastSuccessfulFunctionalTestAt))")
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
                if isStale(lastSuccessfulFunctionalTestAt) {
                    Text("Testergebnis veraltet — erneut vollständige Diagnose starten.")
                        .font(Theme.meta.weight(.semibold))
                        .foregroundStyle(Theme.hintOrange)
                }
            }

            if let banner {
                Text(banner)
                    .font(Theme.caption)
                    .foregroundStyle(bannerIsError ? Theme.danger : Theme.accent)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var progressCard: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("Prüfung läuft")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
            if let phase = lastSelftest?.phase ?? lastSelftest?.message {
                Text(phase)
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ProgressView(value: Double(lastSelftest?.progressPercent ?? 0), total: 100)
                .tint(Theme.accent)
            Text("\(lastSelftest?.progressPercent ?? 0) %")
                .font(Theme.meta)
                .foregroundStyle(Theme.textMuted)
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

    private var componentSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("Komponenten")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)

            ForEach(displayRows) { row in
                componentRow(row)
            }
        }
    }

    private var actionsSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("Aktionen")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)

            ScootSecondaryButton(
                title: isRefreshing ? "Aktualisiere…" : "Status aktualisieren",
                systemImage: "arrow.clockwise"
            ) {
                Task { await refreshStatus(showBanner: true) }
            }
            .disabled(isRefreshing || isRunningFullDiagnostics)

            if isAdmin {
                ScootPrimaryButton(
                    title: isRunningFullDiagnostics
                        ? "Diagnose läuft…"
                        : "Vollständige Serverdiagnose starten",
                    systemImage: "stethoscope",
                    enabled: !(isRefreshing || isRunningFullDiagnostics),
                    busy: isRunningFullDiagnostics
                ) {
                    Task { await startFullDiagnostics() }
                }
            } else {
                Text("Vollständige Diagnose nur mit Admin-Anmeldung oder ADMIN_API_Token. Keine Client-Umgehung.")
                    .font(Theme.meta)
                    .foregroundStyle(Theme.warn)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var lastSelftestSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("Letzter Funktionstest")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)

            if let last = lastSelftest {
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    metaLine("ID", last.id)
                    if let state = last.state { metaLine("Status", state) }
                    if let grade = last.overallGrade {
                        HStack {
                            Text("Note")
                                .font(Theme.caption)
                                .foregroundStyle(Theme.textMuted)
                                .frame(width: 96, alignment: .leading)
                            gradeBadge(grade)
                        }
                    }
                    if let started = last.startedAt {
                        metaLine("Start", Self.dateFormatter.string(from: started))
                    }
                    if let finished = last.finishedAt {
                        metaLine("Ende", Self.dateFormatter.string(from: finished))
                    }
                    if let message = last.message, !message.isEmpty {
                        Text(message)
                            .font(Theme.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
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
            } else if isAdmin {
                Text("Noch kein Funktionstest. „Vollständige Serverdiagnose starten“ ausführen.")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Selftest-Historie nur mit Admin-Berechtigung.")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textMuted)
            }
        }
    }

    private var exportSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("Export")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)

            Text("Lokaler JSON-Export. Keine Tokens, Secrets oder Serverpfade.")
                .font(Theme.meta)
                .foregroundStyle(Theme.textMuted)

            ScootSecondaryButton(
                title: "Lokalen Status exportieren",
                systemImage: "square.and.arrow.up"
            ) {
                Task { await exportReport() }
            }
            .disabled(status == nil && lastSelftest == nil)
        }
    }

    private var footnote: some View {
        Text("Kein Shell-API, kein Env-Dump, keine Keys. `/v1/diagnostics/*` Admin-only. 401/403 = Auth, nicht zwingend Ausfall. Ghidra on-demand; Worker-Idle ≠ Fehler.")
            .font(Theme.meta)
            .foregroundStyle(Theme.textMuted)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Rows

    private func componentRow(_ row: FirmwareDiagnosticsComponentStatus) -> some View {
        let expanded = expandedComponent == row.component
        return VStack(alignment: .leading, spacing: 6) {
            Button {
                withAnimation(Theme.Motion.reduced) {
                    expandedComponent = expanded ? nil : row.component
                }
            } label: {
                HStack(alignment: .center, spacing: Theme.Space.md) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.component.labelDE)
                            .font(Theme.cardTitle)
                            .foregroundStyle(Theme.textPrimary)
                        Text(row.grade.installationCaptionDE)
                            .font(Theme.meta)
                            .foregroundStyle(Theme.textMuted)
                            .lineLimit(2)
                    }
                    Spacer(minLength: Theme.Space.sm)
                    gradeBadge(row.grade)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Theme.textMuted)
                }
            }
            .buttonStyle(.plain)

            if expanded {
                VStack(alignment: .leading, spacing: 4) {
                    metaLine("Status", row.grade.labelDE)
                    metaLine("Installation", installationLabel(row))
                    metaLine("Funktionstest", functionalLabel(row))
                    if let runtime = row.runtimeSec {
                        metaLine("Laufzeit", String(format: "%.2f s", runtime))
                    }
                    if let checked = status?.checkedAt ?? lastSelftest?.finishedAt ?? lastSelftest?.startedAt {
                        metaLine("Letzte Prüfung", Self.dateFormatter.string(from: checked))
                    }
                    if let detail = row.detail, !detail.isEmpty {
                        Text(detail)
                            .font(Theme.meta)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.top, 4)
            }
        }
        .padding(.horizontal, Theme.Space.cardPadding)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                .stroke(row.grade.color.opacity(0.4), lineWidth: Theme.Control.hairline)
        )
        .accessibilityElement(children: .combine)
    }

    private func gradeBadge(_ grade: FirmwareDiagnosticsGrade, label: String? = nil) -> some View {
        HStack(spacing: 6) {
            if let label {
                Text(label)
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
            }
            Circle()
                .fill(grade.color)
                .frame(width: 8, height: 8)
            Text(grade.labelDE)
                .font(Theme.meta.weight(.semibold))
                .foregroundStyle(Theme.textPrimary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(grade.color.opacity(0.18))
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .accessibilityLabel("\(label ?? "Note"): \(grade.labelDE)")
    }

    private func metaLine(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title)
                .font(Theme.caption)
                .foregroundStyle(Theme.textMuted)
                .frame(width: 96, alignment: .leading)
            Text(value)
                .font(Theme.caption)
                .foregroundStyle(Theme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func installationLabel(_ row: FirmwareDiagnosticsComponentStatus) -> String {
        if let installation = row.installation {
            switch installation {
            case "detected": return "Erkannt"
            case "missing": return "Nicht gefunden"
            default: return installation
            }
        }
        return row.grade.installationCaptionDE
    }

    private func functionalLabel(_ row: FirmwareDiagnosticsComponentStatus) -> String {
        switch row.functionalTest {
        case "passed": return "Erfolgreich"
        case "failed": return "Fehlgeschlagen"
        case "ready_only": return "Nur Bereitschaft (kein Funktionstest)"
        case "not_run": return "Nicht durchgeführt"
        default:
            if row.grade == .verified || row.grade == .endToEndVerified {
                return "Erfolgreich"
            }
            if row.grade == .unknown {
                return "Nicht durchgeführt"
            }
            return "Nicht als Funktionstest gewertet"
        }
    }

    private func mergeRows(
        base: [FirmwareDiagnosticsComponentStatus],
        overlay: [FirmwareDiagnosticsComponentStatus]
    ) -> [FirmwareDiagnosticsComponentStatus] {
        FirmwareDiagnosticsComponent.allCases.map { comp in
            overlay.first(where: { $0.component == comp })
                ?? base.first(where: { $0.component == comp })
                ?? FirmwareDiagnosticsComponentStatus(component: comp, grade: .unknown)
        }
    }

    private func isStale(_ date: Date) -> Bool {
        Date().timeIntervalSince(date) > 24 * 60 * 60
    }

    // MARK: - Actions

    @MainActor
    private func refreshStatus(showBanner: Bool) async {
        isRefreshing = true
        defer { isRefreshing = false }
        let client = clientSnapshot
        authHint = nil
        do {
            let detailed = try await client.diagnosticsStatusDetailed()
            status = detailed.status
            authOutcome = detailed.auth
            if detailed.auth != .diagnosticsAuthorized {
                authHint = detailed.status.message
            }
            if showBanner {
                banner = detailed.status.message ?? "Status aktualisiert (Flags, kein Funktionstest)."
                bannerIsError = detailed.auth == .diagnosticsForbidden
                    || detailed.auth == .serverUnreachable
            }
        } catch FirmwareServerAnalysisError.notConfigured {
            authOutcome = .notConfigured
            banner = FirmwareServerAnalysisError.notConfigured.errorDescription
            bannerIsError = true
        } catch {
            authOutcome = .serverUnreachable
            banner = error.localizedDescription
            bannerIsError = true
            if error.localizedDescription.contains("401") || error.localizedDescription.contains("403") {
                authHint = error.localizedDescription
                authOutcome = .diagnosticsForbidden
            }
        }

        guard isAdmin, authOutcome == .diagnosticsAuthorized else { return }
        do {
            if let latest = try await client.diagnosticsLastSelftest() {
                lastSelftest = latest
                rememberSuccessfulTest(latest)
            }
        } catch FirmwareServerAnalysisError.routeNotAvailable {
            // Expected until routes wired on older deploys.
        } catch FirmwareServerAnalysisError.adminRequired {
            authHint = "Selftest-Historie erfordert Admin-Rechte."
        } catch {
            // Non-fatal for status refresh.
        }
    }

    @MainActor
    private func startFullDiagnostics() async {
        guard isAdmin else {
            banner = "Vollständige Diagnose nur mit Admin-Berechtigung."
            bannerIsError = true
            return
        }
        pollTask?.cancel()
        isRunningFullDiagnostics = true
        banner = nil
        let client = clientSnapshot
        do {
            let started = try await client.diagnosticsStartSelftest()
            lastSelftest = started
            banner = "Vollständige Serverdiagnose gestartet."
            bannerIsError = false
            pollTask = Task { await pollSelftest(jobId: started.id) }
        } catch {
            isRunningFullDiagnostics = false
            banner = error.localizedDescription
            bannerIsError = true
        }
    }

    @MainActor
    private func pollSelftest(jobId: String) async {
        let client = clientSnapshot
        defer { isRunningFullDiagnostics = false }
        for _ in 0..<180 {
            if Task.isCancelled { return }
            do {
                let snap = try await client.diagnosticsSelftest(jobId: jobId)
                lastSelftest = snap
                let state = (snap.state ?? "").lowercased()
                if state == "completed" || state == "failed" || state == "refused" {
                    rememberSuccessfulTest(snap)
                    banner = state == "completed"
                        ? "Vollständige Serverdiagnose abgeschlossen."
                        : (snap.message ?? "Diagnose beendet mit Status \(state).")
                    bannerIsError = state != "completed"
                    // Refresh light status afterwards (does not overwrite VERIFIED from selftest display).
                    await refreshStatus(showBanner: false)
                    return
                }
            } catch {
                banner = error.localizedDescription
                bannerIsError = true
                return
            }
            try? await Task.sleep(nanoseconds: 1_000_000_000)
        }
        banner = "Diagnose-Timeout beim Warten auf Ergebnis — bitte Status prüfen."
        bannerIsError = true
    }

    private func rememberSuccessfulTest(_ selftest: FirmwareDiagnosticsSelftest) {
        let grade = selftest.overallGrade
        let anyVerified = selftest.components.contains {
            $0.grade == .verified || $0.grade == .endToEndVerified || $0.functionalTest == "passed"
        }
        if grade == .verified || grade == .endToEndVerified || anyVerified {
            lastSuccessfulFunctionalTestAt = selftest.finishedAt ?? selftest.startedAt ?? Date()
        }
    }

    @MainActor
    private func exportReport() async {
        let client = clientSnapshot
        let stub = await client.diagnosticsReportStub(status: status, lastSelftest: lastSelftest)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        do {
            exportDocument = DiagnosticsJSONDocument(data: try enc.encode(stub))
            showExporter = true
        } catch {
            banner = error.localizedDescription
            bannerIsError = true
        }
    }

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.timeZone = TimeZone(identifier: "Europe/Berlin")
        f.dateFormat = "dd.MM.yyyy HH:mm:ss"
        return f
    }()
}

// MARK: - File export helper

private struct DiagnosticsJSONDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }

    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
