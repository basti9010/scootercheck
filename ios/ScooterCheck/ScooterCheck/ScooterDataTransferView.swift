import SwiftUI

/// Premium Diagnostic Animation 2.1 — fotorealistische Studiokomposition.
/// Native SwiftUI (Canvas / TimelineView / Bézier). Keine GIF-Einzelbilder.
struct ScooterDataTransferView: View {
    /// Drei Balken: Steuergeräte / Fahrzeugdaten / Batteriedaten. `nil` = unbestimmt.
    var ecuProgress: Double?
    var vehicleProgress: Double?
    var batteryProgress: Double?
    /// Laufende Auslese — steuert Strom-Animation (Legacy-Kompatibilität).
    var isTransferring: Bool = true
    /// Expliziter Animationszustand; wenn `nil`, aus Progress/`isTransferring` abgeleitet.
    var animationState: DiagnosticAnimationState? = nil
    /// Statuszeile unter der Grafik (echter BLE-Status).
    var statusText: String = ""
    var height: CGFloat = 200
    /// Isolierte Designvorschau (~15 s) — nur für Previews/QA, nicht produktiv.
    var designPreviewLoop: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    /// Normierte Layout-Anker der Unified-Studiografik (2048×1152).
    private enum Layout {
        /// Cutaway / Platinen-Cluster (Ursprung des Datenstroms).
        static let pcb = CGRect(x: 0.28, y: 0.52, width: 0.22, height: 0.22)
        /// Smartphone-Displayfläche für native UI.
        static let screen = CGRect(x: 0.705, y: 0.14, width: 0.195, height: 0.72)
        /// Empfangspunkt im Display (Ziel der Bahnen).
        static let receive = CGPoint(x: 0.78, y: 0.42)
    }

    private var resolvedState: DiagnosticAnimationState {
        if let animationState { return animationState }
        if isTransferring { return .reading }
        return .idle
    }

    private var animationsAllowed: Bool {
        !reduceMotion && scenePhase == .active
    }

    private var showBinaryStream: Bool {
        switch resolvedState {
        case .reading, .completed: return true
        case .connecting where designPreviewLoop: return true
        default: return false
        }
    }

    private var animateStream: Bool {
        animationsAllowed && showBinaryStream && resolvedState != .completed && resolvedState != .error
    }

    private var boardGlowActive: Bool {
        switch resolvedState {
        case .connecting, .reading, .completed: return true
        case .scanning where designPreviewLoop: return true
        default: return false
        }
    }

    private var boardGlowIntensity: Double {
        switch resolvedState {
        case .connecting: return 0.55
        case .reading: return 1.0
        case .completed: return 0.75
        default: return designPreviewLoop ? 1.0 : 0.2
        }
    }

