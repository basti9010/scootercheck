import SwiftUI

/// Blockiert den App-Start bis die Update-Prüfung erfolgreich und kein Pflicht-Update offen ist.
struct AppUpdateGateView<Content: View>: View {
    @ViewBuilder var content: () -> Content

    @Environment(\.scenePhase) private var scenePhase
    @State private var state: AppUpdateGateState = .checking
    @State private var checkTask: Task<Void, Never>?

    var body: some View {
        Group {
            switch state {
            case .checking:
                ProgressView("Update-Prüfung…")
                    .tint(Theme.accent)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.bg.ignoresSafeArea())
            case .ready:
                content()
            case .updateRequired(let response):
                blockingUpdateView(response)
            case .checkFailed(let message):
                blockingFailureView(message)
            }
        }
        .preferredColorScheme(.dark)
        .tint(Theme.accent)
        .task { await runCheck() }
        .onChange(of: scenePhase) { phase in
            guard phase == .active else { return }
            // Bei Rückkehr aus TestFlight erneut prüfen.
            Task { await runCheck() }
        }
    }

    private func blockingUpdateView(_ response: AppUpdateCheckResponse) -> some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "arrow.down.app.fill")
                .font(.system(size: 44, weight: .medium))
                .foregroundStyle(Theme.accent)
            Text("Update erforderlich")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
            Text(response.message)
                .font(Theme.body)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
            if !response.latestVersion.isEmpty || response.latestBuild > 0 {
                Text(versionLine(response))
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textMuted)
            }
            Button {
                openStore(response.storeURL)
            } label: {
                Text("Jetzt aktualisieren")
                    .font(Theme.button)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: Theme.Control.buttonMinHeight)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.ink)
            .background(Theme.accent)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous))
            .padding(.horizontal, 28)

            Button("Erneut prüfen") {
                Task { await runCheck() }
            }
            .buttonStyle(.bordered)
            .tint(Theme.accent)
            Spacer()
            AppCopyrightFooter()
                .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity)
        .background(Theme.bg.ignoresSafeArea())
    }

    private func blockingFailureView(_ message: String) -> some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 40, weight: .medium))
                .foregroundStyle(Theme.warn)
            Text("Update-Prüfung nicht möglich")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
            Text(message)
                .font(Theme.body)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
            Text("Ohne erfolgreiche Prüfung darf ScooterCheck nicht starten.")
                .font(Theme.caption)
                .foregroundStyle(Theme.textMuted)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
            Button {
                Task { await runCheck() }
            } label: {
                Text("Erneut versuchen")
                    .font(Theme.button)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: Theme.Control.buttonMinHeight)
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.ink)
            .background(Theme.accent)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous))
            .padding(.horizontal, 28)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .background(Theme.bg.ignoresSafeArea())
    }

    private func versionLine(_ response: AppUpdateCheckResponse) -> String {
        var parts: [String] = []
        if !response.latestVersion.isEmpty {
            parts.append("Version \(response.latestVersion)")
        }
        if response.latestBuild > 0 {
            parts.append("Build \(response.latestBuild)")
        }
        let installed = "Installiert: \(response.clientVersion) (\(response.clientBuild))"
        if parts.isEmpty { return installed }
        return "Aktuell: \(parts.joined(separator: " · ")) · \(installed)"
    }

    private func openStore(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed), !trimmed.isEmpty else { return }
        UIApplication.shared.open(url)
    }

    @MainActor
    private func runCheck() async {
        checkTask?.cancel()
        let task = Task { @MainActor in
            state = .checking
            do {
                let response = try await AppUpdateChecker.check()
                if Task.isCancelled { return }
                if response.updateRequired {
                    state = .updateRequired(response)
                } else {
                    state = .ready
                }
            } catch {
                if Task.isCancelled { return }
                let message = (error as? LocalizedError)?.errorDescription
                    ?? "Update-Prüfung fehlgeschlagen. Bitte erneut versuchen."
                state = .checkFailed(message)
            }
        }
        checkTask = task
        await task.value
    }
}
