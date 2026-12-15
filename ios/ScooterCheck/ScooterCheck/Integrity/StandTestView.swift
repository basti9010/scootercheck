import SwiftUI

/// Geführter Aufbock-Test: Anleitung → 30 s Vollgas mit Livewerten → Ergebnis in den Bericht.
struct StandTestView: View {
    @ObservedObject var ble: BleClient
    @StateObject private var recorder: StandTestRecorder
    let onSave: (StandTestReport) -> Void
    let onClose: () -> Void

    @State private var confirmedSafety = false

    init(ble: BleClient, allowedKmh: Double, onSave: @escaping (StandTestReport) -> Void, onClose: @escaping () -> Void) {
        self.ble = ble
        _recorder = StateObject(wrappedValue: StandTestRecorder(allowedKmh: allowedKmh))
        self.onSave = onSave
        self.onClose = onClose
    }

    private var isConnected: Bool { ble.isLiveTelemetryActive }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.section) {
                    switch recorder.phase {
                    case .ready: instructions
                    case .running: runningBlock
                    case .finished: resultBlock
                    }
                }
                .scootPagePadding()
                .padding(.vertical, Theme.Space.lg)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Aufbock-Test")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Schließen") { close() }
                }
            }
        }
        .onChange(of: ble.liveTelemetry) { snap in
            recorder.ingest(snap)
        }
        .onChange(of: recorder.phase) { phase in
            ble.liveFocusMode = phase == .running
        }
        .onDisappear { ble.liveFocusMode = false }
    }

    // MARK: Anleitung

    private var instructions: some View {
        VStack(alignment: .leading, spacing: Theme.Space.lg) {
            Text("Misst die Spitzengeschwindigkeit bei frei drehendem Rad.")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
            VStack(alignment: .leading, spacing: Theme.Space.md) {
                step(1, "Roller sicher aufbocken, sodass das Antriebsrad frei in der Luft dreht.")
                step(2, "Höchste Fahrstufe wählen (z. B. Sport).")
                step(3, "Hände, Kleidung und Kabel weg vom Rad. Niemand steht daneben.")
                step(4, "Start tippen und \(Int(recorder.plannedSeconds)) Sekunden Vollgas geben.")
            }
            Text(String(format: "Zulässig sind bis %.0f km/h. Gewertet wird das Tempo, das der Roller mindestens %.0f s hält, nicht die kurze Spitze beim Hochbeschleunigen.", recorder.allowedKmh, StandTestReport.holdSeconds))
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Toggle(isOn: $confirmedSafety) {
                Text("Roller ist aufgebockt, das Rad dreht frei")
                    .font(Theme.body)
                    .foregroundStyle(Theme.textBody)
            }
            .tint(Theme.accent)
            if !isConnected {
                Text("Keine Livedaten. Erst den Roller auslesen und verbunden bleiben.")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.warn)
            }
            primaryButton("Test starten", enabled: confirmedSafety && isConnected) {
                recorder.start()
            }
        }
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
            Text("\(n).")
                .font(Theme.body.weight(.semibold))
                .foregroundStyle(Theme.accent)
            Text(text)
                .font(Theme.body)
                .foregroundStyle(Theme.textBody)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Läuft

    private var runningBlock: some View {
        VStack(spacing: Theme.Space.lg) {
            Text("Vollgas halten")
                .font(Theme.sectionTitle)
                .foregroundStyle(Theme.textPrimary)
            Text(ble.liveTelemetry.speedKmh.map { String(format: "%.1f", $0) } ?? "–")
                .font(Theme.liveHero)
                .foregroundStyle(speedColor(ble.liveTelemetry.speedKmh))
                .monospacedDigit()
            Text("km/h")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
            ProgressView(value: min(recorder.elapsed, recorder.plannedSeconds), total: recorder.plannedSeconds)
                .tint(Theme.accent)
            Text("noch \(Int(recorder.remaining.rounded(.up))) s")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
                .monospacedDigit()
            peaksRow
            Button("Abbrechen") { recorder.stopEarly() }
                .font(Theme.buttonSecondary)
                .foregroundStyle(Theme.textSecondary)
                .frame(minHeight: Theme.Control.secondaryMinHeight)
        }
        .frame(maxWidth: .infinity)
    }

    private var peaksRow: some View {
        HStack(spacing: Theme.Space.lg) {
            metric("Spitze", recorder.peakSpeedKmh.map { String(format: "%.1f km/h", $0) })
            metric("Strom", recorder.peakCurrentA.map { String(format: "%.1f A", $0) })
            metric("Leistung", recorder.peakPowerW.map { String(format: "%.0f W", $0) })
        }
    }

    private func metric(_ title: String, _ value: String?) -> some View {
        VStack(spacing: 2) {
            Text(value ?? "–")
                .font(Theme.keyFactValue)
                .foregroundStyle(Theme.textPrimary)
                .monospacedDigit()
            Text(title)
                .font(Theme.meta)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func speedColor(_ kmh: Double?) -> Color {
        guard let kmh else { return Theme.textMuted }
        return kmh >= recorder.allowedKmh + StandTestReport.toleranceKmh ? Theme.warn : Theme.textPrimary
    }

    // MARK: Ergebnis

    @ViewBuilder
    private var resultBlock: some View {
        if let report = recorder.report {
            VStack(alignment: .leading, spacing: Theme.Space.lg) {
                Text(report.exceedsAllowed ? "Indiz: schneller als zulässig" : "Ergebnis")
                    .font(Theme.verdictHeadline)
                    .foregroundStyle(report.exceedsAllowed ? Theme.danger : Theme.textPrimary)
                Text(StandTestCheck.sentence(for: report))
                    .font(Theme.body)
                    .foregroundStyle(Theme.textBody)
                    .fixedSize(horizontal: false, vertical: true)
                peaksRow
                primaryButton("In den Bericht übernehmen", enabled: report.speedSampleCount > 0) {
                    onSave(report)
                    close()
                }
                Button("Wiederholen") { recorder.reset() }
                    .font(Theme.buttonSecondary)
                    .foregroundStyle(Theme.accent)
                    .frame(maxWidth: .infinity, minHeight: Theme.Control.secondaryMinHeight)
            }
        }
    }

    private func primaryButton(_ title: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(Theme.button)
                .foregroundStyle(Theme.ink)
                .frame(maxWidth: .infinity, minHeight: Theme.Control.buttonMinHeight)
                .background(enabled ? Theme.accent : Theme.textMuted.opacity(0.4))
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.button, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func close() {
        recorder.reset()
        ble.liveFocusMode = false
        onClose()
    }
}