    var body: some View {
        VStack(spacing: Theme.Space.md) {
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                ZStack {
                    Color(hex: 0x12171C)

                    // Ebene 1+2+5: einheitliche Studiokomposition (Scooter + Phone)
                    Image("diag_unified_scene")
                        .resizable()
                        .scaledToFill()
                        .frame(width: w, height: h)
                        .clipped()
                        .accessibilityHidden(true)

                    // Ebene 3: präzise Platinen-Leuchtmaske (keine freischwebenden Kreise)
                    if boardGlowActive {
                        let pcbFrame = rect(Layout.pcb, in: w, h)
                        if animationsAllowed {
                            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
                                PCBChipGlowLayer(
                                    time: timeline.date.timeIntervalSinceReferenceDate,
                                    intensity: boardGlowIntensity
                                )
                                .frame(width: pcbFrame.width, height: pcbFrame.height)
                                .position(x: pcbFrame.midX, y: pcbFrame.midY)
                            }
                        } else {
                            PCBChipGlowLayer(time: 0, intensity: boardGlowIntensity * 0.6, staticPose: true)
                                .frame(width: pcbFrame.width, height: pcbFrame.height)
                                .position(x: pcbFrame.midX, y: pcbFrame.midY)
                        }
                    }

                    // Ebene 4: zusammenhängender Binärstrom Platinen → Display
                    if showBinaryStream {
                        let paths = Self.streamPaths(width: w, height: h)
                        if animateStream {
                            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
                                BinaryDataStreamCanvas(
                                    time: timeline.date.timeIntervalSinceReferenceDate,
                                    paths: paths,
                                    receivePulseAt: CGPoint(x: w * Layout.receive.x, y: h * Layout.receive.y)
                                )
                            }
                        } else {
                            BinaryDataStreamCanvas(
                                time: 0,
                                paths: paths,
                                staticPose: true,
                                receivePulseAt: CGPoint(x: w * Layout.receive.x, y: h * Layout.receive.y)
                            )
                        }
                    }

                    // Ebene 6: native Displayinhalte im Screen-Rect der Studiografik
                    let screen = rect(Layout.screen, in: w, h)
                    Group {
                        if designPreviewLoop && animationsAllowed {
                            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
                                phoneDisplay(previewTime: timeline.date.timeIntervalSinceReferenceDate)
                            }
                        } else {
                            phoneDisplay(previewTime: 0)
                        }
                    }
                    .frame(width: screen.width, height: screen.height)
                    .position(x: screen.midX, y: screen.midY)

                    if resolvedState == .scanning && animationsAllowed {
                        scanningPulse
                            .position(x: w * 0.82, y: h * 0.08)
                    }

                    if resolvedState == .error {
                        errorBadge.position(x: w * 0.5, y: h * 0.08)
                    }

                    if resolvedState == .completed {
                        completedBadge.position(x: w * 0.5, y: h * 0.08)
                    }

