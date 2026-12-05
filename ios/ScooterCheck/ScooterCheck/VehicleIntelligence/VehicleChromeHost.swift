import SwiftUI

/// Host for vehicle-mode tabs + shared banners. Theme scaffold only (§32).
struct VehicleChromeHost: View {
    @ObservedObject var navigation: AppNavigationCoordinator
    @ObservedObject var dashboardStore: DashboardConfigurationStore
    @ObservedObject var expertStore: ExpertInspectorStore

    let telemetry: LiveTelemetrySnapshot
    let isLiveTelemetryActive: Bool
    let reading: IntegrityReading
    let result: IntegrityResult?
    let profile: ScooterProfile
    var onOpenResult: () -> Void = {}
    var onOpenInvestigate: () -> Void = {}
    /// User-initiated BLE disconnect (Trennen) — restores general chrome.
    var onDisconnect: (() -> Void)? = nil

    @State private var detailsSegment: DetailsSegment = .battery
    @State private var confirmDisconnect = false

    private enum DetailsSegment: String, CaseIterable, Identifiable {
        case battery
        case expert
        var id: String { rawValue }
        var title: String {
            switch self {
            case .battery: return "Batterie"
            case .expert: return "Expert"
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            if let onDisconnect {
                HStack {
                    Spacer(minLength: 0)
                    Button {
                        confirmDisconnect = true
                    } label: {
                        Text("Trennen")
                            .font(Theme.buttonSecondary)
                            .foregroundStyle(Theme.danger)
                            .padding(.horizontal, Theme.Space.md)
                            .frame(height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Verbindung trennen")
                }
                .padding(.horizontal, Theme.Space.page)
                .padding(.top, Theme.Space.xs)
            }

            if navigation.interruptState != .none {
                ConnectionInterruptedBanner {
                    navigation.offerReconnect()
                }
                .padding(.horizontal, Theme.Space.page)
                .padding(.top, Theme.Space.sm)
            }

            Group {
                switch navigation.vehicleTab {
                case .live:
                    VehicleLiveDashboardView(
                        telemetry: telemetry,
                        isLive: isLiveTelemetryActive && !navigation.valuesMarkedStale,
                        isStale: navigation.valuesMarkedStale,
                        configuration: dashboardStore.configuration
                    )
                case .geraet:
                    VehicleIdentityView(
                        profile: profile,
                        reading: reading,
                        serialHint: navigation.session.serialHint,
                        isStale: navigation.valuesMarkedStale
                    )
                case .daten:
                    VehicleDatenPlaceholderView(reading: reading)
                case .analyse:
                    VehicleAnalysePlaceholderView(
                        result: result,
                        reading: reading,
                        profile: profile,
                        onOpenResult: onOpenResult,
                        onOpenInvestigate: onOpenInvestigate
                    )
                case .details:
                    detailsStack
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        // Eine Safe-Area-Quelle für die Fahrzeug-Tabs (wie GeneralChrome via ContentView).
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VehicleChromeTabBar(
                selection: Binding(
                    get: { navigation.vehicleTab },
                    set: { navigation.selectVehicle($0) }
                )
            )
        }
        .background(Theme.bg.ignoresSafeArea())
        .confirmationDialog(
            "Verbindung trennen?",
            isPresented: $confirmDisconnect,
            titleVisibility: .visible
        ) {
            Button("Trennen", role: .destructive) {
                onDisconnect?()
            }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Die Bluetooth-Verbindung zum Fahrzeug wird beendet. Offene Messwerte bleiben in Akten, sofern gespeichert.")
        }
        .onAppear {
            expertStore.rebuild(from: reading, profile: profile)
        }
        .onChange(of: reading.evidenceSha256) { _ in
            expertStore.rebuild(from: reading, profile: profile)
        }
    }

    @ViewBuilder
    private var detailsStack: some View {
        VStack(spacing: 0) {
            Picker("Details", selection: $detailsSegment) {
                ForEach(DetailsSegment.allCases) { segment in
                    Text(segment.title).tag(segment)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, Theme.Space.page)
            .padding(.vertical, Theme.Space.sm)

            switch detailsSegment {
            case .battery:
                VehicleBatteryView(
                    snapshot: BatteryIntelligenceSnapshot.from(reading: reading, profile: profile)
                )
            case .expert:
                VehicleExpertInspectorView(store: expertStore)
            }
        }
    }
}
