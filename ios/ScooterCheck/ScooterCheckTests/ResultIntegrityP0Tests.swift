import XCTest
@testable import ScooterCheck

/// P0 RESULT VIEW · DATA INTEGRITY · VEHICLE RECOGNITION
/// Gate-IDs als Testnamen — nur nachgewiesene Logik (kein iPhone-Device-Claim).
@MainActor
final class ResultIntegrityP0Tests: XCTestCase {

    // MARK: - Temperature parser (BATTERY_TEMPERATURE_*)

    func testBatteryTemperatureRawMappingOffset20StillWorks() {
        // DarknessBot-Fixture: [45, 48] → 25 °C / 28 °C via byte−20
        let data = Data([45, 48, 0, 0])
        let detailed = DiagnosticMap.decodeBmsTempDetailed(data)
        XCTAssertEqual(detailed?.celsius ?? -1, 25, accuracy: 0.1)
        XCTAssertEqual(detailed?.method, .offsetMinus20)
        XCTAssertEqual(DiagnosticMap.decodeBmsTempC(data) ?? -1, 25, accuracy: 0.1)
    }

    func testBatteryTemperatureAbsoluteByteWhenOffsetLooksCold() throws {
        // Feldbeobachtung: Rohbyte 24 → früher fälschlich 4,0 °C (24−20); Absolutbyte 24 °C.
        let data = Data([24, 0])
        let detailed = try XCTUnwrap(DiagnosticMap.decodeBmsTempDetailed(data))
        XCTAssertEqual(detailed.celsius, 24, accuracy: 0.1)
        XCTAssertEqual(detailed.method, .absoluteByte)
        XCTAssertEqual(detailed.confidence, .uncertain)
        XCTAssertFalse(detailed.note.isEmpty)
        XCTAssertEqual(DiagnosticMap.decodeBmsTempC(data) ?? -1, 24, accuracy: 0.1)
    }

    func testBatteryTemperatureProvenanceIncludesRawHex() throws {
        let data = Data([24, 0, 0xAB])
        let detailed = try XCTUnwrap(DiagnosticMap.decodeBmsTempDetailed(data))
        XCTAssertFalse(detailed.rawHex.isEmpty)
    }

    func testTemperatureUncertaintyWhenBatteryFarFromMcu() {
        var reading = IntegrityReading()
        reading.serialDisplay = "1CGBF2531C0999"
        reading.bleStack = BleStack.ninebotEnc2.rawValue
        reading.batteryTempC = 4.0
        reading.mcuTempC = 26.0
        let result = IntegrityAnalyzer.analyze(reading: reading, profile: .maxG3D)
        let battery = result.facts.first { $0.id == "temp.battery" }
        XCTAssertEqual(battery?.status, .nichtFeststellbar)
        XCTAssertEqual(battery?.bewertung, "Messwert nicht verifiziert")
        XCTAssertTrue(battery?.erlaeuterung.contains("MCU") == true)
    }

    func testTemperatureNormalWhenBatteryNearMcu() {
        var reading = IntegrityReading()
        reading.serialDisplay = "1CGBF2531C0888"
        reading.bleStack = BleStack.ninebotEnc2.rawValue
        reading.batteryTempC = 24.0
        reading.mcuTempC = 26.0
        let result = IntegrityAnalyzer.analyze(reading: reading, profile: .maxG3D)
        let battery = result.facts.first { $0.id == "temp.battery" }
        XCTAssertEqual(battery?.status, .regelkonform)
        XCTAssertEqual(battery?.bewertung, "Normal")
    }

    // MARK: - Assignment field integrity (ASSIGNMENT_*)