                    if designPreviewLoop {
                        Text("DEMO 15s")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Color(hex: 0x6BDBC2))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.55))
                            .clipShape(Capsule())
                            .position(x: w * 0.12, y: h * 0.08)
                    }
                }
            }
            .frame(height: height)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Theme.Radius.large, style: .continuous)
                    .stroke(Theme.border.opacity(0.5), lineWidth: Theme.Control.hairline)
            )

            if !statusText.isEmpty {
                Text(statusText)
                    .font(Theme.body)
                    .foregroundStyle(Color(hex: 0x93A1AE))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Datenübertragung")
        .accessibilityValue(statusText.isEmpty ? resolvedState.accessibilityLabel : statusText)
    }

    private func rect(_ r: CGRect, in w: CGFloat, _ h: CGFloat) -> CGRect {
        CGRect(x: r.origin.x * w, y: r.origin.y * h, width: r.width * w, height: r.height * h)
    }

    // MARK: - Native phone display (Ebene 6)

    private func phoneDisplay(previewTime: TimeInterval) -> some View {
        let ecu = barValue(ecuProgress, preview: DesignPreviewProgress.ecu(previewTime))
        let vehicle = barValue(vehicleProgress, preview: DesignPreviewProgress.vehicle(previewTime))
        let battery = barValue(batteryProgress, preview: DesignPreviewProgress.battery(previewTime))

        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                Text("Scooter")
                    .foregroundStyle(Color(hex: 0xF4F7FA))
                Text("Check")
                    .foregroundStyle(Color(hex: 0x6BDBC2))
            }
            .font(.system(size: 13, weight: .bold))
            .minimumScaleFactor(0.75)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 10)

            VStack(spacing: 8) {
                transferRow(title: "Steuergeräte", systemImage: "cpu", value: ecu)
                transferRow(title: "Fahrzeugdaten", systemImage: "cylinder.split.1x2", value: vehicle)
                transferRow(title: "Batteriedaten", systemImage: "battery.100", value: battery)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 8)
        .padding(.top, 14)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .accessibilityHidden(true)
    }

    private func barValue(_ live: Double?, preview: Double) -> Double? {
        if designPreviewLoop { return preview }
        switch resolvedState {
        case .idle, .scanning: return nil
        default: return live
        }
    }

    private func transferRow(title: String, systemImage: String, value: Double?) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x6BDBC2).opacity(0.9))
                Text(title)
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(Color(hex: 0xC5D0D8))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    // Inaktive Spur: dunkelgrau (nicht weiß)
                    Capsule()
                        .fill(Color(hex: 0x2A323A))
                    if let value {
                        Capsule()
                            .fill(Color(hex: 0x6BDBC2))
                            .frame(width: max(5, g.size.width * min(1, max(0, value))))
                    } else if resolvedState == .connecting || resolvedState == .scanning || resolvedState == .reading {
                        IndeterminateBarCapsule(active: animationsAllowed)
                            .frame(width: g.size.width * 0.36)
                    }
                }
            }
            .frame(height: 6)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color(hex: 0x141A20).opacity(0.72))
        )
    }

    private var scanningPulse: some View {
        TimelineView(.animation(minimumInterval: 0.5, paused: !animationsAllowed)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let opacity = animationsAllowed ? (0.45 + 0.55 * (0.5 + 0.5 * sin(t * .pi))) : 0.85
            Image(systemName: "antenna.radiowaves.left.and.right")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color(hex: 0x6BDBC2))
                .opacity(opacity)
        }
    }

    private var errorBadge: some View {
        Text("Auslese unterbrochen")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Color(hex: 0xFF6B6B))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.black.opacity(0.55))
            .clipShape(Capsule())
    }

    private var completedBadge: some View {
        Label("Datenübertragung abgeschlossen", systemImage: "checkmark.circle.fill")
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(Color(hex: 0x6BDBC2))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Color.black.opacity(0.55))
            .clipShape(Capsule())
    }

    /// Zwei bis drei eng benachbarte, geschwungene Bahnen: Platinen → Display.
    private static func streamPaths(width w: CGFloat, height h: CGFloat) -> [BinaryStreamPath] {
        let origin = CGPoint(x: w * (Layout.pcb.midX + 0.02), y: h * Layout.pcb.midY)
        let target = CGPoint(x: w * Layout.receive.x, y: h * Layout.receive.y)
        let spread: CGFloat = h * 0.028
        return [
            BinaryStreamPath(
                start: origin,
                control1: CGPoint(x: w * 0.48, y: h * 0.30),
                control2: CGPoint(x: w * 0.62, y: h * 0.32),
                end: target
            ),
            BinaryStreamPath(
                start: CGPoint(x: origin.x, y: origin.y + spread),
                control1: CGPoint(x: w * 0.49, y: h * 0.40),
                control2: CGPoint(x: w * 0.63, y: h * 0.42),
                end: CGPoint(x: target.x, y: target.y + spread * 0.85)
            ),
            BinaryStreamPath(
                start: CGPoint(x: origin.x - w * 0.01, y: origin.y - spread * 0.7),
                control1: CGPoint(x: w * 0.47, y: h * 0.24),
                control2: CGPoint(x: w * 0.61, y: h * 0.26),
                end: CGPoint(x: target.x, y: target.y - spread * 0.7)
            )
        ]
    }
}

// MARK: - Animation state

enum DiagnosticAnimationState: Equatable {
    case idle
    case scanning
    case connecting
    case reading
    case completed
    case error

    var accessibilityLabel: String {
        switch self {
        case .idle: return "Bereit"
        case .scanning: return "Bluetooth-Suche"
        case .connecting: return "Verbindung"
        case .reading: return "Auslesen"
        case .completed: return "Abgeschlossen"
        case .error: return "Fehler"
        }
    }

