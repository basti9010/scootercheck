import XCTest
@testable import ScooterCheck

final class FAQCatalogTests: XCTestCase {
    func testRequiredCategoriesPresent() {
        let ids = Set(FAQCatalog.categories.map(\.id))
        var needed = [
            "verstehen", "fahrzeuge", "grundlagen", "finden", "tuning", "auslesen",
            "register", "bewertungen", "grenzen", "haeufige",
        ]
        if AppFeatureFlags.pedelecAuslesenVisible {
            needed.insert("pedelec", at: 4)
        } else {
            XCTAssertFalse(ids.contains("pedelec"))
        }
        for id in needed {
            XCTAssertTrue(ids.contains(id), "missing category \(id)")
        }
        let order = FAQCatalog.categories.map(\.id)
        guard let verstehen = order.firstIndex(of: "verstehen"),
              let fahrzeuge = order.firstIndex(of: "fahrzeuge"),
              let grundlagen = order.firstIndex(of: "grundlagen"),
              let finden = order.firstIndex(of: "finden") else {
            return XCTFail("verstehen/fahrzeuge/grundlagen/finden missing")
        }
        XCTAssertEqual(fahrzeuge, verstehen + 1)
        XCTAssertEqual(grundlagen, fahrzeuge + 1)
        XCTAssertEqual(finden, grundlagen + 1)
        if AppFeatureFlags.pedelecAuslesenVisible {
            guard let pedelec = order.firstIndex(of: "pedelec") else {
                return XCTFail("pedelec missing")
            }
            XCTAssertEqual(pedelec, finden + 1)
        }
    }

    func testSupportedVehicleTypesFromRealCatalog() {
        let fahrzeuge = FAQCatalog.categories.first { $0.id == "fahrzeuge" }
        XCTAssertEqual(fahrzeuge?.title, "Fahrzeuge")
        XCTAssertEqual(fahrzeuge?.symbolName, "list.bullet.rectangle")
        let item = fahrzeuge?.items.first { $0.id == "fahrzeugtypen" }
        XCTAssertEqual(item?.question, "Unterstützte Fahrzeugtypen")
        XCTAssertNotNil(item)
        guard let item else { return }

        let text = item.searchableText
        // Every real family title must appear; no invented catalog filler.
        for family in ScooterFamily.allCases {
            XCTAssertTrue(text.contains(FAQCatalog.normalizeSearch(family.title)), "missing \(family.title)")
            XCTAssertTrue(text.contains(FAQCatalog.normalizeSearch(family.manufacturer)), "missing \(family.manufacturer)")
            XCTAssertTrue(text.contains(FAQCatalog.normalizeSearch(family.readoutSummary)), "missing readout for \(family.rawValue)")
            XCTAssertTrue(text.contains(FAQCatalog.normalizeSearch(family.supportNote)), "missing supportNote for \(family.rawValue)")
            for profile in ScooterProfile.profiles(in: family) {
                XCTAssertTrue(
                    text.contains(FAQCatalog.normalizeSearch(profile.shortLabel)),
                    "missing profile \(profile.rawValue)"
                )
            }
        }
        XCTAssertFalse(text.contains("navee"))
        XCTAssertFalse(text.contains("soflow"))
        XCTAssertFalse(text.contains("electric scooter 5"))

        for query in ["Unterstützte Fahrzeugtypen", "Ninebot", "Xiaomi", "Max G3", "ZT3"] {
            let hits = FAQCatalog.filtered(query: query)
            XCTAssertTrue(
                hits.contains(where: { $0.id == "fahrzeuge" }),
                "fahrzeuge missing for \(query)"
            )
        }
    }

    func testManufacturerGroupingCoversAllFamilies() {
        let grouped = ScooterFamily.groupedByManufacturer
        let flat = grouped.flatMap(\.families)
        XCTAssertEqual(Set(flat.map(\.rawValue)), Set(ScooterFamily.allCases.map(\.rawValue)))
        XCTAssertEqual(flat.count, ScooterFamily.allCases.count)
        XCTAssertTrue(grouped.map(\.manufacturer).contains("Ninebot"))
        XCTAssertTrue(grouped.map(\.manufacturer).contains("Xiaomi"))
        XCTAssertTrue(grouped.map(\.manufacturer).contains("Segway"))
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
