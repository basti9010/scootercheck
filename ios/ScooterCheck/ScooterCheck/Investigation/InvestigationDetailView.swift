import SwiftUI

/// Detail einer gespeicherten Untersuchung inkl. Nachzügler- und Export-Aktionen.
struct InvestigationDetailView: View {
    let recordId: String
    var onAppendFirmware: (InvestigationRecord) -> Void
    var onAppendScooter: (InvestigationRecord) -> Void
    var onResume: ((InvestigationRecord) -> Void)? = nil
    var onSwitchScooter: ((InvestigationRecord) -> Void)? = nil
    var onClose: () -> Void

    @ObservedObject private var store = InvestigationStore.shared
    @ObservedObject private var history = ProtocolHistoryStore.shared
    @State private var exportBusy = false
    @State private var exportError: String?
    @State private var exportStatus: ExportStatus = .idle
    @State private var showSwitchConfirm = false
    @State private var exportGeneration = 0

    private enum ExportStatus: Equatable {
        case idle
        case preparing
        case ready
        case failed

        var label: String? {
            switch self {
            case .idle: return nil
            case .preparing: return "Export wird vorbereitet…"
            case .ready: return "Datei bereit"
            case .failed: return "Export fehlgeschlagen"
            }
        }
    }

    private var record: InvestigationRecord? { store.record(id: recordId) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.lg) {
                    if let rec = record {
                        // Einziger Seitentitel: NavigationTitle „Untersuchung“ —
                        // Datensatzname als Abschnittsüberschrift (kein Doppel-PageTitle).
                        Text(rec.title)
                            .font(Theme.sectionTitle)
                            .foregroundStyle(Theme.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(rec.kind.label)
                            .font(Theme.caption.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                        Text(rec.resumeSubtitle)
                            .font(Theme.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        if let q = rec.qualityReport {
                            sectionCard("Qualitätsprüfung") {
                                Text(q.status.label)
                                    .font(Theme.cardTitle)
                                    .foregroundStyle(Theme.textPrimary)
                                Text(q.summaryLine)
                                    .font(Theme.caption)
                                    .foregroundStyle(Theme.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                                meta("Parser", q.parserVersion)
                                meta("Katalog", q.catalogProvenance)
                                meta("Berichtsschema", "v\(q.reportSchemaVersion)")
                                if let digest = q.integrityDigest {
                                    meta("Digest", String(digest.prefix(16)) + "…")
                                }
                                ForEach(q.findings.prefix(6)) { finding in
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(finding.id) · \(finding.title)")
                                            .font(Theme.caption.weight(.semibold))
                                            .foregroundStyle(finding.severity == .error ? Theme.danger : Theme.textPrimary)
                                        Text(finding.detail)
                                            .font(Theme.meta)
                                            .foregroundStyle(Theme.textMuted)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    .accessibilityElement(children: .combine)
                                }
                                if q.findings.count > 6 {
                                    Text("+\(q.findings.count - 6) weitere Hinweise")
                                        .font(Theme.meta)
                                        .foregroundStyle(Theme.textMuted)
                                }
                                ScootSecondaryButton(
                                    title: "Qualitätsprüfung erneut",
                                    systemImage: "checkmark.shield"
                                ) {
                                    _ = store.refreshQuality(for: rec.id)
                                }
                            }
                        }

                        if rec.isResumable {
                            ScootPrimaryButton(
                                title: "Untersuchung fortsetzen",
                                systemImage: "arrow.clockwise"
                            ) {
                                onResume?(rec)
                            }
                        }

                        if let r = rec.readout {
                            sectionCard("Scooter-Auslesung") {
                                meta("Modell", r.modelLabel)
                                meta("Hersteller", r.manufacturer ?? "—")
                                meta("Seriennr.", r.serial ?? "—")
                                meta("BLE-Name", r.bleAdvertisementName ?? "—")
                                meta("VCU", r.fwVcu ?? "—")
                                meta("MCU", r.fwMcu ?? "—")
                                meta("BLE", r.fwBle ?? "—")
                                meta("Gespeichert", Self.fmt(r.savedAt))
                                if let pn = r.protocolNumber {
                                    meta("Prüfung", pn)
                                }
                            }
                        } else {
                            sectionCard("Scooter-Auslesung") {
                                Text("Noch keine BLE-Auslesung in dieser Untersuchung.")
                                    .font(Theme.caption)
                                    .foregroundStyle(Theme.textSecondary)
                            }
                        }

                        sectionCard("Firmwaredateien") {
                            if rec.firmwareRefs.isEmpty {
                                Text("Noch keine Firmwareanalyse.")
                                    .font(Theme.caption)
                                    .foregroundStyle(Theme.textSecondary)
                            } else {
                                ForEach(rec.firmwareRefs) { ref in
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(ref.originalFileName)
                                            .font(Theme.cardTitle)
                                            .foregroundStyle(Theme.textPrimary)
                                        Text(ref.subjectSHA256.map { "SHA-256 \($0.prefix(16))…" } ?? "SHA-256 —")
                                            .font(Theme.meta)
                                            .foregroundStyle(Theme.textMuted)
                                        Text("Archiv: \(ref.archiveStatus ?? "—") · Job: \(ref.serverJobId ?? "—")")
                                            .font(Theme.meta)
                                            .foregroundStyle(Theme.textSecondary)
                                        if let err = ref.archiveError, !err.isEmpty {
                                            Text(err)
                                                .font(Theme.meta)
                                                .foregroundStyle(Theme.warn)
                                        }
                                        Text(Self.fmt(ref.addedAt))
                                            .font(Theme.meta)
                                            .foregroundStyle(Theme.textSecondary)

                                        if store.loadFirmwareReport(ref: ref, investigationId: rec.id) != nil {
                                            Button("Einzelbericht PDF") {
                                                exportSingleFirmwarePDF(ref: ref, investigationId: rec.id)
                                            }
                                            .font(Theme.buttonSecondary)
                                            .foregroundStyle(Theme.accent)
                                            .disabled(exportBusy)
                                        }
                                    }
                                    .padding(.vertical, 4)
                                }
                            }
                        }

                        if rec.comparisonStale {
                            Text("Vergleichsergebnisse sind als veraltet markiert (Scooter-Zuordnung geändert).")
                                .font(Theme.caption)
                                .foregroundStyle(Theme.warn)
                        }

                        Text("Eine importierte Firmwaredatei ist nicht automatisch die auf dem Fahrzeug installierte Firmware.")
                            .font(Theme.caption)
                            .foregroundStyle(Theme.warn)
                            .fixedSize(horizontal: false, vertical: true)

                        sectionCard("Export") {
                            Text("Export bleibt in der geöffneten Untersuchung. Navigation ändert sich nicht.")
                                .font(Theme.caption)
                                .foregroundStyle(Theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)

                            if let statusLabel = exportStatus.label {
                                HStack(spacing: Theme.Space.sm) {
                                    if exportStatus == .preparing {
                                        ProgressView()
                                            .tint(Theme.accent)
                                    }
                                    Text(statusLabel)
                                        .font(Theme.caption.weight(.semibold))
                                        .foregroundStyle(
                                            exportStatus == .failed ? Theme.danger : Theme.accent
                                        )
                                }
                            }

                            if let exportError {
                                Text(exportError)
                                    .font(Theme.caption)
                                    .foregroundStyle(Theme.danger)
                                    .fixedSize(horizontal: false, vertical: true)
                            }

                            VStack(spacing: Theme.Space.sm) {
                                ScootSecondaryButton(
                                    title: "Prüftext kopieren",
                                    systemImage: "doc.on.doc"
                                ) {
                                    copyForensicReportV4Text(record: rec)
                                }

                                ScootSecondaryButton(
                                    title: "Review-Paket kopieren",
                                    systemImage: "tray.and.arrow.up"
                                ) {
                                    copyReviewPackage(record: rec)
                                }

                                ScootSecondaryButton(
                                    title: "Rohdaten exportieren",
                                    systemImage: "doc.zipper"
                                ) {
                                    startExport(.rawData, record: rec)
                                }
                                .disabled(exportBusy)

                                ScootPrimaryButton(
                                    title: "Untersuchungsbericht exportieren",
                                    systemImage: "doc.richtext",
                                    enabled: !exportBusy,
                                    busy: exportBusy && exportStatus == .preparing
                                ) {
                                    startExport(.pdfReport, record: rec)
                                }

                                ScootSecondaryButton(
                                    title: "Vollständige Untersuchung exportieren",
                                    systemImage: "shippingbox"
                                ) {
                                    startExport(.fullPackage, record: rec)
                                }
                                .disabled(exportBusy)
                            }
                        }

                        VStack(spacing: Theme.Space.sm) {
                            if rec.readout != nil {
                                if AppFeatureFlags.firmwareLabVisible {
                                    ScootPrimaryButton(
                                        title: rec.firmwareRefs.isEmpty
                                            ? "Firmwaredatei ergänzen"
                                            : "Weitere Firmwaredatei hinzufügen",
                                        systemImage: "doc.badge.plus"
                                    ) {
                                        onAppendFirmware(rec)
                                    }
                                }

                                ScootOutlineButton(
                                    title: "E-Scooter wechseln",
                                    systemImage: "arrow.triangle.swap"
                                ) {
                                    showSwitchConfirm = true
                                }
                            } else {
                                ScootPrimaryButton(
                                    title: "Scooter-Auslesung ergänzen",
                                    systemImage: "antenna.radiowaves.left.and.right"
                                ) {
                                    onAppendScooter(rec)
                                }
                            }
                        }
                    } else {
                        Text("Untersuchung nicht gefunden.")
                            .foregroundStyle(Theme.danger)
                    }

                    AppCopyrightFooter()
                        .frame(maxWidth: .infinity)
                        .padding(.bottom, Theme.Space.xxl)
                }
                .scootPagePadding()
                .padding(.top, Theme.Space.sm)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Untersuchung")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    ScootToolbarCloseButton(action: onClose)
                }
            }
            .confirmationDialog(
                "E-Scooter wechseln?",
                isPresented: $showSwitchConfirm,
                titleVisibility: .visible
            ) {
                Button("Abbrechen", role: .cancel) {}
                Button("Neue Untersuchung starten") {
                    if let rec = record {
                        onClose()
                        onSwitchScooter?(rec)
                    }
                }
                Button("Scooter-Zuordnung ändern", role: .destructive) {
                    if let rec = record {
                        onAppendScooter(rec)
                    }
                }
            } message: {
                Text("Für diese Untersuchung liegen bereits Auslesedaten vor. Wenn du einen anderen Scooter auswählst, muss die Zuordnung der bisherigen Daten erneut überprüft werden.")
            }
            .preferredColorScheme(.dark)
        }
    }

    // MARK: - Export

    /// Prüfbericht 4.0-Fließtext aus dem gespeicherten Prüfprotokoll (falls vorhanden).
    private func copyForensicReportV4Text(record rec: InvestigationRecord) {
        guard let pn = rec.readout?.protocolNumber else {
            exportError = "Kein Prüfprotokoll für Prüftext 4.0 verknüpft."
            return
        }
        let history = ProtocolHistoryStore.shared
        guard let entry = history.entries.first(where: { $0.protocolNumber == pn }),
              let session = history.loadSession(id: entry.id),
              let result = session.result else {
            exportError = "Gespeicherte Auslese für Prüftext 4.0 nicht gefunden."
            return
        }
        let report = ForensicReportV4.build(session: session, result: result)
        UIPasteboard.general.string = ForensicReportV4.plainText(report)
        exportError = nil
        exportStatus = .idle
    }

    /// Bereinigtes Cursor-/ChatGPT-Übergabepaket (kein Auto-Upload).
    private func copyReviewPackage(record rec: InvestigationRecord) {
        var plain: String? = nil
        if let pn = rec.readout?.protocolNumber,
           let entry = history.entries.first(where: { $0.protocolNumber == pn }),
           let session = history.loadSession(id: entry.id),
           let result = session.result {
            plain = ForensicReportV4.plainText(ForensicReportV4.build(session: session, result: result))
        }
        let package = InvestigationReviewPackage.build(record: rec, reportPlainText: plain)
        _ = store.writeReviewPackage(package, for: rec.id)
        UIPasteboard.general.string = InvestigationReviewPackage.plainHandoffText(package)
        exportError = nil
        exportStatus = .idle
    }

    private func startExport(_ kind: InvestigationExportKind, record rec: InvestigationRecord) {
        guard !exportBusy else { return }
        exportBusy = true
        exportError = nil
        exportStatus = .preparing
        exportGeneration += 1
        let generation = exportGeneration
        // Snapshot: investigation remains open for this export cycle.
        let stillOpen = true

        Task { @MainActor in
            defer {
                if generation == exportGeneration {
                    exportBusy = false
                }
            }
            do {
                // Yield so the preparing ProgressView paints before heavy work.
                await Task.yield()
                guard generation == exportGeneration else { return }

                let outcome = try await InvestigationExportRunner.exportAndShare(
                    kind: kind,
                    record: rec,
                    store: store,
                    history: history,
                    investigationStillOpen: stillOpen
                )

                guard generation == exportGeneration else { return }

                if outcome.sharePresented {
                    exportStatus = .ready
                    if outcome.artifact.manifest.completeness == .partial {
                        let missing = outcome.artifact.manifest.missing.prefix(3).joined(separator: ", ")
                        exportError = missing.isEmpty
                            ? nil
                            : "Teilexport — fehlend: \(missing)"
                    } else {
                        exportError = nil
                    }
                } else {
                    exportStatus = .failed
                    exportError = "Teilen-Menü konnte nicht geöffnet werden. Untersuchung bleibt geöffnet."
                }
            } catch {
                guard generation == exportGeneration else { return }
                exportStatus = .failed
                exportError = error.localizedDescription
            }
        }
    }

    private func exportSingleFirmwarePDF(ref: InvestigationFirmwareRef, investigationId: String) {
        guard !exportBusy else { return }
        exportBusy = true
        exportError = nil
        exportStatus = .preparing
        Task { @MainActor in
            defer { exportBusy = false }
            await Task.yield()
            guard let report = store.loadFirmwareReport(ref: ref, investigationId: investigationId) else {
                exportStatus = .failed
                exportError = "Gespeicherte Firmwareanalyse nicht gefunden."
                return
            }
            let data = FirmwareForensicPDF.render(report)
            guard data.count > 500 else {
                exportStatus = .failed
                exportError = "Firmware-PDF fehlgeschlagen."
                return
            }
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("ScooterCheck-Firmware-\(ref.id.prefix(8)).pdf")
            do {
                try data.write(to: url, options: .atomic)
                await Task.yield()
                FirmwareExportSharePresenter.present(items: [
                    NamedShareFile(url: url, title: "ScooterCheck Firmware-Forensik", utType: "com.adobe.pdf")
                ]) { ok in
                    if ok {
                        exportStatus = .ready
                    } else {
                        exportStatus = .failed
                        exportError = "Teilen-Menü konnte nicht geöffnet werden."
                    }
                }
            } catch {
                exportStatus = .failed
                exportError = error.localizedDescription
            }
        }
    }

    private func sectionCard<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text(title)
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
            content()
        }
        .padding(Theme.Space.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
    }

    private func meta(_ k: String, _ v: String) -> some View {
        HStack {
            Text(k).font(Theme.meta).foregroundStyle(Theme.textMuted)
            Spacer()
            Text(v).font(Theme.caption).foregroundStyle(Theme.textPrimary)
        }
    }

    private static func fmt(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.dateStyle = .medium
        f.timeStyle = .short
        return f.string(from: d)
    }
}
