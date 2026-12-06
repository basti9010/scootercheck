import XCTest
@testable import ScooterCheck

final class FAQCatalogTests: XCTestCase {
    func testRequiredCategoriesPresent() {
        let ids = Set(FAQCatalog.categories.map(\.id))
        var needed = [
            "verstehen", "grundlagen", "tuning", "auslesen",
            "register", "bewertungen", "grenzen", "haeufige",
        ]
        if AppFeatureFlags.anyFindModuleEnabled {
            needed.insert("finden", at: 2)
        } else {
            XCTAssertFalse(ids.contains("finden"), "Finden-FAQ muss bei deaktiviertem Modul ausgeblendet sein")
        }
        if AppFeatureFlags.pedelecAuslesenVisible {
            let idx = needed.firstIndex(of: "tuning") ?? needed.count
            needed.insert("pedelec", at: idx)
        } else {
            XCTAssertFalse(ids.contains("pedelec"))
        }
        for id in needed {
            XCTAssertTrue(ids.contains(id), "missing category \(id)")
        }
        let order = FAQCatalog.categories.map(\.id)
        guard let grundlagen = order.firstIndex(of: "grundlagen") else {
            return XCTFail("grundlagen missing")
        }
        if AppFeatureFlags.anyFindModuleEnabled {
            guard let finden = order.firstIndex(of: "finden") else {
                return XCTFail("finden missing")
            }
            XCTAssertEqual(finden, grundlagen + 1)
        }
    }

    func testPedelecSearchHits() {
        guard AppFeatureFlags.pedelecAuslesenVisible else {
            XCTAssertFalse(FAQCatalog.categories.contains(where: { $0.id == "pedelec" }))
            XCTAssertTrue(FAQCatalog.filtered(query: "Pedelec auslesen").isEmpty)
            return
        }
        for query in ["Pedelec", "Pedelec auslesen", "eBike", "Bosch", "Ghost", "RIOT", "Kiox", "Performance Line CX", "GATT"] {
            let hits = FAQCatalog.filtered(query: query)
            XCTAssertFalse(hits.isEmpty, "no hits for \(query)")
            XCTAssertTrue(
                hits.contains(where: { $0.id == "pedelec" }),
                "pedelec category missing for \(query)"
            )
        }
        let pedelec = FAQCatalog.categories.first { $0.id == "pedelec" }
        XCTAssertEqual(pedelec?.title, "Pedelec auslesen")
        XCTAssertEqual(pedelec?.symbolName, "bicycle")
        let ids = Set(pedelec?.items.map(\.id) ?? [])
        for needed in ["pedelec-was", "pedelec-tuning", "pedelec-ghost"] {
            XCTAssertTrue(ids.contains(needed), "missing \(needed)")
        }
    }

    func testScooterFindenSearchHits() {
        guard AppFeatureFlags.anyFindModuleEnabled else {
            XCTAssertFalse(FAQCatalog.categories.contains(where: { $0.id == "finden" }))
            // Spezifische Finden-Queries liefern keine Treffer in der produktiven FAQ.
            for query in ["E-Scooter finden", "Geräte-Wächter", "Signal-Finder", "Heatmap", "Radar"] {
                let hits = FAQCatalog.filtered(query: query)
                XCTAssertFalse(
                    hits.contains(where: { $0.id == "finden" }),
                    "deaktiviertes Finden darf nicht in FAQ-Treffern erscheinen (\(query))"
                )
            }
            return
        }
        for query in [
            "E-Scooter finden", "Scooter finden", "finden", "Suche", "Ortung", "Standort", "Entfernung",
            "Signal", "RSSI", "Radar", "Signal-Finder", "Geräte-Wächter", "Wächter",
            "Gerät aufspüren", "Heatmap", "Live", "Shelly", "auslesen", "E-Scooter auslesen",
            "Scooter suchen", "Alle BLE", "nicht gefunden",
        ] {
            let hits = FAQCatalog.filtered(query: query)
            XCTAssertFalse(hits.isEmpty, "no hits for \(query)")
            XCTAssertTrue(
                hits.contains(where: { $0.id == "finden" }),
                "finden category missing for \(query)"
            )
        }
        let finden = FAQCatalog.categories.first { $0.id == "finden" }
        XCTAssertGreaterThanOrEqual(finden?.items.count ?? 0, 9)
        XCTAssertEqual(finden?.symbolName, "magnifyingglass")
        let ids = Set(finden?.items.map(\.id) ?? [])
        for needed in [
            "finden-was", "finden-radar",
            "finden-waechter", "finden-signal-finder",
            "finden-geraeteaktionen",
        ] {
            XCTAssertTrue(ids.contains(needed), "missing \(needed)")
        }
        XCTAssertFalse(ids.contains("finden-geraetesuche"))
    }

    func testItemsHaveContent() {
        for category in FAQCatalog.categories {
            XCTAssertFalse(category.items.isEmpty, category.id)
            for item in category.items {
                XCTAssertFalse(item.question.isEmpty)
                XCTAssertFalse(item.segments.isEmpty, item.id)
            }
        }
    }

    func testSearchFindsSoftUnlock() {
        let hits = FAQCatalog.filtered(query: "Soft Unlock")
        XCTAssertFalse(hits.isEmpty)
        let questions = hits.flatMap(\.items).map(\.question)
        XCTAssertTrue(questions.contains(where: { $0.localizedCaseInsensitiveContains("Soft Unlock") }))
    }

    func testSearchFindsEinstellungenAndSchriftgroesse() {
        for query in ["Einstellungen", "Schriftgröße", "Schriftgroesse", "Menü"] {
            let hits = FAQCatalog.filtered(query: query)
            XCTAssertFalse(hits.isEmpty, "no hits for \(query)")
        }
        let ids = Set(FAQCatalog.categories.flatMap(\.items).map(\.id))
        XCTAssertTrue(ids.contains("menue"))
        XCTAssertTrue(ids.contains("einstellungen-schrift"))
    }

    func testSearchEmptyReturnsAll() {
        XCTAssertEqual(
            FAQCatalog.filtered(query: "   ").count,
            FAQCatalog.categories.count
        )
    }

    func testSoftUnlockSettingsStillAvailable() {
        // Detection-/Settings-Modell bleibt; nur der Menüpunkt wurde entfernt.
        XCTAssertTrue(SoftUnlockSettings.isEnabledSnapshot())
        XCTAssertGreaterThan(SoftUnlockSettings.thresholdKmhSnapshot(), 0)
    }
}
