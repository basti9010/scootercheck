import SwiftUI

/// Globale App-Einstellungen — erreichbar über das linke Menü.
/// UI 5.0: ALLGEMEIN / VERBINDUNGEN / ANALYSE & PRÜFUNG (settings-admin-final).
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var auth: AuthSessionStore
    @ObservedObject private var settings = AppSettings.shared
    @State private var pairingPasswordCount = BleClient.storedPairingPasswordCount()
    @State private var showClearPairingConfirm = false
    @State private var clearPairingToast: String?

    var body: some View {
        NavigationStack {
            ZStack {
                Theme.bg.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: Theme.Space.xxl) {
                        ScootPageHeader(
                            title: "Einstellungen",
                            subtitle: "App-Konfiguration und Verbindungen"
                        )

                        allgemeinGroup
                        verbindungenGroup
                        analysePruefungGroup

                        AppCopyrightFooter()
                            .frame(maxWidth: .infinity)
                            .padding(.bottom, Theme.Space.xxl)
                    }
                    .scootPagePadding()
                    .padding(.top, Theme.Space.sm)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 0) {
                AppChromeSheetHeader { dismiss() }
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
    }

    // MARK: - ALLGEMEIN

    private var allgemeinGroup: some View {
        ScootGroupedListCard(sectionTitle: "Allgemein") {
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                Text("Schriftgröße")
                    .font(Theme.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text("Gilt für die gesamte App. Feature-Einstellungen (Radar, Karte) bleiben an Ort und Stelle.")
                    .font(Theme.secondary)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: Theme.Space.sm) {
                    ForEach(AppTextSize.allCases) { size in
                        textSizeRow(size)
                    }
                }
            }
            .padding(.horizontal, Theme.Space.cardPadding)
            .padding(.vertical, 11)

            ScootGroupedRowDivider()

            privacySection

            ScootGroupedRowDivider()

            accountSection

            ScootGroupedRowDivider()

            HStack(spacing: Theme.Space.md) {
                Image(systemName: "info.circle")
                    .font(.system(size: Theme.Icon.standard, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: Theme.Icon.standard, height: Theme.Icon.standard)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Über die App")
                        .font(Theme.cardTitle)
                        .foregroundStyle(Theme.textPrimary)
                    Text(settings.appVersionLabel)
                        .font(Theme.secondary)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Theme.Space.cardPadding)
            .padding(.vertical, 11)
            .frame(minHeight: Theme.Control.buttonMinHeight)
        }
    }

    @ViewBuilder
    private var accountRows: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            HStack(spacing: Theme.Space.md) {
                Image(systemName: "person.crop.circle")
                    .font(.system(size: Theme.Icon.standard, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: Theme.Icon.standard, height: Theme.Icon.standard)
                VStack(alignment: .leading, spacing: 2) {
                    if let user = auth.user {
                        Text(user.displayName?.isEmpty == false ? user.displayName! : user.email)
                            .font(Theme.cardTitle)
                            .foregroundStyle(Theme.textPrimary)
                        Text(user.email)
                            .font(Theme.secondary)
                            .foregroundStyle(Theme.textSecondary)
                        Text(auth.isAdmin ? "Administrator · angemeldet" : "Angemeldet")
                            .font(Theme.caption)
                            .foregroundStyle(Theme.accent)
                    } else {
                        Text("Keine Kontoinformationen")
                            .font(Theme.cardTitle)
                            .foregroundStyle(Theme.textPrimary)
                    }
                }
                Spacer(minLength: 0)
            }

            Button(role: .destructive) {
                dismiss()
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
    }

    // MARK: - VERBINDUNGEN

    private var verbindungenGroup: some View {
        ScootGroupedListCard(sectionTitle: "Verbindungen") {
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                Text("E-Scooter auslesen")
                    .font(Theme.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text("Startwerte für die Geräteliste. Du kannst sie während der Suche weiterhin umschalten.")
                    .font(Theme.secondary)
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

                if !settings.auslesenShowOnlyScooters {
                    settingsToggle(
                        title: "Namenlose Geräte ausblenden",
                        subtitle: "Nur bei „Alle BLE-Geräte“",
                        isOn: $settings.auslesenHideNameless
                    )
                }
            }
            .padding(.horizontal, Theme.Space.cardPadding)
            .padding(.vertical, 11)

            ScootGroupedRowDivider()

            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                Text("Enc2-Pairing")
                    .font(Theme.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text(
                    pairingPasswordCount == 0
                        ? "Kein gespeichertes Passwort — nächstes Pairing braucht die Power-Taste."
                        : "\(pairingPasswordCount) gespeicherte\(pairingPasswordCount == 1 ? "s" : "") Passwort\(pairingPasswordCount == 1 ? "" : "e"). Löschen erzwingt wieder die Power-Taste."
                )
                .font(Theme.secondary)
                .foregroundStyle(Theme.textSecondary)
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

            ScootGroupedRowDivider()

            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                Text("E-Scooter finden")
                    .font(Theme.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text("Standard für die akustische Näherungssuche im Signal-Finder. Radar-Alarme bleiben separat.")
                    .font(Theme.secondary)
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
            .padding(.horizontal, Theme.Space.cardPadding)
            .padding(.vertical, 11)
        }
    }

    // MARK: - ANALYSE & PRÜFUNG

    private var analysePruefungGroup: some View {
        ScootGroupedListCard(sectionTitle: "Analyse & Prüfung") {
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                Text("Firmwareanalyse")
                    .font(Theme.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text("Server-URL und Tokens für optionale Fernanalyse. Diagnose/Selftest: Admin-Login (JWT) oder dedizierter ADMIN_API_Token — nicht der gemeinsame API-Token.")
                    .font(Theme.secondary)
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
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, Theme.Space.cardPadding)
            .padding(.vertical, 11)

            administrationSection
        }
    }

    // MARK: - Structural section symbols (Navigation40 gates)
    // Real UI is composed in ALLGEMEIN / VERBINDUNGEN / ANALYSE groups above.
    // These named builders keep source-structure tests honest about presence.

    @ViewBuilder
    private var privacySection: some View {
        NavigationLink {
            PrivacyView(embeddedInNavigation: true)
        } label: {
            ScootNavRow(
                icon: "checkmark.shield",
                title: "Datenschutz",
                subtitle: "Hinweise zu Speicherung, Rechten und Berechtigungen"
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Datenschutz")
    }

    @ViewBuilder
    private var administrationSection: some View {
        if auth.isAdmin {
            ScootGroupedRowDivider()
            NavigationLink {
                AdminHubView(auth: auth)
            } label: {
                ScootNavRow(
                    icon: "lock.shield",
                    title: "Administration",
                    subtitle: "Benutzer, Domains, Uploads und Serverdiagnose"
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Administration")
        }
    }

    @ViewBuilder
    private var accountSection: some View {
        accountRows
    }

    // MARK: - Rows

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
                        .font(Theme.secondary)
                        .foregroundStyle(Theme.textSecondary)
                }
                Spacer(minLength: Theme.Space.sm)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: Theme.Icon.standard, weight: .semibold))
                    .foregroundStyle(selected ? Theme.accent : Theme.textMuted)
            }
            .padding(.horizontal, Theme.Space.cardPadding)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? Theme.surfaceSecondary : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous)
                    .stroke(
                        selected ? Theme.accent.opacity(0.45) : Theme.line.opacity(0.4),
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
                    .font(Theme.secondary)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .tint(Theme.accent)
        .padding(.vertical, 4)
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
            .padding(.horizontal, Theme.Space.md)
            .padding(.vertical, 8)
            .background(Theme.surfaceSecondary)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous))
        }
        .padding(.vertical, 2)
    }
}
