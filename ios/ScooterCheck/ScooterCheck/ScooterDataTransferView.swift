import SwiftUI

/// Premium Diagnostic Animation 2.2 — fotorealistische Studiokomposition
/// mit gemeinsamem Koordinatensystem (aspect-fit). Keine GIF-/WebView-Ersatzanimation.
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
    /// Isolierte Designvorschau (~20 s) — nur für Previews/QA, nicht produktiv.
    var designPreviewLoop: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    /// Normierte Anker relativ zur Unified-Scene (3072×1728 Aspekt 16:9).
    /// Illustrative Komponenten — keine exakte F3-Pro-Teardown-Dokumentation.
    private enum Layout {
        static let sceneAspect: CGFloat = 16.0 / 9.0
        /// Cutaway-Fenster (Batterie + Controller + BMS).
        static let cutaway = CGRect(x: 0.22, y: 0.48, width: 0.34, height: 0.28)
        /// Steuergerät / Controller-Hotspot.
        static let controller = CGRect(x: 0.30, y: 0.50, width: 0.10, height: 0.14)
        /// BMS nahe Batterie.
        static let bms = CGRect(x: 0.42, y: 0.56, width: 0.08, height: 0.10)
        /// Batterie-Hauptvolumen (nur dezente Impulse, keine Vollfärbung).
        static let battery = CGRect(x: 0.36, y: 0.58, width: 0.18, height: 0.10)
        /// Datenstrom-Ursprung an sichtbarer Elektronik.
        static let streamOrigin = CGPoint(x: 0.40, y: 0.58)
        /// Smartphone-Displayfläche für native UI.
        static let screen = CGRect(x: 0.695, y: 0.12, width: 0.210, height: 0.76)
        /// Empfangspunkt im Display.
        static let receive = CGPoint(x: 0.78, y: 0.40)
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
        case .reading: return true
        case .connecting where designPreviewLoop: return true
        case .completed: return false // Datenstrom ausblenden
        default: return false
        }
    }

    private var animateStream: Bool {
        animationsAllowed && showBinaryStream
    }

    private var boardGlowActive: Bool {
        switch resolvedState {
        case .connecting, .reading, .completed: return true
        case .scanning where designPreviewLoop: return true
        default: return designPreviewLoop
        }
    }

    private var boardGlowIntensity: Double {
        switch resolvedState {
        case .connecting: return 0.45
        case .reading: return 1.0
        case .completed: return 0.35
        default: return designPreviewLoop ? 1.0 : 0.15
        }
    }

    var body: some View {
        VStack(spacing: Theme.Space.md) {
            GeometryReader { geo in
                let space = DiagnosticSceneSpace(container: geo.size, aspect: Layout.sceneAspect)
                ZStack(alignment: .topLeading) {
                    Color(hex: 0x12171C)

                    // Ebene 1+2+5: aspect-fit Studiokomposition (gemeinsames Koordinatensystem)
                    Image("diag_unified_scene")
                        .resizable()
                        .scaledToFit()
                        .frame(width: space.content.width, height: space.content.height)
                        .position(x: space.contentMidX, y: space.contentMidY)
                        .accessibilityHidden(true)

                    // Ebene 3: Komponentenbeleuchtung (Controller / BMS / dezente Batterieimpulse)
                    if boardGlowActive {
                        let cutaway = space.map(Layout.cutaway)
                        Group {
                            if animationsAllowed {
                                TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
                                    ComponentGlowLayer(
                                        time: timeline.date.timeIntervalSinceReferenceDate,
                                        intensity: boardGlowIntensity,
                                        controller: space.normalize(Layout.controller, within: Layout.cutaway),
                                        bms: space.normalize(Layout.bms, within: Layout.cutaway),
                                        battery: space.normalize(Layout.battery, within: Layout.cutaway)
                                    )
                                }
                            } else {
                                ComponentGlowLayer(
                                    time: 0,
                                    intensity: boardGlowIntensity * 0.55,
                                    staticPose: true,
                                    controller: space.normalize(Layout.controller, within: Layout.cutaway),
                                    bms: space.normalize(Layout.bms, within: Layout.cutaway),
                                    battery: space.normalize(Layout.battery, within: Layout.cutaway)
                                )
                            }
                        }
                        .frame(width: cutaway.width, height: cutaway.height)
                        .position(x: cutaway.midX, y: cutaway.midY)
                    }

                    // Ebene 4: Binärstrom (4–5 s) — nur READING / DEMO
                    if showBinaryStream {
                        let paths = streamPaths(in: space)
                        let recv = space.map(Layout.receive)
                        if animateStream {
                            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
                                BinaryDataStreamCanvas(
                                    time: timeline.date.timeIntervalSinceReferenceDate,
                                    paths: paths,
                                    receivePulseAt: recv
                                )
                            }
                        } else {
                            BinaryDataStreamCanvas(
                                time: 0,
                                paths: paths,
                                staticPose: true,
                                receivePulseAt: recv
                            )
                        }
                    }

                    // Ebene 6: native Displayinhalte — Displayhöhe voll nutzen
                    let screen = space.map(Layout.screen)
                    Group {
                        if designPreviewLoop && animationsAllowed {
                            TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
                                phoneDisplay(
                                    previewTime: timeline.date.timeIntervalSinceReferenceDate,
                                    screenSize: screen.size
                                )
                            }
                        } else {
                            phoneDisplay(previewTime: 0, screenSize: screen.size)
                        }
                    }
                    .frame(width: screen.width, height: screen.height)
                    .position(x: screen.midX, y: screen.midY)

                    if resolvedState == .scanning && animationsAllowed {
                        scanningPulse
                            .position(x: space.map(CGPoint(x: 0.84, y: 0.08)).x,
                                      y: space.map(CGPoint(x: 0.84, y: 0.08)).y)
                    }

                    if resolvedState == .error {
                        errorBadge.position(x: geo.size.width * 0.5, y: space.origin.y + 14)
                    }

                    if resolvedState == .completed {
                        completedBadge.position(x: geo.size.width * 0.5, y: space.origin.y + 14)
                    }

                    if designPreviewLoop {
                        Text("DEMO")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Color(hex: 0x6BDBC2))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Color.black.opacity(0.55))
                            .clipShape(Capsule())
                            .position(x: space.origin.x + 28, y: space.origin.y + 14)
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

    // MARK: - Native phone display (Ebene 6)

    private func phoneDisplay(previewTime: TimeInterval, screenSize: CGSize) -> some View {
        let ecu = barValue(ecuProgress, preview: DesignPreviewProgress.ecu(previewTime))
        let vehicle = barValue(vehicleProgress, preview: DesignPreviewProgress.vehicle(previewTime))
        let battery = barValue(batteryProgress, preview: DesignPreviewProgress.battery(previewTime))

        let padX = max(6, screenSize.width * 0.07)
        let padTop = max(8, screenSize.height * 0.055)
        let padBottom = max(8, screenSize.height * 0.05)
        let wordmarkSize = max(11, min(18, screenSize.width * 0.118))
        let rowSpacing = max(6, screenSize.height * 0.025)
        let titleSize = max(8, min(12, screenSize.width * 0.078))
        let barHeight = max(5, min(9, screenSize.height * 0.022))
        let cardPadV = max(5, screenSize.height * 0.012)

        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                Text("Scooter")
                    .foregroundStyle(Color(hex: 0xF4F7FA))
                Text("Check")
                    .foregroundStyle(Color(hex: 0x6BDBC2))
            }
            .font(.system(size: wordmarkSize, weight: .bold))
            .minimumScaleFactor(0.7)
            .lineLimit(1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, max(8, screenSize.height * 0.03))

            // Drei gleichmäßig verteilte Statuskarten — Displayhöhe nutzen, kein Spacer-Loch
            VStack(spacing: rowSpacing) {
                transferRow(
                    title: "Steuergeräte",
                    systemImage: "cpu",
                    value: ecu,
                    titleSize: titleSize,
                    barHeight: barHeight,
                    cardPadV: cardPadV
                )
                .frame(maxHeight: .infinity)

                transferRow(
                    title: "Fahrzeugdaten",
                    systemImage: "cylinder.split.1x2",
                    value: vehicle,
                    titleSize: titleSize,
                    barHeight: barHeight,
                    cardPadV: cardPadV
                )
                .frame(maxHeight: .infinity)

                transferRow(
                    title: "Batteriedaten",
                    systemImage: "battery.100",
                    value: battery,
                    titleSize: titleSize,
                    barHeight: barHeight,
                    cardPadV: cardPadV
                )
                .frame(maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, padX)
        .padding(.top, padTop)
        .padding(.bottom, padBottom)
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

    private func transferRow(
        title: String,
        systemImage: String,
        value: Double?,
        titleSize: CGFloat,
        barHeight: CGFloat,
        cardPadV: CGFloat
    ) -> some View {
        VStack(alignment: .leading, spacing: max(3, titleSize * 0.35)) {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: titleSize * 0.95, weight: .semibold))
                    .foregroundStyle(Color(hex: 0x6BDBC2).opacity(0.95))
                Text(title)
                    .font(.system(size: titleSize, weight: .semibold))
                    .foregroundStyle(Color(hex: 0xF4F7FA).opacity(0.92))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color(hex: 0x2A323A))
                    if let value {
                        let clamped = min(1, max(0, value))
                        // Tatsächliche 0 % = vollständig leer (kein Mindest-pt)
                        if clamped > 0.000_1 {
                            Capsule()
                                .fill(Color(hex: 0x6BDBC2))
                                .frame(width: g.size.width * clamped)
                                .animation(.easeInOut(duration: 0.35), value: clamped)
                        }
                    } else if resolvedState == .connecting || resolvedState == .scanning || resolvedState == .reading {
                        IndeterminateBarCapsule(active: animationsAllowed)
                            .frame(width: g.size.width * 0.36)
                    }
                }
            }
            .frame(height: barHeight)
        }
        .padding(.horizontal, max(6, titleSize * 0.7))
        .padding(.vertical, cardPadV)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(hex: 0x141A20).opacity(0.78))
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

    /// 2–3 enge Bézier-Bahnen in SceneSpace-Koordinaten.
    private func streamPaths(in space: DiagnosticSceneSpace) -> [BinaryStreamPath] {
        let origin = space.map(Layout.streamOrigin)
        let target = space.map(Layout.receive)
        let spread = space.content.height * 0.024
        let c1a = space.map(CGPoint(x: 0.50, y: 0.30))
        let c2a = space.map(CGPoint(x: 0.64, y: 0.32))
        let c1b = space.map(CGPoint(x: 0.51, y: 0.40))
        let c2b = space.map(CGPoint(x: 0.65, y: 0.42))
        let c1c = space.map(CGPoint(x: 0.49, y: 0.24))
        let c2c = space.map(CGPoint(x: 0.63, y: 0.26))
        return [
            BinaryStreamPath(start: origin, control1: c1a, control2: c2a, end: target),
            BinaryStreamPath(
                start: CGPoint(x: origin.x, y: origin.y + spread),
                control1: c1b,
                control2: c2b,
                end: CGPoint(x: target.x, y: target.y + spread * 0.85)
            ),
            BinaryStreamPath(
                start: CGPoint(x: origin.x - space.content.width * 0.008, y: origin.y - spread * 0.7),
                control1: c1c,
                control2: c2c,
                end: CGPoint(x: target.x, y: target.y - spread * 0.7)
            )
        ]
    }
}

