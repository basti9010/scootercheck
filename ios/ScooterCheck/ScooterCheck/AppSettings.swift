import Foundation
import SwiftUI

/// Globale App-Einstellungen — Darstellung, Auslesen-/Finden-Defaults, Über die App.
@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private static let textSizeKey = "app.settings.textSize.v1"
    private static let auslesenScootersOnlyKey = "app.settings.auslesen.scootersOnly.v1"
    private static let auslesenSortKey = "app.settings.auslesen.sort.v1"
    private static let auslesenHideNamelessKey = "app.settings.auslesen.hideNameless.v1"
    private static let findAudioKey = "app.settings.find.proximityAudio.v1"
    private static let findHapticsKey = "app.settings.find.proximityHaptics.v1"
    private static let firmwareServerURLKey = "app.settings.firmware.analysisServerURL.v1"
    private static let firmwareServerTokenKey = "app.settings.firmware.analysisServerToken.v1"
    private static let firmwareAdminTokenKey = "app.settings.firmware.analysisAdminToken.v1"
    private static let firmwareAllowLLMKey = "app.settings.firmware.allowLLM.v1"
    private static let aktenExportFormatKey = "app.settings.akten.exportFormat.v1"
    private static let reportHeaderTextKey = "app.settings.akten.reportHeader.v1"

    @Published var textSize: AppTextSize {
        didSet {
            UserDefaults.standard.set(textSize.rawValue, forKey: Self.textSizeKey)
            Theme.textScale = textSize.scale
        }
    }

    /// Auslesen: Startfilter „nur vermutete E-Scooter“.
    @Published var auslesenShowOnlyScooters: Bool {
        didSet { UserDefaults.standard.set(auslesenShowOnlyScooters, forKey: Self.auslesenScootersOnlyKey) }
    }

    /// Auslesen: Standard-Sortierung der Geräteliste.
    @Published var auslesenListSort: BleDeviceListSort {
        didSet { UserDefaults.standard.set(auslesenListSort.rawValue, forKey: Self.auslesenSortKey) }
    }

    /// Auslesen (Alle BLE): namenlose Geräte standardmäßig ausblenden.
    @Published var auslesenHideNameless: Bool {
        didSet { UserDefaults.standard.set(auslesenHideNameless, forKey: Self.auslesenHideNamelessKey) }
    }

    /// Signal-Finder: Suchton standardmäßig aktiv.
    @Published var findProximityAudioDefault: Bool {
        didSet { UserDefaults.standard.set(findProximityAudioDefault, forKey: Self.findAudioKey) }
    }

    /// Signal-Finder: Haptik standardmäßig aktiv.
    @Published var findProximityHapticsDefault: Bool {
        didSet { UserDefaults.standard.set(findProximityHapticsDefault, forKey: Self.findHapticsKey) }
    }

    /// Basis-URL des Firmware-Analyse-Servers (leer → Client-Default).
    @Published var firmwareAnalysisServerURLString: String {
        didSet { UserDefaults.standard.set(firmwareAnalysisServerURLString, forKey: Self.firmwareServerURLKey) }
    }

    /// Shared Secret für Header `X-ScooterCheck-Token` (Jobs — nicht Admin).
    @Published var firmwareAnalysisAPIToken: String {
        didSet { UserDefaults.standard.set(firmwareAnalysisAPIToken, forKey: Self.firmwareServerTokenKey) }
    }

    /// Dedicated `ADMIN_API_TOKEN` for Serverdiagnose / Selftest (≠ shared API token).
    @Published var firmwareAnalysisAdminAPIToken: String {
        didSet { UserDefaults.standard.set(firmwareAnalysisAdminAPIToken, forKey: Self.firmwareAdminTokenKey) }
    }

    /// True when a dedicated admin token is configured (Cycle 11 gate).
    var isFirmwareDiagnosticsAdmin: Bool {
        !firmwareAnalysisAdminAPIToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// Opt-in: schema-gebundene KI auf dem Analyse-Server (Default false).
    @Published var firmwareAnalysisAllowLLM: Bool {
        didSet { UserDefaults.standard.set(firmwareAnalysisAllowLLM, forKey: Self.firmwareAllowLLMKey) }
    }

    /// Standard-Exportformat für Untersuchungen & Berichte.
    @Published var aktenDefaultExportFormat: AktenExportFormat {
        didSet { UserDefaults.standard.set(aktenDefaultExportFormat.rawValue, forKey: Self.aktenExportFormatKey) }
    }

    /// Optionaler Kopfzeilentext auf Exporten / in der PDF-Ansicht.
    @Published var reportHeaderText: String {
        didSet { UserDefaults.standard.set(reportHeaderText, forKey: Self.reportHeaderTextKey) }
    }

    var appVersionLabel: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
        return "Version \(short) (\(build))"
    }

    private init() {
        let defaults = UserDefaults.standard

        let loadedTextSize: AppTextSize = {
            if let raw = defaults.string(forKey: Self.textSizeKey),
               let stored = AppTextSize(rawValue: raw) {
                return stored
            }
            return .standard
        }()

        let loadedScootersOnly: Bool = {
            if defaults.object(forKey: Self.auslesenScootersOnlyKey) != nil {
                return defaults.bool(forKey: Self.auslesenScootersOnlyKey)
            }
            return true
        }()

        let loadedSort: BleDeviceListSort = {
            if let sortRaw = defaults.string(forKey: Self.auslesenSortKey),
               let sort = BleDeviceListSort(rawValue: sortRaw) {
                return sort
            }
            return .signal
        }()

        let loadedHideNameless = defaults.bool(forKey: Self.auslesenHideNamelessKey)

        let loadedAudio: Bool = {
            if defaults.object(forKey: Self.findAudioKey) != nil {
                return defaults.bool(forKey: Self.findAudioKey)
            }
            return false
        }()

        let loadedHaptics: Bool = {
            if defaults.object(forKey: Self.findHapticsKey) != nil {
                return defaults.bool(forKey: Self.findHapticsKey)
            }
            return true
        }()

        // Alle Stored Properties zuerst setzen (didSet läuft in init nicht).
        textSize = loadedTextSize
        auslesenShowOnlyScooters = loadedScootersOnly
        auslesenListSort = loadedSort
        auslesenHideNameless = loadedHideNameless
        findProximityAudioDefault = loadedAudio
        findProximityHapticsDefault = loadedHaptics
        let storedFWURL = defaults.string(forKey: Self.firmwareServerURLKey) ?? ""
        firmwareAnalysisServerURLString = storedFWURL.isEmpty
            ? FirmwareServerAnalysisClient.defaultBaseURLString
            : storedFWURL
        firmwareAnalysisAPIToken = defaults.string(forKey: Self.firmwareServerTokenKey) ?? ""
        firmwareAnalysisAdminAPIToken = defaults.string(forKey: Self.firmwareAdminTokenKey) ?? ""
        if defaults.object(forKey: Self.firmwareAllowLLMKey) != nil {
            firmwareAnalysisAllowLLM = defaults.bool(forKey: Self.firmwareAllowLLMKey)
        } else {
            firmwareAnalysisAllowLLM = false
        }

        let loadedExport: AktenExportFormat = {
            if let raw = defaults.string(forKey: Self.aktenExportFormatKey),
               let fmt = AktenExportFormat(rawValue: raw) {
                return fmt
            }
            return .pdfAndJson
        }()
        aktenDefaultExportFormat = loadedExport
        reportHeaderText = defaults.string(forKey: Self.reportHeaderTextKey) ?? ""

        Theme.textScale = loadedTextSize.scale
    }
}

