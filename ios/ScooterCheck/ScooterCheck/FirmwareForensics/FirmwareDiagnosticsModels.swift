import Foundation
import SwiftUI

// MARK: - Grade vocabulary (Cycle 11)

/// Epistemic grades for server diagnostics.
/// CONFIGURED ≠ AVAILABLE ≠ VERIFIED ≠ FAILED ≠ UNKNOWN.
/// Flags alone never equal VERIFIED / END_TO_END_VERIFIED.
enum FirmwareDiagnosticsGrade: String, Equatable, Codable, Sendable, CaseIterable {
    case configured = "CONFIGURED"
    case available = "AVAILABLE"
    case verified = "VERIFIED"
    case endToEndVerified = "END_TO_END_VERIFIED"
    case failed = "FAILED"
    case unknown = "UNKNOWN"
    case notConfigured = "NOT_CONFIGURED"
    case routeMissing = "ROUTE_MISSING"
    case degraded = "DEGRADED"

    /// Parse wire / JSON strings; unknown tokens → `.unknown`.
    static func parse(_ raw: String?) -> FirmwareDiagnosticsGrade {
        guard let raw else { return .unknown }
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            .replacingOccurrences(of: "-", with: "_")
            .replacingOccurrences(of: " ", with: "_")
        switch t {
        case "CONFIGURED": return .configured
        case "AVAILABLE": return .available
        case "VERIFIED": return .verified
        case "END_TO_END_VERIFIED", "E2E_VERIFIED", "ENDTOENDVERIFIED":
            return .endToEndVerified
        case "FAILED", "ERROR", "FAIL": return .failed
        case "NOT_CONFIGURED", "NOTCONFIGURED", "UNCONFIGURED":
            return .notConfigured
        case "ROUTE_MISSING", "ROUTEMISSING", "NOT_FOUND", "404":
            return .routeMissing
        case "DEGRADED", "LIMITED", "PARTIAL":
            return .degraded
        case "UNKNOWN", "UNAVAILABLE", "NOT_ASSESSED", "NOT_CHECKED", "":
            return .unknown
        default: return .unknown
        }
    }

    var token: String { rawValue }

    var labelDE: String {
        switch self {
        // Blau — Installation/Konfiguration erkannt, KEIN Funktionstest
        case .configured: return "Bereit"
        case .available: return "Bereit"
        // Grün — nur nach bestandenem Funktionstest
        case .verified: return "Funktionsfähig"
        case .endToEndVerified: return "Funktionsfähig"
        case .failed: return "Fehler"
        // Gelb — nicht geprüft
        case .unknown: return "Nicht geprüft"
        // Orange — eingeschränkt
        case .degraded: return "Eingeschränkt"
        case .notConfigured: return "Nicht konfiguriert"
        // Grau — nicht erreichbar
        case .routeMissing: return "Nicht erreichbar"
        }
    }

    /// Semantic UI colors (spec): green=functional, blue=ready, yellow=unchecked,
    /// orange=limited, red=error, grey=unreachable. Never green without VERIFIED.
    var color: Color {
        switch self {
        case .endToEndVerified, .verified:
            return Color(red: 0.32, green: 0.78, blue: 0.48)
        case .configured, .available:
            return Color(red: 0.35, green: 0.62, blue: 0.92)
        case .unknown:
            return Theme.warn
        case .degraded, .notConfigured:
            return Theme.hintOrange
        case .failed:
            return Theme.danger
        case .routeMissing:
            return Theme.textMuted
        }
    }

    /// Short installation/config caption for diagnostics rows.
    var installationCaptionDE: String {
        switch self {
        case .verified, .endToEndVerified:
            return "Funktionstest erfolgreich"
        case .available:
            return "Dienst erreichbar / Installation erkannt"
        case .configured:
            return "Konfiguration vorhanden"
        case .degraded:
            return "Eingeschränkte Funktionsfähigkeit"
        case .notConfigured:
            return "Nicht konfiguriert"
        case .failed:
            return "Fehler"
        case .routeMissing:
            return "Nicht erreichbar"
        case .unknown:
            return "Funktionstest nicht durchgeführt"
        }
    }
}

