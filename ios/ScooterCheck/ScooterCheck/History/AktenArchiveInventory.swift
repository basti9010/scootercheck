import Foundation

/// Artefakttypen in einem Protokoll-Pack (keine erfundenen Dateien).
enum AktenArtifactKind: String, CaseIterable, Sendable {
    case sessionJSON
    case pruefberichtPDF
    case datenJSON
    case rohdatenPDF
    case integrityManifest
    case berichtVersion
    case binaryRaw
    case photos

    var germanLabel: String {
        switch self {
        case .sessionJSON: return "Session"
        case .pruefberichtPDF: return "Prüfbericht"
        case .datenJSON: return "Daten"
        case .rohdatenPDF: return "Rohdaten"
        case .integrityManifest: return "Manifest"
        case .berichtVersion: return "Berichtversion"
        case .binaryRaw: return "Binär-Roh"
        case .photos: return "Fotos"
        }
    }
}

/// Vorhanden / fehlend / beschädigt (nur aus Dateisystem + leichte Validierung).
enum AktenArtifactAvailability: Equatable, Sendable {
    case present(relativePath: String, byteCount: Int)
    case missing
    case damaged(relativePath: String, reason: String)

    var isPresent: Bool {
        if case .present = self { return true }
        return false
    }
}

/// Integritätsbewertung des Pack-Verzeichnisses (SHA-256-Manifest).
enum AktenIntegrityStatus: Equatable, Sendable {
    case confirmed
    case alteredOrDamaged
    case notPossible

    var label: String {
        switch self {
        case .confirmed:
            return "Integrität bestätigt"
        case .alteredOrDamaged:
            return "Verändert oder beschädigt"
        case .notPossible:
            return "Prüfung nicht möglich"
        }
    }

    var detail: String {
        switch self {
        case .confirmed:
            return "Alle eingetragenen Dateien stimmen mit dem Manifest überein."
        case .alteredOrDamaged:
            return "Mindestens eine Datei weicht vom Manifest ab oder fehlt."
        case .notPossible:
            return "Kein Manifest oder Pack nicht lesbar."
        }
    }

    /// Hash-Übereinstimmung belegt keine Messauthentizität.
    static let measurementDisclaimer =
        "Hinweis: Übereinstimmende Prüfsummen belegen nur die Unveränderlichkeit der gespeicherten Dateien — nicht die Echtheit der ursprünglichen Messung am Fahrzeug."
}

struct AktenReportVersionMeta: Codable, Equatable, Sendable {
    let relativePath: String
    let createdAt: Date?
    let fileName: String
    let byteCount: Int
    let isArchivedPrimary: Bool
    /// True wenn nachträglich aus Session neu gerendert (nicht Originalempfang).
    let regenerated: Bool
    let appVersion: String?

    init(
        relativePath: String,
        createdAt: Date?,
        fileName: String,
        byteCount: Int,
        isArchivedPrimary: Bool,
        regenerated: Bool = false,
        appVersion: String? = nil
    ) {
        self.relativePath = relativePath
        self.createdAt = createdAt
        self.fileName = fileName
        self.byteCount = byteCount
        self.isArchivedPrimary = isArchivedPrimary
        self.regenerated = regenerated
        self.appVersion = appVersion
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        relativePath = try c.decode(String.self, forKey: .relativePath)
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt)
        fileName = try c.decode(String.self, forKey: .fileName)
        byteCount = try c.decode(Int.self, forKey: .byteCount)
        isArchivedPrimary = try c.decodeIfPresent(Bool.self, forKey: .isArchivedPrimary) ?? false
        regenerated = try c.decodeIfPresent(Bool.self, forKey: .regenerated) ?? false
        appVersion = try c.decodeIfPresent(String.self, forKey: .appVersion)
    }

    private enum CodingKeys: String, CodingKey {
        case relativePath, createdAt, fileName, byteCount, isArchivedPrimary, regenerated, appVersion
    }
}

/// Sidecar für nachträglich erzeugte Berichtsversionen (`reports/report-versions.json`).
struct AktenReportVersionLog: Codable, Equatable, Sendable {
    var versions: [AktenReportVersionMeta]

    static func load(from url: URL) -> AktenReportVersionLog? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(AktenReportVersionLog.self, from: data)
    }

    func save(to url: URL) {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(self) else { return }
        try? data.write(to: url, options: .atomic)
    }
}

/// Inventar eines Pack-Ordners — rein aus vorhandenen Dateien abgeleitet.
struct AktenPackInventory: Equatable, Sendable {
    let protocolNumber: String
    let directoryURL: URL
    let artifacts: [AktenArtifactKind: AktenArtifactAvailability]
    let reportVersions: [AktenReportVersionMeta]
    let photoCount: Int
    let binaryRawPaths: [String]

    func availability(for kind: AktenArtifactKind) -> AktenArtifactAvailability {
        artifacts[kind] ?? .missing
    }
}

enum AktenPackClassifier {
    private static let pdfMagic = Data("%PDF".utf8)