    /// Mappt echte BLE-Phasen — keine erfundenen Erfolge.
    static func from(phase: BleClient.Phase, isVehicleDump: Bool) -> DiagnosticAnimationState {
        switch phase {
        case .idle: return .idle
        case .scanning: return .scanning
        case .connecting, .detecting, .handshake, .waitingButton:
            return .connecting
        case .dumping:
            return isVehicleDump ? .reading : .connecting
        case .done:
            return .completed
        case .failed:
            return .error
        }
    }
}

// MARK: - Design-Preview Fortschritt (~15 s Zyklus, nur QA / DEMO)

enum DesignPreviewProgress {
    /// Steuergeräte 0–5 s, Fahrzeugdaten 3–9 s, Batteriedaten 7–12 s, Hold bis 15 s.
    static func ecu(_ t: TimeInterval) -> Double {
        ramp(t.truncatingRemainder(dividingBy: 15), from: 0, to: 5)
    }

    static func vehicle(_ t: TimeInterval) -> Double {
        ramp(t.truncatingRemainder(dividingBy: 15), from: 3, to: 9)
    }

    static func battery(_ t: TimeInterval) -> Double {
        ramp(t.truncatingRemainder(dividingBy: 15), from: 7, to: 12)
    }

    private static func ramp(_ t: Double, from: Double, to: Double) -> Double {
        if t <= from { return 0 }
        if t >= to { return 1 }
        return (t - from) / (to - from)
    }
}

// MARK: - PCB chip / trace glow (Ebene 3) — keine großen Kreise

private struct PCBChipGlowLayer: View {
    let time: TimeInterval
    var intensity: Double = 1
    var staticPose: Bool = false

    /// Relative Chip-Hotspots innerhalb der Maske (klein, auf Bauteilen).
    private let chips: [(CGPoint, CGSize, Double, Double)] = [
        // center, size, phase, period
        (CGPoint(x: 0.42, y: 0.48), CGSize(width: 0.16, height: 0.22), 0.0, 2.5),
        (CGPoint(x: 0.62, y: 0.40), CGSize(width: 0.12, height: 0.16), 0.8, 2.8),
        (CGPoint(x: 0.28, y: 0.55), CGSize(width: 0.10, height: 0.14), 1.5, 3.0),
        (CGPoint(x: 0.55, y: 0.62), CGSize(width: 0.09, height: 0.12), 0.4, 2.6),
        (CGPoint(x: 0.72, y: 0.58), CGSize(width: 0.08, height: 0.10), 1.1, 2.9)
    ]