/// Export-Voreinstellung für Archiv und Teilen.
enum AktenExportFormat: String, CaseIterable, Identifiable, Sendable {
    case pdfAndJson = "pdf+json"
    case pdfOnly = "pdf"
    case jsonOnly = "json"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pdfAndJson: return "PDF + JSON"
        case .pdfOnly: return "Nur PDF"
        case .jsonOnly: return "Nur JSON"
        }
    }
}

enum AppTextSize: String, CaseIterable, Identifiable, Sendable {
    case compact
    case standard
    case large
    case extraLarge

    var id: String { rawValue }

    var title: String {
        switch self {
        case .compact: return "Kompakt"
        case .standard: return "Standard"
        case .large: return "Groß"
        case .extraLarge: return "Sehr groß"
        }
    }

    var subtitle: String {
        switch self {
        case .compact: return "Mehr Inhalt auf dem Screen"
        case .standard: return "Ausgewogene Lesbarkeit"
        case .large: return "Größere Schrift in der ganzen App"
        case .extraLarge: return "Maximale Lesbarkeit"
        }
    }

    /// Multiplikator für Theme-Schriftgrößen.
    var scale: CGFloat {
        switch self {
        case .compact: return 0.92
        case .standard: return 1.0
        case .large: return 1.12
        case .extraLarge: return 1.24
        }
    }
}