    static func inventory(
        directory: URL,
        protocolNumber: String,
        fileManager: FileManager = .default
    ) -> AktenPackInventory {
        var artifacts: [AktenArtifactKind: AktenArtifactAvailability] = [:]
        for kind in AktenArtifactKind.allCases {
            artifacts[kind] = .missing
        }

        var reportVersions: [AktenReportVersionMeta] = []
        var binaryRawPaths: [String] = []
        var photoCount = 0

        var isDir: ObjCBool = false
        guard fileManager.fileExists(atPath: directory.path, isDirectory: &isDir), isDir.boolValue else {
            return AktenPackInventory(
                protocolNumber: protocolNumber,
                directoryURL: directory,
                artifacts: artifacts,
                reportVersions: [],
                photoCount: 0,
                binaryRawPaths: []
            )
        }

        let base = ProtocolPack.fileBaseName(protocolNumber: protocolNumber)
        let berichtCandidates = [
            "\(base)_Bericht.pdf",
            "\(protocolNumber).pdf"
        ]
        let jsonCandidates = [
            "\(base)_Daten.json",
            "\(protocolNumber).json"
        ]
        let rohCandidates = [
            "\(base)_Rohdaten.pdf",
            "\(protocolNumber)_raw.pdf"
        ]

        artifacts[.sessionJSON] = classifyFile(
            directory: directory,
            name: "session.json",
            fileManager: fileManager,
            validatePDF: false
        )
        artifacts[.integrityManifest] = classifyFile(
            directory: directory,
            name: PackIntegrityManifest.fileName,
            fileManager: fileManager,
            validatePDF: false
        )
        artifacts[.pruefberichtPDF] = firstPresent(
            directory: directory,
            names: berichtCandidates,
            fileManager: fileManager,
            validatePDF: true
        )
        artifacts[.datenJSON] = firstPresent(
            directory: directory,
            names: jsonCandidates,
            fileManager: fileManager,
            validatePDF: false
        )
        artifacts[.rohdatenPDF] = firstPresent(
            directory: directory,
            names: rohCandidates,
            fileManager: fileManager,
            validatePDF: true
        )

        let reportsDir = directory.appendingPathComponent("reports", isDirectory: true)
        if fileManager.fileExists(atPath: reportsDir.path, isDirectory: &isDir), isDir.boolValue {
            if let items = try? fileManager.contentsOfDirectory(
                at: reportsDir,
                includingPropertiesForKeys: [.fileSizeKey, .contentModificationDateKey],
                options: [.skipsHiddenFiles]
            ) {
                for url in items where url.pathExtension.lowercased() == "pdf" {
                    let rel = "reports/\(url.lastPathComponent)"
                    let bytes = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                    let mod = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
                    reportVersions.append(
                        AktenReportVersionMeta(
                            relativePath: rel,
                            createdAt: mod,
                            fileName: url.lastPathComponent,
                            byteCount: bytes,
                            isArchivedPrimary: false,
                            regenerated: true
                        )
                    )
                }
            }
        }
        reportVersions.sort { ($0.createdAt ?? .distantPast) > ($1.createdAt ?? .distantPast) }
        artifacts[.berichtVersion] = reportVersions.isEmpty ? .missing : .present(
            relativePath: reportVersions.first?.relativePath ?? "reports/",
            byteCount: reportVersions.reduce(0) { $0 + $1.byteCount }
        )

        let photosDir = directory.appendingPathComponent("photos", isDirectory: true)
        if fileManager.fileExists(atPath: photosDir.path, isDirectory: &isDir), isDir.boolValue,
           let photos = try? fileManager.contentsOfDirectory(at: photosDir, includingPropertiesForKeys: nil) {
            photoCount = photos.filter { !$0.lastPathComponent.hasSuffix("_thumb.jpg") }.count
            artifacts[.photos] = photoCount > 0
                ? .present(relativePath: "photos/", byteCount: photoCount)
                : .missing
        }

        if let rootItems = try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) {
            for url in rootItems {
                let name = url.lastPathComponent.lowercased()
                if name.hasSuffix(".bin") || name.hasSuffix(".raw") || name.contains("rohdaten") && name.hasSuffix(".dat") {
                    binaryRawPaths.append(url.lastPathComponent)
                }
            }
        }
        if !binaryRawPaths.isEmpty {
            artifacts[.binaryRaw] = .present(relativePath: binaryRawPaths[0], byteCount: binaryRawPaths.count)
        }

        return AktenPackInventory(
            protocolNumber: protocolNumber,
            directoryURL: directory,
            artifacts: artifacts,
            reportVersions: reportVersions,
            photoCount: photoCount,
            binaryRawPaths: binaryRawPaths.sorted()
        )
    }

    static func mapIntegrity(verifyResult: PackIntegrity.VerifyResult) -> AktenIntegrityStatus {
        verifyResult.ok ? .confirmed : .alteredOrDamaged
    }

    static func mapIntegrity(error: Error) -> AktenIntegrityStatus {
        .notPossible
    }

    // MARK: - Private

    private static func firstPresent(
        directory: URL,
        names: [String],
        fileManager: FileManager,
        validatePDF: Bool
    ) -> AktenArtifactAvailability {
        for name in names {
            let state = classifyFile(
                directory: directory,
                name: name,
                fileManager: fileManager,
                validatePDF: validatePDF
            )
            if state != .missing {
                return state
            }
        }
        return .missing
    }

    private static func classifyFile(
        directory: URL,
        name: String,
        fileManager: FileManager,
        validatePDF: Bool
    ) -> AktenArtifactAvailability {
        let url = directory.appendingPathComponent(name)
        guard fileManager.fileExists(atPath: url.path) else { return .missing }
        guard let data = try? Data(contentsOf: url) else {
            return .damaged(relativePath: name, reason: "Nicht lesbar")
        }
        if data.isEmpty {
            return .damaged(relativePath: name, reason: "Leere Datei")
        }
        if validatePDF, !data.starts(with: pdfMagic) {
            return .damaged(relativePath: name, reason: "Kein gültiges PDF")
        }
        return .present(relativePath: name, byteCount: data.count)
    }
}