/// Auth/reachability outcome for Serverdiagnose — getrennt von Komponenten-Grades.
/// `/health` allein darf nie DIAGNOSTICS_AUTHORIZED bedeuten.
enum DiagnosticsAuthOutcome: String, Equatable, Sendable, CaseIterable {
    case serverReachable = "SERVER_REACHABLE"
    case diagnosticsAuthorized = "DIAGNOSTICS_AUTHORIZED"
    case diagnosticsForbidden = "DIAGNOSTICS_FORBIDDEN"
    case diagnosticsUnavailable = "DIAGNOSTICS_UNAVAILABLE"
    case serverUnreachable = "SERVER_UNREACHABLE"
    case notConfigured = "NOT_CONFIGURED"

    var labelDE: String {
        switch self {
        case .serverReachable:
            return "Server erreichbar (Diagnose nicht autorisiert)"
        case .diagnosticsAuthorized:
            return "Diagnose autorisiert"
        case .diagnosticsForbidden:
            return "Diagnose verweigert (401/403)"
        case .diagnosticsUnavailable:
            return "Diagnose-API nicht verfügbar"
        case .serverUnreachable:
            return "Server nicht erreichbar"
        case .notConfigured:
            return "Server nicht konfiguriert"
        }
    }
}

/// Named diagnostic subsystems shown in Serverdiagnose.
enum FirmwareDiagnosticsComponent: String, Equatable, Codable, Sendable, CaseIterable, Identifiable {
    case server
    case tea
    case ghidra
    case worker

    var id: String { rawValue }

    var labelDE: String {
        switch self {
        case .server: return "Server"
        case .tea: return "NinebotTEA"
        case .ghidra: return "Ghidra"
        case .worker: return "Worker"
        }
    }
}

struct FirmwareDiagnosticsComponentStatus: Equatable, Codable, Sendable, Identifiable {
    var id: String { component.rawValue }
    var component: FirmwareDiagnosticsComponent
    var grade: FirmwareDiagnosticsGrade
    var detail: String?
    /// `passed` | `failed` | `not_run` | `ready_only` (wire from full selftest).
    var functionalTest: String?
    var runtimeSec: Double?
    var installation: String?

    enum CodingKeys: String, CodingKey {
        case component, grade, detail, status, name, id, label
        case functionalTest, runtimeSec, installation
    }

    init(
        component: FirmwareDiagnosticsComponent,
        grade: FirmwareDiagnosticsGrade,
        detail: String? = nil,
        functionalTest: String? = nil,
        runtimeSec: Double? = nil,
        installation: String? = nil
    ) {
        self.component = component
        self.grade = grade
        self.detail = detail
        self.functionalTest = functionalTest
        self.runtimeSec = runtimeSec
        self.installation = installation
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        // Server Cycle-11 payload uses `id` (decrypt/ghidra/workers); older drafts used component/name.
        let name = try c.decodeIfPresent(String.self, forKey: .component)
            ?? c.decodeIfPresent(String.self, forKey: .id)
            ?? c.decodeIfPresent(String.self, forKey: .name)
            ?? c.decodeIfPresent(String.self, forKey: .label)
            ?? "server"
        let parsedComp = FirmwareDiagnosticsComponent(rawValue: name.lowercased())
            ?? Self.mapAlias(name)
        component = parsedComp
        let gradeRaw = try c.decodeIfPresent(String.self, forKey: .grade)
            ?? c.decodeIfPresent(String.self, forKey: .status)
        grade = FirmwareDiagnosticsGrade.parse(gradeRaw)
        detail = try c.decodeIfPresent(String.self, forKey: .detail)
        functionalTest = try c.decodeIfPresent(String.self, forKey: .functionalTest)
        runtimeSec = try c.decodeIfPresent(Double.self, forKey: .runtimeSec)
        installation = try c.decodeIfPresent(String.self, forKey: .installation)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(component.rawValue, forKey: .component)
        try c.encode(grade.rawValue, forKey: .grade)
        try c.encodeIfPresent(detail, forKey: .detail)
        try c.encodeIfPresent(functionalTest, forKey: .functionalTest)
        try c.encodeIfPresent(runtimeSec, forKey: .runtimeSec)
        try c.encodeIfPresent(installation, forKey: .installation)
    }

