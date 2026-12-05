import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var auth: AuthSessionStore
    @StateObject private var ble = BleClient()
    @StateObject private var ui50Nav = AppNavigationCoordinator()
    @StateObject private var telemetryRecorder = TelemetryRecorder()
    @StateObject private var dashboardStore = DashboardConfigurationStore()
    @StateObject private var expertStore = ExpertInspectorStore()
    @ObservedObject private var history = ProtocolHistoryStore.shared
    @ObservedObject private var softUnlock = SoftUnlockSettings.shared
    @State private var profile: ScooterProfile = .maxG3D
    @State private var result: IntegrityResult?
    @State private var session: CheckSession?
    /// Set before `ble.disconnect()` so UI 5.0 restores general chrome intentionally.
    @State private var ui50IntentionalDisconnect = false
    /// 0 = Wordmark mittig im App-Header, 1 = mittig in der Drawer-Breite.
    @State private var menuProgress: CGFloat = 0
    /// Basis-Progress zu Beginn einer Menü-Wischgeste (nil = kein Drag aktiv).
    @State private var menuDragStartProgress: CGFloat?
    /// Edge-Open-Geste aktiv — Streifen darf mittendrin nicht verschwinden.
    @State private var isEdgeOpeningMenu = false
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
    @State private var busy = false
    /// Prüfungsübersicht: Aktiv | Archiv (bound into ProtocolHistoryOverviewView)
    @State private var historyShelf: ProtocolHistoryShelf = .active
    @State private var historySelecting = false
    @State private var selectedHistoryIds: Set<UUID> = []
    @State private var powerCyclePhase: PowerCyclePhase = .idle
    @State private var powerCycleScanA: IntegrityReading? = nil
    @State private var powerCycleDevice: ScannedDevice? = nil
    @State private var powerCycleHint: String? = nil
    @State private var unlockRescanPhase: UnlockRescanPhase = .idle
    @State private var unlockRescanScanA: IntegrityReading? = nil
    @State private var unlockRescanDevice: ScannedDevice? = nil
    @State private var unlockRescanHint: String? = nil
    @State private var discoveredUnlockCombo: SoftUnlockCombo? = nil
    @State private var softUnlockStoreRevision = 0
    /// Nach Aktivierungs-Scan automatisch Persistenz-Phase (Power-Cycle) anschließen.
    @State private var comparisonChainsPersistenz = false
    @State private var screen: AppScreen = .home
    @State private var pulse = false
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
    @State private var identifyBusy = false
    @State private var identifyNote: String? = nil
    /// Kurzer Glow-Boost im Sonar, wenn ein neues BLE-Gerät auftaucht.
    @State private var sonarDiscoveryFlash = false
    @State private var lastSonarDeviceCount = 0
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
        case find
        case pedelec
        case investigate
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
        .overlay {
            // Ergebnis-Unterseiten: System-Nav-Titel + PageTitle — Brand-Wordmark würde überlagern.
            if screen != .result {
                FloatingAppBrandWordmark(menuProgress: menuProgress)
            }
        }
        .animation(menuDragStartProgress == nil ? Theme.Motion.drawer : nil, value: menuProgress)
        .preferredColorScheme(.dark)
        .tint(Theme.accent)
        .onAppear {
            applyAuslesenDefaultsFromSettings()
            BLEWatchService.shared.attach(ble: ble)
            BLERadarService.shared.attach(ble: ble)
            if AppFeatureFlags.ui50AdaptiveNavigation {
                syncUi50SessionFromBle(phase: ble.phase)
            }
        }
        .onChange(of: showSettings) { open in
            if !open {
                applyAuslesenDefaultsFromSettings()
            }
        }
        .onChange(of: scenePhase) { phase in
            BLEWatchService.shared.setForeground(phase == .active)
            BLERadarService.shared.setForeground(phase == .active)
            if phase == .active {
                Task { await BLENotificationService.shared.refreshAuthorization() }
                if BLERadarSessionStore.shared.sessionRequested {
                    BLERadarService.shared.startSession(enableRadar: true)
                    ble.ensureRadarScanRunning(preferBackgroundFilter: false)
                }
            }
        }
        .onChange(of: ble.phase) { phase in
            syncUi50SessionFromBle(phase: phase)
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
            guard AppFeatureFlags.ui50AdaptiveNavigation, !ui50Nav.isVehicleChrome else { return }
            ui50Nav.selectGeneral(generalTab(for: newScreen))
        }
        .onOpenURL { url in
            handleDeepLink(url)
        }
    }

    /// Chrome + modal presentations (split across two computed props for the type-checker).
    private var rootChromeWithModals: some View {
        rootWithPrimarySheets
            .sheet(item: $bleDetailDevice) { device in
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
            .sheet(item: $pedelecReadout) { target in
                Group {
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
            .onAppear {
                if screen == .pedelec, !AppFeatureFlags.pedelecAuslesenVisible {
                    screen = .home
                }
            }
            .sheet(item: $universalDiagnosisDevice) { device in
                UniversalDiagnosisView(
                    device: device,
                    onNativeDump: {
                        let selected = device
                        universalDiagnosisDevice = nil
                        prepareProfileConfirm(for: selected)
                    },
                    onSignalSearch: {
                        universalDiagnosisDevice = nil
                        findDestination = .signalFinder
                        screen = .find
                    },
                    onWatch: {
                        BLEWatchService.shared.enableWatcher(
                            for: device,
                            isKnownScooter: false
                        )
                        universalDiagnosisDevice = nil
                    }
                )
            }
            .shareIntegrityPack(
                session: session ?? CheckSession(profile: profile),
                result: result ?? IntegrityAnalyzer.demoResult(.stock, profile: profile),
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

    private var rootWithPrimarySheets: some View {
        rootChrome
            .sheet(isPresented: $showSubjectPrompt) { subjectPromptSheet }
            .sheet(isPresented: $showProfileConfirm, onDismiss: {
                if !busy { pendingDevice = nil }
            }) {
                profileConfirmSheet
            }
            .sheet(isPresented: $showFAQ) { FAQView() }
            .sheet(isPresented: $showSettings) { settingsSheetContent }
            .sheet(isPresented: $showFirmwareForensicsHub) { firmwareForensicsHubSheet }
            .sheet(isPresented: $showReuseReadoutPrompt) { reuseReadoutPromptSheet }
            .fullScreenCover(isPresented: $showInvestigationDetail) { investigationDetailCover }
    }

    private var rootChrome: some View {
        ZStack(alignment: .bottom) {
            Theme.bg.ignoresSafeArea()
            if AppFeatureFlags.ui50AdaptiveNavigation, ui50Nav.presentsVehicleHost {
                VehicleChromeHost(
                    navigation: ui50Nav,
                    dashboardStore: dashboardStore,
                    expertStore: expertStore,
                    telemetryRecorder: telemetryRecorder,
                    telemetry: ble.liveTelemetry,
                    isLiveTelemetryActive: ble.isLiveTelemetryActive,
                    reading: result?.reading ?? session?.reading ?? ble.reading,
                    result: result,
                    profile: profile,
                    vehicleName: knownVehicleDisplayName(
                        for: result?.reading ?? session?.reading ?? ble.reading
                    ),
                    onOpenResult: { openClassicResultFromVehicleMode() },
                    onOpenInvestigate: { openClassicInvestigateFromVehicleMode() }
                )
                .transition(.opacity)
            } else {
                rootScreenLayer
                    .animation(reduceMotion ? Theme.Motion.reduced : Theme.Motion.rootCrossfade, value: screen)
                if showsStartLanding {
                    AnimatedSignalWaves()
                        .frame(height: 110)
                        .mask(
                            LinearGradient(
                                colors: [.clear, .white, .white],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .allowsHitTesting(false)
                        .padding(.bottom, 8)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .safeAreaInset(edge: .top, spacing: 0) { appChromeHeader }
        .safeAreaInset(edge: .bottom, spacing: 0) { ui50BottomChrome }
        .overlay { sideMenuOverlay }
    }

    @ViewBuilder
    private var ui50BottomChrome: some View {
        if AppFeatureFlags.ui50AdaptiveNavigation, ui50Nav.presentsVehicleHost {
            // VehicleChromeHost owns its own tab bar.
            EmptyView()
        } else if AppFeatureFlags.ui50AdaptiveNavigation, ui50Nav.isVehicleChrome, ui50Nav.suppressVehicleHost {
            // Classic Untersuchung/Ergebnis pinned — keep vehicle tabs to return to Live without disconnect.
            // Critical: result Speichern/Export overflow must remain reachable above the vehicle tabs.
            VStack(spacing: 0) {
                if showsResultActionChrome {
                    resultActionPanel
                }
                VehicleChromeTabBar(
                    selection: Binding(
                        get: { ui50Nav.vehicleTab },
                        set: { tab in
                            ui50Nav.resumeVehicleHost(tab: tab)
                        }
                    )
                )
            }
        } else if AppFeatureFlags.ui50AdaptiveNavigation {
            VStack(spacing: 0) {
                if !ui50Nav.isVehicleChrome {
                    // Keep legacy primary actions on Home scan surfaces.
                    if screen == .home, !showsStartLanding {
                        bottomBar
                    } else if showsResultActionChrome {
                        // General chrome + Ergebnis: restore M2 Speichern/Overflow (was orphaned under UI 5.0).
                        resultActionPanel
                    }
                }
                GeneralChromeTabBar(
                    selection: Binding(
                        get: { ui50Nav.generalTab },
                        set: { applyGeneralTab($0) }
                    )
                )
            }
        } else {
            bottomBar
        }
    }

    /// Ergebnis-Aktionsleiste is required whenever `.result` is visible outside VehicleChromeHost.
    private var showsResultActionChrome: Bool {
        screen == .result && result != nil
    }

    @ViewBuilder
    private var rootScreenLayer: some View {
        if screen == .investigate {
            InvestigationHubView(
                onScooterOnly: { startScooterOnlyFromHub() },
                onFirmwareOnly: { startFirmwareOnlyFromHub() },
                onCombined: { startCombinedFromHub() },
                onOpenSavedAnalyses: { navigateFromMenu(to: .overview) },
                onOpenInvestigation: { rec in
                    investigationDetailId = rec.id
                    showInvestigationDetail = true
                }
            )
            .transition(.opacity)
        } else if screen == .find {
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
            ProtocolHistoryOverviewView(
                history: history,
                shelf: $historyShelf,
                selecting: $historySelecting,
                selectedIds: $selectedHistoryIds,
                onNewCheck: { primaryAction() },
                onOpen: { openHistoryEntry($0) }
            )
            .transition(.opacity)
        } else if screen == .result {
            resultNavigationStack
                .transition(.opacity)
        } else {
            homeOrResultScroll
                .transition(.opacity)
        }
    }

    /// Eigenes NavigationStack für M3-Ebenen (Befunde / Erweiterte Daten), ohne Root-Zustand zu verlieren.
    private var resultNavigationStack: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.section) {
                    if let result {
                        resultCard(result)
                        subjectAssignmentCard
                    }
                }
                .scootPagePadding()
                .padding(.top, Theme.Space.sm)
                .padding(.bottom, scrollBottomPadding)
            }
            .background(Theme.bg.ignoresSafeArea())
            // Root: Nav-Bar aus (Chrome-X). Gepushte Ziele setzen eigenen inline-Titel + Back.
            .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var homeOrResultScroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let err = ble.lastError, ble.phase == .failed {
                    errorBanner(err)
                }
                switch screen {
                case .overview, .find, .pedelec, .investigate, .result:
                    EmptyView()
                case .home:
                    if isBusyPhase {
                        connectingCard
                    } else if showsStartLanding {
                        startLanding
                    } else {
                        devicesSearchHeader
                        devicesSonarStage
                        if ble.visibleDevices.isEmpty {
                            searchEmptyCopy
                        } else {
                            deviceSection
                        }
                    }
                }
            }
            .scootPagePadding()
            .padding(.top, 8)
            .padding(.bottom, scrollBottomPadding)
        }
    }

    @ViewBuilder
    private var settingsSheetContent: some View {
        SettingsView()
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
        guard let link = BLEDeepLink.parse(url) else { return }
        switch link {
        case .watch(let targetId):
            if ble.isConnectedToScooter { ble.disconnect() }
            findDestination = .watch
            screen = .find
            if let target = BLEWatchStore.shared.targets.first(where: { $0.id == targetId }),
               let device = ble.devices.first(where: { $0.id == target.deviceId }) {
                bleDetailDevice = device
            }
            BLEWatchService.shared.updateBackgroundScanIfNeeded()
        case .radar:
            if ble.isConnectedToScooter { ble.disconnect() }
            findDestination = .radar
            screen = .find
            if ble.phase != .scanning { ble.startScan() }
        case .find:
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

    /// Startscreen laut Mockup: Hero, Statuskarte, Primär/Sekundär-Aktion.
    private var startLanding: some View {
        VStack(alignment: .leading, spacing: Theme.Space.section) {
            ScootPageHeader(
                title: "Home",
                subtitle: ble.statusMessage.isEmpty ? "Kein Scooter verbunden" : ble.statusMessage
            )

            VStack(alignment: .leading, spacing: Theme.Space.md) {
                Text("Fahrzeug verbinden")
                    .font(Theme.sectionTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text("Bluetooth-Scan starten. Unterstützte Fahrzeugtypen stehen nur in der FAQ.")
                    .font(Theme.secondary)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                ScootPrimaryButton(
                    title: "Scooter verbinden",
                    systemImage: "dot.radiowaves.left.and.right",
                    enabled: primaryEnabled,
                    busy: busy
                ) {
                    primaryAction()
                }
            }
            .padding(Theme.Space.cardPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                    .stroke(Theme.line, lineWidth: Theme.Control.hairline)
            )

            homeRecentVehiclesSection
            homeRecentInvestigationsSection

            ScootGroupedListCard(sectionTitle: "Schnellzugriffe") {
                ScootNavRow(
                    icon: "dot.radiowaves.left.and.right",
                    title: "Verbinden",
                    subtitle: "Bluetooth-Scan starten",
                    action: { primaryAction() }
                )
                ScootGroupedRowDivider()
                ScootNavRow(
                    icon: "magnifyingglass.circle",
                    title: "Neue Untersuchung",
                    subtitle: "Analyse-Hub öffnen",
                    action: { navigateFromMenu(to: .investigate) }
                )
                ScootGroupedRowDivider()
                ScootNavRow(
                    icon: "doc.text.magnifyingglass",
                    title: "Firmware-Labor",
                    subtitle: "Firmwaredateien forensisch prüfen",
                    action: { openFirmwareForensicsHub(mode: .fileOnly) }
                )
                ScootGroupedRowDivider()
                ScootNavRow(
                    icon: "folder",
                    title: "Akten",
                    subtitle: "Gespeicherte Analysen, Prüfungen und Fahrten",
                    action: { screen = .overview }
                )
                ScootGroupedRowDivider()
                ScootNavRow(
                    icon: "location.magnifyingglass",
                    title: "Finden",
                    subtitle: "Radar, Karte und Signal-Finder",
                    action: { screen = .find }
                )
            }

            AppCopyrightFooter()
                .frame(maxWidth: .infinity)
                .padding(.top, Theme.Space.sm)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, Theme.Space.sm)
    }

    /// Real known scooters from local history only — never sample/catalog vehicles.
    private var homeRecentVehicles: [ProtocolHistoryStore.Entry] {
        var seen = Set<String>()
        var out: [ProtocolHistoryStore.Entry] = []
        for entry in history.entries where ScooterVerification.qualifiesAsKnownScooter(entry) {
            let key = (entry.serialDisplay?.uppercased()).flatMap { $0.isEmpty ? nil : $0 }
                ?? entry.blePeripheralId?.uuidString
                ?? entry.id.uuidString
            if seen.insert(key).inserted {
                out.append(entry)
            }
            if out.count >= 5 { break }
        }
        return out
    }

    @ViewBuilder
    private var homeRecentVehiclesSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("Zuletzt verwendete Fahrzeuge")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)

            if homeRecentVehicles.isEmpty {
                ScootEmptyStateCard(
                    title: "Noch keine Fahrzeuge",
                    message: "Nach einer erfolgreichen Auslese erscheinen bekannte Scooter hier — ohne Beispieldaten."
                )
            } else {
                VStack(spacing: Theme.Space.listGap) {
                    ForEach(homeRecentVehicles) { entry in
                        Button {
                            openHistoryEntry(entry)
                        } label: {
                            HStack(spacing: Theme.Space.md) {
                                ScooterModelThumbnail(
                                    assetName: ScooterThumbnailAsset.name(for: entry.profile),
                                    width: 56,
                                    height: 50
                                )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.profile.shortLabel)
                                        .font(Theme.cardTitle)
                                        .foregroundStyle(Theme.textPrimary)
                                        .lineLimit(1)
                                    if let name = entry.knownLabel ?? entry.subjectSummary, !name.isEmpty {
                                        Text(name)
                                            .font(Theme.secondary)
                                            .foregroundStyle(Theme.textSecondary)
                                            .lineLimit(1)
                                    } else if let serial = entry.serialDisplay, !serial.isEmpty {
                                        Text(serial)
                                            .font(Theme.meta.monospaced())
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
                                    .stroke(Theme.line, lineWidth: Theme.Control.hairline)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var homeRecentInvestigationsSection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("Letzte Untersuchungen")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)

            let recent = Array(investigationStore.records.prefix(5))
            if recent.isEmpty {
                ScootEmptyStateCard(
                    title: "Noch keine Untersuchungen",
                    message: "Neue Untersuchungen erscheinen hier aus dem lokalen Untersuchungsarchiv."
                )
            } else {
                ScootGroupedListCard {
                    ForEach(Array(recent.enumerated()), id: \.element.id) { index, rec in
                        if index > 0 { ScootGroupedRowDivider() }
                        ScootNavRow(
                            icon: "list.clipboard",
                            title: rec.title,
                            subtitle: homeInvestigationSubtitle(rec),
                            action: {
                                investigationDetailId = rec.id
                                showInvestigationDetail = true
                            }
                        )
                    }
                }
            }
        }
    }

    private func homeInvestigationSubtitle(_ rec: InvestigationRecord) -> String {
        let when = rec.updatedAt.formatted(date: .abbreviated, time: .shortened)
        if let model = rec.readout?.modelLabel, !model.isEmpty {
            return "\(model) · \(when)"
        }
        return "\(rec.kind.label) · \(when)"
    }

    /// Optional assigned name from KnownScooterAlias / history for the connected vehicle.
    private func knownVehicleDisplayName(for reading: IntegrityReading) -> String? {
        let candidates = [
            reading.serialDisplay,
            reading.serialVcu,
            reading.serialBle
        ].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !candidates.isEmpty else { return nil }

        for entry in history.entries where ScooterVerification.qualifiesAsKnownScooter(entry) {
            let entryKeys = [
                entry.serialDisplay,
                entry.bleAdvertisementName
            ].compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            let matched = candidates.contains { cand in
                entryKeys.contains { $0.caseInsensitiveCompare(cand) == .orderedSame }
            }
            guard matched else { continue }
            if let label = entry.knownLabel, !label.isEmpty { return label }
            if let subject = entry.subjectSummary, !subject.isEmpty { return subject }
        }
        return nil
    }

    private var devicesSearchHeader: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            HStack(alignment: .firstTextBaseline) {
                ScootPageHeader(title: "Prüfen", subtitle: "Scooter auslesen")
                Spacer(minLength: Theme.Space.sm)
                if ble.phase == .scanning {
                    HStack(spacing: Theme.Space.sm) {
                        Text("Suche aktiv")
                            .font(Theme.buttonSecondary)
                            .foregroundStyle(Theme.accent)
                        RotatingSonarIcon(size: 20, isScanning: true)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Suche aktiv")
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

    /// Zentrales Radar: dreht nur während des BLE-Scans.
    private var devicesSonarStage: some View {
        let scanning = ble.phase == .scanning
        let count = ble.visibleDevices.count
        return VStack(spacing: 12) {
            PulsingSearchGraphic(
                isScanning: scanning,
                deviceCount: max(count, scanning ? 4 : 0),
                discoveryFlash: sonarDiscoveryFlash,
                // UX 3.0: bei Treffern Grafik weiter zurücknehmen → Liste dominant
                size: count == 0 ? 220 : 132
            )
            if scanning {
                Text(count == 0
                     ? "ScooterCheck sucht aktiv nach Geräten"
                     : (count == 1
                        ? "1 Gerät in Reichweite"
                        : "\(count) Geräte in Reichweite"))
                    .font(Theme.body)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .onChange(of: ble.visibleDevices.count) { newCount in
            guard ble.phase == .scanning, newCount > lastSonarDeviceCount else {
                lastSonarDeviceCount = newCount
                return
            }
            lastSonarDeviceCount = newCount
            sonarDiscoveryFlash = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                sonarDiscoveryFlash = false
            }
        }
        .onChange(of: ble.phase) { phase in
            if phase != .scanning {
                sonarDiscoveryFlash = false
            } else {
                lastSonarDeviceCount = ble.visibleDevices.count
            }
        }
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

    private var connectingCard: some View {
        VStack(spacing: 18) {
            SonarRadarView(
                isScanning: false,
                blipCount: 3,
                size: 148,
                style: .search,
                discoveryFlash: pulse
            )
            .onAppear {
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                    pulse = true
                }
            }
            Text(connectTitle)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
            if ble.phase == .waitingButton {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "power").font(.title3)
                    Text("Power-Knopf drücken").font(.subheadline.weight(.semibold))
                    Spacer(minLength: 0)
                }
                .foregroundStyle(.black)
                .padding(14)
                .background(Theme.warn)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            Text(ble.statusMessage)
                .font(.footnote)
                .foregroundStyle(Theme.muted)
            if ble.detectedStack != .unknown {
                Text("Stack: \(ble.detectedStack.label)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.accent)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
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
                    selectScannedDevice(item)
                } label: {
                    ScooterDeviceCard(
                        device: item,
                        knownAlias: history.knownAlias(for: item),
                        isNearest: auslesenListSort == .signal && index == 0 && listed.count > 1,
                        showsExtendedBleInfo: !ble.showOnlyLikelyScooters
                    )
                }
                .buttonStyle(.plain)
                .disabled(busy || isBusyPhase)
                .opacity(item.isStale ? 0.45 : 1)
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
            },
            telemetry: {
                Group {
                    if ble.liveTelemetry.hasAnyValue || ble.isLiveTelemetryActive {
                        liveTelemetryCard(ble.liveTelemetry, active: ble.isLiveTelemetryActive)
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
                        .foregroundStyle(.secondary)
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
            .navigationTitle("Zuordnung")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        abortSubjectPromptToOverview()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.body.weight(.semibold))
                    }
                    .accessibilityLabel("Zurück zur Prüfungsübersicht")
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
    private func presentResultWithSubjectPrompt(triggerUnlockRescan: Bool = false, forcePrompt: Bool = true) {
        pendingUnlockRescanAfterSubject = triggerUnlockRescan
        let needsPrompt = forcePrompt || (session?.subject.isEmpty ?? true)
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

    /// Livedaten-Streifen (DarknessBot-Parität) nach erfolgreicher Enc2-Auslese.
    @ViewBuilder
    private func liveTelemetryCard(_ snap: LiveTelemetrySnapshot, active: Bool) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            HStack {
                Text("Livedaten")
                    .font(Theme.sectionTitle)
                Spacer()
                Text(active ? "live" : "zuletzt")
                    .font(Theme.caption)
                    .foregroundStyle(active ? Theme.accent : Theme.textMuted)
            }
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                liveMetric("Geschwindigkeit", snap.speedKmh.map { String(format: "%.1f km/h", $0) })
                liveMetric("Batterie", snap.batteryPercent.map { "\($0) %" })
                liveMetric("Spannung", snap.voltageV.map { String(format: "%.2f V", $0) })
                liveMetric("Strom", snap.currentA.map { String(format: "%.2f A", $0) })
                liveMetric("Leistung", snap.powerW.map { String(format: "%.0f W", $0) })
                liveMetric("Restreichweite", snap.remainKm.map { String(format: "%.1f km", $0) })
                liveMetric("Trip", snap.tripKm.map { String(format: "%.1f km", $0) })
                liveMetric("Trip-Zeit", snap.tripMinutes.map { "\($0) min" })
                liveMetric("Controller", snap.controllerTempC.map { String(format: "%.1f °C", $0) })
                liveMetric("Batterie-Temp.", snap.batteryTempC.map { String(format: "%.1f °C", $0) })
            }
            if let deep = ble.reading.deepStatus, deep.hasAnyValue {
                Divider().overlay(Theme.line.opacity(0.5))
                Text("Erweitert (SHFW / Security / UID)")
                    .font(Theme.caption.weight(.semibold))
                    .foregroundStyle(Theme.textMuted)
                ForEach(deep.summaryLines.prefix(8), id: \.self) { line in
                    Text(line)
                        .font(.caption2)
                        .foregroundStyle(.white.opacity(0.88))
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(Theme.Space.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surfaceSecondary)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    @ViewBuilder
    private func liveMetric(_ title: String, _ value: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(Theme.textMuted)
            Text(value ?? "—")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.white.opacity(0.92))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
            if showsStartLanding || screen == .find || screen == .pedelec || screen == .investigate {
                EmptyView()
            } else if screen == .result, result != nil {
                resultActionPanel
            } else if screen == .overview {
                // Selection bar lives inside ProtocolHistoryOverviewView (safeAreaInset).
                EmptyView()
            } else if screen == .home {
                VStack(spacing: 10) {
                    if ble.phase == .scanning {
                        ScootOutlineButton(title: "Suche stoppen", systemImage: "stop.fill") {
                            primaryAction()
                        }
                    } else if ble.phase == .done {
                        ScootPrimaryButton(
                            title: "Manipulation prüfen",
                            systemImage: "checkmark.shield",
                            enabled: primaryEnabled,
                            busy: busy || isBusyPhase
                        ) {
                            primaryAction()
                        }
                    } else {
                        ScootPrimaryButton(
                            title: "Scooter suchen",
                            systemImage: "magnifyingglass",
                            enabled: primaryEnabled,
                            busy: busy || isBusyPhase
                        ) {
                            primaryAction()
                        }
                    }
                }
                .padding(.horizontal, Theme.Space.page)
                .padding(.top, 12)
                .padding(.bottom, 16)
                .background(.ultraThinMaterial)
            }
        }
    }

    /// Zusätzlicher Scroll-Abstand: Ergebnisseite braucht Luft über der festen Action Bar.
    private var scrollBottomPadding: CGFloat {
        if showsStartLanding { return 120 }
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
                Button("Persistenzprüfung überspringen") {
                    cancelPersistenzPhaseOnly()
                }
                .font(Theme.caption.weight(.medium))
                .foregroundStyle(Theme.textMuted)
                .frame(maxWidth: .infinity)
            } else {
                if let saveFeedback {
                    saveFeedbackBanner(saveFeedback)
                }

                HStack(spacing: Theme.Space.sm) {
                    ScootActionPrimaryButton(
                        title: "Speichern",
                        systemImage: "square.and.arrow.down",
                        enabled: primaryEnabled && !saveBusy,
                        busy: saveBusy || (busy && !isComparisonFlowActive)
                    ) {
                        persistCurrentSession(announce: true)
                    }

                    Menu {
                        Button {
                            copyForensicReportV4Text()
                        } label: {
                            Label("Prüftext kopieren", systemImage: "doc.on.doc")
                        }
                        Button {
                            // Teilen ≠ Speichern — Persistenz vorher, aber ohne Erfolgs-Toast-Spam.
                            _ = persistCurrentSession(announce: false)
                            showShare = true
                        } label: {
                            Label("Teilen", systemImage: "square.and.arrow.up")
                        }
                        Button {
                            startComparisonTest()
                        } label: {
                            Label("Vergleichstest starten", systemImage: "testtube.2")
                        }
                        .disabled(busy)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: Theme.Icon.function, weight: .medium))
                            .foregroundStyle(Theme.accent)
                            .frame(width: Theme.Control.buttonMinHeight, height: Theme.Control.buttonMinHeight)
                            .background(Theme.card)
                            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous)
                                    .stroke(Theme.border, lineWidth: Theme.Control.hairline)
                            )
                    }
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
        case .overview, .find, .pedelec, .investigate: return true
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
        case .find, .pedelec, .investigate:
            break
        case .home:
            if ble.phase == .scanning {
                ble.stopScan()
                return
            }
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
            result = nil
            session = nil
            ble.startScan()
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

    /// Prüfbericht 4.0 — verständlicher Fließtext ohne Markdown in die Zwischenablage.
    private func copyForensicReportV4Text() {
        guard let result else { return }
        let report = ForensicReportV4.build(session: session, result: result)
        UIPasteboard.general.string = ForensicReportV4.plainText(report)
    }

    private func goToOverview() {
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
        // Nur erkanntes Modell übernehmen — kein stiller Fallback auf das letzte Profil (oft Max G3).
        if let suggested = device.suggestedProfile
            ?? ScooterProfile.suggested(fromBluetoothName: name) {
            profile = suggested
        }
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
                                .foregroundStyle(.secondary)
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
                        .foregroundStyle(.secondary)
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
                                .foregroundStyle(.secondary)
                        }
                    }
                    .disabled(pendingDevice == nil || busy || identifyBusy || isBusyPhase)

                    if let identifyNote, !identifyNote.isEmpty {
                        Text(identifyNote)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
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
            .navigationTitle("Profil bestätigen")
            .navigationBarTitleDisplayMode(.inline)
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
    }

    /// Persistenz-Phase überspringen, Aktivierungs-Ergebnis behalten.
    private func cancelPersistenzPhaseOnly() {
        comparisonChainsPersistenz = false
        powerCyclePhase = .idle
        powerCycleScanA = nil
        powerCycleDevice = nil
        powerCycleHint = nil
    }

    private func startPowerCycleTest() {
        guard let report = result else { return }
        powerCycleScanA = report.reading
        powerCyclePhase = .awaitReboot
        // Gerät für Reconnect merken (falls noch in Scan-Liste / last connect).
        if let last = ble.visibleDevices.first {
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
        // Bei eindeutiger Übernahme kein zusätzliches Popup — Hinweis in der Zuordnungskarte.
        let needsPrompt = subject.isEmpty || !conflictingPriorAssignments.isEmpty
        presentResultWithSubjectPrompt(triggerUnlockRescan: true, forcePrompt: needsPrompt)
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

    // MARK: - Side menu (über dem aktuellen Bildschirm)

    private func setMenuOpen(_ open: Bool) {
        menuDragStartProgress = nil
        isEdgeOpeningMenu = false
        withAnimation(Theme.Motion.drawer) {
            menuProgress = open ? 1 : 0
        }
    }

    private func beginMenuDrag() {
        if menuDragStartProgress == nil {
            menuDragStartProgress = menuProgress
        }
    }

    private func updateMenuDrag(translationWidth: CGFloat, panelWidth: CGFloat) {
        guard panelWidth > 1 else { return }
        beginMenuDrag()
        let base = menuDragStartProgress ?? 0
        // Beim Öffnen: kleiner Wisch zieht das Panel schon weit auf.
        let opening = base < 0.05 || isEdgeOpeningMenu
        let gain: CGFloat = opening ? 3.2 : 1.0
        let next = base + (translationWidth / panelWidth) * gain
        menuProgress = min(1, max(0, next))
    }

    private func endMenuDrag(
        translationWidth: CGFloat,
        predictedWidth: CGFloat,
        panelWidth: CGFloat,
        velocityX: CGFloat = 0
    ) {
        let startedClosed = isEdgeOpeningMenu || (menuDragStartProgress ?? menuProgress) < 0.05
        defer {
            menuDragStartProgress = nil
            isEdgeOpeningMenu = false
        }
        guard panelWidth > 1 else {
            setMenuOpen(menuProgress > 0.5)
            return
        }
        // Vom linken Rand: jeder klare Rechtswisch öffnet vollständig.
        if startedClosed {
            let openFully = translationWidth > 12
                || velocityX > 280
                || predictedWidth > 24
                || menuProgress > 0.08
            setMenuOpen(openFully)
            return
        }
        // Geöffnetes Menü zuschieben.
        let projected = menuProgress + (predictedWidth - translationWidth) * 0.35 / panelWidth
        let shouldOpen = projected > 0.35
            || (menuProgress > 0.55 && predictedWidth > -120 && velocityX > -400)
        setMenuOpen(shouldOpen)
    }

    /// Fester Header unter der Safe Area; Wordmark kommt als Overlay (gleiche Y wie Hamburger).
    private var appChromeHeader: some View {
        AppChromeHeaderBar {
            if screen == .result {
                Button {
                    persistCurrentSession()
                    goToOverview()
                } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Prüfbericht schließen")
            } else {
                MenuGlyphButton {
                    setMenuOpen(true)
                }
                .opacity(1 - Double(menuProgress) * 2)
                .allowsHitTesting(menuProgress < 0.2)
            }
        }
    }

    private var sideMenuOverlay: some View {
        GeometryReader { geo in
            let panelWidth = Theme.Chrome.drawerPanelWidth(screenWidth: geo.size.width)
            // Nie 0 melden lassen — sonst rutscht der Drawer-Header in die Statusleiste.
            let safeTop = Theme.Chrome.resolvedSafeAreaTop(geo.safeAreaInsets.top)
            // Unterseiten (Find-Stack): Edge-Swipe = Zurück, nicht Menü.
            let edgeOpenEnabled = screen != .result
                && (screen != .find || findDestination == .hub)
                && (menuProgress < 0.02 || isEdgeOpeningMenu)
            // Header inkl. Safe Area freilassen — sonst blockiert der Edge-Pan den Hamburger.
            let edgeExcludedTop = safeTop + Theme.Chrome.headerHeight
            ZStack(alignment: .leading) {
                Color.black.opacity(0.55 * Double(menuProgress))
                    .ignoresSafeArea()
                    .onTapGesture { setMenuOpen(false) }
                    .allowsHitTesting(menuProgress > 0.05)
                    // Nur Dimmer zum Zuwischen — nicht das Panel (sonst fressen Gesten die Menü-Taps).
                    .gesture(menuCloseDragGesture(panelWidth: panelWidth))

                sideMenuPanel
                    .padding(.top, safeTop)
                    .frame(width: panelWidth)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .background(Theme.card.ignoresSafeArea())
                    // Gleicher Progress wie die Wordmark — nur X, gleiche Y.
                    .offset(x: -panelWidth * (1 - menuProgress))
                    .allowsHitTesting(menuProgress > 0.5)

                // UIKit-Edge-Pan unterhalb des Headers; schmale Hit-Breite.
                MenuLeftEdgeOpenBridge(
                    isEnabled: edgeOpenEnabled,
                    edgeWidth: 44,
                    excludedTop: edgeExcludedTop,
                    onBegan: {
                        isEdgeOpeningMenu = true
                        beginMenuDrag()
                    },
                    onChanged: { translationX in
                        updateMenuDrag(translationWidth: translationX, panelWidth: panelWidth)
                    },
                    onEnded: { translationX, velocityX in
                        endMenuDrag(
                            translationWidth: translationX,
                            predictedWidth: translationX + velocityX * 0.18,
                            panelWidth: panelWidth,
                            velocityX: velocityX
                        )
                    }
                )
                .frame(width: 44)
                .frame(maxHeight: .infinity, alignment: .leading)
                .allowsHitTesting(edgeOpenEnabled)
                .accessibilityLabel("Menü aufziehen")
            }
        }
        .ignoresSafeArea()
    }

    private func menuCloseDragGesture(panelWidth: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 10, coordinateSpace: .local)
            .onChanged { value in
                guard menuProgress > 0.05 || menuDragStartProgress != nil else { return }
                let horizontal = abs(value.translation.width)
                let vertical = abs(value.translation.height)
                guard horizontal > vertical * 0.7 else { return }
                updateMenuDrag(translationWidth: value.translation.width, panelWidth: panelWidth)
            }
            .onEnded { value in
                guard menuDragStartProgress != nil || menuProgress > 0.05 else { return }
                endMenuDrag(
                    translationWidth: value.translation.width,
                    predictedWidth: value.predictedEndTranslation.width,
                    panelWidth: panelWidth,
                    velocityX: 0
                )
            }
    }

    private var sideMenuPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                // Wordmark-Overlay sitzt mittig in der Drawer-Breite auf derselben Header-Y.
                Color.clear.frame(width: 44, height: 44)
                Spacer(minLength: 0)
                Button {
                    setMenuOpen(false)
                } label: {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Theme.textMuted)
                        .frame(width: 44, height: 44)
                }
                .accessibilityLabel("Menü schließen")
            }
            .frame(height: Theme.Chrome.headerHeight)
            .padding(.horizontal, Theme.Space.lg)
            .padding(.bottom, Theme.Space.md)

            VStack(spacing: Theme.Space.sm) {
                sideNavPrimaryRow(
                    title: "E-Scooter-Analyse",
                    subtitle: "Auslesen · Firmware · Berichte",
                    systemImage: "magnifyingglass.circle",
                    selected: screen == .investigate || screen == .overview || screen == .home || screen == .result
                ) {
                    navigateFromMenu(to: .investigate)
                }
                sideNavPrimaryRow(
                    title: "E-Scooter finden",
                    subtitle: "Radar · Gerätewächter · Signalfinder",
                    systemImage: "location.magnifyingglass",
                    selected: screen == .find
                ) {
                    navigateFromMenu(to: .find)
                }
            }
            .padding(.horizontal, 12)

            Text("Weitere Bereiche")
                .font(Theme.caption)
                .foregroundStyle(Theme.textMuted)
                .padding(.horizontal, Theme.Space.xl)
                .padding(.top, Theme.Space.xl)
                .padding(.bottom, Theme.Space.sm)

            VStack(spacing: 2) {
                sideNavSecondaryRow(
                    title: "Wissensbasis",
                    systemImage: "questionmark.circle"
                ) {
                    openFAQFromMenu()
                }
                sideNavSecondaryRow(
                    title: "Einstellungen",
                    systemImage: "gearshape"
                ) {
                    openSettingsFromMenu()
                }
            }
            .padding(.horizontal, 12)

            Spacer(minLength: Theme.Space.md)

            if ble.isConnectedToScooter {
                Button(role: .destructive) {
                    performIntentionalDisconnect(navigateHome: true)
                } label: {
                    Label("Trennen", systemImage: "xmark.circle")
                        .font(Theme.caption.weight(.semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Theme.Space.page)
                        .padding(.vertical, Theme.Space.sm)
                }
                .foregroundStyle(Theme.danger)
            }

            AppCopyrightFooter()
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Theme.Space.page)
                .padding(.bottom, 24)
        }
        .preferredColorScheme(.dark)
    }

    private func openFAQFromMenu() {
        setMenuOpen(false)
        showFAQ = true
    }

    private func openSettingsFromMenu() {
        setMenuOpen(false)
        showSettings = true
    }

    private func sideNavPrimaryRow(
        title: String,
        subtitle: String,
        systemImage: String,
        selected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.md) {
                Image(systemName: systemImage)
                    .font(.body.weight(.semibold))
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: title)
                        .font(selected ? Theme.buttonSecondary : Theme.cardTitle)
                        .foregroundStyle(selected ? Theme.ink : Theme.textTitle)
                    Text(verbatim: subtitle)
                        .font(Theme.meta)
                        .foregroundStyle(selected ? Theme.ink.opacity(0.72) : Theme.textMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.ink)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(selected ? Theme.accent : Theme.surfaceSecondary)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title). \(subtitle)")
    }

    private func sideNavSecondaryRow(
        title: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.md) {
                Image(systemName: systemImage)
                    .font(.subheadline.weight(.medium))
                    .frame(width: 20)
                    .foregroundStyle(Theme.textMuted)
                Text(verbatim: title)
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textSecondary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    private func generalTab(for screen: AppScreen) -> GeneralTab {
        switch screen {
        case .home: return .home
        case .find: return .finden
        case .investigate, .result: return .pruefen
        case .overview: return .akten
        case .pedelec: return .mehr
        }
    }

    private func applyGeneralTab(_ tab: GeneralTab) {
        ui50Nav.selectGeneral(tab)
        switch tab {
        case .home:
            navigateFromMenu(to: .home)
        case .finden:
            navigateFromMenu(to: .find)
        case .pruefen:
            navigateFromMenu(to: .investigate)
        case .akten:
            navigateFromMenu(to: .overview)
        case .mehr:
            setMenuOpen(false)
            showSettings = true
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
        setMenuOpen(false)
        let apply = {
            switch target {
            case .investigate:
                if screen == .result { persistCurrentSession() }
                if AppFeatureFlags.ui50AdaptiveNavigation, ui50Nav.isVehicleChrome {
                    ui50Nav.openClassicShellWhileConnected()
                }
                screen = .investigate
            case .home:
                if screen == .result { persistCurrentSession() }
                if AppFeatureFlags.ui50AdaptiveNavigation, ui50Nav.isVehicleChrome {
                    // Home while connected → resume Live host (session stays).
                    ui50Nav.resumeVehicleHost(tab: .live)
                    return
                }
                screen = .home
                if ble.phase != .scanning, !isBusyPhase {
                    ble.startScan()
                }
            case .overview:
                if screen == .result { persistCurrentSession() }
                if AppFeatureFlags.ui50AdaptiveNavigation, ui50Nav.isVehicleChrome {
                    ui50Nav.openClassicShellWhileConnected()
                }
                goToOverview()
            case .result:
                guard result != nil else { return }
                if AppFeatureFlags.ui50AdaptiveNavigation, ui50Nav.isVehicleChrome {
                    ui50Nav.openClassicShellWhileConnected()
                }
                screen = .result
            case .find:
                if screen == .result { persistCurrentSession() }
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
                if screen == .result { persistCurrentSession() }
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
        let rec = investigationStore.create(title: "Firmwareanalyse", progress: .selectFirmware)
        activeFirmwareInvestigationId = rec.id
        setMenuOpen(false)
        openFirmwareForensicsHub(mode: .fileOnly)
    }

    private func openFirmwareForensicsHub(mode: FirmwareForensicsMode?) {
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

    /// Restore a stored Prüfbericht into the result shell.
    private func openHistoryEntry(_ entry: ProtocolHistoryStore.Entry) {
        guard let stored = history.loadSession(id: entry.id),
              let storedResult = stored.result else { return }
        profile = stored.profile
        session = stored
        result = storedResult
        // Historische Session öffnen — kein Autofill-Hinweis einer neuen Auslese.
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
