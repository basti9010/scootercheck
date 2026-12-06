import SwiftUI

/// Premium Diagnostic Animation 2.0 — mehrschichtige fotorealistische Fahrzeugdiagnostik.
/// Keine GIF-Einzelbilder. Native SwiftUI (Canvas / TimelineView / Bézier).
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
        case .connecting: return 0.45
        case .reading: return 1.0
        case .completed: return 0.7
        default: return designPreviewLoop ? 1.0 : 0.15
        }
    }

    var body: some View {
        VStack(spacing: Theme.Space.md) {
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                ZStack {
                    Color(hex: 0x12171C)

                    // Ebene 1+2: fotorealistischer Scooter inkl. Cutaway-Platinen
                    Image("diag_scooter_f3_cutaway")
                        .resizable()
                        .scaledToFit()
                        .frame(width: w * 0.62, height: h * 0.86)
                        .position(x: w * 0.34, y: h * 0.54)
                        .accessibilityHidden(true)

                    // Ebene 3: animierte Leuchtmasken über dem Cutaway
                    if boardGlowActive && animationsAllowed {
                        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
                            PCBGlowOverlay(
                                time: timeline.date.timeIntervalSinceReferenceDate,
                                intensity: boardGlowIntensity
                            )
                            .frame(width: w * 0.28, height: h * 0.22)
                            .position(x: w * 0.30, y: h * 0.58)
                        }
                    } else if boardGlowActive {
                        PCBGlowOverlay(time: 0, intensity: boardGlowIntensity * 0.55, staticPose: true)
                            .frame(width: w * 0.28, height: h * 0.22)
                            .position(x: w * 0.30, y: h * 0.58)
                    }

                    // Ebene 4: binärer Datenstrom (metaphorisch, keine Fahrzeugdaten)
                    if showBinaryStream {
                        if animateStream {
                            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
                                BinaryDataStreamCanvas(
                                    time: timeline.date.timeIntervalSinceReferenceDate,
                                    paths: Self.streamPaths(width: w, height: h)
                                )
                            }
                        } else {
                            BinaryDataStreamCanvas(
                                time: 0,
                                paths: Self.streamPaths(width: w, height: h),
                                staticPose: true
                            )
                        }
                    }

                    // Ebene 5+6: Smartphone-Gehäuse + native Displayinhalte
                    Group {
                        if designPreviewLoop && animationsAllowed {
                            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
                                phoneStack(previewTime: timeline.date.timeIntervalSinceReferenceDate)
                            }
                        } else {
                            phoneStack(previewTime: 0)
                        }
                    }
                    .frame(width: min(128, w * 0.30), height: h * 0.90)
                    .position(x: w * 0.80, y: h * 0.50)

                    if resolvedState == .scanning && animationsAllowed {
                        scanningPulse
                            .position(x: w * 0.80, y: h * 0.12)
                    }

                    if resolvedState == .error {
                        errorBadge
                            .position(x: w * 0.5, y: h * 0.12)
                    }

                    if resolvedState == .completed {
                        completedBadge
                            .position(x: w * 0.5, y: h * 0.10)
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

    // MARK: - Phone (Ebene 5 Gehäuse + Ebene 6 native UI)

    private func phoneStack(previewTime: TimeInterval) -> some View {
        let ecu = barValue(ecuProgress, preview: DesignPreviewProgress.ecu(previewTime))
        let vehicle = barValue(vehicleProgress, preview: DesignPreviewProgress.vehicle(previewTime))
        let battery = barValue(batteryProgress, preview: DesignPreviewProgress.battery(previewTime))
        return ZStack {
            Image("diag_phone_bezel")
                .resizable()
                .scaledToFit()
                .accessibilityHidden(true)

            // Native Display — scharf, unabhängig von Asset-Auflösung
            GeometryReader { g in
                let insetX = g.size.width * 0.10
                let insetTop = g.size.height * 0.10
                let insetBottom = g.size.height * 0.08
                VStack(spacing: 7) {
                    HStack(spacing: 0) {
                        Text("Scooter")
                            .foregroundStyle(Color(hex: 0xF4F7FA))
                        Text("Check")
                            .foregroundStyle(Color(hex: 0x6BDBC2))
                    }
                    .font(.system(size: max(9, g.size.width * 0.11), weight: .semibold))
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                    .padding(.top, 4)

                    VStack(alignment: .leading, spacing: 6) {
                        transferBar(title: "Steuergeräte", value: ecu)
                        transferBar(title: "Fahrzeugdaten", value: vehicle)
                        transferBar(title: "Batteriedaten", value: battery)
                    }

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, insetX)
                .padding(.top, insetTop)
                .padding(.bottom, insetBottom)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: g.size.width * 0.12, style: .continuous)
                        .fill(Color(hex: 0x1D232A).opacity(0.92))
                        .padding(.horizontal, g.size.width * 0.06)
                        .padding(.vertical, g.size.height * 0.05)
                )
            }
        }
        .accessibilityHidden(true)
    }

    /// IDLE: keine gefüllten Balken. Design-Preview: zeitgesteuert (nur QA).
    private func barValue(_ live: Double?, preview: Double) -> Double? {
        if designPreviewLoop { return preview }
        switch resolvedState {
        case .idle, .scanning: return nil
        default: return live
        }
    }

    private func transferBar(title: String, value: Double?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 8, weight: .medium))
                .foregroundStyle(Color(hex: 0x93A1AE))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.08))
                    if let value {
                        Capsule()
                            .fill(Color(hex: 0x6BDBC2))
                            .frame(width: max(4, g.size.width * min(1, max(0, value))))
                    } else if resolvedState == .connecting || resolvedState == .scanning || resolvedState == .reading {
                        IndeterminateBarCapsule(active: animationsAllowed)
                            .frame(width: g.size.width * 0.38)
                    }
                }
            }
            .frame(height: 5)
        }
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

    /// Zwei bis drei dezente Bézier-Bahnen von Platinen → Display.
    private static func streamPaths(width w: CGFloat, height h: CGFloat) -> [BinaryStreamPath] {
        let start = CGPoint(x: w * 0.42, y: h * 0.54)
        let end = CGPoint(x: w * 0.68, y: h * 0.42)
        return [
            BinaryStreamPath(
                start: start,
                control1: CGPoint(x: w * 0.50, y: h * 0.28),
                control2: CGPoint(x: w * 0.60, y: h * 0.34),
                end: end
            ),
            BinaryStreamPath(
                start: CGPoint(x: start.x, y: start.y + h * 0.04),
                control1: CGPoint(x: w * 0.52, y: h * 0.48),
                control2: CGPoint(x: w * 0.62, y: h * 0.50),
                end: CGPoint(x: end.x, y: end.y + h * 0.08)
            ),
            BinaryStreamPath(
                start: CGPoint(x: start.x - w * 0.02, y: start.y - h * 0.03),
                control1: CGPoint(x: w * 0.48, y: h * 0.18),
                control2: CGPoint(x: w * 0.58, y: h * 0.22),
                end: CGPoint(x: end.x, y: end.y - h * 0.05)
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

// MARK: - Design-Preview Fortschritt (~15 s Zyklus, nur QA)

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

// MARK: - PCB glow (Ebene 3)

private struct PCBGlowOverlay: View {
    let time: TimeInterval
    var intensity: Double = 1
    var staticPose: Bool = false

    var body: some View {
        Canvas { context, size in
            let centers: [(CGPoint, Double, Double)] = [
                (CGPoint(x: size.width * 0.35, y: size.height * 0.45), 0.0, 2.4),
                (CGPoint(x: size.width * 0.58, y: size.height * 0.40), 0.7, 2.8),
                (CGPoint(x: size.width * 0.48, y: size.height * 0.62), 1.4, 3.1)
            ]
            for (c, phase, period) in centers {
                let pulse: Double
                if staticPose {
                    pulse = 0.55
                } else {
                    let u = ((time + phase) / period).truncatingRemainder(dividingBy: 1.0)
                    // Sanftes Aufleuchten/Abdimmen (Halbperiode sinusförmig)
                    pulse = 0.35 + 0.65 * (0.5 + 0.5 * sin(u * .pi * 2))
                }
                let radius = min(size.width, size.height) * 0.42
                let rect = CGRect(
                    x: c.x - radius,
                    y: c.y - radius,
                    width: radius * 2,
                    height: radius * 2
                )
                let alpha = pulse * intensity * 0.55
                context.fill(
                    Path(ellipseIn: rect),
                    with: .radialGradient(
                        Gradient(colors: [
                            Color(hex: 0x6BDBC2).opacity(alpha),
                            Color(hex: 0x6BDBC2).opacity(alpha * 0.25),
                            .clear
                        ]),
                        center: c,
                        startRadius: 0,
                        endRadius: radius
                    )
                )
            }
        }
        .blendMode(.plusLighter)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Binary stream along cubic Bézier (Ebene 4)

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

    /// ~3–4 s Übertragungsdauer pro Ziffer.
    private let travelDuration: Double = 3.6
    private let particlesPerPath = 8

    var body: some View {
        Canvas { context, _ in
            for (pathIndex, path) in paths.enumerated() {
                var guide = Path()
                guide.move(to: path.start)
                guide.addCurve(to: path.end, control1: path.control1, control2: path.control2)
                context.stroke(guide, with: .color(Color(hex: 0x6BDBC2).opacity(0.12)), lineWidth: 1.2)

                for i in 0..<particlesPerPath {
                    let phase = (Double(i) + Double(pathIndex) * 0.27) / Double(particlesPerPath)
                    let t: Double
                    if staticPose {
                        if i % 3 != 0 { continue }
                        t = phase
                    } else {
                        t = (time / travelDuration + phase).truncatingRemainder(dividingBy: 1.0)
                    }
                    let p = cubicPoint(t: t, p0: path.start, p1: path.control1, p2: path.control2, p3: path.end)
                    let fadeIn = smoothstep(0, 0.10, t)
                    let fadeOut = 1 - smoothstep(0.86, 1.0, t)
                    let alpha = fadeIn * fadeOut * 0.92
                    let bit = ((i + pathIndex + Int(floor(time * 2))) % 2 == 0) ? "1" : "0"

                    let label = Text(bit)
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundColor(Color(hex: 0x6BDBC2).opacity(alpha))
                    context.draw(context.resolve(label), at: CGPoint(x: p.x - 3, y: p.y - 6))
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
            .offset(x: active && phase ? 22 : 0)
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
                ecuProgress: nil,
                vehicleProgress: nil,
                batteryProgress: nil,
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
            .previewDisplayName("Design Preview 15s")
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