    var body: some View {
        ZStack {
            Image("diag_pcb_glow_mask")
                .resizable()
                .scaledToFit()
                .opacity(0.35 * intensity)
                .blendMode(.screen)

            Canvas { context, size in
                for (center, chipSize, phase, period) in chips {
                    let pulse: Double
                    if staticPose {
                        pulse = 0.55
                    } else {
                        let u = ((time + phase) / period).truncatingRemainder(dividingBy: 1.0)
                        pulse = 0.25 + 0.75 * (0.5 + 0.5 * sin(u * .pi * 2))
                    }
                    let rect = CGRect(
                        x: size.width * (center.x - chipSize.width / 2),
                        y: size.height * (center.y - chipSize.height / 2),
                        width: size.width * chipSize.width,
                        height: size.height * chipSize.height
                    )
                    let alpha = pulse * intensity * 0.55
                    // Kleine Chip-Masken, kein großer Kreis
                    var path = Path(roundedRect: rect, cornerRadius: min(rect.width, rect.height) * 0.18)
                    context.fill(path, with: .color(Color(hex: 0x6BDBC2).opacity(alpha)))

                    // Dezenter Trace-Impuls entlang horizontaler Leiterbahn
                    if !staticPose {
                        let sweep = ((time + phase * 0.5) / (period * 1.2)).truncatingRemainder(dividingBy: 1.0)
                        let traceY = rect.midY
                        let traceX = size.width * (0.15 + 0.7 * sweep)
                        let traceRect = CGRect(x: traceX - 6, y: traceY - 1.2, width: 14, height: 2.4)
                        context.fill(
                            Path(roundedRect: traceRect, cornerRadius: 1),
                            with: .color(Color(hex: 0x6BDBC2).opacity(alpha * 0.7))
                        )
                    }
                }
            }
            .blendMode(.plusLighter)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Binary stream (Ebene 4)

private struct BinaryStreamPath {
    let start: CGPoint
    let control1: CGPoint
    let control2: CGPoint
    let end: CGPoint
}

private struct BinaryDataStreamCanvas: View {
    let time: TimeInterval
    let paths: [BinaryStreamPath]
    var staticPose: Bool = false
    var receivePulseAt: CGPoint? = nil

    /// ~3,5–4,5 s Übertragungsdauer pro Ziffer.
    private let travelDuration: Double = 4.0
    /// Gleichmäßige Abstände — dichter, zusammenhängender Strom.
    private let particlesPerPath = 10

    var body: some View {
        Canvas { context, _ in
            for (pathIndex, path) in paths.enumerated() {
                var guide = Path()
                guide.move(to: path.start)
                guide.addCurve(to: path.end, control1: path.control1, control2: path.control2)
                context.stroke(guide, with: .color(Color(hex: 0x6BDBC2).opacity(0.10)), lineWidth: 1.0)

                for i in 0..<particlesPerPath {
                    // Gleichmäßiger Phasenversatz entlang der Bahn
                    let phase = Double(i) / Double(particlesPerPath)
                    let pathPhase = Double(pathIndex) * 0.08
                    let t: Double
                    if staticPose {
                        t = (phase + pathPhase).truncatingRemainder(dividingBy: 1.0)
                    } else {
                        t = (time / travelDuration + phase + pathPhase).truncatingRemainder(dividingBy: 1.0)
                    }
                    let p = cubicPoint(t: t, p0: path.start, p1: path.control1, p2: path.control2, p3: path.end)
                    let fadeIn = smoothstep(0, 0.08, t)
                    let fadeOut = 1 - smoothstep(0.88, 1.0, t)
                    let alpha = fadeIn * fadeOut * 0.95
                    let bit = ((i + pathIndex) % 2 == 0) ? "1" : "0"

                    let label = Text(bit)
                        .font(.system(size: 15, weight: .semibold, design: .monospaced))
                        .foregroundColor(Color(hex: 0x6BDBC2).opacity(alpha))
                    context.draw(context.resolve(label), at: CGPoint(x: p.x - 4, y: p.y - 8))

                    // Dezenter Empfangsimpuls am Display
                    if !staticPose, t > 0.92, let recv = receivePulseAt {
                        let pulse = smoothstep(0.92, 1.0, t)
                        let r = 3.0 + 5.0 * pulse
                        let ring = Path(ellipseIn: CGRect(x: recv.x - r, y: recv.y - r, width: r * 2, height: r * 2))
                        context.stroke(ring, with: .color(Color(hex: 0x6BDBC2).opacity(0.25 * (1 - pulse))), lineWidth: 1)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func cubicPoint(t: Double, p0: CGPoint, p1: CGPoint, p2: CGPoint, p3: CGPoint) -> CGPoint {
        let u = 1 - t
        let tt = t * t
        let uu = u * u
        let uuu = uu * u
        let ttt = tt * t
        let x = uuu * p0.x + 3 * uu * t * p1.x + 3 * u * tt * p2.x + ttt * p3.x
        let y = uuu * p0.y + 3 * uu * t * p1.y + 3 * u * tt * p2.y + ttt * p3.y
        return CGPoint(x: x, y: y)
    }

    private func smoothstep(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
        let t = min(1, max(0, (e1 == e0) ? 0 : (x - e0) / (e1 - e0)))
        return t * t * (3 - 2 * t)
    }
}

private struct IndeterminateBarCapsule: View {
    var active: Bool
    @State private var phase = false

    var body: some View {
        Capsule()
            .fill(Color(hex: 0x6BDBC2).opacity(0.85))
            .offset(x: active && phase ? 18 : 0)
            .animation(
                active
                    ? .easeInOut(duration: 0.9).repeatForever(autoreverses: true)
                    : .default,
                value: phase
            )
            .onAppear { if active { phase = true } }
            .onChange(of: active) { on in
                phase = on
            }
    }
}

// MARK: - Compact BLE search indicator (ersetzt großes Sonar)

struct CompactBluetoothSearchIndicator: View {
    var isScanning: Bool
    var deviceCount: Int
    var statusHint: String?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        HStack(spacing: Theme.Space.sm) {
            Image(systemName: "antenna.radiowaves.left.and.right")
                .font(.body.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .opacity(isScanning && !reduceMotion && pulse ? 0.55 : 1)

            VStack(alignment: .leading, spacing: 2) {
                Text(isScanning ? "Bluetooth-Suche aktiv" : "Bluetooth bereit")
                    .font(Theme.buttonSecondary)
                    .foregroundStyle(Theme.textPrimary)
                Text(statusHint ?? (deviceCount == 0
                    ? "Warte auf Geräte…"
                    : (deviceCount == 1 ? "1 Gerät gefunden" : "\(deviceCount) Geräte gefunden")))
                    .font(Theme.caption)
                    .foregroundStyle(Color(hex: 0x93A1AE))
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.Space.cardPadding)
        .padding(.vertical, Theme.Space.md)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .onAppear {
            guard isScanning, !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Progress mapping from BLE phase / dump

enum ScooterTransferProgressMapper {
    /// Mappt echte Phasen/Dump-Zähler auf die drei Balken. Keine erfundenen Werte.
    static func bars(
        phase: BleClient.Phase,
        dumpCurrent: Int?,
        dumpTotal: Int?
    ) -> (ecu: Double?, vehicle: Double?, battery: Double?) {
        switch phase {
        case .connecting, .detecting:
            return (nil, nil, nil)
        case .handshake, .waitingButton:
            return (nil, 0, 0)
        case .dumping:
            guard let cur = dumpCurrent, let tot = dumpTotal, tot > 0 else {
                return (1, nil, nil)
            }
            let f = Double(cur) / Double(tot)
            let ecu: Double = 1
            let vehicle: Double = min(1, max(0, f / 0.55))
            let battery: Double = f < 0.55 ? 0 : min(1, (f - 0.55) / 0.45)
            return (ecu, vehicle, battery)
        case .done:
            return (1, 1, 1)
        default:
            return (nil, nil, nil)
        }
    }
}

// MARK: - Previews (Designabnahme)

#if DEBUG
struct ScooterDataTransferView_Previews: PreviewProvider {
    static var previews: some View {
        Group {
            ScooterDataTransferView(
                ecuProgress: nil,
                vehicleProgress: nil,
                batteryProgress: nil,
                isTransferring: false,
                animationState: .idle,
                height: 220
            )
            .padding()
            .background(Color.black)
            .previewDisplayName("IDLE")

            ScooterDataTransferView(
                ecuProgress: 1,
                vehicleProgress: 0.55,
                batteryProgress: 0.2,
                isTransferring: true,
                animationState: .reading,
                statusText: "Diagnosefelder lesen",
                height: 220
            )
            .padding()
            .background(Color.black)
            .previewDisplayName("READING")

            ScooterDataTransferView(
                ecuProgress: nil,
                vehicleProgress: nil,
                batteryProgress: nil,
                isTransferring: true,
                animationState: .reading,
                height: 240,
                designPreviewLoop: true
            )
            .padding()
            .background(Color.black)
            .previewDisplayName("DEMO Preview 15s")
        }
    }
}
#endif

// MARK: - Color helper

private extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}
