import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var auth: AuthSessionStore
    @StateObject private var ble = BleClient()
    @StateObject private var ui50Nav = AppNavigationCoordinator()
    @StateObject private var telemetryRecorder = TelemetryRecorder()
    /// Demo ohne Roller (Vorführung / App-Store-Prüfung) — eigener Recorder, nie gespeichert.
    @StateObject private var demoMode = DemoModeController()
    @State private var showDemoPicker = false
    @State private var profileBeforeDemo: ScooterProfile?
    @StateObject private var dashboardStore = DashboardConfigurationStore()
    @StateObject private var expertStore = ExpertInspectorStore()
    @ObservedObject private var history = ProtocolHistoryStore.shared
    @ObservedObject private var softUnlock = SoftUnlockSettings.shared
    @State private var profile: ScooterProfile = .maxG3D
    @State private var result: IntegrityResult?
    @State private var session: CheckSession?
    /// Set before `ble.disconnect()` so UI 5.0 restores general chrome intentionally.
    @State private var ui50IntentionalDisconnect = false
    @State private var showFAQ = false
    @State private var showSettings = false
    @State private var showFirmwareForensicsHub = false
    /// Investigation Hub detail sheet (P1-1 Hub/UI slice).
    @State private var showInvestigationDetail = false
    @State private var investigationDetailId: String? = nil
    /// Active investigation that should receive the next firmware report.
    @State private var activeFirmwareInvestigationId: String? = nil
    @State private var firmwareHubInitialMode: FirmwareForensicsMode? = .fileOnly
    @State private var firmwareHubVehicleContext: FirmwareVehicleContext? = nil
    @State private var showReuseReadoutPrompt = false
    @State private var reuseReadoutCandidates: [InvestigationReadoutSummary] = []
    @ObservedObject private var investigationStore = InvestigationStore.shared
    @ObservedObject private var appSettings = AppSettings.shared
    @State private var auslesenListSort: BleDeviceListSort = AppSettings.shared.auslesenListSort
    @State private var auslesenHideNameless = AppSettings.shared.auslesenHideNameless
    @State private var showShare = false
    /// 5.2: Teilen = nur Bericht-PDF; „Alle Dateien teilen“ legt Rohdaten + JSON dazu.
    @State private var shareAllFiles = false
    @State private var busy = false
    /// Prüfungsübersicht: Aktiv | Archiv (bound into ProtocolHistoryOverviewView)
    @State private var historyShelf: ProtocolHistoryShelf = .active
    @State private var historySelecting = false
    @State private var selectedHistoryIds: Set<UUID> = []
    /// Akten-Detail (5.1) statt direktem Sprung in die Ergebnisansicht.
    @State private var aktenDetailEntry: ProtocolHistoryStore.Entry?
    @State private var powerCyclePhase: PowerCyclePhase = .idle
    @State private var powerCycleScanA: IntegrityReading? = nil
    @State private var powerCycleDevice: ScannedDevice? = nil
    @State private var powerCycleHint: String? = nil
    /// Neustart-Prüfung ohne vorherigen Aktivierungsschritt (aus dem Menü gestartet).
    @State private var powerCycleStandalone = false
    @State private var unlockRescanPhase: UnlockRescanPhase = .idle
    @State private var unlockRescanScanA: IntegrityReading? = nil
    @State private var unlockRescanDevice: ScannedDevice? = nil
    @State private var unlockRescanHint: String? = nil
    @State private var discoveredUnlockCombo: SoftUnlockCombo? = nil
    @State private var softUnlockStoreRevision = 0
    /// Nach Aktivierungs-Scan automatisch Persistenz-Phase (Power-Cycle) anschließen.
    @State private var comparisonChainsPersistenz = false
    @State private var screen: AppScreen = .home
    /// Nach der Auswertung: Kennzeichen/Nutzer erfassen, bevor das Protokoll erscheint.
    @State private var showSubjectPrompt = false
    @State private var pendingUnlockRescanAfterSubject = false
    /// Hinweis nach SN-basierter Übernahme vorhandener Zuordnung (nicht flüchtig löschen bei Tippen).
    @State private var assignmentAutofillHint: String?
    /// Widersprüchliche frühere Zuordnungen — Benutzerwahl statt stiller Übernahme.
    @State private var conflictingPriorAssignments: [ProtocolHistoryStore.PriorAssignment] = []
    /// Speichern-Feedback (nur nach bestätigter Persistenz bzw. Fehler).
    @State private var saveFeedback: SaveFeedback?
    @State private var saveBusy = false

    private enum SaveFeedback: Equatable {
        case success(String)
        case failure(String)
    }
    /// Scooter gewählt → Profil bestätigen, dann auslesen.
    @State private var showProfileConfirm = false
    @State private var pendingDevice: ScannedDevice? = nil
    /// Auswahl in der Startliste — verbindet erst über „Fahrzeug verbinden“.
    @State private var homeSelectedDeviceID: UUID? = nil
    @State private var identifyBusy = false
    @State private var identifyNote: String? = nil
    /// Detailansicht für allgemeine BLE-Geräte (kein Scooter-Persistieren).
    @State private var bleDetailDevice: ScannedDevice? = nil
    /// Unbekannte Scooter ohne natives Protokoll → universelle Diagnose (kein Fake-Dump).
    @State private var universalDiagnosisDevice: ScannedDevice? = nil
    /// Pedelec-Kandidat → Standard-GATT-Auslese (kein Bosch-Register-Dump).
    @State private var pedelecReadout: PedelecReadoutTarget? = nil
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var watchService = BLEWatchService.shared

    private enum AppScreen: Equatable {
        case home
        case result
        case overview
        case fahrzeuge
        case find
        case pedelec
        case investigate
        case mehr
    }

    /// Aktiver Reiter im Prüfbericht (5.2).
    @State private var resultSegment: ResultSegment = .bericht

    enum ResultSegment: String, CaseIterable, Identifiable {
        case bericht
        case live
        case rohdaten

        var id: String { rawValue }

        var title: String {
            switch self {
            case .bericht: return "Bericht"
            case .live: return "Live"
            case .rohdaten: return "Rohdaten"
            }
        }
    }

    /// Unterziel in „E-Scooter finden“ (Hub / Radar / Wächter / Signal-Finder).
    @State private var findDestination: ScooterFindDestination = .hub

    private enum PowerCyclePhase: Equatable {
        case idle
        case awaitReboot
        case scanningB
    }

    private enum UnlockRescanPhase: Equatable {
        case idle
        case awaitUnlock
        case scanningB
    }

    /// Vergleichstest aktiv (Aktivierung und/oder Persistenz-Phase).
    private var isComparisonFlowActive: Bool {
        unlockRescanPhase != .idle || powerCyclePhase != .idle
    }

    /// Seriennummer des aktuellen Scooters (Ergebnis oder laufende Auslese).
    private var currentScooterSerial: String? {
        let candidates = [
            result?.reading.serialDisplay,
            result?.reading.serialVcu,
            result?.reading.serialBle,
            session?.reading.serialDisplay,
            ble.reading.serialDisplay,
            ble.reading.serialVcu,
            unlockRescanScanA?.serialDisplay
        ]
        for value in candidates {
            if let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty {
                return trimmed
            }
        }
        return nil
    }

    /// Legacy-Fahrzeugmodus (zweite Tab-Leiste) nur bei aktivem Flag. 5.2: Live ist ein Reiter im Prüfbericht.
    private var showsVehicleHost: Bool {
        AppFeatureFlags.ui50AdaptiveNavigation
            && AppFeatureFlags.vehicleChromeHostEnabled
            && ui50Nav.presentsVehicleHost
    }

    /// Idle-Start ohne Scan; Geräte-UI sobald gesucht wird oder Geräte da sind.
    private var showsStartLanding: Bool {
        screen == .home
            && !isBusyPhase
            && ble.phase != .scanning
            && ble.phase != .done
            && ble.visibleDevices.isEmpty
    }

    var body: some View {
        // Split for Swift type-checker (Xcode 26): one giant body times out after Settings/Serverdiagnose grew.
        NavigationStack {
            rootChromeWithModals
        }
        .preferredColorScheme(.dark)
        .tint(Theme.accent)
        .onAppear {
            applyAuslesenDefaultsFromSettings()
            configureFindBackgroundServices()
            if AppFeatureFlags.ui50AdaptiveNavigation {
                syncUi50SessionFromBle(phase: ble.phase)
            }
            // Falls Restzustand auf Finden zeigt, obwohl Modul aus: zurück auf Home.
            if screen == .find, !AppFeatureFlags.findenTabVisible {
                screen = .home
                findDestination = .hub
            }
        }
        .onChange(of: showSettings) { open in
            if !open {
                applyAuslesenDefaultsFromSettings()
            }
        }
        .onChange(of: scenePhase) { phase in
            if AppFeatureFlags.geraetewaechterEnabled {
                BLEWatchService.shared.setForeground(phase == .active)
            }
            if AppFeatureFlags.scooterRadarEnabled {
                BLERadarService.shared.setForeground(phase == .active)
            }
            if phase == .active {
                if AppFeatureFlags.anyFindModuleEnabled {
                    Task { await BLENotificationService.shared.refreshAuthorization() }
                }
                if AppFeatureFlags.scooterRadarEnabled, BLERadarSessionStore.shared.sessionRequested {
                    BLERadarService.shared.startSession(enableRadar: true)
                    ble.ensureRadarScanRunning(preferBackgroundFilter: false)
                }
            }
        }
        .onChange(of: ble.phase) { phase in
            syncUi50SessionFromBle(phase: phase)
            // Diagnose-Flow bleibt auf Tab Prüfen (auch ohne screen-Wechsel).
            if AppFeatureFlags.ui50AdaptiveNavigation, screen == .home, !ui50Nav.isVehicleChrome {
                ui50Nav.selectGeneral(.pruefen)
            }
        }
        .onChange(of: ble.liveTelemetry) { snap in
            guard AppFeatureFlags.ui50AdaptiveNavigation else { return }
            if telemetryRecorder.isRecording {
                telemetryRecorder.ingest(snap)
            }
            if ui50Nav.isVehicleChrome, ble.isLiveTelemetryActive, snap.hasAnyValue {
                ui50Nav.markLive()
            }
        }
        .onChange(of: screen) { newScreen in
            // Demo endet, sobald der Bericht verlassen wird (Tab, Schließen, Menü).
            if newScreen != .result, demoMode.isActive {
                endDemo()
            }
            guard AppFeatureFlags.ui50AdaptiveNavigation, !ui50Nav.isVehicleChrome else { return }
            ui50Nav.selectGeneral(generalTab(for: newScreen))
        }
        .onOpenURL { url in
            handleDeepLink(url)
        }
    }

    /// Chrome + Share/Banner. Modals liegen in `rootChrome` unter dem Tab-Bar-Inset —
    /// System-Sheets/FullScreenCover würden die untere Navigation verdecken.
    private var rootChromeWithModals: some View {
        rootChrome
            .onAppear {
                if screen == .pedelec, !AppFeatureFlags.pedelecAuslesenVisible {
                    screen = .home
                }
            }
            .shareIntegrityPack(
                session: session ?? CheckSession(profile: profile),
                result: result ?? IntegrityAnalyzer.demoResult(.stock, profile: profile),
                includeAllFiles: shareAllFiles,
                isPresented: $showShare
            )
            .overlay(alignment: .top) {
                if let banner = watchService.lastBanner, screen != .find || findDestination == .hub {
                    BLERadarBannerView(text: banner)
                        .padding(.horizontal, Theme.Space.xl)
                        .padding(.top, Theme.Chrome.headerHeight + 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
    }

    private var rootChrome: some View {
        ZStack(alignment: .bottom) {
            Theme.bg.ignoresSafeArea()
            if showsVehicleHost {
                VehicleChromeHost(
                    navigation: ui50Nav,
                    dashboardStore: dashboardStore,
                    expertStore: expertStore,
                    telemetry: ble.liveTelemetry,
                    isLiveTelemetryActive: ble.isLiveTelemetryActive,
                    reading: result?.reading ?? session?.reading ?? ble.reading,
                    result: result,
                    profile: profile,
                    onOpenResult: { openClassicResultFromVehicleMode() },
                    onOpenInvestigate: { openClassicInvestigateFromVehicleMode() },
                    onDisconnect: { performIntentionalDisconnect(navigateHome: true) }
                )
                .transition(.opacity)
            } else {
                rootScreenLayer
                    .animation(reduceMotion ? Theme.Motion.reduced : Theme.Motion.rootCrossfade, value: screen)
            }

            // Persistente Overlays: bleiben oberhalb des Inhalts, aber unter/mit Tab-Bar-Inset.
            persistentChromeOverlays
        }
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top, spacing: 0) { appChromeHeader }
        .safeAreaInset(edge: .bottom, spacing: 0) { ui50BottomChrome }
    }

    /// Untere Hauptnavigation (Prüfen|Fahrzeuge|Akten|Mehr) — immer sichtbar, egal welcher Screen/Overlay.
    @ViewBuilder
    private var ui50BottomChrome: some View {
        if AppFeatureFlags.ui50AdaptiveNavigation {
            VStack(spacing: 0) {
                // Ergebnis-Aktionsleiste (Speichern/Teilen) muss auf `.result` sichtbar sein —
                // vorher nur `.home`, dadurch gab es keinen Weg zum PDF/JSON-Export.
                if !ui50Nav.presentsVehicleHost, screen == .home || screen == .result, !showsStartLanding {
                    bottomBar
                }
                GeneralChromeTabBar(
                    selection: Binding(
                        get: { generalTab(for: screen) },
                        set: { applyGeneralTab($0) }
                    )
                )
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Hauptnavigation")
        } else {
            bottomBar
        }
    }

    @ViewBuilder
    private var persistentChromeOverlays: some View {
        if let device = bleDetailDevice {
            chromeOverlayContainer {
                BleDeviceDetailSheet(
                    device: device,
                    isKnownScooter: history.entries.contains {
                        $0.blePeripheralId == device.id && ScooterVerification.qualifiesAsKnownScooter($0)
                    },
                    onProbeAsScooter: {
                        let selected = device
                        bleDetailDevice = nil
                        prepareProfileConfirm(for: selected)
                    },
                    onDismiss: { bleDetailDevice = nil }
                )
            }
        }

        if let target = pedelecReadout {
            chromeOverlayContainer {
                if AppFeatureFlags.pedelecAuslesenVisible {
                    PedelecReadoutView(
                        device: target.device,
                        match: target.match,
                        onDismiss: { pedelecReadout = nil }
                    )
                } else {
                    Color.clear.onAppear { pedelecReadout = nil }
                }
            }
        }

        if let device = universalDiagnosisDevice {
            chromeOverlayContainer {
                UniversalDiagnosisView(
                    device: device,
                    onNativeDump: {
                        let selected = device
                        universalDiagnosisDevice = nil
                        prepareProfileConfirm(for: selected)
                    },
                    onSignalSearch: AppFeatureFlags.signalFinderEnabled && AppFeatureFlags.findenTabVisible
                        ? {
                            universalDiagnosisDevice = nil
                            findDestination = .signalFinder
                            screen = .find
                        }
                        : nil,
                    onWatch: AppFeatureFlags.geraetewaechterEnabled
                        ? {
                            BLEWatchService.shared.enableWatcher(
                                for: device,
                                isKnownScooter: false
                            )
                            universalDiagnosisDevice = nil
                        }
                        : nil
                )
            }
        }

        if showSubjectPrompt {
            chromeOverlayContainer { subjectPromptSheet }
        }

        if showProfileConfirm {
            chromeOverlayContainer {
                profileConfirmSheet
                    .onDisappear {
                        if !busy, !showProfileConfirm { pendingDevice = nil }
                    }
            }
        }

        if showFAQ {
            chromeOverlayContainer {
                FAQView(onClose: { showFAQ = false })
            }
        }

        if showSettings {
            chromeOverlayContainer {
                SettingsView(onClose: { showSettings = false })
                    .environmentObject(auth)
            }
        }

        if showFirmwareForensicsHub {
            chromeOverlayContainer { firmwareForensicsHubSheet }
        }

        if showReuseReadoutPrompt {
            chromeOverlayContainer { reuseReadoutPromptSheet }
        }

        if showInvestigationDetail {
            chromeOverlayContainer { investigationDetailCover }
        }

        if let entry = aktenDetailEntry {
            chromeOverlayContainer {
                AktenDetailView(
                    entry: entry,
                    onDismiss: { aktenDetailEntry = nil },
                    onOpenClassicResult: { selected in
                        aktenDetailEntry = nil
                        openClassicResultFromHistory(selected)
                    }
                )
            }
        }
    }

    /// Volle Fläche über dem Inhalt; Safe-Area-Inset der Tab-Bar bleibt erhalten.
    private func chromeOverlayContainer<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.bg.ignoresSafeArea())
            .transition(.opacity)
            .zIndex(20)
    }

    @ViewBuilder
    private var rootScreenLayer: some View {
        if screen == .investigate {
            InvestigationHubView(
                onScooterOnly: { startScooterOnlyFromHub() },
                onFirmwareOnly: {
                    guard AppFeatureFlags.firmwareLabVisible else { return }
                    startFirmwareOnlyFromHub()
                },
                onCombined: {
                    guard AppFeatureFlags.firmwareLabVisible else { return }
                    startCombinedFromHub()
                },
                onOpenSavedAnalyses: { navigateFromMenu(to: .overview) },
                onOpenInvestigation: { rec in
                    investigationDetailId = rec.id
                    showInvestigationDetail = true
                }
            )
            .transition(.opacity)
        } else if screen == .mehr {
            MehrHubView()
                .environmentObject(auth)
                .transition(.opacity)
        } else if screen == .find, AppFeatureFlags.findenTabVisible {
            ScooterFindHubView(ble: ble, destination: $findDestination)
                .transition(.opacity)
        } else if screen == .pedelec, AppFeatureFlags.pedelecAuslesenVisible {
            PedelecEvaluationView(
                ble: ble,
                onOpenReadout: { device, match in
                    pedelecReadout = PedelecReadoutTarget(device: device, match: match)
                },
                onOpenSignalFinder: {
                    findDestination = .signalFinder
                    screen = .find
                }
            )
            .transition(.opacity)
        } else if screen == .overview {
            VStack(spacing: 0) {
                fahrzeugeTabSegmentHeader
                ProtocolHistoryOverviewView(
                    history: history,
                    shelf: $historyShelf,
                    selecting: $historySelecting,
                    selectedIds: $selectedHistoryIds,
                    onNewCheck: { primaryAction() },
                    onOpen: { openHistoryEntry($0) }
                )
            }
            .transition(.opacity)
        } else if screen == .fahrzeuge {
            VStack(spacing: 0) {
                fahrzeugeTabSegmentHeader
                FahrzeugeOverviewView(onOpenAkte: { openHistoryEntry($0) })
            }
            .transition(.opacity)
        } else if screen == .result {
            resultNavigationStack
                .transition(.opacity)
        } else {
            homeOrResultScroll
                .transition(.opacity)
        }
    }

    /// Tab Fahrzeuge (5.2): Fahrzeuge | Alle Berichte — ersetzt den eigenen Tab Akten.
    private var fahrzeugeTabSegmentHeader: some View {
        Picker(
            "Ansicht",
            selection: Binding(
                get: { screen == .overview ? 1 : 0 },
                set: { navigateFromMenu(to: $0 == 1 ? .overview : .fahrzeuge) }
            )
        ) {
            Text("Fahrzeuge").tag(0)
            Text("Alle Berichte").tag(1)
        }
        .pickerStyle(.segmented)
        .padding(.horizontal, Theme.Space.page)
        .padding(.vertical, Theme.Space.sm)
        .accessibilityLabel("Fahrzeuge oder alle Berichte")
    }

    /// Reiter im Prüfbericht (5.2): Bericht | Live | Rohdaten. Live nur mit Verbindung oder Livedaten.
    private var availableResultSegments: [ResultSegment] {
        let liveAvailable = demoMode.isActive
            || ble.isConnectedToScooter || ble.isLiveTelemetryActive || ble.liveTelemetry.hasAnyValue
        return ResultSegment.allCases.filter { $0 != .live || liveAvailable }
    }

    private var effectiveResultSegment: ResultSegment {
        availableResultSegments.contains(resultSegment) ? resultSegment : .bericht
    }

    /// Eigenes NavigationStack für M3-Ebenen (Befunde / Erweiterte Daten), ohne Root-Zustand zu verlieren.
    private var resultNavigationStack: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if demoMode.isActive {
                    demoStrip
                } else if ble.isConnectedToScooter {
                    resultConnectionStrip
                }
                if availableResultSegments.count > 1 {
                    Picker("Ansicht", selection: $resultSegment) {
                        ForEach(availableResultSegments) { segment in
                            Text(segment.title).tag(segment)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, Theme.Space.page)
                    .padding(.vertical, Theme.Space.sm)
                }
                resultSegmentContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(Theme.bg.ignoresSafeArea())
            // Root: Nav-Bar aus (Chrome-X). Gepushte Ziele setzen eigenen inline-Titel + Back.
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    @ViewBuilder
    private var resultSegmentContent: some View {
        switch effectiveResultSegment {
        case .bericht:
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.section) {
                    if let result {
                        resultCard(result)
                        if !demoMode.isActive {
                            subjectAssignmentCard
                        }
                    }
                }
                .scootPagePadding()
                .padding(.top, Theme.Space.sm)
                .padding(.bottom, scrollBottomPadding)
            }
        case .live:
            if demoMode.isActive {
                ResultLiveView(
                    telemetry: demoMode.telemetry,
                    isLive: true,
                    isStale: false,
                    result: result,
                    recorder: demoMode.recorder,
                    isDemo: true,
                    onOpenReport: { resultSegment = .bericht }
                )
            } else {
                ResultLiveView(
                    telemetry: ble.liveTelemetry,
                    isLive: ble.isLiveTelemetryActive && !ui50Nav.valuesMarkedStale,
                    isStale: ui50Nav.valuesMarkedStale,
                    result: result,
                    recorder: telemetryRecorder,
                    deepStatusLines: ble.reading.deepStatus.map { Array($0.summaryLines.prefix(8)) } ?? [],
                    onOpenReport: { resultSegment = .bericht }
                )
            }
        case .rohdaten:
            if let result {
                ResultExtendedHubView(
                    result: result,
                    document: ResultReportDocumentFactory.make(session: session, result: result),
                    photosEntryId: session?.id ?? result.sessionId,
                    embedded: true
                )
            }
        }
    }

    /// Hinweisleiste im Demo-Modus: Beispieldaten, kein echter Roller.
    private var demoStrip: some View {
        HStack(spacing: Theme.Space.sm) {
            Text("DEMO")
                .font(Theme.badgeFont)
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Theme.warn)
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            Text("Beispieldaten · kein echter Roller · wird nicht gespeichert")
                .font(Theme.caption)
                .foregroundStyle(Theme.textBody)
                .lineLimit(2)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.Space.md)
        .padding(.vertical, Theme.Space.sm)
        .background(Theme.warn.opacity(0.10))
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous))
        .padding(.horizontal, Theme.Space.page)
        .padding(.top, Theme.Space.xs)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Demo-Modus. Beispieldaten, kein echter Roller, wird nicht gespeichert.")
    }

    /// Einstieg auf der Startseite: Demo ohne Roller (nur ohne laufende Verbindung/Suche).
    private var demoEntryButton: some View {
        Button {
            showDemoPicker = true
        } label: {
            Label("Demo ohne Roller ansehen", systemImage: "play.rectangle")
                .font(Theme.caption.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .frame(maxWidth: .infinity)
                .frame(minHeight: Theme.Control.buttonMinHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Zeigt einen Beispielbericht mit simulierter Fahrt, ohne Bluetooth")
        .confirmationDialog("Demo-Szenario wählen", isPresented: $showDemoPicker, titleVisibility: .visible) {
            ForEach(DemoScenario.allCases) { scenario in
                Button(scenario.title) { startDemo(scenario) }
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Beispieldaten eines Max G3. Nichts wird gespeichert.")
        }
    }

    private func startDemo(_ scenario: DemoScenario) {
        if ble.phase == .scanning { ble.stopScan() }
        if profileBeforeDemo == nil { profileBeforeDemo = profile }
        profile = DemoScenario.profile
        session = nil
        saveFeedback = nil
        assignmentAutofillHint = nil
        conflictingPriorAssignments = []
        result = scenario.makeResult()
        resultSegment = .bericht
        demoMode.start(scenario)
        withAnimation(reduceMotion ? Theme.Motion.reduced : Theme.Motion.rootCrossfade) {
            screen = .result
        }
    }

    private func endDemo() {
        guard demoMode.isActive else { return }
        demoMode.stop()
        result = nil
        session = nil
        saveFeedback = nil
        if let previous = profileBeforeDemo {
            profile = previous
            profileBeforeDemo = nil
        }
    }

    /// Schmale Statusleiste statt eigenem Fahrzeugmodus — Trennen sitzt im Kopfbereich.
    private var resultConnectionStrip: some View {
        HStack(spacing: Theme.Space.sm) {
            Circle()
                .fill(ui50Nav.valuesMarkedStale ? Theme.warn : Theme.accent)
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(ui50Nav.valuesMarkedStale
                 ? "Verbindung unterbrochen · \(profile.label)"
                 : "Verbunden · \(profile.label)")
                .font(Theme.caption)
                .foregroundStyle(Theme.textBody)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.Space.md)
        .padding(.vertical, Theme.Space.sm)
        .background((ui50Nav.valuesMarkedStale ? Theme.warn : Theme.accent).opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous))
        .padding(.horizontal, Theme.Space.page)
        .padding(.top, Theme.Space.xs)
        .accessibilityElement(children: .combine)
    }

    private var homeOrResultScroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let err = ble.lastError, ble.phase == .failed {
                    errorBanner(err)
                }
                switch screen {
                case .overview, .fahrzeuge, .find, .pedelec, .investigate, .result, .mehr:
                    EmptyView()
                case .home:
                    startLanding
                        .transition(homeSectionTransition)
                }
            }
            .scootPagePadding()
            .padding(.top, 8)
            .padding(.bottom, scrollBottomPadding)
            .animation(homeScanAnimation, value: ble.phase)
            .animation(homeScanAnimation, value: ble.visibleDevices.count)
        }
    }

    private var homeScanAnimation: Animation {
        reduceMotion ? Theme.Motion.reduced : .spring(response: 0.42, dampingFraction: 0.86)
    }

    private var homeSectionTransition: AnyTransition {
        reduceMotion
            ? .opacity
            : .asymmetric(
                insertion: .opacity.combined(with: .scale(scale: 0.98)),
                removal: .opacity.combined(with: .scale(scale: 0.98))
            )
    }

    private var homeRecentExitTransition: AnyTransition {
        reduceMotion
            ? .opacity
            : .asymmetric(
                insertion: .move(edge: .top).combined(with: .opacity),
                removal: .move(edge: .top).combined(with: .opacity).combined(with: .scale(scale: 0.94))
            )
    }

    private var homeSearchEnterTransition: AnyTransition {
        reduceMotion
            ? .opacity
            : .asymmetric(
                insertion: .move(edge: .bottom).combined(with: .opacity),
                removal: .move(edge: .bottom).combined(with: .opacity)
            )
    }

    private var firmwareForensicsHubSheet: some View {
        FirmwareForensicsHubView(
            vehicleContext: firmwareHubVehicleContext,
            initialMode: firmwareHubInitialMode,
            onClose: {
                showFirmwareForensicsHub = false
                firmwareHubInitialMode = .fileOnly
                firmwareHubVehicleContext = nil
            },
            onReportProduced: { report, originalData in
                attachFirmwareReportFromHub(report, originalData: originalData)
            }
        )
    }

    private var reuseReadoutPromptSheet: some View {
        ReuseReadoutPromptView(
            candidates: reuseReadoutCandidates,
            onUse: { _ in
                showReuseReadoutPrompt = false
                navigateFromMenu(to: .home)
            },
            onPickNew: {
                showReuseReadoutPrompt = false
                navigateFromMenu(to: .home)
            },
            onCancel: {
                showReuseReadoutPrompt = false
                screen = .investigate
            }
        )
    }

    @ViewBuilder
    private var investigationDetailCover: some View {
        if let id = investigationDetailId {
            InvestigationDetailView(
                recordId: id,
                onAppendFirmware: { rec in
                    guard AppFeatureFlags.firmwareLabVisible else { return }
                    showInvestigationDetail = false
                    activeFirmwareInvestigationId = rec.id
                    firmwareHubVehicleContext = nil
                    firmwareHubInitialMode = .fileOnly
                    showFirmwareForensicsHub = true
                },
                onAppendScooter: { _ in
                    showInvestigationDetail = false
                    navigateFromMenu(to: .home)
                },
                onResume: { _ in
                    showInvestigationDetail = false
                    screen = .investigate
                },
                onSwitchScooter: { _ in
                    showInvestigationDetail = false
                    navigateFromMenu(to: .home)
                },
                onClose: {
                    showInvestigationDetail = false
                    investigationDetailId = nil
                }
            )
        } else {
            Color.clear.onAppear { showInvestigationDetail = false }
        }
    }

    private func handleDeepLink(_ url: URL) {
        guard AppFeatureFlags.anyFindModuleEnabled else { return }
        guard let link = BLEDeepLink.parse(url) else { return }
        switch link {
        case .watch(let targetId):
            guard AppFeatureFlags.geraetewaechterEnabled, AppFeatureFlags.findenTabVisible else { return }
            if ble.isConnectedToScooter { ble.disconnect() }
            findDestination = .watch
            screen = .find
            if let target = BLEWatchStore.shared.targets.first(where: { $0.id == targetId }),
               let device = ble.devices.first(where: { $0.id == target.deviceId }) {
                bleDetailDevice = device
            }
            BLEWatchService.shared.updateBackgroundScanIfNeeded()
        case .radar:
            guard AppFeatureFlags.scooterRadarEnabled, AppFeatureFlags.findenTabVisible else { return }
            if ble.isConnectedToScooter { ble.disconnect() }
            findDestination = .radar
            screen = .find
            if ble.phase != .scanning { ble.startScan() }
        case .find:
            guard AppFeatureFlags.findenTabVisible else { return }
            if ble.isConnectedToScooter { ble.disconnect() }
            findDestination = .hub
            screen = .find
            if ble.phase != .scanning { ble.startScan() }
        }
    }

    private var isBusyPhase: Bool {
        switch ble.phase {
        case .connecting, .detecting, .handshake, .waitingButton, .dumping: return true
        default: return false
        }
    }

    /// Diagnose-Startseite: die Szene bleibt bei Suche, Auswahl, Verbindung und Auslese.
    private var startLanding: some View {
        let isScanning = ble.phase == .scanning
        let bars = ScooterTransferProgressMapper.bars(
            phase: ble.phase,
            dumpCurrent: ble.dumpProgressCurrent,
            dumpTotal: ble.dumpProgressTotal
        )
        let shouldShowRecentVehicles = !isScanning && !isBusyPhase && ble.phase != .done && homeSelectedDeviceID == nil
        let showsNearbySearch = isScanning || isBusyPhase || homeSelectedDeviceID != nil || !ble.visibleDevices.isEmpty
        return VStack(spacing: Theme.Space.section) {
            HStack(spacing: Theme.Space.sm) {
                Image(systemName: "antenna.radiowaves.left.and.right")
                    .font(.system(size: Theme.Icon.compact, weight: .medium))
                    .foregroundStyle(Theme.accent)
                Text(homeBluetoothStatusText)
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.top, Theme.Space.xs)

            VStack(spacing: Theme.Space.md) {
                ScooterDataTransferView(
                    ecuProgress: bars.ecu,
                    vehicleProgress: bars.vehicle,
                    batteryProgress: bars.battery,
                    overallProgress: homePlainStep?.fraction,
                    isTransferring: isVehicleDumpTransfer,
                    animationState: DiagnosticAnimationState.from(
                        phase: ble.phase,
                        isVehicleDump: isVehicleDumpTransfer
                    ),
                    // 5.2: keine technische Statuszeile unter der Szene — Klartext-Schritt darunter.
                    statusText: "",
                    height: 250
                )

                Text("Fahrzeugdiagnostik")
                    .font(Theme.sectionTitle)
                    .foregroundStyle(Theme.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Text(homeDiagnosticSubtitle)
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    // Prozent steht sichtbar groß im Handy der Szene; für VoiceOver hier.
                    .accessibilityValue(homePlainStep?.fraction.map { "\(Int(($0 * 100).rounded())) Prozent" } ?? "")

                if ble.phase == .waitingButton {
                    HStack(alignment: .top, spacing: Theme.Space.md) {
                        Image(systemName: "power")
                            .accessibilityHidden(true)
                        Text("Power-Knopf drücken")
                            .font(Theme.cardTitle)
                        Spacer(minLength: 0)
                    }
                    .foregroundStyle(Theme.ink)
                    .padding(Theme.Space.md)
                    .background(Theme.warn)
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                }

                // 5.2: Prozent steht groß im Handy; hier nur einmal das gerade gelesene Register.
                if let register = DiagnosticPlainProgress.registerLine(
                    phase: ble.phase,
                    statusMessage: ble.statusMessage
                ) {
                    Text(register)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .accessibilityLabel(register)
                }

                ScootPrimaryButton(
                    title: homePrimaryTitle,
                    systemImage: homePrimaryIcon,
                    enabled: primaryEnabled,
                    busy: busy && !isScanning
                ) {
                    primaryAction()
                }
            }
            .padding(Theme.Space.cardPadding)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
                    .stroke(Theme.border, lineWidth: Theme.Control.hairline)
            )

            if shouldShowRecentVehicles, !homeRecentVehicleEntries.isEmpty {
                homeRecentVehiclesSection
                    .transition(homeRecentExitTransition)
            }

            if showsNearbySearch {
                homeNearbySearchSection
                    .transition(homeSearchEnterTransition)
            }

            if shouldShowRecentVehicles, !showsNearbySearch, !ble.isConnectedToScooter {
                demoEntryButton
            }

            AppCopyrightFooter()
                .padding(.top, Theme.Space.lg)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity)
        .onChange(of: ble.visibleDevices.count) { _ in
            pruneHomeSelection()
        }
        .onChange(of: ble.phase) { _ in
            pruneHomeSelection()
        }
    }

    private var homeSelectedDevice: ScannedDevice? {
        guard let id = homeSelectedDeviceID else { return nil }
        return ble.visibleDevices.first { $0.id == id }
    }

    private var homePrimaryTitle: String {
        if ble.phase == .done { return "Manipulation prüfen" }
        if homeSelectedDevice != nil { return "Fahrzeug verbinden" }
        if ble.phase == .scanning { return "Suche stoppen" }
        return "Nach E-Scootern suchen"
    }

    private var homePrimaryIcon: String {
        if ble.phase == .done { return "checkmark.shield" }
        if homeSelectedDevice != nil { return "link" }
        if ble.phase == .scanning { return "stop.fill" }
        return "magnifyingglass"
    }

    private var homePlainStep: DiagnosticPlainProgress.Step? {
        DiagnosticPlainProgress.step(
            phase: ble.phase,
            dumpCurrent: ble.dumpProgressCurrent,
            dumpTotal: ble.dumpProgressTotal
        )
    }

    private var homeDiagnosticSubtitle: String {
        if isBusyPhase || ble.phase == .done {
            return homePlainStep?.title ?? connectTitle
        }
        if homeSelectedDevice != nil {
            return "Ausgewähltes Fahrzeug verbinden und auslesen."
        }
        if ble.phase == .scanning {
            return "Suche nach E-Scootern in der Nähe…"
        }
        return "Scooter per Bluetooth suchen und technisch auslesen."
    }

    private func pruneHomeSelection() {
        guard let id = homeSelectedDeviceID else { return }
        if !ble.visibleDevices.contains(where: { $0.id == id }) {
            homeSelectedDeviceID = nil
        }
    }

    /// Nearby-Scooter / aktiver Suchstatus unter der Diagnostik-Grafik.
    private var homeNearbySearchSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            devicesSearchHeader
            if ble.phase == .scanning {
                devicesSonarStage
            }
            if ble.visibleDevices.isEmpty {
                if ble.phase == .scanning {
                    homeSearchingPlaceholder
                } else {
                    searchEmptyCopy
                }
            } else {
                deviceSection
                    .transition(homeSearchEnterTransition)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var homeSearchingPlaceholder: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            HStack(spacing: Theme.Space.sm) {
                ProgressView()
                    .tint(Theme.accent)
                Text("Suche E-Scooter in der Nähe…")
                    .font(Theme.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
            }
            Text("Die Liste aktualisiert sich automatisch, sobald Geräte gefunden werden.")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .scootCard()
        .padding(.top, Theme.Space.xs)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Suche E-Scooter in der Nähe")
    }

    private var homeBluetoothStatusText: String {
        if !ble.statusMessage.isEmpty { return ble.statusMessage }
        switch ble.phase {
        case .idle: return "Bluetooth bereit"
        case .scanning: return "Suche aktiv"
        default: return "Bluetooth aktiv"
        }
    }

    /// Max. 3 zuletzt geprüfte Fahrzeuge, dedupliziert nach SN / BLE-ID (nicht Personenname).
    private var homeRecentVehicleEntries: [ProtocolHistoryStore.Entry] {
        var seen = Set<String>()
        var out: [ProtocolHistoryStore.Entry] = []
        for entry in history.entries where !entry.isArchived {
            guard ScooterVerification.qualifiesAsKnownScooter(entry) else { continue }
            let key: String
            if let sn = entry.serialDisplay?.uppercased().filter({ $0.isLetter || $0.isNumber }),
               sn.count >= 8 {
                key = "sn:\(sn)"
            } else if let pid = entry.blePeripheralId {
                key = "ble:\(pid.uuidString)"
            } else {
                continue
            }
            guard seen.insert(key).inserted else { continue }
            out.append(entry)
            if out.count >= 3 { break }
        }
        return out
    }

    private static let homeDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateStyle = .medium
        f.timeStyle = .short
        return f
    }()

    private var homeRecentVehiclesSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            HStack(alignment: .firstTextBaseline) {
                Text("Letzte Fahrzeuge")
                    .font(Theme.sectionTitle)
                    .foregroundStyle(Theme.textPrimary)
                Spacer(minLength: 0)
                Button("Alle anzeigen") {
                    navigateFromMenu(to: .fahrzeuge)
                }
                .font(Theme.buttonSecondary)
                .foregroundStyle(Theme.accent)
            }

            VStack(spacing: Theme.Space.listGap) {
                ForEach(homeRecentVehicleEntries) { entry in
                    Button {
                        openHistoryEntry(entry)
                    } label: {
                        HStack(alignment: .center, spacing: Theme.Space.md) {
                            VehicleHeroThumbnail(
                                vehicle: DocumentedVehicle.fromSingleEntry(entry),
                                entries: [entry],
                                preset: .akten
                            )
                            VStack(alignment: .leading, spacing: 3) {
                                Text(entry.profile.family.title)
                                    .font(Theme.cardTitle)
                                    .foregroundStyle(Theme.textPrimary)
                                    .lineLimit(1)
                                Text(Self.homeDateFormatter.string(from: entry.createdAt))
                                    .font(Theme.meta)
                                    .foregroundStyle(Theme.textSecondary)
                                if let verdict = entry.verdict {
                                    Text(verdict.label)
                                        .font(Theme.meta.weight(.semibold))
                                        .foregroundStyle(Theme.verdict(verdict))
                                }
                                if let meta = entry.knownLabel ?? entry.subjectSummary, !meta.isEmpty {
                                    Text(meta)
                                        .font(Theme.meta)
                                        .foregroundStyle(Theme.textMuted)
                                        .lineLimit(1)
                                }
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.system(size: Theme.Icon.chevron, weight: .semibold))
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
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(entry.profile.family.title), \(Self.homeDateFormatter.string(from: entry.createdAt))")
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var devicesSearchHeader: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            HStack(alignment: .firstTextBaseline) {
                PageTitle(text: "E-Scooter auslesen")
                Spacer(minLength: Theme.Space.sm)
                if ble.phase == .scanning {
                    if homeSelectedDevice != nil {
                        Button("Suche stoppen") {
                            withAnimation(homeScanAnimation) {
                                ble.stopScan()
                            }
                        }
                        .font(Theme.buttonSecondary)
                        .foregroundStyle(Theme.accent)
                    } else {
                        Text("Suche aktiv")
                            .font(Theme.buttonSecondary)
                            .foregroundStyle(Theme.accent)
                            .accessibilityLabel("Suche aktiv")
                    }
                }
            }

            Picker("Suchmodus", selection: $ble.showOnlyLikelyScooters) {
                Text("E-Scooter").tag(true)
                Text("Alle BLE-Geräte").tag(false)
            }
            .scootSegmented()

            if !ble.showOnlyLikelyScooters {
                Text("Zeigt alle in der Umgebung erkannten BLE-Signale. Nicht jedes Gerät ist ein Scooter.")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            BleDeviceListSortFilterBar(
                sort: $auslesenListSort,
                hideNameless: $auslesenHideNameless,
                showsHideNameless: !ble.showOnlyLikelyScooters
            )
        }
    }

    /// Kompakter Bluetooth-Indikator während der Gerätesuche (kein Sonar, keine Transfer-Animation).
    private var devicesSonarStage: some View {
        let scanning = ble.phase == .scanning
        let count = ble.visibleDevices.count
        return CompactBluetoothSearchIndicator(
            isScanning: scanning,
            deviceCount: count,
            statusHint: scanning
                ? (count == 0 ? "Suche nach Geräten…" : nil)
                : nil
        )
        .padding(.vertical, Theme.Space.xs)
    }

    private var searchEmptyCopy: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text(ble.showOnlyLikelyScooters
                 ? "Kein kompatibler Scooter gefunden"
                 : "Keine BLE-Geräte gefunden")
                .font(Theme.cardTitle)
                .foregroundStyle(Theme.textPrimary)
            Text(ble.showOnlyLikelyScooters
                 ? "Stelle sicher, dass dein Scooter eingeschaltet und in der Nähe ist. Unsichere Treffer erscheinen unter „Alle BLE-Geräte“."
                 : "Stelle sicher, dass Bluetooth aktiv ist und Geräte in der Nähe werben.")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            if ble.showOnlyLikelyScooters {
                ScootSecondaryButton(title: "Alle BLE-Geräte anzeigen", systemImage: "list.bullet") {
                    ble.showOnlyLikelyScooters = false
                }
                .padding(.top, 2)
            }
        }
        .scootCard()
        .padding(.top, Theme.Space.xs)
    }

    /// Transfer-Animation nur bei echter Fahrzeugauslese (`dumpProgressTotal` gesetzt).
    private var isVehicleDumpTransfer: Bool {
        ble.phase == .dumping && ble.dumpProgressTotal != nil
    }

    private var connectTitle: String {
        switch ble.phase {
        case .waitingButton: return "Power-Knopf drücken"
        case .dumping: return "Diagnosefelder lesen"
        case .detecting: return "Protokoll erkennen"
        case .handshake: return "Authentifizieren"
        default: return "Verbinden"
        }
    }

    private var deviceSection: some View {
        let listed = auslesenListedDevices
        return VStack(spacing: 10) {
            ForEach(Array(listed.enumerated()), id: \.element.id) { index, item in
                Button {
                    homeSelectedDeviceID = item.id
                } label: {
                    ScooterDeviceCard(
                        device: item,
                        knownAlias: history.knownAlias(for: item),
                        isNearest: auslesenListSort == .signal && index == 0 && listed.count > 1,
                        showsExtendedBleInfo: !ble.showOnlyLikelyScooters
                    )
                }
                .buttonStyle(.plain)
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                        .stroke(homeSelectedDeviceID == item.id ? Theme.accent : Color.clear, lineWidth: 1.5)
                )
                .accessibilityAddTraits(homeSelectedDeviceID == item.id ? .isSelected : [])
                .disabled(busy || isBusyPhase)
                .opacity(item.isStale ? 0.45 : 1)
                .transition(homeSearchEnterTransition)
            }
        }
        .padding(.top, 4)
    }

    /// Signal-Sortierung kommt aus BleClient (5‑s‑RSSI-Mittel) — hier nicht erneut nach Roh-RSSI sortieren.
    private var auslesenListedDevices: [ScannedDevice] {
        if ble.showOnlyLikelyScooters {
            let base = history.sortForScanList(ble.visibleDevices)
            if auslesenListSort == .name {
                return BleDeviceListOrdering.prepare(base, sort: .name, hideNameless: false)
            }
            return base
        }
        if auslesenListSort == .name {
            return BleDeviceListOrdering.prepare(
                ble.visibleDevices,
                sort: .name,
                hideNameless: auslesenHideNameless
            )
        }
        var list = ble.visibleDevices
        if auslesenHideNameless {
            list = list.filter(BleDeviceListOrdering.hasAdvertisedName)
        }
        return list
    }

    /// M3 Ergebnisübersicht (Ebene 1) — Befunde/Technik per Navigation (Ebene 2/3).
    private func resultCard(_ report: IntegrityResult) -> some View {
        let document = ResultReportDocumentFactory.make(session: session, result: report)
        let photosId = session?.id ?? report.sessionId
        return ResultOverviewView(
            result: report,
            document: document,
            photosEntryId: photosId,
            banners: {
                Group {
                    if powerCyclePhase == .awaitReboot {
                        powerCycleBanner
                    }
                    if unlockRescanPhase == .awaitUnlock {
                        unlockRescanBanner
                    }
                    if let hint = powerCycleHint {
                        Text(hint)
                            .font(Theme.caption)
                            .foregroundStyle(Theme.warn)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let hint = unlockRescanHint {
                        Text(hint)
                            .font(Theme.caption)
                            .foregroundStyle(Theme.warn)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let reset = report.facts.first(where: {
                        $0.id == "flag.session.reset"
                            && ($0.status == .abweichend || $0.status == .erheblichAbweichend)
                    }) {
                        Text(reset.bewertung)
                            .font(Theme.caption.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let attr = report.evidence.attribution {
                        VStack(alignment: .leading, spacing: Theme.Space.xs) {
                            Text("Vermutete Art der Veränderung")
                                .font(Theme.caption.weight(.semibold))
                                .foregroundStyle(Theme.accent)
                            Text(attr.headline)
                                .font(Theme.caption)
                                .foregroundStyle(Theme.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("Nur Einschätzung — kein Nachweis eines bestimmten Werkzeugs")
                                .font(Theme.meta)
                                .foregroundStyle(Theme.textMuted)
                        }
                    }
                }
            }
        )
    }

    /// Popup direkt nach der Auswertung — vor dem Protokoll.
    private var subjectPromptSheet: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Zuordnung für dieses Protokoll. Alle Angaben freiwillig und nicht bewertungsrelevant.")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                        .listRowBackground(Color.clear)
                }
                Section("Fahrzeug / Person") {
                    TextField("Kennzeichen", text: subjectStringBinding(\.licensePlate))
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                    TextField("Nachname", text: subjectStringBinding(\.lastName))
                        .textContentType(.familyName)
                        .textInputAutocapitalization(.words)
                    TextField("Vorname", text: subjectStringBinding(\.firstName))
                        .textContentType(.givenName)
                        .textInputAutocapitalization(.words)
                    Toggle("Geburtsdatum angeben", isOn: birthDateEnabledBinding)
                    if session?.subject.birthDate != nil {
                        DatePicker(
                            "Geburtsdatum",
                            selection: birthDateValueBinding,
                            in: ...Date(),
                            displayedComponents: .date
                        )
                    }
                }
                if let summary = session?.subject.summaryLine {
                    Section("Vorschau") {
                        Text(summary)
                            .font(.footnote.weight(.medium))
                    }
                }
                if let hint = assignmentAutofillHint {
                    Section {
                        Text(hint)
                            .font(.footnote)
                            .foregroundStyle(Theme.accent)
                    }
                }
            }
            .scootCompactNavigationBar("Zuordnung")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    ScootNavIconButton(
                        systemName: "chevron.left",
                        accessibilityLabel: "Zurück zur Prüfungsübersicht"
                    ) {
                        abortSubjectPromptToOverview()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Weiter zum Protokoll") { finishSubjectPrompt() }
                        .fontWeight(.semibold)
                }
            }
            .safeAreaInset(edge: .bottom) {
                HStack {
                    Button("Überspringen") { finishSubjectPrompt() }
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                    Spacer()
                    AppCopyrightFooter()
                }
                .padding(.horizontal, Theme.Space.page)
                .padding(.vertical, 10)
            }
            .interactiveDismissDisabled(true)
        }
        .presentationDetents([.medium, .large])
        .preferredColorScheme(.dark)
    }

    /// Nachträgliche Bearbeitung im Protokoll — nicht bewertungsrelevant.
    private var subjectAssignmentCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Zuordnung")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
            Text("Kennzeichen / Nutzer — optional, jederzeit änderbar. Fließt nicht in die Bewertung ein.")
                .font(.caption)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)

            if let hint = assignmentAutofillHint {
                Text(hint)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(Theme.accent)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(hint)
            }

            if conflictingPriorAssignments.count > 1 {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Mehrere frühere Zuordnungen — bitte bestätigen:")
                        .font(.caption)
                        .foregroundStyle(Theme.warn)
                    ForEach(Array(conflictingPriorAssignments.enumerated()), id: \.element.sessionId) { _, prior in
                        Button {
                            applyPriorAssignment(prior)
                        } label: {
                            Text(prior.subject.summaryLine ?? prior.protocolNumber)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.accent)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(Theme.Space.sm)
                .background(Theme.surfaceSecondary)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous))
            }

            TextField("Kennzeichen", text: subjectStringBinding(\.licensePlate))
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .scootField()

            TextField("Nachname", text: subjectStringBinding(\.lastName))
                .textContentType(.familyName)
                .textInputAutocapitalization(.words)
                .scootField()

            TextField("Vorname", text: subjectStringBinding(\.firstName))
                .textContentType(.givenName)
                .textInputAutocapitalization(.words)
                .scootField()

            // Geburtsdatum: eigener State — kein summaryLine darunter (wirkte wie falscher Feldinhalt).
            HStack(alignment: .center, spacing: Theme.Space.sm) {
                Toggle("Geburtsdatum", isOn: birthDateEnabledBinding)
                    .font(.footnote)
                    .foregroundStyle(.white)
                if session?.subject.birthDate != nil {
                    DatePicker(
                        "Geburtsdatum",
                        selection: birthDateValueBinding,
                        in: ...Date(),
                        displayedComponents: .date
                    )
                    .labelsHidden()
                    .colorScheme(.dark)
                    .accessibilityLabel("Geburtsdatum")
                }
            }
        }
        .padding(.top, 4)
    }

    /// Auswertung fertig → zuerst Zuordnungs-Popup, dann Protokoll.
    private func presentResultWithSubjectPrompt(
        triggerUnlockRescan: Bool = false,
        forcePrompt: Bool = true,
        promptIfSubjectEmpty: Bool = true
    ) {
        pendingUnlockRescanAfterSubject = triggerUnlockRescan
        let needsPrompt = forcePrompt || (promptIfSubjectEmpty && (session?.subject.isEmpty ?? true))
        if needsPrompt {
            showSubjectPrompt = true
        } else {
            screen = .result
            if triggerUnlockRescan, let analyzed = result {
                maybeStartUnlockRescanAfterTuning(analyzed)
            }
        }
    }

    private func finishSubjectPrompt() {
        persistCurrentSession()
        showSubjectPrompt = false
        screen = .result
        let shouldRescan = pendingUnlockRescanAfterSubject
        pendingUnlockRescanAfterSubject = false
        if shouldRescan, let analyzed = result {
            maybeStartUnlockRescanAfterTuning(analyzed)
        }
    }

    /// Zurück zur Prüfungsübersicht — vor dem Prüfbericht, Auslese bleibt gespeichert.
    private func abortSubjectPromptToOverview() {
        pendingUnlockRescanAfterSubject = false
        persistCurrentSession()
        showSubjectPrompt = false
        goToOverview()
    }

    private func subjectStringBinding(_ keyPath: WritableKeyPath<ProtocolSubject, String?>) -> Binding<String> {
        Binding(
            get: { session?.subject[keyPath: keyPath] ?? "" },
            set: { newValue in
                updateSubject { subject in
                    let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                    subject[keyPath: keyPath] = trimmed.isEmpty ? nil : trimmed
                }
            }
        )
    }

    private var birthDateEnabledBinding: Binding<Bool> {
        Binding(
            get: { session?.subject.birthDate != nil },
            set: { enabled in
                updateSubject { subject in
                    if enabled {
                        if subject.birthDate == nil {
                            let fallback = Calendar.current.date(byAdding: .year, value: -25, to: Date()) ?? Date()
                            subject.birthDate = Calendar.current.startOfDay(for: fallback)
                        }
                    } else {
                        subject.birthDate = nil
                    }
                }
            }
        )
    }

    private var birthDateValueBinding: Binding<Date> {
        Binding(
            get: {
                session?.subject.birthDate
                    ?? Calendar.current.date(byAdding: .year, value: -25, to: Date())
                    ?? Date()
            },
            set: { date in
                // Kalendertag ohne Uhrzeit-Drift (Timezone).
                updateSubject { $0.birthDate = Calendar.current.startOfDay(for: date) }
            }
        )
    }

    private func updateSubject(_ mutate: (inout ProtocolSubject) -> Void) {
        guard var current = session else { return }
        mutate(&current.subject)
        current.subject = current.subject.sanitized()
        session = current
        // Manuelle Änderung → Autofill-Hinweis bleibt (Herkunft), Konfliktliste schließen wenn gewählt.
        _ = persistSession(current, announce: false)
    }

    private func applyPriorAssignment(_ prior: ProtocolHistoryStore.PriorAssignment) {
        guard var current = session else { return }
        current.subject = prior.subject.sanitized()
        session = current
        let df = DateFormatter()
        df.locale = Locale(identifier: "de_DE")
        df.dateStyle = .medium
        df.timeStyle = .none
        assignmentAutofillHint = "Zuordnung aus vorheriger Untersuchung übernommen (\(prior.protocolNumber), \(df.string(from: prior.createdAt)))"
        conflictingPriorAssignments = []
        _ = persistSession(current, announce: false)
    }

    /// Speichert Protokoll; BLE-Wiedererkennung nur nach verifizierter Scooter-Auslese.
    /// `announce`: true nur für explizites „Speichern“ — Feedback nur nach bestätigter Persistenz.
    @discardableResult
    private func persistSession(_ current: CheckSession, announce: Bool = false) -> Bool {
        let reading = current.result?.reading ?? current.reading
        guard ScooterVerification.isVerifiedScooterReading(reading) else {
            if announce {
                presentSaveFeedback(.failure("Kein unterstützter Scooter — Speicherung nicht möglich."))
            }
            return false
        }
        // lastConnectedDevice kann nach einem späteren Fehlversuch (TV o.ä.) auf ein
        // Fremdgerät zeigen — UUID nur verknüpfen, wenn die Session noch authentifiziert
        // ist oder die Geräteidentität zur ausgelesenen SN passt.
        let candidate = ble.lastConnectedDevice ?? unlockRescanDevice ?? powerCycleDevice
        let device: ScannedDevice? = {
            guard let candidate else { return nil }
            if ble.lastConnectedDevice?.id == candidate.id, ble.isAuthenticatedForDump {
                return candidate
            }
            if ProtocolHistoryStore.deviceMatchesSerial(candidate, serial: reading.serialDisplay) {
                return candidate
            }
            if let unlock = unlockRescanDevice, unlock.id == candidate.id { return candidate }
            if let power = powerCycleDevice, power.id == candidate.id { return candidate }
            return nil
        }()
        do {
            _ = try history.save(current, scannedDevice: device)
            if announce {
                presentSaveFeedback(.success("Untersuchung gespeichert"))
            }
            return true
        } catch {
            if announce {
                presentSaveFeedback(.failure(error.localizedDescription))
            }
            return false
        }
    }

    private func presentSaveFeedback(_ feedback: SaveFeedback) {
        saveFeedback = feedback
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_400_000_000)
            if saveFeedback == feedback {
                saveFeedback = nil
            }
        }
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .top, spacing: Theme.Space.md) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Theme.danger)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Fehler").font(Theme.cardTitle)
                Text(message).font(Theme.caption)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .foregroundStyle(Theme.danger)
        .scootCard()
    }

    private var bottomBar: some View {
        Group {
            // find/pedelec/investigate: kein Bottom-Chrome — sonst leerer Material-Streifen (grauer Fleck)
            if showsStartLanding || screen == .find || screen == .pedelec || screen == .investigate
                || screen == .fahrzeuge {
                EmptyView()
            } else if screen == .result, result != nil {
                resultActionPanel
            } else if screen == .overview {
                // Selection bar lives inside ProtocolHistoryOverviewView (safeAreaInset).
                EmptyView()
            } else if screen == .home {
                // Start/Stop und „Fahrzeug verbinden“ sitzen in der Diagnostik-Karte.
                EmptyView()
            }
        }
    }

    /// Zusätzlicher Scroll-Abstand: Ergebnisseite braucht Luft über der festen Action Bar.
    private var scrollBottomPadding: CGFloat {
        if screen == .home { return Theme.Chrome.copyrightToTabBarSpacing }
        if screen == .result { return 20 }
        return 28
    }

    /// Kompakte Ergebnis-Aktionsleiste (UX Redesign 3.0 / M2).
    /// Idle: eine Primäraktion + Overflow-Menü (~72 pt Inhalt + Safe Area).
    /// „Zur Übersicht“ entfällt — Header-X / goToOverview bleibt.
    private var resultActionPanel: some View {
        VStack(spacing: Theme.Space.sm) {
            if unlockRescanPhase == .awaitUnlock || unlockRescanPhase == .scanningB {
                ScootActionPrimaryButton(
                    title: "Erneut auslesen",
                    systemImage: "arrow.triangle.2.circlepath",
                    enabled: !busy,
                    busy: busy || unlockRescanPhase == .scanningB
                ) {
                    Task { await continueUnlockRescanScanB() }
                }
                Button("Vergleichstest abbrechen") {
                    cancelComparisonTest()
                }
                .font(Theme.caption.weight(.medium))
                .foregroundStyle(Theme.textMuted)
                .frame(maxWidth: .infinity)
            } else if powerCyclePhase == .awaitReboot || powerCyclePhase == .scanningB {
                ScootActionPrimaryButton(
                    title: "Weiter nach Neustart",
                    systemImage: "bolt.horizontal.circle",
                    enabled: !busy,
                    busy: busy || powerCyclePhase == .scanningB
                ) {
                    Task { await continuePowerCycleScanB() }
                }
                Button(powerCycleStandalone ? "Neustart-Prüfung abbrechen" : "Persistenzprüfung überspringen") {
                    cancelPersistenzPhaseOnly()
                }
                .font(Theme.caption.weight(.medium))
                .foregroundStyle(Theme.textMuted)
                .frame(maxWidth: .infinity)
            } else if demoMode.isActive {
                ScootActionPrimaryButton(
                    title: "Demo beenden",
                    systemImage: "xmark.circle"
                ) {
                    // Verlassen des Berichts beendet die Demo (onChange(screen)).
                    navigateFromMenu(to: .home)
                }
            } else {
                if let saveFeedback {
                    saveFeedbackBanner(saveFeedback)
                }

                HStack(spacing: Theme.Space.sm) {
                    // 5.2: Ein Tipp → PDF erzeugen, in den Akten ablegen, „Sichern in Dateien“ öffnen.
                    ScootActionPrimaryButton(
                        title: "PDF speichern",
                        systemImage: "square.and.arrow.down",
                        enabled: primaryEnabled && !saveBusy,
                        busy: saveBusy || (busy && !isComparisonFlowActive)
                    ) {
                        savePDFToFiles()
                    }

                    Menu {
                        Button {
                            persistCurrentSession(announce: true)
                        } label: {
                            Label("Nur in der App speichern", systemImage: "tray.and.arrow.down")
                        }
                        Button {
                            copyForensicReportV4Text()
                        } label: {
                            Label("Prüftext kopieren", systemImage: "doc.on.doc")
                        }
                        Button {
                            // Teilen ≠ Speichern — Persistenz vorher, aber ohne Erfolgs-Toast-Spam.
                            _ = persistCurrentSession(announce: false)
                            shareAllFiles = false
                            showShare = true
                        } label: {
                            Label("Bericht teilen", systemImage: "square.and.arrow.up")
                        }
                        Button {
                            _ = persistCurrentSession(announce: false)
                            shareAllFiles = true
                            showShare = true
                        } label: {
                            Label("Alle Dateien teilen (inkl. Rohdaten, JSON)", systemImage: "doc.on.doc.fill")
                        }
                        Button {
                            startStandalonePowerCycle()
                        } label: {
                            Label("Neustart-Prüfung", systemImage: "bolt.horizontal.circle")
                        }
                        .disabled(busy)
                        Button {
                            startComparisonTest()
                        } label: {
                            Label("Vergleichstest starten", systemImage: "testtube.2")
                        }
                        .disabled(busy)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: Theme.Icon.nav, weight: .medium))
                            .foregroundStyle(Theme.accent)
                            .frame(width: Theme.Control.toolbarIconHit, height: Theme.Control.toolbarIconHit)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Weitere Aktionen")
                    .disabled(busy && isComparisonFlowActive)
                }
            }
        }
        .padding(.horizontal, Theme.Space.page)
        .padding(.top, Theme.Space.md)
        .padding(.bottom, Theme.Space.sm)
        .frame(maxWidth: .infinity)
        .background {
            Theme.bg
                .ignoresSafeArea(edges: .bottom)
        }
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.border.opacity(0.65))
                .frame(height: Theme.Control.hairline)
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .contain)
        .accessibilityHint("Übersicht über Schließen im Kopfbereich")
    }

    private var primaryEnabled: Bool {
        switch screen {
        case .overview, .fahrzeuge, .find, .pedelec, .investigate, .mehr: return true
        case .result: return result != nil
        case .home:
            if isBusyPhase || busy { return ble.phase == .scanning }
            return true
        }
    }

    /// Übernimmt globale Auslesen-Defaults (nach App-Start / Einstellungen schließen).
    private func applyAuslesenDefaultsFromSettings() {
        ble.showOnlyLikelyScooters = appSettings.auslesenShowOnlyScooters
        auslesenListSort = appSettings.auslesenListSort
        auslesenHideNameless = appSettings.auslesenHideNameless
    }

    private func primaryAction() {
        switch screen {
        case .overview:
            startNewCheck()
        case .result:
            persistCurrentSession()
        case .fahrzeuge, .find, .pedelec, .investigate, .mehr:
            break
        case .home:
            if ble.phase == .done {
                if ScooterVerification.isVerifiedScooterReading(ble.reading) {
                    finalizeAnalysis()
                } else {
                    ble.markUnsupportedScooter(
                        "Dieses BLE-Gerät konnte nicht als unterstützter Scooter bestätigt werden."
                    )
                }
                return
            }
            if let device = homeSelectedDevice {
                if ble.phase == .scanning {
                    ble.stopScan()
                }
                selectScannedDevice(device)
                return
            }
            if ble.phase == .scanning {
                withAnimation(homeScanAnimation) {
                    ble.stopScan()
                }
                return
            }
            result = nil
            session = nil
            homeSelectedDeviceID = nil
            withAnimation(homeScanAnimation) {
                ble.startScan()
            }
        }
    }

    @ViewBuilder
    private func saveFeedbackBanner(_ feedback: SaveFeedback) -> some View {
        switch feedback {
        case let .success(msg):
            Text(msg)
                .font(Theme.caption.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(msg)
        case let .failure(msg):
            Text(msg)
                .font(Theme.caption.weight(.semibold))
                .foregroundStyle(Theme.danger)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityLabel(msg)
        }
    }

    @discardableResult
    private func persistCurrentSession(announce: Bool = false) -> Bool {
        // Demo-Berichte landen nie in Akten/Fahrzeuge; Verlassen bleibt möglich.
        if demoMode.isActive { return true }
        guard let result else {
            if announce {
                presentSaveFeedback(.failure("Keine Untersuchung zum Speichern."))
            }
            return false
        }
        if announce { saveBusy = true }
        defer { if announce { saveBusy = false } }
        if var current = session {
            current.result = result
            current.subject = current.subject.sanitized()
            session = current
            return persistSession(current, announce: announce)
        } else {
            let newSession = CheckSession(
                id: result.sessionId,
                profile: profile,
                reading: result.reading,
                result: result
            )
            session = newSession
            return persistSession(newSession, announce: announce)
        }
    }

    /// 5.2: Prüfbericht-PDF mit einem Tipp aufs Handy (Dateien) — legt die Untersuchung
    /// zugleich in den Akten ab. Teilen (PDF+JSON, AirDrop …) bleibt im Menü.
    private func savePDFToFiles() {
        guard let result else {
            presentSaveFeedback(.failure("Keine Untersuchung zum Speichern."))
            return
        }
        saveBusy = true
        _ = persistCurrentSession(announce: false)
        let current = session ?? CheckSession(
            id: result.sessionId,
            profile: profile,
            reading: result.reading,
            result: result
        )
        let pack: ProtocolPack.PackURLs
        do {
            pack = try ProtocolPack.makePack(session: current, result: result)
        } catch {
            saveBusy = false
            presentSaveFeedback(.failure("PDF konnte nicht erstellt werden."))
            return
        }
        saveBusy = false
        FirmwareDocumentPickerPresenter.presentExport(
            url: pack.pdfURL,
            onSaved: { _ in presentSaveFeedback(.success("PDF gespeichert")) }
        )
    }

    /// Prüfbericht 4.0 — verständlicher Fließtext ohne Markdown in die Zwischenablage.
    private func copyForensicReportV4Text() {
        guard let result else { return }
        let report = ForensicReportV4.build(session: session, result: result)
        UIPasteboard.general.string = ForensicReportV4.plainText(report)
    }

    private func goToOverview() {
        endDemo()
        cancelComparisonTest()
        discoveredUnlockCombo = nil
        result = nil
        session = nil
        assignmentAutofillHint = nil
        conflictingPriorAssignments = []
        saveFeedback = nil
        historySelecting = false
        selectedHistoryIds = []
        historyShelf = .active
        screen = .overview
        history.reload()
    }

    private func startNewCheck() {
        result = nil
        session = nil
        assignmentAutofillHint = nil
        conflictingPriorAssignments = []
        saveFeedback = nil
        cancelComparisonTest()
        discoveredUnlockCombo = nil
        ble.disconnect()
        screen = .home
        ble.startScan()
    }

    /// Scooter-/bekannte Geräte → Profil; ohne natives Protokoll → universelle Diagnose; sonst BLE-Detail.
    private func selectScannedDevice(_ device: ScannedDevice) {
        let known = history.knownAlias(for: device) != nil
        if known || device.suggestedProfile != nil {
            prepareProfileConfirm(for: device)
            return
        }
        if device.looksLikeScooter {
            let assessment = UniversalScooterDetectionService.shared.assessPassively(device: device)
            if assessment.compatibility.supportLevel == .fullNative {
                prepareProfileConfirm(for: device)
            } else {
                universalDiagnosisDevice = device
            }
            return
        }
        bleDetailDevice = device
    }

    private func prepareProfileConfirm(for device: ScannedDevice) {
        let name = device.cryptoName.isEmpty ? device.name : device.cryptoName
        // MODEL-01: Nur erkanntes Modell übernehmen — kein stiller Carry-over vom letzten Scan.
        if let suggested = device.suggestedProfile
            ?? ScooterProfile.suggested(fromBluetoothName: name) {
            profile = suggested
        }
        // Ohne Hint: Picker bleibt editierbar; Sheet-Text fordert manuelle Prüfung (kein Auto-Flip).
        pendingDevice = device
        identifyNote = nil
        identifyBusy = false
        showProfileConfirm = true
    }

    /// Bestätigung: erkanntes Modell + Profil, dann Auslese starten.
    private var profileConfirmSheet: some View {
        NavigationStack {
            Form {
                if let device = pendingDevice {
                    Section("Gerät") {
                        Text(deviceDisplayTitle(device))
                            .font(.headline)
                        if let model = device.modelLabel ?? device.modelBadge {
                            LabeledContent("Erkannt") {
                                Text(model)
                            }
                        } else {
                            Text("Modell nicht eindeutig aus dem Bluetooth-Namen erkannt — bitte Profil prüfen.")
                                .font(.footnote)
                                .foregroundStyle(Theme.textSecondary)
                        }
                        if let badge = device.modelBadge {
                            LabeledContent("Kurz") { Text(badge) }
                        }
                    }
                }

                Section {
                    Picker("Profil", selection: $profile) {
                        ForEach(ScooterProfile.allCases) { p in
                            Text(verbatim: "\(p.family.title) · \(p.shortLabel) · \(Int(p.ratedMaxKmh)) km/h")
                                .tag(p)
                        }
                    }
                    .pickerStyle(.navigationLink)

                    LabeledContent("Aktuell") {
                        Text(verbatim: "\(profile.label)")
                    }

                    Text(profile.family.supportNote)
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } header: {
                    Text("Vergleichsprofil")
                } footer: {
                    Text("Vorschlag aus Bluetooth-Name/SN. Nur ändern, wenn die Erkennung nicht stimmt — davon hängen Soll-Tempo und Auswertung ab.")
                }

                Section {
                    Button {
                        Task { await identifyPendingDevice() }
                    } label: {
                        HStack {
                            if identifyBusy {
                                ProgressView()
                            }
                            Text("Identifizieren")
                                .fontWeight(.semibold)
                            Spacer(minLength: 0)
                            Text("Piepton")
                                .font(.caption)
                                .foregroundStyle(Theme.textSecondary)
                        }
                    }
                    .disabled(pendingDevice == nil || busy || identifyBusy || isBusyPhase)

                    if let identifyNote, !identifyNote.isEmpty {
                        Text(identifyNote)
                            .font(.footnote)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Button {
                        guard let device = pendingDevice else { return }
                        showProfileConfirm = false
                        Task { await connectAndCheck(device) }
                    } label: {
                        Text("Auslesen starten")
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(pendingDevice == nil || busy || identifyBusy || isBusyPhase)
                } footer: {
                    Text("Identifizieren verbindet kurz und löst Piep/Blinken aus (falls das Modell das unterstützt). Die Verbindung bleibt für „Auslesen starten“.")
                }
            }
            .scootCompactNavigationBar("Profil bestätigen")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Abbrechen") {
                        if identifyBusy || ble.isConnectedToScooter {
                            ble.disconnect()
                        }
                        showProfileConfirm = false
                        pendingDevice = nil
                        identifyNote = nil
                        identifyBusy = false
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .preferredColorScheme(.dark)
        .interactiveDismissDisabled(identifyBusy || busy)
    }

    private func identifyPendingDevice() async {
        guard let device = pendingDevice else { return }
        identifyBusy = true
        identifyNote = nil
        defer { identifyBusy = false }
        await ble.connectAndIdentify(to: device, profile: profile)
        if ble.phase == .failed {
            identifyNote = ble.lastError ?? ble.statusMessage
        } else {
            identifyNote = ble.statusMessage
        }
    }

    private func deviceDisplayTitle(_ device: ScannedDevice) -> String {
        if let compact = BleModelHint.compactScooterId(
            from: device.cryptoName.isEmpty ? device.name : device.cryptoName
        ) {
            return compact
        }
        return device.name
    }

    private func connectAndCheck(_ device: ScannedDevice) async {
        // Profil kommt aus der Bestätigungs-Maske (oder bleibt der letzte Vorschlag).
        // Nach Identifizieren kann die Enc2-Session schon stehen — kein zweites Pairing.
        busy = true
        result = nil
        defer {
            busy = false
            pendingDevice = nil
            identifyNote = nil
        }
        do {
            let reuse = ble.lastConnectedDevice?.id == device.id && ble.isAuthenticatedForDump
            if !reuse {
                try await ble.connect(to: device)
            }
            await ble.handshakeAndDump(profile: profile)
            if ble.phase == .done {
                let assessment = UniversalScooterDetectionService.shared.assessPassively(device: device)
                let snap = ReadOnlyDiagnosticEngine.shared.snapshotFromIntegrityReading(
                    ble.reading,
                    profile: assessment.compatibility.profile
                )
                ble.annotateDiagnosticSnapshot(snap)
                ReadOnlyDiagnosticEngine.shared.apply(snap)
                // Nur nach technisch verifizierter Scooter-Auslese speichern/merken.
                if ScooterVerification.isVerifiedScooterReading(ble.reading) {
                    powerCycleDevice = device
                    finalizeAnalysis()
                } else {
                    // Verbunden, aber keine Scooter-Identität — nicht als bekannt speichern.
                    ble.markUnsupportedScooter(
                        "Dieses BLE-Gerät konnte nicht als unterstützter Scooter bestätigt werden."
                    )
                }
            }
        } catch {
            // lastError already set by BleClient
        }
    }

    private var powerCycleBanner: some View {
        if powerCycleStandalone {
            return AnyView(standalonePowerCycleBanner)
        }
        return AnyView(chainedPowerCycleBanner)
    }

    private var standalonePowerCycleBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Neustart-Prüfung")
                .font(.caption.weight(.bold))
                .foregroundStyle(Theme.accent)
            Text("Roller aus- und wieder einschalten")
                .font(.subheadline.weight(.semibold))
            Text("1. Die erste Auslesung ist gespeichert.\n2. Roller regulär ausschalten, etwa 10 Sekunden warten und wieder einschalten.\n3. Unten „Weiter nach Neustart“ tippen.")
                .font(.footnote)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            Text("ScooterCheck liest dann erneut aus und markiert Einstellungen, die sich durch den Neustart geändert haben. Das spricht für Tuning, das nur im Arbeitsspeicher aktiv war.")
                .font(.caption)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.white)
        .scootCard()
    }

    private var chainedPowerCycleBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Vergleichstest · Schritt 3 von 3")
                .font(.caption.weight(.bold))
                .foregroundStyle(Theme.accent)
            Text("Neustart / Persistenzprüfung")
                .font(.subheadline.weight(.semibold))
            Text("Ausgangszustand und aktivierte Messung sind erfasst. Scooter regulär ausschalten, wieder einschalten, dann unten „weiter“. So prüft ScooterCheck, ob Änderungen nur temporär oder dauerhaft sind.")
                .font(.footnote)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.white)
        .scootCard()
    }

    private var unlockRescanBanner: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Vergleichstest · Schritt 2 von 3")
                .font(.caption.weight(.bold))
                .foregroundStyle(Theme.accent)
            Text(discoveredUnlockCombo == nil
                  ? "Aktivierung — Geheimkombination eingeben"
                  : "Gespeicherte Geheimkombination eingeben")
                .font(.subheadline.weight(.semibold))
            Text("Schritt 1 (Ausgangszustand) ist der aktuelle Prüfbericht. Jetzt den Scooter mit Geheimkombination aktivieren und erneut auslesen.")
                .font(.footnote)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
            Text(discoveredUnlockCombo?.displayCode ?? softUnlock.unlockCodeSummary)
                .font(.title3.weight(.bold))
                .foregroundStyle(Theme.accent)
            if let note = discoveredUnlockCombo?.note, !note.isEmpty {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            } else if discoveredUnlockCombo == nil {
                Text("Keine gespeicherte Kombination für diese Seriennummer. Kombination selbst am Scooter herausfinden, dann erneut auslesen. Bei Erfolg wird sie für diese SN gespeichert. Mehr dazu in der FAQ unter Soft Unlock.")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(discoveredUnlockCombo?.entrySteps
                 ?? "Kombination am Scooter eingeben. Danach unten „erneut auslesen“ tippen. Anschließend folgt die Persistenzprüfung nach Neustart.")
                .font(.footnote)
                .foregroundStyle(Theme.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.white)
        .scootCard()
    }

    /// Einstieg in den geführten Vergleichstest (Aktivierung → Persistenz).
    private func startComparisonTest() {
        comparisonChainsPersistenz = true
        startUnlockRescan()
    }

    private func cancelComparisonTest() {
        comparisonChainsPersistenz = false
        unlockRescanPhase = .idle
        unlockRescanScanA = nil
        unlockRescanDevice = nil
        unlockRescanHint = nil
        powerCyclePhase = .idle
        powerCycleScanA = nil
        powerCycleDevice = nil
        powerCycleHint = nil
        powerCycleStandalone = false
    }

    /// Persistenz-Phase überspringen, Aktivierungs-Ergebnis behalten.
    private func cancelPersistenzPhaseOnly() {
        comparisonChainsPersistenz = false
        powerCyclePhase = .idle
        powerCycleScanA = nil
        powerCycleDevice = nil
        powerCycleHint = nil
        powerCycleStandalone = false
    }

    /// Neustart-Prüfung direkt aus dem Bericht: Scan A = aktueller Bericht.
    private func startStandalonePowerCycle() {
        comparisonChainsPersistenz = false
        powerCycleStandalone = true
        startPowerCycleTest()
    }

    private func startPowerCycleTest() {
        guard let report = result else { return }
        powerCycleScanA = report.reading
        powerCyclePhase = .awaitReboot
        // Gerät für Reconnect merken: zuletzt verbundenes Gerät zuerst.
        if let connected = ble.lastConnectedDevice {
            powerCycleDevice = connected
        } else if let last = ble.visibleDevices.first {
            powerCycleDevice = last
        } else if let unlockDevice = unlockRescanDevice {
            powerCycleDevice = unlockDevice
        }
        ble.disconnect()
        ble.startScan()
    }

    private func continuePowerCycleScanB() async {
        guard let scanA = powerCycleScanA else { return }
        busy = true
        powerCyclePhase = .scanningB
        defer { busy = false }
        do {
            let device: ScannedDevice
            if let chosen = powerCycleDevice ?? ble.visibleDevices.first {
                device = chosen
            } else {
                powerCycleHint = "Kein Scooter für Scan B gefunden — näher heran und erneut versuchen."
                powerCyclePhase = .awaitReboot
                return
            }
            powerCycleHint = nil
            try await ble.connect(to: device)
            await ble.handshakeAndDump(profile: profile)
            guard ble.phase == .done else {
                powerCyclePhase = .awaitReboot
                return
            }
            var readingB = ble.reading
            if readingB.serialExpected == nil {
                readingB.serialExpected = readingB.serialDisplay ?? scanA.serialDisplay
            }
            let pc = PowerCycleAnalyzer.compare(scanA: scanA, scanB: readingB, profile: profile)
            let serial = readingB.serialDisplay ?? readingB.serialVcu ?? scanA.serialDisplay
            let snapshot = history.priorSnapshot(forSerial: serial)
            let priorUnlock = history.priorUnlockEvidence(forSerial: serial)
            let analyzed = IntegrityAnalyzer.analyze(
                reading: readingB,
                profile: profile,
                priorUnlock: priorUnlock,
                priorReading: snapshot?.reading,
                priorProtocolNumber: snapshot?.protocolNumber,
                powerCycle: pc
            )
            result = analyzed
            let newSession = CheckSession(id: analyzed.sessionId, profile: profile, reading: readingB, result: analyzed)
            session = newSession
            persistSession(newSession)
            powerCyclePhase = .idle
            powerCycleScanA = nil
            powerCycleDevice = nil
            powerCycleStandalone = false
            comparisonChainsPersistenz = false
            presentResultWithSubjectPrompt(forcePrompt: false)
        } catch {
            powerCyclePhase = .awaitReboot
        }
    }


    private func startUnlockRescan() {
        guard let report = result else { return }
        let serial = report.reading.serialDisplay
            ?? report.reading.serialVcu
            ?? report.reading.serialBle
        // Gespeicherte Kombination für diese SN auslesen — kein Katalog.
        if let stored = SoftUnlockComboStore.load(forSerial: serial) {
            discoveredUnlockCombo = stored
            softUnlock.apply(stored)
        } else {
            discoveredUnlockCombo = nil
        }
        unlockRescanScanA = report.reading
        unlockRescanPhase = .awaitUnlock
        unlockRescanHint = nil
        if let last = ble.visibleDevices.first {
            unlockRescanDevice = last
        } else if let pc = powerCycleDevice {
            unlockRescanDevice = pc
        }
        ble.disconnect()
        ble.startScan()
    }

    private func continueUnlockRescanScanB() async {
        guard let scanA = unlockRescanScanA else { return }
        busy = true
        unlockRescanPhase = .scanningB
        defer { busy = false }
        do {
            let device: ScannedDevice
            if let chosen = unlockRescanDevice ?? ble.visibleDevices.first {
                device = chosen
            } else {
                unlockRescanHint = "Kein Scooter für die Entsperr-Auslese gefunden — näher heran und erneut versuchen."
                unlockRescanPhase = .awaitUnlock
                return
            }
            unlockRescanHint = nil
            try await ble.connect(to: device)
            await ble.handshakeAndDump(profile: profile)
            guard ble.phase == .done else {
                unlockRescanPhase = .awaitUnlock
                return
            }
            var readingB = ble.reading
            if readingB.serialExpected == nil {
                readingB.serialExpected = readingB.serialDisplay ?? scanA.serialDisplay
            }
            let unlockReport = UnlockRescanReport.make(
                unlockCode: SoftUnlockSettings.unlockCodeSnapshot(),
                thresholdKmh: SoftUnlockSettings.thresholdKmhSnapshot(),
                before: scanA,
                after: readingB
            )
            let serial = readingB.serialDisplay ?? readingB.serialVcu ?? scanA.serialDisplay
            let snapshot = history.priorSnapshot(forSerial: serial)
            let priorUnlock = history.priorUnlockEvidence(forSerial: serial)
            let analyzed = IntegrityAnalyzer.analyze(
                reading: readingB,
                profile: profile,
                priorUnlock: priorUnlock,
                priorReading: snapshot?.reading,
                priorProtocolNumber: snapshot?.protocolNumber,
                unlockRescan: unlockReport
            )
            result = analyzed
            let newSession = CheckSession(id: analyzed.sessionId, profile: profile, reading: readingB, result: analyzed)
            session = newSession
            persistSession(newSession)
            // Erfolgreiche Freischaltung → Kombination für diese SN speichern.
            let threshold = SoftUnlockSettings.thresholdKmhSnapshot()
            let afterTempo = max(
                readingB.speedLimitKmh ?? 0,
                readingB.speedMaxKmh ?? 0,
                readingB.peakSpeedKmh ?? 0
            )
            if afterTempo >= threshold || readingB.hiddenTuningDetected == true {
                let combo = SoftUnlockCombo.fromSettings(
                    softUnlock,
                    note: "Bestätigt nach Zweitauslese (Limit/Peak ≥ \(Int(threshold)) km/h)."
                )
                SoftUnlockComboStore.save(combo, forSerial: serial)
                discoveredUnlockCombo = combo
                softUnlockStoreRevision += 1
            }
            let shouldChainPersistenz = comparisonChainsPersistenz
            let deviceForPersistenz = device
            unlockRescanPhase = .idle
            unlockRescanScanA = nil
            unlockRescanDevice = nil
            if shouldChainPersistenz {
                // Schritt 3: Persistenz nach Neustart — bestehende Power-Cycle-Logik.
                unlockRescanDevice = deviceForPersistenz
                screen = .result
                startPowerCycleTest()
            } else {
                presentResultWithSubjectPrompt(forcePrompt: false)
            }
        } catch {
            unlockRescanPhase = .awaitUnlock
        }
    }

    private func finalizeAnalysis() {
        var reading = ble.reading
        guard ScooterVerification.isVerifiedScooterReading(reading) else {
            ble.markUnsupportedScooter(
                "Dieses BLE-Gerät konnte nicht als unterstützter Scooter bestätigt werden."
            )
            return
        }
        if reading.serialExpected == nil, let sn = reading.serialDisplay {
            reading.serialExpected = sn
        }
        let serial = reading.serialDisplay ?? reading.serialVcu ?? reading.serialBle
        let snapshot = history.priorSnapshot(forSerial: serial)
        let priorUnlock = history.priorUnlockEvidence(forSerial: serial)
        let analyzed = IntegrityAnalyzer.analyze(
            reading: reading,
            profile: profile,
            priorUnlock: priorUnlock,
            priorReading: snapshot?.reading,
            priorProtocolNumber: snapshot?.protocolNumber
        )
        result = analyzed
        resultSegment = .bericht
        // Fahrzeugwiedererkennung: nur bestätigte SN (≥8), nie nur Modell/BLE-Name.
        let prefill = history.suggestedSubjectForNewInvestigation(
            serial: serial,
            excludingSessionId: analyzed.sessionId
        )
        let conflictResolution = history.resolvePriorAssignment(
            forSerial: serial,
            excludingSessionId: analyzed.sessionId
        )
        var subject = ProtocolSubject.empty
        assignmentAutofillHint = nil
        conflictingPriorAssignments = []
        switch conflictResolution {
        case .none:
            break
        case let .single(prior):
            if let prefill {
                subject = prefill.subject
                assignmentAutofillHint = prefill.provenance
            } else {
                subject = prior.subject
                assignmentAutofillHint = "Zuordnung aus vorheriger Untersuchung übernommen"
            }
        case let .conflicting(list):
            conflictingPriorAssignments = list
            // Keine stille Übernahme personenbezogener Daten bei Widerspruch.
            assignmentAutofillHint = "Mehrere frühere Zuordnungen — bitte bestätigen"
        }
        let newSession = CheckSession(
            id: analyzed.sessionId,
            profile: profile,
            reading: reading,
            result: analyzed,
            subject: subject
        )
        session = newSession
        _ = persistSession(newSession, announce: false)
        // 5.2: Kein Popup vor dem Ergebnis — das Urteil kommt zuerst. Kennzeichen/Nutzer und
        // widersprüchliche frühere Zuordnungen stehen in der Zuordnungskarte im Bericht.
        presentResultWithSubjectPrompt(
            triggerUnlockRescan: true,
            forcePrompt: false,
            promptIfSubjectEmpty: false
        )
    }

    /// Wenn Tuning erkannt wurde: geführten Vergleichstest (Aktivierung + Persistenz) starten.
    private func maybeStartUnlockRescanAfterTuning(_ analyzed: IntegrityResult) {
        guard unlockRescanPhase == .idle, powerCyclePhase == .idle else { return }
        let threshold = SoftUnlockSettings.thresholdKmhSnapshot()
        let tempo = max(
            analyzed.reading.speedLimitKmh ?? 0,
            analyzed.reading.speedMaxKmh ?? 0,
            analyzed.reading.peakSpeedKmh ?? 0
        )
        let tuned = analyzed.reading.hiddenTuningDetected == true
            || tempo >= threshold
            || analyzed.verdict == .eindeutig
            || analyzed.verdict == .hinweise
        guard tuned else { return }
        startComparisonTest()
    }

    // MARK: - App chrome (kein Side-Drawer)

    /// Zentraler Header: Wordmark links; Ergebnis schließen / Trennen rechts.
    private var appChromeHeader: some View {
        AppChromeHeaderBar {
            HStack(spacing: Theme.Space.sm) {
                if ble.isConnectedToScooter, !showsVehicleHost {
                    Button {
                        performIntentionalDisconnect(navigateHome: true)
                    } label: {
                        Text("Trennen")
                            .font(Theme.buttonSecondary)
                            .foregroundStyle(Theme.danger)
                            .padding(.horizontal, 8)
                            .frame(height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Verbindung trennen")
                }
                if screen == .result {
                    ScootNavIconButton(
                        systemName: "xmark",
                        accessibilityLabel: "Prüfbericht schließen"
                    ) {
                        // P0 DATA-01: nur bei erfolgreichem Speichern verlassen.
                        if persistCurrentSession(announce: true) {
                            goToOverview()
                        }
                    }
                }
            }
        }
    }

    private func generalTab(for screen: AppScreen) -> GeneralTab {
        switch screen {
        case .home, .investigate, .result:
            // Gesamter Diagnoseablauf (Start → Suche → Auslese → Ergebnis) = Tab Prüfen.
            return .pruefen
        case .find: return AppFeatureFlags.findenTabVisible ? .finden : .pruefen
        // 5.2: Berichte (Akten) und Fahrzeuge teilen sich den Tab Fahrzeuge.
        case .overview, .fahrzeuge: return .fahrzeuge
        case .mehr, .pedelec: return .mehr
        }
    }

    /// Overlays schließen, wenn die untere Hauptnavigation gewechselt wird.
    private func dismissPersistentChromeOverlays() {
        bleDetailDevice = nil
        pedelecReadout = nil
        universalDiagnosisDevice = nil
        showSubjectPrompt = false
        showProfileConfirm = false
        showFAQ = false
        showSettings = false
        showFirmwareForensicsHub = false
        showReuseReadoutPrompt = false
        showInvestigationDetail = false
        investigationDetailId = nil
        aktenDetailEntry = nil
    }

    private func applyGeneralTab(_ tab: GeneralTab) {
        dismissPersistentChromeOverlays()
        let effective: GeneralTab = {
            if tab == .home { return .pruefen }
            if tab == .finden, !AppFeatureFlags.findenTabVisible { return .pruefen }
            return tab
        }()
        ui50Nav.selectGeneral(effective)
        switch effective {
        case .home:
            navigateFromMenu(to: .home)
        case .finden:
            guard AppFeatureFlags.findenTabVisible else {
                navigateFromMenu(to: .home)
                return
            }
            navigateFromMenu(to: .find)
        case .pruefen:
            // Prüfen = Diagnose-Start / laufende Auslese (kein separater Hub-Umweg).
            if screen == .home {
                return
            }
            navigateFromMenu(to: .home)
        case .fahrzeuge:
            navigateFromMenu(to: .fahrzeuge)
        case .akten:
            navigateFromMenu(to: .overview)
        case .mehr:
            navigateFromMenu(to: .mehr)
        }
    }

    /// Find-/Radar-/Wächter-Dienste nur bei aktivem Feature-Flag anbinden; sonst hart stoppen.
    private func configureFindBackgroundServices() {
        if AppFeatureFlags.geraetewaechterEnabled {
            BLEWatchService.shared.attach(ble: ble)
        } else {
            // Keine neuen Hintergrund-Scans; bestehende Wächter bleiben in Store, laufen aber nicht.
            BLEWatchService.shared.setForeground(false)
            BLEWatchService.shared.updateBackgroundScanIfNeeded()
        }

        if AppFeatureFlags.scooterRadarEnabled {
            BLERadarService.shared.attach(ble: ble)
        } else {
            BLERadarService.shared.endSession()
        }

        if !AppFeatureFlags.radarMapEnabled {
            RadarMapRecorder.shared.endMapSession()
        }
    }

    private func performIntentionalDisconnect(navigateHome: Bool) {
        ui50IntentionalDisconnect = true
        if telemetryRecorder.isRecording {
            telemetryRecorder.stop()
        }
        ble.disconnect()
        result = nil
        session = nil
        if AppFeatureFlags.ui50AdaptiveNavigation {
            ui50Nav.intentionalDisconnect()
            ui50IntentionalDisconnect = false
        }
        if navigateHome {
            navigateFromMenu(to: .home)
        }
    }

    private func syncUi50SessionFromBle(phase: BleClient.Phase) {
        guard AppFeatureFlags.ui50AdaptiveNavigation else { return }
        switch phase {
        case .done:
            guard ble.isConnectedToScooter else { return }
            if ui50Nav.isVehicleChrome {
                ui50Nav.markLive()
            } else {
                ui50Nav.enterVehicleMode(
                    profile: profile,
                    peripheralId: ble.lastConnectedDevice?.id,
                    serialHint: currentScooterSerial
                )
            }
            if !telemetryRecorder.isRecording {
                telemetryRecorder.start()
            }
            if ble.liveTelemetry.hasAnyValue {
                telemetryRecorder.ingest(ble.liveTelemetry)
            }
        case .idle, .failed, .scanning:
            guard ui50Nav.isVehicleChrome else { return }
            if ui50IntentionalDisconnect {
                ui50IntentionalDisconnect = false
                if telemetryRecorder.isRecording {
                    telemetryRecorder.stop()
                }
                ui50Nav.intentionalDisconnect()
            } else {
                telemetryRecorder.markConnectionGap()
                ui50Nav.handleUnexpectedDisconnect()
            }
        case .connecting, .detecting, .handshake, .waitingButton, .dumping:
            break
        }
    }

    /// P0-REG-1: Prüfbericht ohne BLE-Trennung aus dem Fahrzeugmodus.
    private func openClassicResultFromVehicleMode() {
        guard result != nil else {
            openClassicInvestigateFromVehicleMode()
            return
        }
        ui50Nav.openClassicShellWhileConnected()
        screen = .result
    }

    private func openClassicInvestigateFromVehicleMode() {
        ui50Nav.openClassicShellWhileConnected()
        screen = .investigate
    }

    private func navigateFromMenu(to target: AppScreen) {
        let apply = {
            // P0 DATA-01: Ergebnis nur verlassen, wenn Persistenz gelingt.
            if screen == .result, target != .result {
                guard persistCurrentSession(announce: true) else { return }
            }
            switch target {
            case .investigate:
                if AppFeatureFlags.ui50AdaptiveNavigation, ui50Nav.isVehicleChrome {
                    ui50Nav.openClassicShellWhileConnected()
                }
                screen = .investigate
            case .home:
                if AppFeatureFlags.ui50AdaptiveNavigation, ui50Nav.isVehicleChrome {
                    if AppFeatureFlags.vehicleChromeHostEnabled {
                        // Legacy 5.0: Home while connected → resume Live host (session stays).
                        ui50Nav.resumeVehicleHost(tab: .live)
                        return
                    }
                    // 5.2: Prüfen while connected → zurück zum Prüfbericht der laufenden Sitzung.
                    if result != nil {
                        screen = .result
                        return
                    }
                }
                // NAV-P1-HOME: Home = Idle-Landing — kein Auto-Scan (Scan über CTA / Prüfen).
                screen = .home
                if ble.phase == .scanning {
                    ble.stopScan()
                }
            case .overview:
                if AppFeatureFlags.ui50AdaptiveNavigation, ui50Nav.isVehicleChrome {
                    ui50Nav.openClassicShellWhileConnected()
                }
                goToOverview()
            case .fahrzeuge:
                if AppFeatureFlags.ui50AdaptiveNavigation, ui50Nav.isVehicleChrome {
                    ui50Nav.openClassicShellWhileConnected()
                }
                screen = .fahrzeuge
            case .result:
                guard result != nil else { return }
                if AppFeatureFlags.ui50AdaptiveNavigation, ui50Nav.isVehicleChrome {
                    ui50Nav.openClassicShellWhileConnected()
                }
                screen = .result
            case .mehr:
                if AppFeatureFlags.ui50AdaptiveNavigation, ui50Nav.isVehicleChrome {
                    ui50Nav.openClassicShellWhileConnected()
                }
                screen = .mehr
            case .find:
                guard AppFeatureFlags.findenTabVisible else {
                    screen = .home
                    return
                }
                // Finder nutzt Scan-only — aktive Diagnoseverbindung trennen.
                if ble.isConnectedToScooter {
                    ui50IntentionalDisconnect = true
                    if AppFeatureFlags.ui50AdaptiveNavigation, ui50Nav.isVehicleChrome {
                        if telemetryRecorder.isRecording { telemetryRecorder.stop() }
                        ui50Nav.intentionalDisconnect()
                    }
                    ble.disconnect()
                    ui50IntentionalDisconnect = false
                }
                findDestination = .hub
                screen = .find
                if ble.phase != .scanning {
                    ble.startScan()
                }
            case .pedelec:
                guard AppFeatureFlags.pedelecAuslesenVisible else {
                    screen = .home
                    return
                }
                if ble.isConnectedToScooter {
                    ui50IntentionalDisconnect = true
                    if AppFeatureFlags.ui50AdaptiveNavigation, ui50Nav.isVehicleChrome {
                        if telemetryRecorder.isRecording { telemetryRecorder.stop() }
                        ui50Nav.intentionalDisconnect()
                    }
                    ble.disconnect()
                    ui50IntentionalDisconnect = false
                }
                screen = .pedelec
                if ble.phase != .scanning {
                    ble.startScan()
                }
            }
        }
        withAnimation(reduceMotion ? Theme.Motion.reduced : Theme.Motion.rootCrossfade) {
            apply()
        }
    }

    // MARK: - Investigation Hub entry points (P1-1; full attach deferred)

    private func startScooterOnlyFromHub() {
        _ = investigationStore.create(title: "E-Scooter-Untersuchung", progress: .selectScooter)
        navigateFromMenu(to: .home)
    }

    private func startFirmwareOnlyFromHub() {
        guard AppFeatureFlags.firmwareLabVisible else { return }
        let rec = investigationStore.create(title: "Firmwareanalyse", progress: .selectFirmware)
        activeFirmwareInvestigationId = rec.id
        openFirmwareForensicsHub(mode: .fileOnly)
    }

    private func openFirmwareForensicsHub(mode: FirmwareForensicsMode?) {
        guard AppFeatureFlags.firmwareLabVisible else { return }
        firmwareHubInitialMode = mode
        firmwareHubVehicleContext = nil
        showFirmwareForensicsHub = true
    }

    private func attachFirmwareReportFromHub(_ report: FirmwareForensicReport, originalData: Data?) {
        let outcome = FirmwareInvestigationAttach.attach(
            report: report,
            originalData: originalData,
            store: investigationStore,
            activeInvestigationId: &activeFirmwareInvestigationId
        )
        guard outcome.didAttach else {
            // Keep hub open; soft note already appended by attach helper.
            return
        }
        showFirmwareForensicsHub = false
        investigationDetailId = outcome.investigationId
        showInvestigationDetail = true
    }

    private func startCombinedFromHub() {
        guard AppFeatureFlags.firmwareLabVisible else { return }
        let candidates = availableReadoutCandidates()
        _ = investigationStore.create(title: "Kombinierte Untersuchung", progress: .selectScooter)
        if candidates.isEmpty {
            navigateFromMenu(to: .home)
        } else {
            reuseReadoutCandidates = candidates
            showReuseReadoutPrompt = true
        }
    }

    /// Readouts already in InvestigationStore packs plus recent history sessions.
    private func availableReadoutCandidates() -> [InvestigationReadoutSummary] {
        var out: [InvestigationReadoutSummary] = []
        for rec in investigationStore.records {
            if let r = rec.readout { out.append(r) }
        }
        for entry in history.activeEntries.prefix(12) {
            if let session = history.loadSession(id: entry.id),
               let result = session.result,
               ScooterVerification.isVerifiedScooterReading(result.reading) {
                var summary = InvestigationReadoutSummary.from(
                    result: result,
                    historyEntryId: entry.id.uuidString,
                    bleId: entry.blePeripheralId
                )
                summary.protocolNumber = entry.protocolNumber
                summary.savedAt = entry.createdAt
                if !out.contains(where: { $0.historyEntryId == summary.historyEntryId && $0.serial == summary.serial }) {
                    out.append(summary)
                }
            }
        }
        if let result,
           ScooterVerification.isVerifiedScooterReading(result.reading) {
            let current = InvestigationReadoutSummary.from(
                result: result,
                historyEntryId: session?.id.uuidString,
                bleId: nil
            )
            if !out.contains(where: { $0.serial == current.serial && $0.serial != nil }) {
                out.insert(current, at: 0)
            }
        }
        return Array(out.prefix(8))
    }

    /// Öffnet die Akten-Detailansicht (PDF/Rohdaten offline — ohne stilles PDF-Regenerieren).
    private func openHistoryEntry(_ entry: ProtocolHistoryStore.Entry) {
        // Auch ohne session.json öffnen — fehlende Artefakte werden in der Akte gekennzeichnet.
        historySelecting = false
        selectedHistoryIds = []
        aktenDetailEntry = entry
    }

    /// Klassische Ergebnisansicht aus der Akten-Übersicht.
    private func openClassicResultFromHistory(_ entry: ProtocolHistoryStore.Entry) {
        guard let stored = history.loadSession(id: entry.id),
              let storedResult = stored.result else { return }
        profile = stored.profile
        session = stored
        result = storedResult
        assignmentAutofillHint = nil
        conflictingPriorAssignments = []
        saveFeedback = nil
        cancelComparisonTest()
        discoveredUnlockCombo = nil
        historySelecting = false
        selectedHistoryIds = []
        screen = .result
    }

}

#Preview {
    ContentView()
        .environmentObject(AuthSessionStore.shared)
}
