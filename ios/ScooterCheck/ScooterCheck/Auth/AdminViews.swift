import SwiftUI

/// Einstieg Administration — Push-Navigation (kein Sheet).
struct AdminHubView: View {
    @ObservedObject var auth: AuthSessionStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.section) {
                Text("Benutzer, Domains, Uploads und Serverdiagnose.")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: Theme.Space.listGap) {
                    NavigationLink {
                        AdminUsersView(auth: auth)
                    } label: {
                        adminLinkRow(
                            title: "Benutzerverwaltung",
                            subtitle: "Registrierungen freigeben, bearbeiten oder sperren.",
                            systemImage: "person.badge.shield.checkmark"
                        )
                    }
                    .buttonStyle(.plain)

                    NavigationLink {
                        AdminDomainsView(auth: auth)
                    } label: {
                        adminLinkRow(
                            title: "Domains",
                            subtitle: "E-Mail-Domains freigeben, die sich registrieren dürfen.",
                            systemImage: "at.circle"
                        )
                    }
                    .buttonStyle(.plain)

                    if AppFeatureFlags.firmwareLabVisible || AppFeatureFlags.firmwareServerAnalysisEnabled {
                        NavigationLink {
                            AdminFirmwareUploadsView(auth: auth)
                        } label: {
                            adminLinkRow(
                                title: "Firmware-Uploads",
                                subtitle: "Uploads und Decrypt/Ghidra-Status verwalten.",
                                systemImage: "icloud.and.arrow.up"
                            )
                        }
                        .buttonStyle(.plain)
                    }

                    if AppFeatureFlags.firmwareServerDiagnosticsVisible {
                        NavigationLink {
                            FirmwareServerDiagnosticsView()
                        } label: {
                            adminLinkRow(
                                title: "Serverdiagnose",
                                subtitle: "TEA · Ghidra · Worker — aussagekräftige Statusprüfungen.",
                                systemImage: "waveform.path.ecg"
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
            .padding(.bottom, Theme.Space.xxl)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("Administration")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.dark)
    }

    private func adminLinkRow(title: String, subtitle: String, systemImage: String) -> some View {
        HStack(alignment: .center, spacing: Theme.Space.md) {
            Image(systemName: systemImage)
                .font(.system(size: Theme.Icon.standard, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 22)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text(subtitle)
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: Theme.Space.sm)

            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Theme.textMuted)
        }
        .padding(.horizontal, Theme.Space.cardPadding)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                .stroke(Theme.border, lineWidth: Theme.Control.hairline)
        )
    }
}

struct AdminUsersView: View {
    @ObservedObject var auth: AuthSessionStore
    @State private var users: [AuthUser] = []
    @State private var filter: AuthUserStatus? = .pending
    @State private var busy = false
    @State private var errorText: String?
    @State private var resetAlert: String?
    @State private var confirmDisable: AuthUser?
    @State private var confirmDelete: AuthUser?
    @State private var confirmPromote: AuthUser?