    private static func mapAlias(_ raw: String) -> FirmwareDiagnosticsComponent {
        let u = raw.lowercased()
        if u.contains("tea") || u.contains("decrypt") || u == "ninebottea" { return .tea }
        if u.contains("ghidra") { return .ghidra }
        if u.contains("worker") || u == "workers" || u.contains("health") { return .worker }
        if u.contains("auth") || u == "server" || u.contains("api") { return .server }
        // Extra probe rows (r2, yara, …) are not primary UI rows — fold into server bucket.
        return .server
    }
}

/// Response from `GET /v1/diagnostics/status` (admin-preferred; 404 until PM wires).
struct FirmwareDiagnosticsStatus: Equatable, Codable, Sendable {
    var ok: Bool?
    var service: String?
    var checkedAt: Date?
    var components: [FirmwareDiagnosticsComponentStatus]
    var overallGrade: FirmwareDiagnosticsGrade?
    var message: String?
    var lastSelftestId: String?

    enum CodingKeys: String, CodingKey {
        case ok, service, checkedAt, generatedAt, components, overallGrade, message, notes, lastSelftestId
        case tea, ghidra, worker, server
        case teaGrade, ghidraGrade, workerGrade, serverGrade
    }

    init(
        ok: Bool? = nil,
        service: String? = nil,
        checkedAt: Date? = nil,
        components: [FirmwareDiagnosticsComponentStatus] = [],
        overallGrade: FirmwareDiagnosticsGrade? = nil,
        message: String? = nil,
        lastSelftestId: String? = nil
    ) {
        self.ok = ok
        self.service = service
        self.checkedAt = checkedAt
        self.components = components
        self.overallGrade = overallGrade
        self.message = message
        self.lastSelftestId = lastSelftestId
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ok = try c.decodeIfPresent(Bool.self, forKey: .ok)
        service = try c.decodeIfPresent(String.self, forKey: .service)
        if let dated = try? c.decode(Date.self, forKey: .checkedAt) {
            checkedAt = dated
        } else {
            let checkedRaw = try c.decodeIfPresent(String.self, forKey: .checkedAt)
            let generatedRaw = try c.decodeIfPresent(String.self, forKey: .generatedAt)
            checkedAt = Self.parseFlexibleDate(checkedRaw) ?? Self.parseFlexibleDate(generatedRaw)
        }
        let notes = try c.decodeIfPresent([String].self, forKey: .notes)
        let directMessage = try c.decodeIfPresent(String.self, forKey: .message)
        if let directMessage, !directMessage.isEmpty {
            message = directMessage
        } else if let notes, !notes.isEmpty {
            message = notes.prefix(2).joined(separator: " · ")
        } else {
            message = nil
        }
        lastSelftestId = try c.decodeIfPresent(String.self, forKey: .lastSelftestId)
        if let g = try c.decodeIfPresent(String.self, forKey: .overallGrade) {
            overallGrade = FirmwareDiagnosticsGrade.parse(g)
        } else {
            overallGrade = nil
        }

        if let list = try c.decodeIfPresent([FirmwareDiagnosticsComponentStatus].self, forKey: .components),
           !list.isEmpty {
            // Prefer first occurrence per primary component (server may send many probe rows).
            var seen = Set<FirmwareDiagnosticsComponent>()
            var preferred: [FirmwareDiagnosticsComponentStatus] = []
            for row in list {
                if seen.contains(row.component) { continue }
                // Skip folding obscure tool rows into server when a real auth/server row exists later —
                // keep first mapped row only.
                seen.insert(row.component)
                preferred.append(row)
            }
            components = preferred
        } else {
            // Flat grade fields (Agent A may propose either shape).
            var built: [FirmwareDiagnosticsComponentStatus] = []
            if let g = try c.decodeIfPresent(String.self, forKey: .serverGrade)
                ?? c.decodeIfPresent(String.self, forKey: .server) {
                built.append(.init(component: .server, grade: .parse(g)))
            }
            if let g = try c.decodeIfPresent(String.self, forKey: .teaGrade)
                ?? c.decodeIfPresent(String.self, forKey: .tea) {
                built.append(.init(component: .tea, grade: .parse(g)))
            }
            if let g = try c.decodeIfPresent(String.self, forKey: .ghidraGrade)
                ?? c.decodeIfPresent(String.self, forKey: .ghidra) {
                built.append(.init(component: .ghidra, grade: .parse(g)))
            }
            if let g = try c.decodeIfPresent(String.self, forKey: .workerGrade)
                ?? c.decodeIfPresent(String.self, forKey: .worker) {
                built.append(.init(component: .worker, grade: .parse(g)))
            }
            components = built
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(ok, forKey: .ok)
        try c.encodeIfPresent(service, forKey: .service)
        try c.encodeIfPresent(checkedAt, forKey: .checkedAt)
        try c.encode(components, forKey: .components)
        try c.encodeIfPresent(overallGrade?.rawValue, forKey: .overallGrade)
        try c.encodeIfPresent(message, forKey: .message)
        try c.encodeIfPresent(lastSelftestId, forKey: .lastSelftestId)
    }

    func grade(for component: FirmwareDiagnosticsComponent) -> FirmwareDiagnosticsGrade {
        components.first(where: { $0.component == component })?.grade ?? .unknown
    }

    private static func parseFlexibleDate(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = iso.date(from: raw) { return d }
        iso.formatOptions = [.withInternetDateTime]
        return iso.date(from: raw)
    }
}

/// Selftest job / summary from `/v1/diagnostics/selftest*`.
struct FirmwareDiagnosticsSelftest: Equatable, Codable, Sendable, Identifiable {
    var id: String
    var state: String?
    var startedAt: Date?
    var finishedAt: Date?
    var overallGrade: FirmwareDiagnosticsGrade?
    var components: [FirmwareDiagnosticsComponentStatus]
    var message: String?
    var syntheticOnly: Bool?
    var progressPercent: Int?
    var phase: String?

