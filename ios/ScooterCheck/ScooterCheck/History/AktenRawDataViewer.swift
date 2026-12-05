import SwiftUI
import UniformTypeIdentifiers

enum AktenRawDataSegment: String, CaseIterable, Identifiable {
    case structured
    case original

    var id: String { rawValue }

    var title: String {
        switch self {
        case .structured: return "Strukturiert"
        case .original: return "Original"
        }
    }
}

/// Nur-Lese-Ansicht der Pack-Rohdaten (kein BLE, kein Schreiben).
struct AktenRawDataViewer: View {
    let session: CheckSession?
    let jsonURL: URL?
    let binaryRawURLs: [URL]

    @State private var segment: AktenRawDataSegment = .structured
    @State private var jsonSearch = ""
    @State private var showCopied = false

    private var reading: IntegrityReading? {
        session?.result?.reading ?? session?.reading
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            Picker("Ansicht", selection: $segment) {
                ForEach(AktenRawDataSegment.allCases) { seg in
                    Text(seg.title).tag(seg)
                }
            }
            .scootSegmented()

            switch segment {
            case .structured:
                structuredList
            case .original:
                originalJSONView
            }

            if !binaryRawURLs.isEmpty {
                binarySection
            }
        }
    }

    @ViewBuilder
    private var structuredList: some View {
        let rows = structuredRows
        if rows.isEmpty {
            Text("Keine strukturierten Register in der Session gespeichert.")
                .font(Theme.caption)
                .foregroundStyle(Theme.textMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            ScrollView {
                LazyVStack(spacing: Theme.Space.sm) {
                    ForEach(rows) { row in
                        structuredRowCard(row)
                    }
                }
            }
        }
    }

    private struct StructuredRow: Identifiable {
        let id: String
        let board: String
        let name: String
        let value: String
        let unit: String
        let hex: String
        let source: String
    }

    private var structuredRows: [StructuredRow] {
        guard let reading else { return [] }
        let sourceLabel = reading.bleStack ?? "nicht vorhanden"
        return ProtocolPDF.registersWithContent(from: reading).map { reg in
            StructuredRow(
                id: reg.id,
                board: reg.address.isEmpty ? "nicht vorhanden" : reg.address,
                name: reg.name.isEmpty ? "nicht vorhanden" : reg.name,
                value: reg.valueDecoded?.isEmpty == false ? reg.valueDecoded! : "nicht vorhanden",
                unit: inferUnit(from: reg),
                hex: reg.valueHex.isEmpty ? "nicht vorhanden" : reg.valueHex,
                source: reg.note?.isEmpty == false ? reg.note! : sourceLabel
            )
        }
    }

    private func inferUnit(from reg: RawRegister) -> String {
        guard let decoded = reg.valueDecoded?.lowercased() else { return "nicht vorhanden" }
        if decoded.contains("km/h") { return "km/h" }
        if decoded.contains("km") { return "km" }
        if decoded.contains("°c") || decoded.contains("c°") { return "°C" }
        if decoded.contains("%") { return "%" }
        if decoded.contains("v") && decoded.contains(where: { $0.isNumber }) { return "V" }
        return "nicht vorhanden"
    }

    private func structuredRowCard(_ row: StructuredRow) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(row.name)
                    .font(Theme.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text(row.board)
                    .font(Theme.meta)
                    .foregroundStyle(Theme.accent)
            }
            metaLine("Wert", row.value)
            metaLine("Einheit", row.unit)
            metaLine("Hex", row.hex)
            metaLine("Quelle", row.source)
        }
        .padding(Theme.Space.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous)
                .stroke(Theme.border, lineWidth: Theme.Control.hairline)
        )
    }

    private func metaLine(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Text("\(label):")
                .font(Theme.meta)
                .foregroundStyle(Theme.textMuted)
                .frame(width: 52, alignment: .leading)
            Text(value)
                .font(Theme.meta)
                .foregroundStyle(Theme.textSecondary)
                .textSelection(.enabled)
        }
    }

    private var originalJSONView: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(Theme.textMuted)
                TextField("JSON durchsuchen", text: $jsonSearch)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .font(Theme.secondary)
            }
            .padding(.horizontal, Theme.Space.sm)
            .padding(.vertical, 8)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous))

            ScrollView {
                Text(filteredJSONText)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
                    .padding(Theme.Space.sm)
            }
            .background(Theme.bg)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous)
                    .stroke(Theme.border, lineWidth: Theme.Control.hairline)
            )

            Button {
                UIPasteboard.general.string = filteredJSONText
                showCopied = true
            } label: {
                Label("JSON kopieren", systemImage: "doc.on.doc")
                    .font(Theme.secondary.weight(.semibold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.accent)
            .disabled(filteredJSONText.isEmpty)
        }
        .overlay(alignment: .bottom) {
            if showCopied {
                Text("Kopiert")
                    .font(Theme.meta.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Theme.accent.opacity(0.9))
                    .foregroundStyle(Theme.ink)
                    .clipShape(Capsule())
                    .onAppear {
                        Task { @MainActor in
                            try? await Task.sleep(nanoseconds: 1_200_000_000)
                            showCopied = false
                        }
                    }
            }
        }
    }

    private var filteredJSONText: String {
        let raw = prettyJSONString() ?? ""
        let q = jsonSearch.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return raw }
        return raw
            .components(separatedBy: .newlines)
            .filter { $0.localizedCaseInsensitiveContains(q) }
            .joined(separator: "\n")
    }

    private func prettyJSONString() -> String? {
        if let jsonURL, let data = try? Data(contentsOf: jsonURL),
           let object = try? JSONSerialization.jsonObject(with: data),
           let pretty = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]),
           let text = String(data: pretty, encoding: .utf8) {
            return text
        }
        if let session,
           let data = try? JSONEncoder.aktenPretty.encode(session),
           let text = String(data: data, encoding: .utf8) {
            return text
        }
        return nil
    }

    private var binarySection: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text("Binär-Rohdatei")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
            ForEach(binaryRawURLs, id: \.path) { url in
                Text(url.lastPathComponent)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(Theme.textSecondary)
                if let data = try? Data(contentsOf: url), !data.isEmpty {
                    Text(data.prefix(256).map { String(format: "%02x", $0) }.joined(separator: " "))
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(Theme.textMuted)
                        .lineLimit(4)
                        .textSelection(.enabled)
                }
            }
        }
        .padding(.top, Theme.Space.sm)
    }
}

private extension JSONEncoder {
    static let aktenPretty: JSONEncoder = {
        let e = JSONEncoder()
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        e.dateEncodingStrategy = .iso8601
        return e
    }()
}