// MARK: - Shared scene coordinate space (aspect-fit)

struct DiagnosticSceneSpace {
    let container: CGSize
    let content: CGSize
    let origin: CGPoint

    init(container: CGSize, aspect: CGFloat) {
        self.container = container
        let fitW: CGFloat
        let fitH: CGFloat
        if container.width / max(container.height, 1) > aspect {
            fitH = container.height
            fitW = fitH * aspect
        } else {
            fitW = container.width
            fitH = fitW / aspect
        }
        content = CGSize(width: fitW, height: fitH)
        origin = CGPoint(
            x: (container.width - fitW) * 0.5,
            y: (container.height - fitH) * 0.5
        )
    }

    var contentMidX: CGFloat { origin.x + content.width * 0.5 }
    var contentMidY: CGFloat { origin.y + content.height * 0.5 }

    func map(_ r: CGRect) -> CGRect {
        CGRect(
            x: origin.x + r.origin.x * content.width,
            y: origin.y + r.origin.y * content.height,
            width: r.width * content.width,
            height: r.height * content.height
        )
    }

    func map(_ p: CGPoint) -> CGPoint {
        CGPoint(
            x: origin.x + p.x * content.width,
            y: origin.y + p.y * content.height
        )
    }

    /// Normiert einen Scene-Rect relativ zu einem Parent-Rect (für Glow innerhalb Cutaway).
    func normalize(_ child: CGRect, within parent: CGRect) -> CGRect {
        guard parent.width > 0, parent.height > 0 else { return .zero }
        return CGRect(
            x: (child.minX - parent.minX) / parent.width,
            y: (child.minY - parent.minY) / parent.height,
            width: child.width / parent.width,
            height: child.height / parent.height
        )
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

// MARK: - Design-Preview Fortschritt (~20 s Zyklus, nur DEMO)

enum DesignPreviewProgress {
    /// 0–3 Elektronik, 3–8 ECU, 6–13 Fahrzeug, 10–17 Batterie, 17–20 Hold.
    static let cycle: Double = 20

    static func electronicsActive(_ t: TimeInterval) -> Bool {
        t.truncatingRemainder(dividingBy: cycle) >= 0
    }

    static func ecu(_ t: TimeInterval) -> Double {
        ramp(t.truncatingRemainder(dividingBy: cycle), from: 3, to: 8)
    }

    static func vehicle(_ t: TimeInterval) -> Double {
        ramp(t.truncatingRemainder(dividingBy: cycle), from: 6, to: 13)
    }

    static func battery(_ t: TimeInterval) -> Double {
        ramp(t.truncatingRemainder(dividingBy: cycle), from: 10, to: 17)
    }

    private static func ramp(_ t: Double, from: Double, to: Double) -> Double {
        if t <= from { return 0 }
        if t >= to { return 1 }
        return (t - from) / (to - from)
    }
}

// MARK: - Component glow (Ebene 3) — Controller / BMS / dezente Batterie

private struct ComponentGlowLayer: View {
    let time: TimeInterval
    var intensity: Double = 1
    var staticPose: Bool = false
    var controller: CGRect
    var bms: CGRect
    var battery: CGRect

    var body: some View {
        ZStack {
            Image("diag_pcb_glow_mask")
                .resizable()
                .scaledToFit()
                .opacity(0.28 * intensity)
                .blendMode(.screen)

            Canvas { context, size in
                // Controller — stärkere Impulse
                drawModule(
                    context: context,
                    size: size,
                    rect: controller,
                    phase: 0.0,
                    period: 2.6,
                    strength: 0.7
                )
                // BMS — versetzt
                drawModule(
                    context: context,
                    size: size,
                    rect: bms,
                    phase: 1.1,
                    period: 2.9,
                    strength: 0.55
                )
                // Batterie — nur dezente Kantenimpulse, keine Vollfärbung
                drawModule(
                    context: context,
                    size: size,
                    rect: battery,
                    phase: 1.8,
                    period: 3.1,
                    strength: 0.22,
                    edgeOnly: true
                )
            }
            .blendMode(.plusLighter)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func drawModule(
        context: GraphicsContext,
        size: CGSize,
        rect: CGRect,
        phase: Double,
        period: Double,
        strength: Double,
        edgeOnly: Bool = false
    ) {
        let pulse: Double
        if staticPose {
            pulse = 0.5
        } else {
            let u = ((time + phase) / period).truncatingRemainder(dividingBy: 1.0)
            pulse = 0.3 + 0.7 * (0.5 + 0.5 * sin(u * .pi * 2))
        }
        let frame = CGRect(
            x: size.width * rect.minX,
            y: size.height * rect.minY,
            width: size.width * rect.width,
            height: size.height * rect.height
        )
        let alpha = pulse * intensity * strength
        if edgeOnly {
            var stroke = Path(roundedRect: frame.insetBy(dx: 1, dy: 1), cornerRadius: 3)
            context.stroke(stroke, with: .color(Color(hex: 0x6BDBC2).opacity(alpha)), lineWidth: 1.2)
        } else {
            var fill = Path(roundedRect: frame, cornerRadius: min(frame.width, frame.height) * 0.18)
            context.fill(fill, with: .color(Color(hex: 0x6BDBC2).opacity(alpha * 0.55)))
            if !staticPose {
                let sweep = ((time + phase * 0.4) / (period * 1.15)).truncatingRemainder(dividingBy: 1.0)
                let tx = frame.minX + frame.width * sweep
                let trace = CGRect(x: tx - 5, y: frame.midY - 1, width: 12, height: 2)
                context.fill(Path(roundedRect: trace, cornerRadius: 1), with: .color(Color(hex: 0x6BDBC2).opacity(alpha * 0.65)))
            }
        }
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

    /// ~4–5 s Übertragungsdauer pro Ziffer.
    private let travelDuration: Double = 4.5
    private let particlesPerPath = 11

    var body: some View {
        Canvas { context, _ in
            for (pathIndex, path) in paths.enumerated() {
                var guide = Path()
                guide.move(to: path.start)
                guide.addCurve(to: path.end, control1: path.control1, control2: path.control2)
                context.stroke(guide, with: .color(Color(hex: 0x6BDBC2).opacity(0.09)), lineWidth: 1.0)

                for i in 0..<particlesPerPath {
                    let phase = Double(i) / Double(particlesPerPath)
                    let pathPhase = Double(pathIndex) * 0.07
                    let t: Double
                    if staticPose {
                        t = (phase + pathPhase).truncatingRemainder(dividingBy: 1.0)
                    } else {
                        t = (time / travelDuration + phase + pathPhase).truncatingRemainder(dividingBy: 1.0)
                    }
                    let p = cubicPoint(t: t, p0: path.start, p1: path.control1, p2: path.control2, p3: path.end)
                    let fadeIn = smoothstep(0, 0.07, t)
                    let fadeOut = 1 - smoothstep(0.90, 1.0, t)
                    let alpha = fadeIn * fadeOut * 0.95
                    let bit = ((i + pathIndex) % 2 == 0) ? "1" : "0"

                    let label = Text(bit)
                        .font(.system(size: 16, weight: .semibold, design: .monospaced))
                        .foregroundColor(Color(hex: 0x6BDBC2).opacity(alpha))
                    context.draw(context.resolve(label), at: CGPoint(x: p.x - 4, y: p.y - 8))

                    if !staticPose, t > 0.93, let recv = receivePulseAt {
                        let pulse = smoothstep(0.93, 1.0, t)
                        let r = 2.5 + 4.5 * pulse
                        let ring = Path(ellipseIn: CGRect(x: recv.x - r, y: recv.y - r, width: r * 2, height: r * 2))
                        context.stroke(ring, with: .color(Color(hex: 0x6BDBC2).opacity(0.22 * (1 - pulse))), lineWidth: 1)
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
                ecuProgress: 0,
                vehicleProgress: 0,
                batteryProgress: 0,
                isTransferring: true,
                animationState: .reading,
                height: 220
            )
            .padding()
            .background(Color.black)
            .previewDisplayName("READING 0%")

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
            .previewDisplayName("DEMO 20s")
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
