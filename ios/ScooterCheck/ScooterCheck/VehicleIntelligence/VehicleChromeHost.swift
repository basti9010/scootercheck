import SwiftUI

/// Vehicle-mode shell: one page header per tab content + bottom tab bar.
/// APPROVED tabs never show `DesignPendingBanner` here — Battery stays IN_REVIEW
/// via caption-only copy inside `VehicleBatteryView`.
struct VehicleChromeHost: View {
    @ObservedObject var navigation: AppNavigationCoordinator
    @ObservedObject var dashboardStore: DashboardConfigurationStore
    @ObservedObject var expertStore: ExpertInspectorStore
    @ObservedObject var telemetryRecorder: TelemetryRecorder

    let telemetry: LiveTelemetrySnapshot
    let isLiveTelemetryActive: Bool
    let reading: IntegrityReading
    let result: IntegrityResult?
    let profile: ScooterProfile
    var vehicleName: String? = nil
    var onOpenResult: () -> Void = {}
    var onOpenInvestigate: () -> Void = {}

    @State private var detailsSegment: DetailsSegment = .battery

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
            // Interrupt only — no DesignPendingBanner on APPROVED vehicle chrome.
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
                        configuration: dashboardStore.configuration,
                        profile: profile,
                        vehicleName: vehicleName,
                        reading: reading,
                        isRecording: telemetryRecorder.isRecording,
                        recordingSampleCount: telemetryRecorder.sampleCount,
                        recordingGapCount: telemetryRecorder.gapCount
                    )
                case .geraet:
                    VehicleIdentityView(
                        profile: profile,
                        reading: reading,
                        serialHint: navigation.session.serialHint,
                        isStale: navigation.valuesMarkedStale
                    )
                case .daten:
                    VehicleDatenPlaceholderView(
                        reading: reading,
                        isRecording: telemetryRecorder.isRecording,
                        recordingSampleCount: telemetryRecorder.sampleCount,
                        archivedRecordingCount: telemetryRecorder.archivedSessions.count
                    )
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

            VehicleChromeTabBar(
                selection: Binding(
                    get: { navigation.vehicleTab },
                    set: { navigation.selectVehicle($0) }
                )
            )
        }
        .background(Theme.bg.ignoresSafeArea())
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
