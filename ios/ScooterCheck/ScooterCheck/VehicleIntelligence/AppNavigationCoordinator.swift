import Foundation

/// Coordinates General ↔ Vehicle chrome for ScooterCheck 5.0 adaptive navigation.
/// Owns presentation mode only — never constructs a second BleClient.
@MainActor
final class AppNavigationCoordinator: ObservableObject {
    @Published private(set) var session = VehicleSessionState()

    var chromeMode: AppChromeMode { session.chromeMode }
    var generalTab: GeneralTab { session.generalTab }
    var vehicleTab: VehicleTab { session.vehicleTab }
    var valuesMarkedStale: Bool { session.valuesMarkedStale }
    var interruptState: VehicleConnectionInterruptState { session.interruptState }
    var isVehicleChrome: Bool { session.isVehicleChrome }
    var presentsVehicleHost: Bool { session.presentsVehicleHost }
    var suppressVehicleHost: Bool { session.suppressVehicleHost }

    func selectGeneral(_ tab: GeneralTab) {
        let resolved = tab.resolvedVisible
        session.generalTab = resolved
        if session.chromeMode == .general {
            session.previousGeneralTab = resolved
        }
    }

    func selectVehicle(_ tab: VehicleTab) {
        guard session.chromeMode == .vehicle else { return }
        session.vehicleTab = tab
        // Returning to any vehicle tab restores the Live host (clears classic pin).
        session.suppressVehicleHost = false
    }

    func enterVehicleMode(
        profile: ScooterProfile,
        peripheralId: UUID?,
        serialHint: String? = nil,
        at: Date = Date()
    ) {
        session.previousGeneralTab = session.generalTab
        session.chromeMode = .vehicle
        session.vehicleTab = .live
        session.profile = profile
        session.peripheralId = peripheralId
        session.serialHint = serialHint
        session.valuesMarkedStale = false
        session.interruptState = .none
        session.enteredVehicleAt = at
        session.lastLiveAt = at
        session.suppressVehicleHost = false
    }

    /// Keep vehicle session / BLE; show classic Untersuchung/Ergebnis without disconnect.
    func openClassicShellWhileConnected() {
        guard session.chromeMode == .vehicle else { return }
        session.suppressVehicleHost = true
    }

    /// Return to VehicleChromeHost (default Live) without reconnect.
    func resumeVehicleHost(tab: VehicleTab = .live) {
        guard session.chromeMode == .vehicle else { return }
        session.suppressVehicleHost = false
        session.vehicleTab = tab
    }

    /// User-initiated disconnect (menu Trennen / intentional leave).
    func intentionalDisconnect() {
        session.chromeMode = .general
        session.generalTab = session.previousGeneralTab.resolvedVisible
        session.vehicleTab = .live
        session.peripheralId = nil
        session.serialHint = nil
        session.valuesMarkedStale = false
        session.interruptState = .none
        session.lastLiveAt = nil
        session.suppressVehicleHost = false
    }

    /// BLE drop / failed / idle while vehicle chrome was active — keep context, mark stale.
    func handleUnexpectedDisconnect(at: Date = Date()) {
        guard session.chromeMode == .vehicle else { return }
        session.valuesMarkedStale = true
        session.interruptState = .interrupted
        session.lastLiveAt = at
    }

    func offerReconnect() {
        guard session.interruptState == .interrupted else { return }
        session.interruptState = .reconnectOffered
    }

    func markLive(at: Date = Date()) {
        guard session.chromeMode == .vehicle else { return }
        session.valuesMarkedStale = false
        session.interruptState = .none
        session.lastLiveAt = at
    }

    func syncProfile(_ profile: ScooterProfile) {
        session.profile = profile
    }
}
