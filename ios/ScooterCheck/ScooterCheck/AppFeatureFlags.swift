import Foundation

/// Kompilierzeit-Schalter für Produktmodule.
/// Deaktivierte Module bleiben im Quellcode, sind aber nicht in der produktiven UI erreichbar.
/// ScooterCheck 5.1 internal TestFlight RC — Core Stabilization (#171).
enum AppFeatureFlags {
    // MARK: - Bestehende Schalter

    /// Menü, FAQ und Navigation für „Pedelec auslesen“.
    /// `false` = unsichtbar (Präsentation: nur E-Scooter auslesen).
    static let pedelecAuslesenVisible = false

    /// ScooterCheck 5.0 adaptive General↔Vehicle chrome.
    static let ui50AdaptiveNavigation = true

    /// Vollflächiger Fahrzeugmodus mit eigener zweiter Tab-Leiste (Live/Gerät/Daten/Analyse/Details).
    /// 5.2: aus — nach dem Auslesen erscheint direkt der Prüfbericht, Live ist dort ein Reiter.
    static let vehicleChromeHostEnabled = false

    // MARK: - Core Diagnostics Refocus (Standard: Finden/Firmware-Lab aus)

    /// Produktmodus: lesende Fahrzeugdiagnostik + Akten; Finden/Firmware-Lab ausgeblendet.
    static let coreDiagnosticsFocus = true

    /// Hauptnavigation „Finden“ sowie Drawer/Shortcuts.
    static let findenTabVisible = false

    /// E-Scooter-Radar (UI + Session).
    static let scooterRadarEnabled = false

    /// Gerätewächter (UI + Hintergrund-Scan/Notifications).
    static let geraetewaechterEnabled = false

    /// Signal-Finder inkl. Heatmap/AR.
    static let signalFinderEnabled = false

    /// Radarkarte / Heatmap-Kartenortung.
    static let radarMapEnabled = false

    /// Firmware-Labor: Datei-Import, Hub-Karten, Forensik-Sheet.
    static let firmwareLabVisible = false

    /// Serverseitige Firmware-Codeanalyse / Job-Submit aus der App.
    static let firmwareServerAnalysisEnabled = false

    /// Admin-Serverdiagnose (Ghidra/Emulation-Status) in Einstellungen.
    static let firmwareServerDiagnosticsVisible = false

    // MARK: - Abgeleitete Helfer

    /// Irgendein Finden-Untermodul aktiv.
    static var anyFindModuleEnabled: Bool {
        findenTabVisible
            || scooterRadarEnabled
            || geraetewaechterEnabled
            || signalFinderEnabled
            || radarMapEnabled
    }

    /// Sichtbare General-Tabs.
    /// 5.2: Prüfen | Fahrzeuge | Mehr — Akten (alle Berichte) liegt als Reiter im Tab Fahrzeuge.
    /// Home/Finden legacy oder feature-gated.
    static var visibleGeneralTabs: [GeneralTab] {
        GeneralTab.allCases.filter { tab in
            switch tab {
            case .home:
                return false
            case .finden:
                return findenTabVisible
            case .akten:
                return false
            case .pruefen, .fahrzeuge, .mehr:
                return true
            }
        }
    }
}