    enum CodingKeys: String, CodingKey {
        case id, selftestId, jobId, state, status, startedAt, finishedAt
        case overallGrade, components, message, syntheticOnly
        case progressPercent, phase, result
    }

    init(
        id: String,
        state: String? = nil,
        startedAt: Date? = nil,
        finishedAt: Date? = nil,
        overallGrade: FirmwareDiagnosticsGrade? = nil,
        components: [FirmwareDiagnosticsComponentStatus] = [],
        message: String? = nil,
        syntheticOnly: Bool? = true,
        progressPercent: Int? = nil,
        phase: String? = nil
    ) {
        self.id = id
        self.state = state
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.overallGrade = overallGrade
        self.components = components
        self.message = message
        self.syntheticOnly = syntheticOnly
        self.progressPercent = progressPercent
        self.phase = phase
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id)
            ?? c.decodeIfPresent(String.self, forKey: .selftestId)
            ?? c.decodeIfPresent(String.self, forKey: .jobId)
            ?? UUID().uuidString
        state = try c.decodeIfPresent(String.self, forKey: .state)
            ?? c.decodeIfPresent(String.self, forKey: .status)
        if let dated = try? c.decode(Date.self, forKey: .startedAt) {
            startedAt = dated
        } else {
            startedAt = Self.parseFlexibleDate(try c.decodeIfPresent(String.self, forKey: .startedAt))
        }
        if let dated = try? c.decode(Date.self, forKey: .finishedAt) {
            finishedAt = dated
        } else {
            finishedAt = Self.parseFlexibleDate(try c.decodeIfPresent(String.self, forKey: .finishedAt))
        }
        if let g = try c.decodeIfPresent(String.self, forKey: .overallGrade) {
            overallGrade = FirmwareDiagnosticsGrade.parse(g)
        } else {
            overallGrade = nil
        }
        var comps = try c.decodeIfPresent([FirmwareDiagnosticsComponentStatus].self, forKey: .components) ?? []
        if comps.isEmpty,
           let result = try c.decodeIfPresent(SelftestResultEnvelope.self, forKey: .result) {
            comps = result.components
            if overallGrade == nil { overallGrade = result.overallGrade }
        }
        components = comps
        message = try c.decodeIfPresent(String.self, forKey: .message)
        syntheticOnly = try c.decodeIfPresent(Bool.self, forKey: .syntheticOnly)
        progressPercent = try c.decodeIfPresent(Int.self, forKey: .progressPercent)
        phase = try c.decodeIfPresent(String.self, forKey: .phase)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encodeIfPresent(state, forKey: .state)
        try c.encodeIfPresent(startedAt, forKey: .startedAt)
        try c.encodeIfPresent(finishedAt, forKey: .finishedAt)
        try c.encodeIfPresent(overallGrade?.rawValue, forKey: .overallGrade)
        try c.encode(components, forKey: .components)
        try c.encodeIfPresent(message, forKey: .message)
        try c.encodeIfPresent(syntheticOnly, forKey: .syntheticOnly)
        try c.encodeIfPresent(progressPercent, forKey: .progressPercent)
        try c.encodeIfPresent(phase, forKey: .phase)
    }

