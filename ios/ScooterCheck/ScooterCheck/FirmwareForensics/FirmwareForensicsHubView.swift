import SwiftUI

/// Einstieg Firmware-Forensik: Datei allein oder mit Scooter-Auslese kombinieren.
enum FirmwareForensicsMode: Equatable, Sendable {
    /// Nur Datei / Server-Analyse, ohne Fahrzeugkontext.
    case fileOnly
    /// Datei + Live-Auslese (Dual-Source / Fahrzeugkontext).
    case withReadout
}

/// Minimal Hub (ported from unified-investigation-flow) — opens Cycle-8 analysis flow.
struct FirmwareForensicsHubView: View {
    var vehicleContext: FirmwareVehicleContext?
    /// `nil` = Hub zeigen; sonst direkt in den gewählten Modus.
    var initialMode: FirmwareForensicsMode? = nil
    var onClose: () -> Void
    var onReportProduced: ((FirmwareForensicReport, Data?) -> Void)? = nil
    var preloadedReport: FirmwareForensicReport? = nil

    @State private var mode: FirmwareForensicsMode?

    var body: some View {
        Group {
            if let mode {
                FirmwareForensicsAnalysisView(
                    mode: mode,
                    vehicleContext: mode == .withReadout ? vehicleContext : nil,
                    onBackToHub: initialMode == nil ? { self.mode = nil } : nil,
                    onClose: onClose,
                    onReportProduced: onReportProduced,
                    preloadedReport: preloadedReport
                )
            } else {
                NavigationStack {
                    hubContent
                }
            }
        }
        .onAppear {
            if mode == nil, let initialMode {
                mode = initialMode
            }
        }
    }

    private var hubContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.section) {
                ScootPageHeader(
                    title: "Firmware-Forensik",
                    subtitle: "Direktzugriff auf die vorhandene Analyse. Der empfohlene Einstieg ist „E-Scooter untersuchen“."
                )

                Text("Importierte Datei ≠ installierte Fahrzeug-Firmware. Keine Flash-, Unlock-, Aktivierungs- oder Tuning-Funktion. Abweichung allein ist kein Manipulationsbeweis. Unklare Befunde bleiben neutral.")
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)

                Text(FactoryIntelligence.versionIsNotStockProof)
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(spacing: Theme.Space.listGap) {
                    ScootFunctionCard(
                        title: "Datei allein auswerten",
                        subtitle: "ZIP/ENC/BIN lokal und optional auf dem Server (Decrypt + Ghidra). Ohne Fahrzeugbezug — nur Lesen/Analyse.",
                        systemImage: "doc.text.magnifyingglass"
                    ) {
                        mode = .fileOnly
                    }

                    ScootFunctionCard(
                        title: "Mit Scooter-Auslese kombinieren",
                        subtitle: vehicleContext != nil
                            ? "Aktuelle Auslese ist vorhanden — Datei wird dem Fahrzeugkontext zugeordnet (Dual-Source). Kein Flash/Write."
                            : "Zuerst einen E-Scooter auslesen, dann Firmware-Datei dazu legen. Kein Flash/Write.",
                        systemImage: "link"
                    ) {
                        mode = .withReadout
                    }
                }

                if vehicleContext == nil {
                    Text("Tipp: Für die Kombination unter „E-Scooter untersuchen“ den kombinierten Ablauf starten.")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Auslese bereit: \(vehicleContext?.modelLabel ?? "Scooter") · \(vehicleContext?.serial ?? "ohne Seriennr.")")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.accent)
                        .fixedSize(horizontal: false, vertical: true)
                }

                AppCopyrightFooter()
                    .frame(maxWidth: .infinity)
                    .padding(.top, Theme.Space.sm)
                    .padding(.bottom, Theme.Space.xxl)
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
        }
        .background(Theme.bg.ignoresSafeArea())
        // Kein navigationTitle — ScootPageHeader oben ist die einzige Überschrift (UI 5.0).
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                ScootToolbarCloseButton(action: onClose)
            }
        }
        .toolbarBackground(Theme.bg, for: .navigationBar)
        .preferredColorScheme(.dark)
    }
}
