import SwiftUI

/// Globale App-Einstellungen — über Tab „Mehr“ oder Sheet.
struct SettingsView: View {
    /// `true` = Push innerhalb von Mehr (kein Sheet-Header / kein eigener NavigationStack).
    var embeddedInNavigation: Bool = false
    /// Schließen bei Overlay-Präsentation (sonst `dismiss` für Sheet/Push).
    var onClose: (() -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var auth: AuthSessionStore
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var history = ProtocolHistoryStore.shared
    @State private var pairingPasswordCount = BleClient.storedPairingPasswordCount()
    @State private var showClearPairingConfirm = false
    @State private var clearPairingToast: String?

    var body: some View {
        Group {
            if embeddedInNavigation {
                settingsChrome
                    .scootCompactNavigationBar("Einstellungen")
            } else {
                NavigationStack {
                    settingsChrome
                        .toolbar(.hidden, for: .navigationBar)
                        .safeAreaInset(edge: .top, spacing: 0) {
                            AppChromeSheetHeader { closeSettings() }
                        }
                }
            }
        }
    }

    private var settingsChrome: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.xxl) {
                    if !embeddedInNavigation {
                        PageTitle(text: "Einstellungen")
                    }

                    displaySection
                    untersuchungenBerichteSection
                    auslesenSection
                    if AppFeatureFlags.anyFindModuleEnabled {
                        findenSection
                    }
                    if AppFeatureFlags.firmwareLabVisible || AppFeatureFlags.firmwareServerAnalysisEnabled {
                        firmwareAnalyseSection
                    }
                    privacySection
                    if auth.requireAdmin() {
                        administrationSection
                    }
                    accountSection
                    aboutSection

                    AppCopyrightFooter()
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, Theme.Space.xxl)
                }
                .scootPagePadding()
                .padding(.top, Theme.Space.sm)
            }
        }
        .confirmationDialog(
            "Enc2-Passwörter löschen?",
            isPresented: $showClearPairingConfirm,
            titleVisibility: .visible
        ) {
            Button("Löschen", role: .destructive) {
                let removed = BleClient.clearAllStoredPairingPasswords()
                pairingPasswordCount = BleClient.storedPairingPasswordCount()
                clearPairingToast = removed == 0
                    ? "Keine Passwörter gespeichert"
                    : (removed == 1
                        ? "1 Pairing-Passwort gelöscht"
                        : "\(removed) Pairing-Passwörter gelöscht")
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Beim nächsten Auslesen verlangt der Scooter wieder die Power-Taste. Nur App-Daten — kein iOS-Bluetooth-Bond.")
        }
        .overlay(alignment: .bottom) {
            if let clearPairingToast {
                Text(clearPairingToast)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.ink)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Theme.accent.opacity(0.95))
                    .clipShape(Capsule())
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear {
            pairingPasswordCount = BleClient.storedPairingPasswordCount()
        }
        .onChange(of: clearPairingToast) { message in
            guard message != nil else { return }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 1_800_000_000)
                withAnimation(.easeIn(duration: 0.2)) {
                    clearPairingToast = nil
                }
            }
        }
    }

    // MARK: - Darstellung

    private var displaySection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            sectionLabel("Darstellung")

            Text("Schriftgröße")
                .font(Theme.cardTitle)
                .foregroundStyle(Theme.textPrimary)

            Text(
                AppFeatureFlags.anyFindModuleEnabled
                    ? "Gilt für die gesamte App. Feature-Einstellungen (Radar, Karte) bleiben an Ort und Stelle."
                    : "Gilt für die gesamte App (Darstellung und Auslesen-Defaults)."
            )
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: Theme.Space.sm) {
                ForEach(AppTextSize.allCases) { size in
                    textSizeRow(size)
                }
            }
            .padding(.top, Theme.Space.xs)
        }
    }

    // MARK: - Untersuchungen & Berichte

    private var untersuchungenBerichteSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            sectionLabel("Untersuchungen & Berichte")

            Text("Offline-Archiv unter Application Support. Export und Kopfzeile gelten als Voreinstellung.")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text("Standard-Exportformat")
                    .font(Theme.secondary)
                    .foregroundStyle(Theme.textPrimary)
                Picker("Exportformat", selection: $settings.aktenDefaultExportFormat) {
                    ForEach(AktenExportFormat.allCases) { fmt in
                        Text(fmt.title).tag(fmt)
                    }
                }
                .scootSegmented()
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

            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text("Bericht-Kopfzeile (optional)")
                    .font(Theme.secondary)
                    .foregroundStyle(Theme.textPrimary)
                TextField("z. B. Behörde / Dienststelle", text: $settings.reportHeaderText)
                    .font(Theme.secondary)
                    .foregroundStyle(Theme.textPrimary)
                    .textInputAutocapitalization(.sentences)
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

            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Speicherübersicht")
                        .font(Theme.secondary)
                        .foregroundStyle(Theme.textPrimary)
                    Text("\(history.historyEntryCount) Einträge · ca. \(Self.formatBytes(history.approximateHistoryStorageBytes()))")
                        .font(Theme.meta)
                        .foregroundStyle(Theme.textMuted)
                }
                Spacer()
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

    private static func formatBytes(_ bytes: Int64) -> String {
        guard bytes > 0 else { return "0 B" }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }

    // MARK: - Auslesen

    private var auslesenSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            sectionLabel("E-Scooter auslesen")

            Text("Startwerte für die Geräteliste. Du kannst sie während der Suche weiterhin umschalten.")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            settingsToggle(
                title: "Nur vermutete E-Scooter",
                subtitle: "Sonst alle BLE-Geräte in der Nähe",
                isOn: $settings.auslesenShowOnlyScooters
            )

            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text("Sortierung")
                    .font(Theme.secondary)
                    .foregroundStyle(Theme.textPrimary)
                Picker("Sortierung", selection: $settings.auslesenListSort) {
                    ForEach(BleDeviceListSort.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }
                .scootSegmented()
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

            if !settings.auslesenShowOnlyScooters {
                settingsToggle(
                    title: "Namenlose Geräte ausblenden",
                    subtitle: "Nur bei „Alle BLE-Geräte“",
                    isOn: $settings.auslesenHideNameless
                )
            }

            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text("Enc2-Pairing")
                    .font(Theme.secondary)
                    .foregroundStyle(Theme.textPrimary)
                Text(
                    pairingPasswordCount == 0
                        ? "Kein gespeichertes Passwort — nächstes Pairing braucht die Power-Taste."
                        : "\(pairingPasswordCount) gespeicherte\(pairingPasswordCount == 1 ? "s" : "") Passwort\(pairingPasswordCount == 1 ? "" : "e"). Löschen erzwingt wieder die Power-Taste."
                )
                .font(Theme.meta)
                .foregroundStyle(Theme.textMuted)
                .fixedSize(horizontal: false, vertical: true)

                Button {
                    showClearPairingConfirm = true
                } label: {
                    Text("Gespeicherte Passwörter löschen")
                        .font(Theme.secondary.weight(.semibold))
                        .foregroundStyle(Theme.danger)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.plain)
                .disabled(pairingPasswordCount == 0)
                .opacity(pairingPasswordCount == 0 ? 0.45 : 1)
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

    // MARK: - Finden

    private var findenSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            sectionLabel("E-Scooter finden")

            Text("Standard für die akustische Näherungssuche im Signal-Finder. Radar-Alarme bleiben separat.")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            settingsToggle(
                title: "Suchton standardmäßig an",
                subtitle: "Kann im Finder jederzeit umgeschaltet werden",
                isOn: $settings.findProximityAudioDefault
            )

            settingsToggle(
                title: "Haptik standardmäßig an",
                subtitle: "Leichte Vibrationen bei Signaländerungen",
                isOn: $settings.findProximityHapticsDefault
            )
        }
    }

    // MARK: - Firmwareanalyse

    private var firmwareAnalyseSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            sectionLabel("Firmwareanalyse")

            Text("Server-URL und Tokens für optionale Fernanalyse. Diagnose/Selftest: Admin-Login (JWT) oder dedizierter ADMIN_API_Token — nicht der gemeinsame API-Token.")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            settingsToggle(
                title: "Externe KI-Anreicherung",
                subtitle: "Nur bewusst aktivieren — Analyse bleibt ohne KI voll nutzbar",
                isOn: $settings.firmwareAnalysisAllowLLM
            )

            settingsTextField(
                title: "Basis-URL",
                placeholder: FirmwareServerAnalysisClient.defaultBaseURLString,
                text: $settings.firmwareAnalysisServerURLString,
                isSecure: false,
                isURL: true
            )

            settingsTextField(
                title: "API-Token",
                placeholder: "X-ScooterCheck-Token (Jobs)",
                text: $settings.firmwareAnalysisAPIToken,
                isSecure: true,
                isURL: false
            )

            // Admin-Token nur für Admin-Rolle — keine Client-Umgehung für Normaluser.
            if auth.isAdmin {
                settingsTextField(
                    title: "Admin-API-Token",
                    placeholder: "ADMIN_API_TOKEN (Diagnose / Selftest)",
                    text: $settings.firmwareAnalysisAdminAPIToken,
                    isSecure: true,
                    isURL: false
                )
            } else {
                Text("Admin-API-Token und Serverdiagnose sind nur für Konten mit Admin-Rolle sichtbar.")
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Datenschutz

    private var privacySection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            sectionLabel("Datenschutz")

            NavigationLink {
                PrivacyView(embeddedInNavigation: true)
            } label: {
                settingsNavRow(
                    title: "Datenschutz",
                    subtitle: "Hinweise zu Speicherung, Rechten und Berechtigungen",
                    systemImage: "checkmark.shield"
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Datenschutz")
        }
    }

    // MARK: - Administration

    private var administrationSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            sectionLabel("Administration")

            NavigationLink {
                AdminHubView(auth: auth)
            } label: {
                settingsNavRow(
                    title: "Administration",
                    subtitle: "Benutzer, Domains, Uploads und Serverdiagnose",
                    systemImage: "lock.shield"
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Administration")
        }
    }

    // MARK: - Konto

    private var accountSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            sectionLabel("Konto")

            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                if let user = auth.user {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(user.displayName?.isEmpty == false ? user.displayName! : user.email)
                            .font(Theme.cardTitle)
                            .foregroundStyle(Theme.textPrimary)
                        Text(user.email)
                            .font(Theme.meta)
                            .foregroundStyle(Theme.textMuted)
                        Text(auth.isAdmin ? "Administrator · angemeldet" : "Angemeldet")
                            .font(Theme.meta)
                            .foregroundStyle(Theme.accent)
                    }
                } else {
                    Text("Keine Kontoinformationen")
                        .font(Theme.cardTitle)
                        .foregroundStyle(Theme.textPrimary)
                }

                Button(role: .destructive) {
                    closeSettings()
                    auth.logout()
                } label: {
                    Text("Abmelden")
                        .font(Theme.buttonSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: Theme.Control.buttonMinHeight)
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.danger)
                .background(Theme.surfaceSecondary)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous))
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

    // MARK: - Über

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            sectionLabel("Über die App")

            VStack(alignment: .leading, spacing: 4) {
                Text("ScooterCheck")
                    .font(Theme.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text(settings.appVersionLabel)
                    .font(Theme.meta)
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

    // MARK: - Rows

    private func sectionLabel(_ title: String) -> some View {
        Text(title)
            .font(Theme.caption)
            .foregroundStyle(Theme.textMuted)
            .textCase(.uppercase)
    }

    private func settingsNavRow(title: String, subtitle: String, systemImage: String) -> some View {
        HStack(spacing: Theme.Space.md) {
            Image(systemName: systemImage)
                .font(.system(size: Theme.Icon.standard, weight: .semibold))
                .foregroundStyle(Theme.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text(subtitle)
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Theme.Space.sm)
            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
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

    private func textSizeRow(_ size: AppTextSize) -> some View {
        let selected = settings.textSize == size
        return Button {
            settings.textSize = size
        } label: {
            HStack(alignment: .center, spacing: Theme.Space.md) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(size.title)
                        .font(Theme.cardTitle)
                        .foregroundStyle(Theme.textPrimary)
                    Text(size.subtitle)
                        .font(Theme.meta)
                        .foregroundStyle(Theme.textMuted)
                }
                Spacer(minLength: Theme.Space.sm)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: Theme.Icon.standard, weight: .semibold))
                    .foregroundStyle(selected ? Theme.accent : Theme.textMuted)
            }
            .padding(.horizontal, Theme.Space.cardPadding)
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? Theme.surfaceSecondary : Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                    .stroke(
                        selected ? Theme.accent.opacity(0.55) : Theme.border,
                        lineWidth: Theme.Control.hairline
                    )
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel(size.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func settingsToggle(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text(subtitle)
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(Theme.accent)
        .padding(.horizontal, Theme.Space.cardPadding)
        .padding(.vertical, 11)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                .stroke(Theme.border, lineWidth: Theme.Control.hairline)
        )
    }

    private func settingsTextField(
        title: String,
        placeholder: String,
        text: Binding<String>,
        isSecure: Bool,
        isURL: Bool
    ) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(title)
                .font(Theme.secondary)
                .foregroundStyle(Theme.textPrimary)
            Group {
                if isSecure {
                    SecureField(placeholder, text: text)
                } else {
                    TextField(placeholder, text: text)
                        .keyboardType(isURL ? .URL : .default)
                }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .font(Theme.caption)
            .foregroundStyle(Theme.textBody)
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

    fileprivate func closeSettings() {
        if let onClose {
            onClose()
        } else {
            dismiss()
        }
    }
}
