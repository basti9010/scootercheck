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

    func selectGeneral(_ tab: GeneralTab) {
        session.generalTab = tab
        if session.chromeMode == .general {
            session.previousGeneralTab = tab
        }
    }

    func selectVehicle(_ tab: VehicleTab) {
        guard session.chromeMode == .vehicle else { return }
        session.vehicleTab = tab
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
    }

    /// User-initiated disconnect (menu Trennen / intentional leave).
    func intentionalDisconnect() {
        session.chromeMode = .general
        session.generalTab = session.previousGeneralTab
        session.vehicleTab = .live
        session.peripheralId = nil
        session.serialHint = nil
        session.valuesMarkedStale = false
        session.interruptState = .none
        session.lastLiveAt = nil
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