    func testAssignmentFieldsStayIndependentAfterSanitize() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Berlin")!
        let birth = cal.date(from: DateComponents(year: 1988, month: 3, day: 4))!
        let subject = ProtocolSubject(
            lastName: "Neukirch",
            firstName: "Alex",
            birthDate: birth,
            licensePlate: "905YFI"
        ).sanitized()
        XCTAssertEqual(subject.lastName, "Neukirch")
        XCTAssertEqual(subject.firstName, "Alex")
        XCTAssertEqual(subject.licensePlate, "905YFI")
        XCTAssertEqual(cal.component(.year, from: try XCTUnwrap(subject.birthDate)), 1988)
        // summaryLine darf Geburtsdatum formatieren — aber nicht als Binding-Ersatz dienen.
        let line = try XCTUnwrap(subject.summaryLine)
        XCTAssertTrue(line.contains("Alex Neukirch"))
        XCTAssertTrue(line.contains("905YFI"))
        XCTAssertFalse(line.hasPrefix("Neukirch")) // Vorname zuerst in displayName
    }

    func testAssignmentDateNotConfusedWithName() throws {
        let subject = ProtocolSubject(
            lastName: "Mustermann",
            firstName: nil,
            birthDate: nil,
            licensePlate: "B-AB 1"
        ).sanitized()
        XCTAssertNil(subject.birthDate)
        XCTAssertEqual(subject.lastName, "Mustermann")
        // Ohne Geburtsdatum enthält summary nur Name/Kennzeichen — UI darf das nicht unter „Geburtsdatum“ zeigen.
        let line = try XCTUnwrap(subject.summaryLine)
        XCTAssertTrue(line.contains("Mustermann"))
        XCTAssertFalse(line.contains("1988"))
    }

    func testCheckSessionSubjectRoundTripPreservesFields() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Berlin")!
        let birth = cal.startOfDay(for: cal.date(from: DateComponents(year: 1991, month: 7, day: 15))!)
        let subject = ProtocolSubject(
            lastName: "Schmidt",
            firstName: "Lea",
            birthDate: birth,
            licensePlate: "M-SC 42"
        )
        var reading = IntegrityReading()
        reading.serialDisplay = "1EFHE2515C0440"
        reading.bleStack = BleStack.ninebotEnc2.rawValue
        reading.fwMcu = "1.2.3"
        let result = IntegrityAnalyzer.analyze(reading: reading, profile: .ninebotF3D)
        var session = CheckSession(
            id: result.sessionId,
            profile: .ninebotF3D,
            reading: reading,
            result: result,
            subject: subject
        )
        session.protocolNumber = "SC-P0-ASSIGN-\(UUID().uuidString.prefix(8))"

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(session)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let decoded = try decoder.decode(CheckSession.self, from: data)
        XCTAssertEqual(decoded.subject.lastName, "Schmidt")
        XCTAssertEqual(decoded.subject.firstName, "Lea")
        XCTAssertEqual(decoded.subject.licensePlate, "M-SC 42")
        XCTAssertNotNil(decoded.subject.birthDate)
        XCTAssertEqual(cal.component(.day, from: try XCTUnwrap(decoded.subject.birthDate)), 15)
    }

    // MARK: - Save + recognition (SAVE_* / KNOWN_*)

    func testSavePersistenceAndSuggestedSubjectAutofill() throws {
        let serial = "1CGBP0\(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(8))XX"
        var reading = IntegrityReading()
        reading.serialDisplay = serial
        reading.bleStack = BleStack.ninebotEnc2.rawValue
        reading.fwMcu = "1.5.0"
        reading.speedLimitKmh = 20
        let analyzed = IntegrityAnalyzer.analyze(reading: reading, profile: .maxG3D)
        let subject = ProtocolSubject(
            lastName: "Autofill",
            firstName: "Test",
            birthDate: nil,
            licensePlate: "P0-TEST"
        ).sanitized()
        var sessionA = CheckSession(
            id: analyzed.sessionId,
            profile: .maxG3D,
            reading: reading,
            result: analyzed,
            subject: subject
        )
        sessionA.protocolNumber = "SC-P0-A-\(UUID().uuidString.prefix(8))"

        let history = ProtocolHistoryStore.shared
        defer {
            history.delete(id: sessionA.id)
            // session B falls angelegt
        }

        _ = try history.save(sessionA, scannedDevice: nil)
        XCTAssertTrue(history.entries.contains { $0.id == sessionA.id })

        let suggested = try XCTUnwrap(history.suggestedSubjectForNewInvestigation(serial: serial))
        XCTAssertEqual(suggested.subject.lastName, "Autofill")
        XCTAssertEqual(suggested.subject.firstName, "Test")
        XCTAssertEqual(suggested.subject.licensePlate, "P0-TEST")
        XCTAssertTrue(suggested.provenance.contains("Zuordnung aus vorheriger Untersuchung übernommen"))
        XCTAssertTrue(suggested.provenance.contains(sessionA.protocolNumber))

        // Untersuchung B: neue Session-ID, gleiche SN — Autofill, Historie A unverändert.
        var readingB = reading
        readingB.speedLimitKmh = 20
        let analyzedB = IntegrityAnalyzer.analyze(reading: readingB, profile: .maxG3D)
        var sessionB = CheckSession(
            id: analyzedB.sessionId,
            profile: .maxG3D,
            reading: readingB,
            result: analyzedB,
            subject: suggested.subject
        )
        sessionB.protocolNumber = "SC-P0-B-\(UUID().uuidString.prefix(8))"
        sessionB.subject.firstName = "Geaendert"
        _ = try history.save(sessionB, scannedDevice: nil)
        defer { history.delete(id: sessionB.id) }

        let reloadedA = try XCTUnwrap(history.loadSession(id: sessionA.id))
        XCTAssertEqual(reloadedA.subject.firstName, "Test", "Historische Untersuchung darf nicht überschrieben werden")
        let reloadedB = try XCTUnwrap(history.loadSession(id: sessionB.id))
        XCTAssertEqual(reloadedB.subject.firstName, "Geaendert")
        XCTAssertNotEqual(sessionA.id, sessionB.id)
    }

    func testConflictingAssignmentsDoNotAutofill() async throws {
        let serial = "1CGBCF\(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(8))YY"
        func makeSession(name: String, plate: String) throws -> CheckSession {
            var reading = IntegrityReading()
            reading.serialDisplay = serial
            reading.bleStack = BleStack.ninebotEnc2.rawValue
            reading.fwMcu = "1.0.0"
            let analyzed = IntegrityAnalyzer.analyze(reading: reading, profile: .maxG3D)
            var session = CheckSession(
                id: analyzed.sessionId,
                profile: .maxG3D,
                reading: reading,
                result: analyzed,
                subject: ProtocolSubject(lastName: name, licensePlate: plate).sanitized()
            )
            session.protocolNumber = "SC-P0-C-\(UUID().uuidString.prefix(8))"
            _ = try ProtocolHistoryStore.shared.save(session, scannedDevice: nil)
            return session
        }
        let a = try makeSession(name: "PersonA", plate: "AA-1")
        try await Task.sleep(nanoseconds: 50_000_000)
        let b = try makeSession(name: "PersonB", plate: "BB-2")
        defer {
            ProtocolHistoryStore.shared.delete(ids: [a.id, b.id])
        }

        let resolution = ProtocolHistoryStore.shared.resolvePriorAssignment(forSerial: serial)
        if case .conflicting(let list) = resolution {
            XCTAssertGreaterThanOrEqual(list.count, 2)
        } else {
            XCTFail("Erwartete widersprüchliche Zuordnungen, got \(resolution)")
        }
        XCTAssertNil(ProtocolHistoryStore.shared.suggestedSubjectForNewInvestigation(serial: serial))
    }

    func testShortSerialDoesNotTriggerAutofill() {
        XCTAssertNil(ProtocolHistoryStore.shared.suggestedSubjectForNewInvestigation(serial: "ABC"))
        XCTAssertEqual(
            ProtocolHistoryStore.shared.resolvePriorAssignment(forSerial: nil),
            .none
        )
    }

    func testModelMatchAloneIsNotVehicleIdentity() {
        // Nur Profilgleichheit ohne SN → keine PriorAssignment-Auflösung.
        XCTAssertEqual(
            ProtocolHistoryStore.shared.resolvePriorAssignment(forSerial: "SHORT"),
            .none
        )
    }

    // MARK: - Navigation / header contract (static source checks)

    func testResultSubpagesDoNotDuplicatePageTitleWithNavTitle() throws {
        let url = try XCTUnwrap(
            Bundle.main.url(forResource: "ResultInvestigationViews", withExtension: "swift")
            ?? findSourceFile("ResultInvestigationViews.swift")
        )
        let source = try String(contentsOf: url, encoding: .utf8)
        // Nach Fix: ResultFindingsListView / ResultExtendedHubView ohne PageTitle-Duplikat.
        XCTAssertFalse(
            source.contains("PageTitle(text: \"Technische Befunde\")"),
            "RESULT_HEADER_NO_OVERLAP: kein doppeltes PageTitle neben navigationTitle"
        )
        XCTAssertFalse(
            source.contains("PageTitle(text: \"Erweiterte technische Daten\")"),
            "RESULT_HEADER_NO_OVERLAP: Extended Hub ohne PageTitle"
        )
        XCTAssertTrue(source.contains("scootCompactNavigationBar(\"Erweiterte technische Daten\")"))
        XCTAssertTrue(source.contains("scootCompactNavigationBar(\"Technische Befunde\")"))
    }

    private func findSourceFile(_ name: String) -> URL? {
        let fm = FileManager.default
        let cwd = URL(fileURLWithPath: fm.currentDirectoryPath)
        let candidates = [
            cwd.appendingPathComponent("ScooterCheck/\(name)"),
            cwd.appendingPathComponent("ios/ScooterCheck/ScooterCheck/Integrity/\(name)"),
            cwd.appendingPathComponent("ScooterCheck/Integrity/\(name)")
        ]
        for url in candidates where fm.fileExists(atPath: url.path) {
            return url
        }
        // Walk up from #filePath
        var dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        for _ in 0..<6 {
            let hit = dir.appendingPathComponent("ScooterCheck/Integrity/\(name)")
            if fm.fileExists(atPath: hit.path) { return hit }
            dir.deleteLastPathComponent()
        }
        return nil
    }
}