    var body: some View {
        // ScrollView+Karten statt List: List clippt abgerundete Row-Hintergründe
        // an der Section-Oberkante und erzwingt Disclosure-Chevrons neben dem Menü.
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                Picker("Filter", selection: $filter) {
                    Text("Offen").tag(Optional.some(AuthUserStatus.pending))
                    Text("Aktiv").tag(Optional.some(AuthUserStatus.active))
                    Text("Gesperrt").tag(Optional.some(AuthUserStatus.disabled))
                    Text("Alle").tag(Optional<AuthUserStatus>.none)
                }
                .scootSegmented()
                .onChange(of: filter) { _ in
                    Task { await reload() }
                }

                if let errorText {
                    Text(errorText)
                        .font(Theme.caption)
                        .foregroundStyle(Theme.danger)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let resetAlert {
                    Text(resetAlert)
                        .font(Theme.meta)
                        .foregroundStyle(Theme.accent)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if users.isEmpty, errorText == nil, !busy {
                    Text("Keine Benutzer in diesem Filter.")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .padding(.top, Theme.Space.xs)
                }

                LazyVStack(spacing: Theme.Space.listGap) {
                    ForEach(users) { user in
                        userCard(user)
                    }
                }
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
            .padding(.bottom, Theme.Space.xxl)
        }
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("Benutzerverwaltung")
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.dark)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await reload() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: Theme.Icon.headerAction, weight: .medium))
                        .frame(width: Theme.Control.toolbarIconHit, height: Theme.Control.toolbarIconHit)
                        .contentShape(Rectangle())
                }
                .disabled(busy)
                .accessibilityLabel("Aktualisieren")
            }
        }
        .confirmationDialog(
            "Benutzer sperren?",
            isPresented: Binding(
                get: { confirmDisable != nil },
                set: { if !$0 { confirmDisable = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Sperren", role: .destructive) {
                if let user = confirmDisable {
                    Task { await disable(user) }
                }
                confirmDisable = nil
            }
            Button("Abbrechen", role: .cancel) { confirmDisable = nil }
        } message: {
            Text("Der Benutzer kann sich danach nicht mehr anmelden.")
        }
        .confirmationDialog(
            "Benutzer löschen?",
            isPresented: Binding(
                get: { confirmDelete != nil },
                set: { if !$0 { confirmDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Löschen", role: .destructive) {
                if let user = confirmDelete {
                    Task { await deleteUser(user) }
                }
                confirmDelete = nil
            }
            Button("Abbrechen", role: .cancel) { confirmDelete = nil }
        } message: {
            Text("Diese Aktion kann nicht rückgängig gemacht werden.")
        }
        .confirmationDialog(
            "Administratorrechte vergeben?",
            isPresented: Binding(
                get: { confirmPromote != nil },
                set: { if !$0 { confirmPromote = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Admin machen", role: .destructive) {
                if let user = confirmPromote {
                    Task { await promoteAdmin(user) }
                }
                confirmPromote = nil
            }
            Button("Abbrechen", role: .cancel) { confirmPromote = nil }
        } message: {
            Text("Der Benutzer erhält volle Administrationsrechte. Die Vergabe wird serverseitig geprüft.")
        }
        .task { await reload() }
    }

    /// Kompakte Benutzerkarte — ein Menü für Admin-Aktionen, Tap öffnet Bearbeitung (kein List-Chevron).
    private func userCard(_ user: AuthUser) -> some View {
        HStack(alignment: .center, spacing: Theme.Space.sm) {
            NavigationLink {
                AdminUserEditView(auth: auth, user: user) { _ in
                    Task { await reload() }
                }
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(user.displayName?.isEmpty == false ? user.displayName! : user.email)
                        .font(Theme.cardTitle)
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    Text(user.email)
                        .font(Theme.meta)
                        .foregroundStyle(Theme.textMuted)
                        .lineLimit(1)
                    Text("\(roleLabel(user.role)) · \(statusLabel(user.status))")
                        .font(Theme.meta)
                        .foregroundStyle(Theme.accent)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if user.status == .pending {
                Button("Freigeben") {
                    Task { await act(approve: true, user) }
                }
                .font(Theme.meta.weight(.semibold))
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(minHeight: 32)
                .background(Theme.accent)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous))
                .buttonStyle(.plain)
                .accessibilityLabel("Benutzer freigeben")
            }

            Menu {
                if user.status == .pending {
                    // Freigeben bleibt als Primärbutton sichtbar — im Menü nur Ablehnen.
                    Button("Ablehnen", role: .destructive) {
                        Task { await act(approve: false, user) }
                    }
                } else if user.status == .active {
                    Button("Sperren", role: .destructive) {
                        confirmDisable = user
                    }
                    .disabled(user.id == auth.user?.id)
                } else if user.status == .disabled || user.status == .rejected {
                    Button("Entsperren") {
                        Task { await enable(user) }
                    }
                }

                Button("Passwort zurücksetzen") {
                    Task { await resetPassword(user) }
                }

                if user.role != .admin {
                    Button("Administratorrechte vergeben") {
                        confirmPromote = user
                    }
                }

                Button("Benutzer löschen", role: .destructive) {
                    confirmDelete = user
                }
                .disabled(user.id == auth.user?.id)
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: Theme.Icon.headerAction, weight: .medium))
                    .foregroundStyle(Theme.textMuted)
                    .frame(width: Theme.Control.toolbarIconHit, height: Theme.Control.toolbarIconHit)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Aktionen")
        }
        .padding(.horizontal, Theme.Space.cardPadding)
        .padding(.vertical, Theme.Control.compactRowVertical)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                .stroke(Theme.border, lineWidth: Theme.Control.hairline)
        )
    }

    private func statusLabel(_ s: AuthUserStatus) -> String {
        switch s {
        case .pending: return "offen"
        case .active: return "aktiv"
        case .rejected: return "abgelehnt"
        case .disabled: return "gesperrt"
        }
    }

    private func roleLabel(_ role: AuthUserRole) -> String {
        switch role {
        case .admin: return "Admin"
        case .user: return "Benutzer"
        }
    }

    private func reload() async {
        guard auth.requireAdmin(), let token = auth.token else {
            errorText = "Administratorrechte erforderlich."
            return
        }
        busy = true
        defer { busy = false }
        do {
            try auth.requireServerAuth()
            users = try await AuthAPIClient.listUsers(token: token, status: filter)
            errorText = nil
        } catch {
            errorText = (error as? AuthAPIError)?.message ?? error.localizedDescription
        }
    }

    private func act(approve: Bool, _ user: AuthUser) async {
        guard auth.requireAdmin(), let token = auth.token else {
            errorText = "Administratorrechte erforderlich."
            return
        }
        do {
            try auth.requireServerAuth()
            if approve {
                _ = try await AuthAPIClient.approve(userId: user.id, token: token)
            } else {
                _ = try await AuthAPIClient.reject(userId: user.id, token: token)
            }
            await reload()
        } catch {
            errorText = (error as? AuthAPIError)?.message ?? error.localizedDescription
        }
    }

    private func disable(_ user: AuthUser) async {
        guard auth.requireAdmin(), let token = auth.token else {
            errorText = "Administratorrechte erforderlich."
            return
        }
        do {
            try auth.requireServerAuth()
            _ = try await AuthAPIClient.disable(userId: user.id, token: token)
            await reload()
        } catch {
            errorText = (error as? AuthAPIError)?.message ?? error.localizedDescription
        }
    }

    private func enable(_ user: AuthUser) async {
        guard auth.requireAdmin(), let token = auth.token else {
            errorText = "Administratorrechte erforderlich."
            return
        }
        do {
            try auth.requireServerAuth()
            _ = try await AuthAPIClient.enable(userId: user.id, token: token)
            await reload()
        } catch {
            errorText = (error as? AuthAPIError)?.message ?? error.localizedDescription
        }
    }

    private func deleteUser(_ user: AuthUser) async {
        guard auth.requireAdmin(), let token = auth.token else {
            errorText = "Administratorrechte erforderlich."
            return
        }
        do {
            try auth.requireServerAuth()
            try await AuthAPIClient.deleteUser(userId: user.id, token: token)
            await reload()
        } catch {
            errorText = (error as? AuthAPIError)?.message ?? error.localizedDescription
        }
    }

    private func resetPassword(_ user: AuthUser) async {
        guard auth.requireAdmin(), let token = auth.token else {
            errorText = "Administratorrechte erforderlich."
            return
        }
        do {
            try auth.requireServerAuth()
            let result = try await AuthAPIClient.resetPassword(userId: user.id, token: token)
            if let temp = result.temporaryPassword {
                resetAlert = "Temp-Passwort für \(user.email):\n\(temp)\n(nur einmal anzeigen — dem Nutzer mitteilen)"
            } else {
                resetAlert = result.message
            }
            errorText = nil
        } catch {
            resetAlert = nil
            errorText = (error as? AuthAPIError)?.message ?? error.localizedDescription
        }
    }

    private func promoteAdmin(_ user: AuthUser) async {
        guard auth.requireAdmin(), let token = auth.token else {
            errorText = "Administratorrechte erforderlich."
            return
        }
        do {
            try auth.requireServerAuth()
            _ = try await AuthAPIClient.makeAdmin(userId: user.id, token: token)
            await reload()
        } catch {
            errorText = (error as? AuthAPIError)?.message ?? error.localizedDescription
        }
    }
}

struct AdminDomainsView: View {
    @ObservedObject var auth: AuthSessionStore
    @State private var domains: [AuthDomain] = []
    @State private var newDomain = ""
    @State private var busy = false
    @State private var errorText: String?

    var body: some View {
        List {
            if let errorText {
                Text(errorText).foregroundStyle(Theme.danger)
            }

            Section {
                Text("Nur diese Domains dürfen sich registrieren (nach dem @). Ohne Eintrag ist die Registrierung gesperrt.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .listRowBackground(Color.clear)
            }

            Section("Neue Domain") {
                HStack {
                    Text("@")
                        .foregroundStyle(.secondary)
                    TextField("polizei.bayern.de", text: $newDomain)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    Button("Freigeben") {
                        Task { await addDomain() }
                    }
                    .disabled(busy || newDomain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }

            Section("Freigegeben") {
                if domains.isEmpty {
                    Text("Noch keine Domains")
                        .foregroundStyle(.secondary)
                }
                ForEach(domains) { item in
                    HStack {
                        Text("@\(item.domain)")
                        Spacer()
                        Button(role: .destructive) {
                            Task { await removeDomain(item.domain) }
                        } label: {
                            Image(systemName: "trash")
                        }
                    }
                }
            }
        }
        .navigationTitle("Domains")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await reload() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: Theme.Icon.headerAction, weight: .medium))
                        .frame(width: Theme.Control.toolbarIconHit, height: Theme.Control.toolbarIconHit)
                        .contentShape(Rectangle())
                }
                .disabled(busy)
                .accessibilityLabel("Aktualisieren")
            }
        }
        .task { await reload() }
    }

    private func reload() async {
        guard auth.requireAdmin(), let token = auth.token else {
            errorText = "Administratorrechte erforderlich."
            return
        }
        busy = true
        defer { busy = false }
        do {
            try auth.requireServerAuth()
            domains = try await AuthAPIClient.listDomains(token: token)
            errorText = nil
        } catch {
            errorText = (error as? AuthAPIError)?.message ?? error.localizedDescription
        }
    }

    private func addDomain() async {
        guard auth.requireAdmin(), let token = auth.token else {
            errorText = "Administratorrechte erforderlich."
            return
        }
        let value = newDomain.trimmingCharacters(in: .whitespacesAndNewlines)
        busy = true
        defer { busy = false }
        do {
            try auth.requireServerAuth()
            _ = try await AuthAPIClient.addDomain(value, token: token)
            newDomain = ""
            await reload()
        } catch {
            errorText = (error as? AuthAPIError)?.message ?? error.localizedDescription
        }
    }

    private func removeDomain(_ domain: String) async {
        guard auth.requireAdmin(), let token = auth.token else {
            errorText = "Administratorrechte erforderlich."
            return
        }
        do {
            try auth.requireServerAuth()
            try await AuthAPIClient.removeDomain(domain, token: token)
            await reload()
        } catch {
            errorText = (error as? AuthAPIError)?.message ?? error.localizedDescription
        }
    }
}