    private static func parseFlexibleDate(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = iso.date(from: raw) { return d }
        iso.formatOptions = [.withInternetDateTime]
        return iso.date(from: raw)
    }
}

private struct SelftestResultEnvelope: Decodable {
    var components: [FirmwareDiagnosticsComponentStatus]
    var overallGrade: FirmwareDiagnosticsGrade?

    enum CodingKeys: String, CodingKey { case components, overallGrade }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        components = try c.decodeIfPresent([FirmwareDiagnosticsComponentStatus].self, forKey: .components) ?? []
        if let g = try c.decodeIfPresent(String.self, forKey: .overallGrade) {
            overallGrade = FirmwareDiagnosticsGrade.parse(g)
        } else {
            overallGrade = nil
        }
    }
}

struct FirmwareDiagnosticsSelftestStartResponse: Equatable, Codable, Sendable {
    var selftest: FirmwareDiagnosticsSelftest?

    enum CodingKeys: String, CodingKey {
        case selftest, id, selftestId, jobId, state, message, progressPercent, phase
    }

    init(selftest: FirmwareDiagnosticsSelftest?) {
        self.selftest = selftest
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        if let nested = try c.decodeIfPresent(FirmwareDiagnosticsSelftest.self, forKey: .selftest) {
            selftest = nested
        } else if let id = try c.decodeIfPresent(String.self, forKey: .id)
            ?? c.decodeIfPresent(String.self, forKey: .selftestId)
            ?? c.decodeIfPresent(String.self, forKey: .jobId) {
            selftest = FirmwareDiagnosticsSelftest(
                id: id,
                state: try c.decodeIfPresent(String.self, forKey: .state),
                message: try c.decodeIfPresent(String.self, forKey: .message),
                progressPercent: try c.decodeIfPresent(Int.self, forKey: .progressPercent),
                phase: try c.decodeIfPresent(String.self, forKey: .phase)
            )
        } else {
            selftest = nil
        }
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encodeIfPresent(selftest, forKey: .selftest)
    }
}

/// Stub export payload for share sheet (full report when PM wires `/v1/diagnostics/report`).
struct FirmwareDiagnosticsReportStub: Equatable, Codable, Sendable {
    var generatedAt: Date
    var status: FirmwareDiagnosticsStatus?
    var lastSelftest: FirmwareDiagnosticsSelftest?
    var note: String

    static func make(
        status: FirmwareDiagnosticsStatus?,
        lastSelftest: FirmwareDiagnosticsSelftest?,
        note: String = "Diagnosebericht (Stub) — voller Export folgt nach Server-Route."
    ) -> FirmwareDiagnosticsReportStub {
        FirmwareDiagnosticsReportStub(
            generatedAt: Date(),
            status: status,
            lastSelftest: lastSelftest,
            note: note
        )
    }
}

// MARK: - Mapping helpers (testable)

