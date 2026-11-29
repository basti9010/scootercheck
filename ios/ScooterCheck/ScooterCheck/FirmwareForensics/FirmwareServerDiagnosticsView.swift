import SwiftUI
import UniformTypeIdentifiers

/// Settings → Administration → Serverdiagnose (Admin only).
/// Shows Server / TEA / Ghidra / Worker grades; refresh; admin selftest; local report export.
struct FirmwareServerDiagnosticsView: View {
    @ObservedObject private var settings = AppSettings.shared
    @EnvironmentObject private var auth: AuthSessionStore

    @State private var status: FirmwareDiagnosticsStatus?
    @State private var authOutcome: DiagnosticsAuthOutcome?
    @State private var lastSelftest: FirmwareDiagnosticsSelftest?
    @State private var isRefreshing = false
    @State private var isStartingSelftest = false
    @State private var banner: String?
    @State private var bannerIsError = false
    @State private var authHint: String?
    @State private var exportDocument = DiagnosticsJSONDocument(data: Data())
    @State private var showExporter = false

    private var clientSnapshot: FirmwareServerAnalysisClient {
        FirmwareServerAnalysisClient.fromAppSettings()
    }

    /// Admin UI: Settings-ADMIN_API_TOKEN oder JWT-Rolle admin (Server prüft erneut).
    private var isAdmin: Bool {
        settings.isFirmwareDiagnosticsAdmin || (auth.isAdmin && auth.hasBearerToken)
    }

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.xxl) {
                    intro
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
        // Settings root hides the nav bar; restore system back only (kein zweiter Chevron).
        .toolbar(.visible, for: .navigationBar)
        .navigationTitle("Serverdiagnose")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.dark)
        .task { await refreshStatus(showBanner: false) }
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
            Text("Status von Server, TEA, Ghidra und Worker. Flags allein sind nie VERIFIED — nur Selftest kann verifizieren.")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            if let overall = status?.overallGrade {
                gradeBadge(overall, label: "Gesamt")
            }

            if let authOutcome {
                Text(authOutcome.labelDE)
                    .font(Theme.caption.weight(.semibold))
                    .foregroundStyle(
                        authOutcome == .diagnosticsAuthorized ? Theme.accent : Theme.warn
                    )
                    .accessibilityLabel("Diagnose-Auth: \(authOutcome.rawValue)")
            }

            if let authHint {
                Text(authHint)
                    .font(Theme.caption)
                    .foregroundStyle(Theme.warn)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let banner {
                Text(banner)
                    .font(Theme.caption)
                    .foregroundStyle(bannerIsError ? Theme.danger : Theme.accent)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var componentSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("Komponenten")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)

            let rows = FirmwareDiagnosticsStatusMapper.normalizedComponents(
                from: status ?? FirmwareDiagnosticsStatus()
            )
            ForEach(rows) { row in
                componentRow(row)
            }
        }
    }

    private var actionsSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("Aktionen")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)

            ScootPrimaryButton(
                title: isRefreshing ? "Aktualisiere…" : "Status aktualisieren",
                systemImage: "arrow.clockwise",
                enabled: !(isRefreshing || isStartingSelftest),
                busy: isRefreshing
            ) {
                Task { await refreshStatus(showBanner: true) }
            }

            if isAdmin {
                ScootSecondaryButton(
                    title: isStartingSelftest ? "Selftest läuft…" : "Selftest starten",
                    systemImage: "stethoscope"
                ) {
                    Task { await startSelftest() }
                }
                .disabled(isRefreshing || isStartingSelftest)
            } else {
                Text("Selftest nicht verfügbar — Admin-Anmeldung oder ADMIN_API_Token in den Einstellungen erforderlich. Keine Client-Umgehung.")
                    .font(Theme.meta)
                    .foregroundStyle(Theme.warn)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var lastSelftestSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("Letzter Selftest")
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
                                .frame(width: 88, alignment: .leading)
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
                Text("Noch kein Selftest geladen. Status aktualisieren oder Selftest starten.")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Selftest-Historie nur mit Admin-Berechtigung.")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var exportSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("Export")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)

            Text("Lokaler JSON-Export der angezeigten Statusdaten. Kein serverseitiger Diagnosebericht.")
                .font(Theme.meta)
                .foregroundStyle(Theme.textMuted)
                .fixedSize(horizontal: false, vertical: true)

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
        Text("Kein Shell-API, kein Env-Dump, keine Keys. Diagnose-Routen `/v1/diagnostics/*` sind Admin-only. HTTP 401/403 bedeuten Authentifizierung — nicht zwingend Serverausfall.")
            .font(Theme.meta)
            .foregroundStyle(Theme.textMuted)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Rows

    private func componentRow(_ row: FirmwareDiagnosticsComponentStatus) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(row.component.labelDE)
                    .font(Theme.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: Theme.Space.sm)
                gradeBadge(row.grade)
            }
            if let checked = status?.checkedAt {
                Text("Letzte Prüfung: \(checked.formatted(date: .abbreviated, time: .shortened))")
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
            }
            if let detail = row.detail, !detail.isEmpty {
                Text(detail)
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, Theme.Space.cardPadding)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                .stroke(row.grade.color.opacity(0.35), lineWidth: Theme.Control.hairline)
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
            Text(grade.token)
                .font(Theme.badgeFont)
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(grade.color)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            Text(grade.labelDE)
                .font(Theme.meta)
                .foregroundStyle(Theme.textSecondary)
        }
        .accessibilityLabel("\(label ?? "Note"): \(grade.labelDE)")
    }

    private func metaLine(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title)
                .font(Theme.caption)
                .foregroundStyle(Theme.textMuted)
                .frame(width: 88, alignment: .leading)
            Text(value)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(Theme.textPrimary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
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
            // /health-Erreichbarkeit ≠ autorisierte Diagnose
            if detailed.auth != .diagnosticsAuthorized {
                authHint = detailed.status.message
            }
            if showBanner {
                banner = detailed.status.message ?? "Status aktualisiert."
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
            lastSelftest = try await client.diagnosticsLastSelftest()
        } catch FirmwareServerAnalysisError.routeNotAvailable {
            // Expected until routes wired.
        } catch FirmwareServerAnalysisError.adminRequired {
            authHint = "Selftest-Historie erfordert Admin-Rechte."
        } catch {
            if banner == nil {
                banner = error.localizedDescription
                bannerIsError = true
            }
        }
    }

    @MainActor
    private func startSelftest() async {
        guard isAdmin else {
            banner = "Selftest nur mit Admin-Berechtigung."
            bannerIsError = true
            return
        }
        isStartingSelftest = true
        defer { isStartingSelftest = false }
        let client = clientSnapshot
        do {
            let started = try await client.diagnosticsStartSelftest()
            lastSelftest = started
            banner = "Selftest gestartet · \(started.id)"
            bannerIsError = false
        } catch {
            banner = error.localizedDescription
            bannerIsError = true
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
