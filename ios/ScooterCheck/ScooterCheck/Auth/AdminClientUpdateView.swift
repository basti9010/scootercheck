import SwiftUI

/// Admin: Pflicht-Update-Policy für die iOS-App setzen.
struct AdminClientUpdateView: View {
    @ObservedObject var auth: AuthSessionStore

    @State private var minimumVersion = "0.0.0"
    @State private var latestVersion = ""
    @State private var minimumBuild = "0"
    @State private var latestBuild = "0"
    @State private var storeURL = "itms-beta://testflight.apple.com"
    @State private var message =
        "Es ist ein verpflichtendes Update verfügbar. Bitte aktualisiere ScooterCheck über TestFlight."
    @State private var busy = false
    @State private var statusText: String?
    @State private var errorText: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.md) {
                Text(
                    "Start-Sperre: Die App prüft bei jedem Start und bei Rückkehr aus dem Hintergrund. "
                        + "Ist ein Update nötig oder die Prüfung fehlgeschlagen, bleibt die App gesperrt."
                )
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)

                field("Mindest-Version", text: $minimumVersion)
                field("Aktuelle Version (latest)", text: $latestVersion)
                field("Mindest-Build", text: $minimumBuild)
                    .keyboardType(.numberPad)
                field("Aktueller Build (latest)", text: $latestBuild)
                    .keyboardType(.numberPad)
                field("Store-/TestFlight-URL", text: $storeURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                Text("Hinweistext")
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
                TextEditor(text: $message)
                    .frame(minHeight: 100)
                    .padding(8)
                    .background(Theme.card)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                    .foregroundStyle(Theme.textPrimary)

                if let statusText {
                    Text(statusText)
                        .font(Theme.caption)
                        .foregroundStyle(Theme.accent)
                }
                if let errorText {
                    Text(errorText)
                        .font(Theme.caption)
                        .foregroundStyle(Theme.danger)
                }

                Button {
                    Task { await save() }
                } label: {
                    if busy {
                        ProgressView().tint(Theme.ink)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: Theme.Control.buttonMinHeight)
                    } else {
                        Text("Policy speichern")
                            .font(Theme.button)
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: Theme.Control.buttonMinHeight)
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.ink)
                .background(Theme.accent.opacity(busy ? 0.5 : 1))
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous))
                .disabled(busy)
            }
            .scootPagePadding()
            .padding(.bottom, Theme.Space.xxl)
        }
        .background(Theme.bg.ignoresSafeArea())
        .scootCompactNavigationBar("App-Update")
        .task { await load() }
    }

    private func field(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(Theme.meta)
                .foregroundStyle(Theme.textMuted)
            TextField(title, text: text)
                .scootField()
        }
    }

    @MainActor
    private func load() async {
        guard let token = auth.token else {
            errorText = "Nicht angemeldet."
            return
        }
        busy = true
        defer { busy = false }
        do {
            let policy = try await AppUpdateChecker.fetchPolicy(token: token)
            minimumVersion = policy.minimumVersion
            latestVersion = policy.latestVersion
            minimumBuild = String(policy.minimumBuild)
            latestBuild = String(policy.latestBuild)
            storeURL = policy.storeURL
            message = policy.message
            statusText = "Aktuelle Server-Policy geladen."
            errorText = nil
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription ?? "Laden fehlgeschlagen."
        }
    }

    @MainActor
    private func save() async {
        guard let token = auth.token else {
            errorText = "Nicht angemeldet."
            return
        }
        busy = true
        defer { busy = false }
        let policy = AppUpdatePolicy(
            minimumVersion: minimumVersion.trimmingCharacters(in: .whitespacesAndNewlines),
            latestVersion: latestVersion.trimmingCharacters(in: .whitespacesAndNewlines),
            minimumBuild: Int(minimumBuild) ?? 0,
            latestBuild: Int(latestBuild) ?? 0,
            storeURL: storeURL.trimmingCharacters(in: .whitespacesAndNewlines),
            message: message.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        do {
            let saved = try await AppUpdateChecker.savePolicy(policy, token: token)
            minimumVersion = saved.minimumVersion
            latestVersion = saved.latestVersion
            minimumBuild = String(saved.minimumBuild)
            latestBuild = String(saved.latestBuild)
            storeURL = saved.storeURL
            message = saved.message
            statusText = "Policy gespeichert. Ältere Builds sind ab sofort gesperrt, sobald latest/minimum > 0."
            errorText = nil
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription ?? "Speichern fehlgeschlagen."
        }
    }
}