enum FirmwareDiagnosticsStatusMapper {
    /// Map public `/health` flags → component grades.
    /// Never promotes flag-only signals to VERIFIED / END_TO_END_VERIFIED.
    static func fromWorkerHealth(_ health: FirmwareWorkerHealth) -> FirmwareDiagnosticsStatus {
        var components: [FirmwareDiagnosticsComponentStatus] = []

        let serverGrade: FirmwareDiagnosticsGrade = health.ok ? .available : .failed
        components.append(.init(
            component: .server,
            grade: serverGrade,
            detail: health.service ?? "scootercheck-fw"
        ))

        // /health liefert nur Konfigurationsflags — kein Funktionstest.
        // Früher wirkte das wie „Unavailable“; korrekt: Installation erkannt vs. nicht geprüft.
        let teaGrade: FirmwareDiagnosticsGrade = {
            guard let configured = health.decryptConfigured else { return .unknown }
            return configured ? .configured : .notConfigured
        }()
        components.append(.init(
            component: .tea,
            grade: teaGrade,
            detail: teaHealthDetail(configured: health.decryptConfigured)
        ))

        let ghidraGrade: FirmwareDiagnosticsGrade = {
            guard let configured = health.ghidraConfigured else { return .unknown }
            return configured ? .configured : .notConfigured
        }()
        components.append(.init(
            component: .ghidra,
            grade: ghidraGrade,
            detail: ghidraHealthDetail(
                configured: health.ghidraConfigured,
                enabled: health.ghidraEnabled
            )
        ))

        let workerGrade: FirmwareDiagnosticsGrade = health.ok ? .available : .failed
        components.append(.init(
            component: .worker,
            grade: workerGrade,
            detail: health.ok
                ? "Analyse-API antwortet (/health). Kein aktiver Job erforderlich — Worker gilt nicht als ausgefallen nur weil idle."
                : "Analyse-API meldet Fehler — Worker-/Jobannahme nicht bestätigt."
        ))

        let overall: FirmwareDiagnosticsGrade = {
            if components.contains(where: { $0.grade == .failed }) { return .failed }
            if components.allSatisfy({ $0.grade == .available || $0.grade == .configured }) {
                return .available
            }
            if components.contains(where: { $0.grade == .notConfigured }) { return .configured }
            return .unknown
        }()

        return FirmwareDiagnosticsStatus(
            ok: health.ok,
            service: health.service,
            checkedAt: Date(),
            components: components,
            overallGrade: overall,
            message: "Leichtgewichtiger Status aus /health. Kein Selftest — daher kein VERIFIED. Admin kann Selftest bewusst starten."
        )
    }

    /// Ensure UI always shows all four rows even if the API omits some.
    static func normalizedComponents(from status: FirmwareDiagnosticsStatus) -> [FirmwareDiagnosticsComponentStatus] {
        FirmwareDiagnosticsComponent.allCases.map { comp in
            status.components.first(where: { $0.component == comp })
                ?? FirmwareDiagnosticsComponentStatus(
                    component: comp,
                    grade: .unknown,
                    detail: "Keine Messdaten in der Antwort — Nicht geprüft (kein bestätigter Ausfall)."
                )
        }
    }

    private static func teaHealthDetail(configured: Bool?) -> String {
        switch configured {
        case true:
            return "NinebotTEA-/Decrypt-Integration laut Server konfiguriert. Kein Funktionstest — Selftest für Nachweis erforderlich."
        case false:
            return "Decrypt/TEA laut Server nicht konfiguriert."
        case nil:
            return "Health liefert kein decryptConfigured — Nicht geprüft."
        }
    }

    private static func ghidraHealthDetail(configured: Bool?, enabled: Bool?) -> String {
        guard let cfg = configured else {
            return "Health liefert kein ghidraConfigured — Nicht geprüft (kein bestätigter Ausfall)."
        }
        if !cfg {
            return "Ghidra-Pfad/-Installation laut Server nicht konfiguriert. On-Demand-Start ≠ dauerhafter Prozess."
        }
        if enabled == false {
            return "Ghidra konfiguriert, aber deaktiviert. Kein Ausfall allein weil kein Headless-Prozess läuft."
        }
        return "Ghidra laut Server konfiguriert. Idle/kein Prozess ≠ Fehler — Funktionstest nur per Selftest."
    }
}
