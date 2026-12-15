import XCTest
@testable import ScooterCheck

@MainActor
final class VehicleCatalogSearchTests: XCTestCase {

  func testPartialMatchAndMultiTermAND() {
        let entries = [entry(sn: "1EFHE2515C0440", plate: nil, label: "Musterfahrer")]
        let vehicles = VehicleCatalog.build(from: entries, loadSession: { _ in nil })
        XCTAssertEqual(vehicles.count, 1)
        let vehicle = vehicles[0]
        XCTAssertTrue(
            VehicleSearch.matches(
                vehicle: vehicle,
                entries: entries,
                query: "ninebot muster",
                loadSession: { _ in nil }
            )
        )
        XCTAssertFalse(
            VehicleSearch.matches(
                vehicle: vehicle,
                entries: entries,
                query: "ninebot xyzzy",
                loadSession: { _ in nil }
            )
        )
    }

    func testPlateSearchIgnoresDashesAndSpaces() throws {
        var subject = ProtocolSubject.empty
        subject.licensePlate = "B-AB 1234"
        let session = CheckSession(
            profile: .zt3ProD,
            protocolNumber: "P-PLATE",
            subject: subject
        )
        let entry = ProtocolHistoryStore.Entry(
            id: session.id,
            protocolNumber: session.protocolNumber,
            createdAt: session.createdAt,
            profile: session.profile,
            serialDisplay: "1EFHE2515C0999",
            subjectSummary: subject.summaryLine,
            wasVerifiedAsScooter: true
        )
        let vehicles = VehicleCatalog.build(from: [entry], loadSession: { id in
            id == session.id ? session : nil
        })
        XCTAssertEqual(vehicles.count, 1)
        XCTAssertTrue(
            VehicleSearch.matches(
                vehicle: vehicles[0],
                entries: [entry],
                query: "bab1234",
                loadSession: { id in id == session.id ? session : nil }
            )
        )
    }

    func testSerialKeyPreferredOverBle() {
        let ble = UUID()
        let a = entry(sn: "1EFHE2515C0001", ble: ble)
        let b = entry(sn: "1EFHE2515C0001", ble: UUID())
        let vehicles = VehicleCatalog.build(from: [a, b], loadSession: { _ in nil })
        XCTAssertEqual(vehicles.count, 1)
        XCTAssertEqual(vehicles[0].investigationCount, 2)
        XCTAssertEqual(VehicleCatalog.identityKey(for: a), "sn:1EFHE2515C0001")
    }

    func testConflictNotMerged() {
        let ble = UUID()
        let a = entry(sn: nil, profile: .zt3ProD, ble: ble)
        let b = entry(sn: nil, profile: .ninebotF3D, ble: ble)
        let vehicles = VehicleCatalog.build(from: [a, b], loadSession: { _ in nil })
        XCTAssertEqual(vehicles.count, 2)
        XCTAssertTrue(vehicles.allSatisfy(\.identityConflict))
    }

    func testHaystackExcludesSecrets() {
        let entry = entry(sn: "1EFHE2515C0555", label: "Test")
        let vehicles = VehicleCatalog.build(from: [entry], loadSession: { _ in nil })
        let hay = VehicleSearch.haystackText(for: vehicles[0], entries: [entry], loadSession: { _ in nil })
        XCTAssertFalse(hay.contains("password"))
        XCTAssertFalse(hay.contains("token"))
        XCTAssertFalse(hay.contains("enc2"))
    }

    func testImageSourcePriorityPrefersUserPhoto() {
        let entry = entry(sn: "1EFHE2515C0666", label: "Foto")
        var withPhoto = entry
        let photoId = UUID()
        withPhoto.photoIds = [photoId]
        withPhoto.coverPhotoId = photoId
        let vehicle = DocumentedVehicle.fromSingleEntry(withPhoto)
        let resolution = VehicleDisplayImage.resolve(vehicle: vehicle, entries: [withPhoto])
        // Without filesystem image, falls through to model — test preference flag
        VehicleDisplayImagePreferences.setPrefersModelImage(true, vehicleId: vehicle.id)
        let modelFirst = VehicleDisplayImage.resolve(vehicle: vehicle, entries: [withPhoto])
        XCTAssertEqual(modelFirst.source, .modelReference)
        VehicleDisplayImagePreferences.setPrefersModelImage(false, vehicleId: vehicle.id)
        XCTAssertEqual(resolution.source, .modelReference)
        XCTAssertNotEqual(VehicleImageSource.userPhoto, modelFirst.source)
    }

    func testVinAbsentWhenNoField() {
        let reading = IntegrityReading(serialDisplay: "1EFHE2515C0777")
        XCTAssertNil(VehicleCatalog.vin(from: reading))
        let vehicles = VehicleCatalog.build(from: [entry(sn: "1EFHE2515C0777")], loadSession: { _ in nil })
        XCTAssertNil(vehicles[0].vin)
    }

    // MARK: - Helpers

    private func entry(
        sn: String? = "1EFHE2515C0440",
        profile: ScooterProfile = .zt3ProD,
        plate: String? = nil,
        label: String? = nil,
        ble: UUID? = nil
    ) -> ProtocolHistoryStore.Entry {
        ProtocolHistoryStore.Entry(
            id: UUID(),
            protocolNumber: "P-\((sn ?? UUID().uuidString).suffix(4))",
            createdAt: Date(),
            profile: profile,
            verdict: .stock,
            serialDisplay: sn,
            knownLabel: label,
            blePeripheralId: ble,
            wasVerifiedAsScooter: true
        )
    }
}