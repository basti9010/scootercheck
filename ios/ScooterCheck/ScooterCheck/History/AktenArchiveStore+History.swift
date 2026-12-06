import Foundation

extension ProtocolHistoryStore {

  // MARK: - Public storage metrics

    var historyEntryCount: Int { entries.count }

    func approximateHistoryStorageBytes() -> Int64 {
        guard let enumerator = fileManager.enumerator(
            at: historyRootURL,
            includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else { return 0 }
        var total: Int64 = 0
        for case let url as URL in enumerator {
            guard let values = try? url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
                  values.isRegularFile == true,
                  let size = values.fileSize
            else { continue }
            total += Int64(size)
        }
        return total
    }

    // MARK: - Akten inventory

    func artifactInventory(for entry: Entry) -> AktenPackInventory {
        let dir = packDirectory(for: entry.protocolNumber)
        return AktenPackClassifier.inventory(directory: dir, protocolNumber: entry.protocolNumber, fileManager: fileManager)
    }

    func verifyPackIntegrity(for entry: Entry) -> AktenIntegrityStatus {
        let dir = packDirectory(for: entry.protocolNumber)
        do {
            let result = try PackIntegrity.verify(directory: dir, fileManager: fileManager)
            return AktenPackClassifier.mapIntegrity(verifyResult: result)
        } catch {
            return AktenPackClassifier.mapIntegrity(error: error)
        }
    }

    func archivedBerichtURL(for entry: Entry) -> URL? {
        existingFileURL(
            for: entry,
            candidates: [
                "\(ProtocolPack.fileBaseName(protocolNumber: entry.protocolNumber))_Bericht.pdf",
                "\(entry.protocolNumber).pdf"
            ],
            validatePDF: true
        )
    }

    func archivedRohdatenURL(for entry: Entry) -> URL? {
        existingFileURL(
            for: entry,
            candidates: [
                "\(ProtocolPack.fileBaseName(protocolNumber: entry.protocolNumber))_Rohdaten.pdf",
                "\(entry.protocolNumber)_raw.pdf"
            ],
            validatePDF: true
        )
    }

    func archivedJSONURL(for entry: Entry) -> URL? {
        existingFileURL(
            for: entry,
            candidates: [
                "\(ProtocolPack.fileBaseName(protocolNumber: entry.protocolNumber))_Daten.json",
                "\(entry.protocolNumber).json"
            ],
            validatePDF: false
        )
    }

    /// Schreibt `reports/Bericht_v<timestamp>.pdf` — lässt archivierte Originale unverändert.
    @discardableResult
    func regenerateBerichtVersion(for entry: Entry) throws -> URL {
        guard let session = loadSession(id: entry.id), let result = session.result else {
            throw HistoryError.missingResult
        }
        let dir = packDirectory(for: entry.protocolNumber)
        let reportsDir = dir.appendingPathComponent("reports", isDirectory: true)
        try fileManager.createDirectory(at: reportsDir, withIntermediateDirectories: true)

        let stamp = Self.berichtVersionStamp()
        let fileName = "Bericht_v\(stamp).pdf"
        let target = reportsDir.appendingPathComponent(fileName)

        let pdfData = try ProtocolPDF.render(session: session, result: result)
        try pdfData.write(to: target, options: .atomic)

        // Versionsspur — Originalbericht bleibt unangetastet.
        let metaURL = reportsDir.appendingPathComponent("report-versions.json")
        var log = AktenReportVersionLog.load(from: metaURL) ?? AktenReportVersionLog(versions: [])
        log.versions.append(
            AktenReportVersionMeta(
                relativePath: "reports/\(fileName)",
                createdAt: Date(),
                fileName: fileName,
                byteCount: pdfData.count,
                isArchivedPrimary: false,
                regenerated: true,
                appVersion: ProtocolPDF.appVersion
            )
        )
        log.save(to: metaURL)

        try sealPack(for: entry)
        applyFileProtection(to: dir)
        return target
    }

    func applyFileProtection(to packDir: URL) {
        var isDir: ObjCBool = false
        guard fileManager.fileExists(atPath: packDir.path, isDirectory: &isDir), isDir.boolValue else {
            return
        }
        // Lokal halten: kein iCloud-Backup der Untersuchungsakten.
        func protect(_ url: URL) {
            var mutable = url
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? mutable.setResourceValues(values)
            try? (url as NSURL).setResourceValue(
                URLFileProtection.completeUntilFirstUserAuthentication,
                forKey: .fileProtectionKey
            )
        }
        protect(packDir)
        if let enumerator = fileManager.enumerator(at: packDir, includingPropertiesForKeys: nil) {
            for case let url as URL in enumerator {
                protect(url)
            }
        }
    }

    // MARK: - Internal paths (History extensions)

    var historyRootURL: URL {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        return appSupport.appendingPathComponent("ScooterCheck/History", isDirectory: true)
    }

    func packDirectory(for protocolNumber: String) -> URL {
        historyRootURL.appendingPathComponent(protocolNumber, isDirectory: true)
    }

    // MARK: - Private helpers

    private func existingFileURL(for entry: Entry, candidates: [String], validatePDF: Bool) -> URL? {
        let dir = packDirectory(for: entry.protocolNumber)
        let pdfMagic = Data("%PDF".utf8)
        for name in candidates {
            let url = dir.appendingPathComponent(name)
            guard fileManager.fileExists(atPath: url.path),
                  let data = try? Data(contentsOf: url),
                  !data.isEmpty
            else { continue }
            if validatePDF, !data.starts(with: pdfMagic) { continue }
            return url
        }
        return nil
    }

    private static func berichtVersionStamp() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.timeZone = TimeZone.current
        f.dateFormat = "yyyyMMdd-HHmmss"
        return f.string(from: Date())
    }
}