struct AdminFirmwareUploadsView: View {
    @ObservedObject var auth: AuthSessionStore
    @State private var stats: FirmwareAdminStats?
    @State private var workerHealth: FirmwareWorkerHealth?
    @State private var jobs: [FirmwareAnalysisJobStatus] = []
    @State private var filterUser: String?
    @State private var busy = false
    @State private var errorText: String?
    @State private var preview: FirmwareDecompilePreview?
    @State private var showPreview = false
    @State private var stockRefs: [FirmwareStockRef] = []
    @State private var promoteConfirmJobId: String?

    var body: some View {
        List {
            if let errorText {
                Text(errorText).foregroundStyle(Theme.danger)
            }

            if let workerHealth {
                Section("Worker") {
                    Text(workerStatusLine(workerHealth))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if workerHealth.llmConfigured == true {
                        Text("KI: \(workerHealth.llmProvider ?? "?") · \(workerHealth.llmModel ?? "Default-Modell")")
                            .font(.caption2)
                            .foregroundStyle(Theme.accent)
                    } else if let hint = workerHealth.llmKeyStatus?.hint, !hint.isEmpty {
                        Text(hint)
                            .font(.caption2)
                            .foregroundStyle(Theme.warn)
                    } else {
                        Text("KI aus: Claude-API-Key (sk-ant-usr… / sk-ant-api…) via setllmkey setzen.")
                            .font(.caption2)
                            .foregroundStyle(Theme.warn)
                    }
                    if (workerHealth.stockRefCount ?? 0) == 0 {
                        Text("Stock-Lib leer: nur echte OEM-/Serien-Klartext-BINs hinterlegen — keine Fall-Uploads als „Stock“.")
                            .font(.caption2)
                            .foregroundStyle(Theme.warn)
                    }
                }
            }

            if !stockRefs.isEmpty {
                Section("Stock-Referenzen (\(stockRefs.count))") {
                    ForEach(stockRefs) { ref in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(ref.label)
                                .font(.subheadline.weight(.semibold))
                            Text("\(ref.model) · \(ref.controllerType) · \(ref.version) · \(ref.byteCount) B")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                            Text("source=\(ref.source ?? "unknown")\(ref.trusted == true ? " · trusted" : " · nicht für Diff")\(ref.region.map { $0.isEmpty ? "" : " · \($0)" } ?? "")")
                                .font(.caption2)
                                .foregroundStyle(ref.trusted == true ? Theme.accent : Theme.warn)
                            Button("Löschen", role: .destructive) {
                                Task { await deleteStock(ref.id) }
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
            }

            if let stats {
                Section("Übersicht") {
                    Text("Gesamt: \(stats.totalJobs) Jobs · Aufbewahrung \(stats.retentionDays) Tage · Cap \(stats.maxStoredJobs)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    ForEach(stats.users) { u in
                        Button {
                            filterUser = u.createdBy
                            Task { await reloadJobs() }
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(u.createdBy)
                                    .font(.headline)
                                    .foregroundStyle(Theme.textPrimary)
                                Text("\(u.jobs) Uploads · \(u.completed) ok · \(u.failed) fehlgeschlagen · \(u.withDecompile) mit .c")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    if filterUser != nil {
                        Button("Filter zurücksetzen") {
                            filterUser = nil
                            Task { await reloadJobs() }
                        }
                    }
                }
            }

            Section(filterUser.map { "Jobs von \($0)" } ?? "Letzte Jobs") {
                if jobs.isEmpty {
                    Text("Keine Uploads")
                        .foregroundStyle(.secondary)
                }
                ForEach(jobs, id: \.jobId) { job in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(job.originalFileName?.isEmpty == false ? job.originalFileName! : job.jobId)
                            .font(.headline)
                        Text(job.createdBy ?? "unbekannt")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("\(job.state.label) · Decrypt \(job.plaintextSaved == true ? "ja" : "nein") · Ghidra .c \(job.decompileSaved == true ? "ja" : "nein")")
                            .font(.caption2)
                            .foregroundStyle(Theme.accent)
                        if !job.message.isEmpty {
                            Text(job.message)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(3)
                        }
                        HStack {
                            if job.decompileSaved == true {
                                Button("`.c` Vorschau") {
                                    Task { await openPreview(job.jobId) }
                                }
                                .buttonStyle(.bordered)
                            }
                            if job.plaintextSaved == true {
                                Button("→ OEM-Stock") {
                                    promoteConfirmJobId = job.jobId
                                }
                                .buttonStyle(.bordered)
                            }
                            Button("Löschen", role: .destructive) {
                                Task { await deleteJob(job.jobId) }
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
        .navigationTitle("Firmware-Uploads")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    Task { await reload() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(busy)
            }
        }
        .task { await reload() }
        .confirmationDialog(
            "Als OEM-/Serien-Stock hinterlegen?",
            isPresented: Binding(
                get: { promoteConfirmJobId != nil },
                set: { if !$0 { promoteConfirmJobId = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Ja, echte OEM-/Serien-Referenz") {
                if let id = promoteConfirmJobId {
                    Task { await promoteStock(id) }
                }
                promoteConfirmJobId = nil
            }
            Button("Abbrechen", role: .cancel) {
                promoteConfirmJobId = nil
            }
        } message: {
            Text("Nur echte Werks-/Serien-Klartexte. Fall-Uploads und CFW (Panic/SHFW) werden serverseitig abgelehnt. Sonst wirkt jeder Re-Upload fälschlich „Stock identisch“.")
        }
        .sheet(isPresented: $showPreview) {
            NavigationStack {
                ScrollView {
                    Text(preview?.preview ?? "")
                        .font(.system(.caption, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                }
                .navigationTitle("Ghidra .c")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Schließen") { showPreview = false }
                    }
                }
            }
        }
    }

    private func reload() async {
        await reloadStats()
        await reloadJobs()
    }

    private func workerStatusLine(_ h: FirmwareWorkerHealth) -> String {
        let bits = [
            "Decrypt \(h.decryptConfigured == true ? "ok" : "fehlt")",
            "Ghidra \(h.ghidraConfigured == true ? "ok" : "fehlt")",
            "KI \(h.llmConfigured == true ? "ok" : "aus")",
            "r2 \(h.r2Configured == true ? "ok" : "aus")",
            "CS \(h.capstoneConfigured == true ? "ok" : "aus")",
            "YARA \(h.yaraConfigured == true ? "ok" : "aus")",
            "Uni \(h.unicornConfigured == true ? "ok" : "aus")",
            "Pfad \(h.angrLiteConfigured == true ? "ok" : "aus")",
            "Stock \(h.stockRefCount ?? 0)",
        ]
        return bits.joined(separator: " · ")
    }

    private func reloadStats() async {
        busy = true
        defer { busy = false }
        do {
            let client = FirmwareServerAnalysisClient.fromAppSettings()
            async let statsTask = client.adminStats()
            async let healthTask = client.workerHealth()
            async let stockTask = client.adminListStock()
            stats = try await statsTask
            workerHealth = try? await healthTask
            stockRefs = (try? await stockTask)?.refs ?? []
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func deleteStock(_ id: String) async {
        do {
            let client = FirmwareServerAnalysisClient.fromAppSettings()
            try await client.adminDeleteStock(refId: id)
            await reloadStats()
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func promoteStock(_ jobId: String) async {
        do {
            let client = FirmwareServerAnalysisClient.fromAppSettings()
            _ = try await client.adminPromoteJobToStock(
                jobId: jobId,
                source: "oem",
                confirmOem: true
            )
            await reloadStats()
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func reloadJobs() async {
        busy = true
        defer { busy = false }
        do {
            let client = FirmwareServerAnalysisClient.fromAppSettings()
            let list = try await client.adminListJobs(createdBy: filterUser, limit: 100)
            jobs = list.jobs
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func deleteJob(_ id: String) async {
        busy = true
        defer { busy = false }
        do {
            let client = FirmwareServerAnalysisClient.fromAppSettings()
            try await client.adminDeleteJob(jobId: id)
            await reload()
        } catch {
            errorText = error.localizedDescription
        }
    }

    private func openPreview(_ id: String) async {
        do {
            let client = FirmwareServerAnalysisClient.fromAppSettings()
            preview = try await client.decompilePreview(jobId: id)
            showPreview = true
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
    }
}
