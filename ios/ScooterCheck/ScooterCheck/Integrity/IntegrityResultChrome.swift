import SwiftUI

// MARK: - Forensic chrome helpers (UI only — no engine changes)

/// DQ status chip — Prüfbericht 2.0 raw labels; missing/not-read stay explicit.
struct DataQualityBadge: View {
    let status: ReportDataAvailability

    var body: some View {
        Text(status.rawValue)
            .font(Theme.badgeFont)
            .foregroundStyle(Theme.ink)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.90))
            .clipShape(Capsule())
            .accessibilityLabel("Datenqualität \(status.rawValue)")
    }

    private var color: Color {
        switch status {
        case .available: return Theme.accent
        case .contradictory: return Theme.danger
        case .notVerified: return Theme.warn
        case .notRead, .notAvailable, .notSupported: return Theme.textMuted
        }
    }
}

/// Chrome-only strength wording: no unsupported manipulation verdicts for
/// non-assessable / indicative tiers (engine labels unchanged underneath).
enum FindingChrome {
    static func strengthLabel(for block: ProtocolReportDocument.FindingBlock) -> String {
        switch block.evidenceTier {
        case .notAssessable:
            return "Nicht belastbar"
        case .indicative:
            // Keep neutral — indicative ≠ proven manipulation.
            if block.strengthLabel.localizedCaseInsensitiveContains("Manipulation") {
                return "Indiziell · Prüfung nötig"
            }
            return block.strengthLabel
        case .live, .validatedReference:
            return block.strengthLabel
        }
    }

    static func strengthColor(for block: ProtocolReportDocument.FindingBlock) -> Color {
        switch block.evidenceTier {
        case .notAssessable: return Theme.textMuted
        case .indicative: return Theme.warn
        case .live, .validatedReference: return Theme.warn
        }
    }
}

struct FactRow: View {
    let fact: MeasuredFact
    @State private var showTechnical = false

    private var showsExplanation: Bool {
        let e = fact.erlaeuterung.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !e.isEmpty else { return false }
        if e == fact.bewertung || e == fact.auslesewert || e == fact.title { return false }
        // Lange Analyse-Texte nur aufklappen, Messzeilen kurz halten.
        if fact.group == .speed || fact.group == .serial || fact.group == .odometer {
            return false
        }
        return e.count < 160
    }

    /// Missing / placeholder readings must stay visible as gaps (missing ≠ 0).
    private var readingLooksMissing: Bool {
        let v = fact.auslesewert.trimmingCharacters(in: .whitespacesAndNewlines)
        if v.isEmpty { return true }
        let lowered = v.lowercased()
        return v == "—" || v == "-" || lowered == "n/a" || lowered == "na"
            || lowered == "nicht ausgelesen" || lowered == "nicht verfügbar"
            || lowered == "nicht unterstützt"
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: icon)
                .foregroundStyle(Theme.fact(displayStatus))
                .frame(width: 18)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 6) {
                Text(fact.title)
                    .font(Theme.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                if showsExplanation {
                    Text(fact.erlaeuterung)
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // UX 3.0: Status auch bei nichtFeststellbar sichtbar
                // (kein stilles „Unauffällig“ bei unvollständiger Bewertung).
                // Chrome: never invent a manipulation verdict for missing data.
                if displayStatus == .nichtFeststellbar {
                    Text(statusPhrase)
                        .font(Theme.caption.weight(.semibold))
                        .foregroundStyle(Theme.fact(displayStatus))
                } else if displayStatus != .regelkonform {
                    Text(statusPhrase)
                        .font(Theme.caption.weight(.semibold))
                        .foregroundStyle(Theme.fact(displayStatus))
                } else if let evidenceClass = fact.evidenceClass, evidenceClass != .info {
                    Text(chromeEvidenceClassLabel(evidenceClass))
                        .font(Theme.caption.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                }
                Text("Gefunden: \(readingLooksMissing ? "—" : fact.auslesewert)")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textPrimary.opacity(0.85))
                Text("Ab Werk erwartet: \(fact.sollwert)")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textMuted)

                if fact.raw != nil || fact.sourceBoard != nil || fact.volatility != nil {
                    Button {
                        showTechnical.toggle()
                    } label: {
                        Text(showTechnical ? "Technische Details ausblenden" : "Technische Details")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                    }
                    .buttonStyle(.plain)
                }

                if showTechnical {
                    VStack(alignment: .leading, spacing: 3) {
                        if let board = fact.sourceBoard {
                            Text("Quelle: \(board)" + (fact.sourceRegister.map { " / \($0)" } ?? ""))
                        }
                        if let hex = fact.rawHex {
                            Text("Rohwert: \(hex)")
                        }
                        if !fact.erlaeuterung.isEmpty, !showsExplanation {
                            Text(fact.erlaeuterung)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if let volatility = fact.volatility {
                            Text("Persistenz: \(volatility.label) · \(volatility.resetsOnPowerOffHint)")
                        }
                        if let evidenceClass = fact.evidenceClass {
                            Text("Technische Klasse: \(evidenceClass.label)")
                        }
                        Text("Marker-ID: \(fact.id)")
                        Text("Status: \(displayStatus.rawValue)")
                        if let raw = fact.raw, !raw.isEmpty {
                            Text(raw)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .font(.caption.monospaced())
                    .foregroundStyle(Theme.textMuted)
                }
            }
        }
        .padding(.vertical, 12)
    }

    /// Prefer engine status; if the reading is missing, never show as numeric/manipulation.
    private var displayStatus: FactStatus {
        if readingLooksMissing { return .nichtFeststellbar }
        return fact.status
    }

    private var statusPhrase: String {
        switch displayStatus {
        case .abweichend: return "Auffällig"
        case .erheblichAbweichend: return "Deutlich abweichend"
        case .regelkonform: return "Unauffällig"
        case .nichtFeststellbar: return "Nicht feststellbar"
        }
    }

    private func chromeEvidenceClassLabel(_ evidenceClass: EvidenceClass) -> String {
        // Chrome softens unsupported manipulation wording when reading is incomplete.
        if readingLooksMissing { return "Nicht feststellbar" }
        switch evidenceClass {
        case .indiz: return "Abweichungshinweis"
        case .starkerHinweis: return "Starker Abweichungshinweis"
        case .info, .abweichung: return evidenceClass.label
        }
    }

    private var icon: String {
        switch displayStatus {
        case .regelkonform: return "checkmark.circle.fill"
        case .abweichend: return "exclamationmark.circle.fill"
        case .erheblichAbweichend: return "xmark.circle.fill"
        case .nichtFeststellbar: return "questionmark.circle"
        }
    }
}

struct ScoreRing: View {
    let score: Int
    let color: Color
    var body: some View {
        ZStack {
            // Matte track — Theme.line, no glow / neon bloom.
            Circle().stroke(Theme.line, lineWidth: 7)
            Circle()
                .trim(from: 0, to: CGFloat(min(max(score, 0), 100)) / 100)
                .stroke(color, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text("\(score)")
                    .font(.system(.title2, design: .rounded).weight(.bold).monospacedDigit())
                    .foregroundStyle(Theme.textPrimary)
                Text("Seriennähe")
                    .font(Theme.badgeFont)
                    .foregroundStyle(Theme.textMuted)
            }
        }
        .frame(width: 84, height: 84)
        .accessibilityLabel("Seriennähe \(score) von 100")
    }
}
