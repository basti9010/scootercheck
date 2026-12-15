import SwiftUI

/// Premium Diagnostic Animation 2.9 — Final Micro-Polish.
/// Scene `diag_unified_scene` Design-Lock (2.6); nur Overlay-Ebenen. Kein GIF/WebView.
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
    /// QA: erzwingt Glow-Envelope 0…1 (min/max Detailaufnahmen). `nil` = normal.
    var qaGlowEnvelope: Double? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    /// Anker aus `diag_scene_anchors.json` (Assets 2.6) — nicht aus 2.4/2.5 übernehmen.
    /// Komponenten illustrativ — keine Teardown-Doku.
    private enum Layout {
        static let sceneAspect: CGFloat = 2.0
        // Zoom the unified layers together so the phone, clip masks and data path stay aligned.
        static let sceneScale: CGFloat = 1.04
        static let primaryChipCenter = CGPoint(x: 0.39177, y: 0.755355)
        /// Ursprung exakt auf Chip-Oberfläche (2.9) — nicht oberhalb des Trittbretts.
        static let streamOrigin = CGPoint(x: 0.39177, y: 0.755355)
        static let rightModuleCenter = CGPoint(x: 0.453777, y: 0.746336)
        static let receive = CGPoint(x: 0.760992, y: 0.405862)
        /// Native UI-Inhalt (ohne Rahmen/Dynamic Island).
        static let phoneContent = CGRect(x: 0.777339, y: 0.19053, width: 0.151071, height: 0.614431)
        static let phoneUISafe = CGRect(x: 0.771139, y: 0.174746, width: 0.163472, height: 0.656144)
        /// Zwei Bahnen — Start am Chip-Center; Kontrollpunkte an neuen Ursprung angepasst.
        static let streamPathA = (
            start: CGPoint(x: 0.39177, y: 0.755355),
            c1: CGPoint(x: 0.430, y: 0.620),
            c2: CGPoint(x: 0.620068, y: 0.287486),
            end: CGPoint(x: 0.760992, y: 0.388952)
        )
        static let streamPathB = (
            start: CGPoint(x: 0.3975, y: 0.758),
            c1: CGPoint(x: 0.455, y: 0.640),
            c2: CGPoint(x: 0.631342, y: 0.340474),
            end: CGPoint(x: 0.760992, y: 0.416009)
        )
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
        case .reading, .scanning: return true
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
            // 2:1 Container — kein Letterboxing / keine dunklen Balken ober-/unterhalb.
            Color.clear
                .aspectRatio(Layout.sceneAspect, contentMode: .fit)
                .frame(maxHeight: height)
                .overlay {
                    GeometryReader { geo in
                        let space = DiagnosticSceneSpace(container: geo.size, aspect: Layout.sceneAspect)
                        ZStack(alignment: .topLeading) {
                    // Ebene 1+2+5: Scene füllt den 2:1-Container
                    Image("diag_unified_scene")
                        .resizable()
                        .scaledToFit()
                        .frame(width: space.content.width, height: space.content.height)
                        .position(x: space.contentMidX, y: space.contentMidY)
                        .accessibilityHidden(true)

                    // Ebene 3: Vollflächen-Leuchtmasken (identische Scene-Transformation)
                    if boardGlowActive {
                        Group {
                            if let forced = qaGlowEnvelope {
                                ComponentGlowLayer(
                                    time: 0,
                                    intensity: boardGlowIntensity,
                                    forcedEnvelope: forced
                                )
                            } else if animationsAllowed {
                                TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
                                    ComponentGlowLayer(
                                        time: timeline.date.timeIntervalSinceReferenceDate,
                                        intensity: boardGlowIntensity
                                    )
                                }
                            } else {
                                ComponentGlowLayer(
                                    time: 0,
                                    intensity: boardGlowIntensity * 0.55,
                                    staticPose: true
                                )
                            }
                        }
                        .frame(width: space.content.width, height: space.content.height)
                        .position(x: space.contentMidX, y: space.contentMidY)
                    }

                    // Ebene 4: Binärstrom — Anker-Béziers, Ursprung am zentralen Chip
                    if showBinaryStream {
                        let paths = streamPathsLocal(in: space)
                        let recv = CGPoint(
                            x: Layout.receive.x * space.content.width,
                            y: Layout.receive.y * space.content.height
                        )
                        Group {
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
                        .frame(width: space.content.width, height: space.content.height)
                        .position(x: space.contentMidX, y: space.contentMidY)
                    }

                    // Empfangsmaske am Phone (Vollfläche, Screen-Blend)
                    if showBinaryStream {
                        Group {
                            if animationsAllowed {
                                TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
                                    PhoneReceiveGlowLayer(
                                        time: timeline.date.timeIntervalSinceReferenceDate,
                                        intensity: boardGlowIntensity
                                    )
                                }
                            } else {
                                PhoneReceiveGlowLayer(time: 0, intensity: 0.35, staticPose: true)
                            }
                        }
                        .frame(width: space.content.width, height: space.content.height)
                        .position(x: space.contentMidX, y: space.contentMidY)
                    }

                    // Ebene 6: native Displayinhalte im Content-Rect; Clip-Maske vollflächig zur Scene
                    let phoneContent = space.map(Layout.phoneContent)
                    ZStack(alignment: .topLeading) {
                        Color.clear
                            .frame(width: space.content.width, height: space.content.height)
                        Group {
                            if designPreviewLoop && animationsAllowed {
                                TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
                                    phoneDisplay(
                                        previewTime: timeline.date.timeIntervalSinceReferenceDate,
                                        screenSize: phoneContent.size
                                    )
                                }
                            } else {
                                phoneDisplay(previewTime: 0, screenSize: phoneContent.size)
                            }
                        }
                        .frame(width: phoneContent.width, height: phoneContent.height)
                        .position(
                            x: phoneContent.midX - space.origin.x,
                            y: phoneContent.midY - space.origin.y
                        )
                    }
                    .frame(width: space.content.width, height: space.content.height)
                    .mask(
                        Image("diag_phone_ui_clip_mask")
                            .resizable()
                            .scaledToFit()
                            .frame(width: space.content.width, height: space.content.height)
                    )
                    .position(x: space.contentMidX, y: space.contentMidY)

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
                        .scaleEffect(Layout.sceneScale, anchor: .top)
                    }
                }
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

    /// Logisches Design-Koordinatensystem = `phoneContentRect` in Pixeln (Anker 2.6).
    /// Gesamtes UI wird einheitlich auf den verfügbaren Displaybereich skaliert —
    /// keine getrennte Schrift-/Symbol-/Balken-Skalierung, keine Auslassungspunkte.
    /// Proportionen bezogen auf nutzbare innere Displayfläche (`phoneContentRect`).
    private enum PhoneDesign {
        static let size = CGSize(width: 268, height: 545)
        /// Karten ~12 % breiter vs. 2.8 (Rand 6,25 % → ~3 %).
        static let padX: CGFloat = size.width * 0.03
        static let padTop: CGFloat = size.height * 0.045
        static let padBottom: CGFloat = size.height * 0.05
        static let wordmarkWidthFactor: CGFloat = 0.94
        static let wordmarkSize: CGFloat = size.width * 0.17
        static let wordmarkBlock: CGFloat = size.height * 0.11
        static let gapAfterWordmark: CGFloat = size.height * 0.028
        /// Kartenhöhe / Symbole / Balken unverändert vs. 2.8.
        static let cardHeight: CGFloat = size.height * 0.175
        static let cardRadius: CGFloat = cardHeight * 0.18
        static let cardPadH: CGFloat = size.width * 0.028
        static let cardPadV: CGFloat = cardHeight * 0.14
        static let iconSize: CGFloat = cardHeight * 0.42
        static let titleSize: CGFloat = cardHeight * 0.22
        static let barHeight: CGFloat = cardHeight * 0.12
        static let rowSpacing: CGFloat = cardHeight * 0.08
    }

    private func phoneDisplay(previewTime: TimeInterval, screenSize: CGSize) -> some View {
        let design = PhoneDesign.size
        let scale = min(
            screenSize.width / max(1, design.width),
            screenSize.height / max(1, design.height)
        )
        return phoneDisplayDesign(previewTime: previewTime)
            .frame(width: design.width, height: design.height, alignment: .top)
            .scaleEffect(scale, anchor: .top)
            .frame(width: screenSize.width, height: screenSize.height, alignment: .top)
            .accessibilityHidden(true)
    }

    private func phoneDisplayDesign(previewTime: TimeInterval) -> some View {
        let ecu = barValue(ecuProgress, preview: DesignPreviewProgress.ecu(previewTime))
        let vehicle = barValue(vehicleProgress, preview: DesignPreviewProgress.vehicle(previewTime))
        let battery = barValue(batteryProgress, preview: DesignPreviewProgress.battery(previewTime))

        let innerW = PhoneDesign.size.width - PhoneDesign.padX * 2
        let usableH = PhoneDesign.size.height - PhoneDesign.padTop - PhoneDesign.padBottom
        let cardsBlock = PhoneDesign.cardHeight * 3
        let afterWordmark = usableH - PhoneDesign.wordmarkBlock - PhoneDesign.gapAfterWordmark
        let cardGap = max(8, (afterWordmark - cardsBlock) / 4)

        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                Text("Scooter")
                    .foregroundStyle(Color(hex: 0xF4F7FA))
                Text("Check")
                    .foregroundStyle(Color(hex: 0x6BDBC2))
            }
            .font(.system(size: PhoneDesign.wordmarkSize, weight: .bold))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(width: innerW * PhoneDesign.wordmarkWidthFactor, alignment: .center)
            .frame(maxWidth: .infinity)
            .frame(height: PhoneDesign.wordmarkBlock, alignment: .center)

            Color.clear.frame(height: PhoneDesign.gapAfterWordmark + cardGap)

            transferRow(title: "Steuergeräte", systemImage: "cpu", value: ecu)
                .frame(height: PhoneDesign.cardHeight)

            Color.clear.frame(height: cardGap)

            transferRow(title: "Fahrzeugdaten", systemImage: "cylinder.split.1x2", value: vehicle)
                .frame(height: PhoneDesign.cardHeight)

            Color.clear.frame(height: cardGap)

            transferRow(title: "Batteriedaten", systemImage: "battery.100", value: battery)
                .frame(height: PhoneDesign.cardHeight)

            Spacer(minLength: cardGap)
        }
        .padding(.horizontal, PhoneDesign.padX)
        .padding(.top, PhoneDesign.padTop)
        .padding(.bottom, PhoneDesign.padBottom)
        .frame(width: PhoneDesign.size.width, height: PhoneDesign.size.height, alignment: .top)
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
        value: Double?
    ) -> some View {
        // Symbol links mittig; Beschriftung + Balken rechts daneben.
        HStack(alignment: .center, spacing: PhoneDesign.rowSpacing + 4) {
            Image(systemName: systemImage)
                .symbolRenderingMode(.monochrome)
                .font(.system(size: PhoneDesign.iconSize, weight: .semibold))
                .foregroundStyle(Color(hex: 0xF4F7FA))
                .frame(width: PhoneDesign.iconSize, height: PhoneDesign.iconSize)

            VStack(alignment: .leading, spacing: PhoneDesign.rowSpacing) {
                Text(title)
                    .font(.system(size: PhoneDesign.titleSize, weight: .semibold))
                    .foregroundStyle(Color(hex: 0xF4F7FA))
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .allowsTightening(true)

                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color(hex: 0x2A323A))
                        if let value {
                            let clamped = min(1, max(0, value))
                            if clamped > 0.000_1 {
                                Capsule()
                                    .fill(Color(hex: 0x6BDBC2))
                                    .frame(width: g.size.width * clamped)
                                    .animation(.easeInOut(duration: 0.45), value: clamped)
                            }
                        } else if resolvedState == .connecting || resolvedState == .reading {
                            IndeterminateBarCapsule(active: animationsAllowed)
                                .frame(width: g.size.width * 0.36)
                        }
                    }
                }
                .frame(height: PhoneDesign.barHeight)
            }
        }
        .padding(.horizontal, PhoneDesign.cardPadH)
        .padding(.vertical, PhoneDesign.cardPadV)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: PhoneDesign.cardRadius, style: .continuous)
                .fill(Color(hex: 0x141A20).opacity(0.88))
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

    /// Zwei Bahnen in Content-Lokalcoords (gemeinsame Aspect-Fit-Transformation).
    private func streamPathsLocal(in space: DiagnosticSceneSpace) -> [BinaryStreamPath] {
        func local(_ p: CGPoint) -> CGPoint {
            CGPoint(x: p.x * space.content.width, y: p.y * space.content.height)
        }
        let a = Layout.streamPathA
        let b = Layout.streamPathB
        return [
            BinaryStreamPath(
                start: local(a.start),
                control1: local(a.c1),
                control2: local(a.c2),
                end: local(a.end)
            ),
            BinaryStreamPath(
                start: local(b.start),
                control1: local(b.c1),
                control2: local(b.c2),
                end: local(b.end)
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
    /// 0–3 Chip, 3–9 ECU, 7–14 Fahrzeug, 12–18 Batterie, 18–20 Hold (Owner-Brief 2.4).
    static let cycle: Double = 20

    static func electronicsActive(_ t: TimeInterval) -> Bool {
        t.truncatingRemainder(dividingBy: cycle) >= 0
    }

    static func ecu(_ t: TimeInterval) -> Double {
        ramp(t.truncatingRemainder(dividingBy: cycle), from: 3, to: 9)
    }

    static func vehicle(_ t: TimeInterval) -> Double {
        ramp(t.truncatingRemainder(dividingBy: cycle), from: 7, to: 14)
    }

    static func battery(_ t: TimeInterval) -> Double {
        ramp(t.truncatingRemainder(dividingBy: cycle), from: 12, to: 18)
    }

    private static func ramp(_ t: Double, from: Double, to: Double) -> Double {
        if t <= from { return 0 }
        if t >= to { return 1 }
        return (t - from) / (to - from)
    }
}

// MARK: - Component glow (Ebene 3) — Controller / BMS / dezente Batterie

/// Vollflächen-Leuchtmasken 2.6 — gleiche Aspect-Fit-Transformation wie die Scene.
private struct ComponentGlowLayer: View {
    let time: TimeInterval
    var intensity: Double = 1
    var staticPose: Bool = false
    /// QA: erzwingt Envelope unabhängig von `time` (0 = min, 1 = max).
    var forcedEnvelope: Double? = nil

    /// Envelope ~2,7 s: Rise → Peak → Fall.
    private func envelope(period: Double, phase: Double) -> Double {
        if let forced = forcedEnvelope { return min(1, max(0, forced)) }
        if staticPose { return 0.55 }
        let u = ((time + phase) / period).truncatingRemainder(dividingBy: 1.0)
        if u < 0.35 {
            let t = u / 0.35
            return t * t * (3 - 2 * t)
        } else if u < 0.50 {
            return 1
        } else {
            let t = (u - 0.50) / 0.50
            return 1 - (t * t * (3 - 2 * t))
        }
    }

    var body: some View {
        let chipEnv = envelope(period: 2.7, phase: 0)
        // Rechtes Modul: eigene Periode/Phase; Maske hat niedriges Alpha → Gain + Mint-Multiply.
        let modEnv = envelope(period: 3.2, phase: 1.25)
        return ZStack {
            Image("diag_pcb_glow_mask")
                .resizable()
                .scaledToFit()
                .opacity((0.40 + 0.58 * chipEnv) * intensity)
                .blendMode(.screen)

            // Maske hat niedriges Alpha (~42/255) — Brightness/Contrast + Multi-Pass,
            // damit Min↔Max und der zeitversetzte Puls klar erkennbar bleiben.
            Image("diag_right_module_glow_mask")
                .resizable()
                .scaledToFit()
                .colorMultiply(Color(hex: 0x9AF0DC))
                .brightness(0.25 + 0.45 * modEnv)
                .contrast(1.35 + 0.45 * modEnv)
                .opacity(intensity)
                .blendMode(.screen)

            Image("diag_right_module_glow_mask")
                .resizable()
                .scaledToFit()
                .colorMultiply(Color(hex: 0x6BDBC2))
                .brightness(0.15 + 0.35 * modEnv)
                .opacity(intensity)
                .blendMode(.plusLighter)

            Image("diag_right_module_glow_mask")
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .foregroundStyle(Color(hex: 0x6BDBC2).opacity(0.35 + 0.55 * modEnv))
                .opacity(intensity)
                .blendMode(.screen)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct PhoneReceiveGlowLayer: View {
    let time: TimeInterval
    var intensity: Double = 1
    var staticPose: Bool = false

    private var opacity: Double {
        if staticPose { return 0.35 * intensity }
        let u = (time / 2.4).truncatingRemainder(dividingBy: 1.0)
        let pulse = 0.35 + 0.65 * (0.5 + 0.5 * sin(u * .pi * 2))
        return pulse * 0.55 * intensity
    }

    var body: some View {
        Image("diag_phone_receive_mask")
            .resizable()
            .scaledToFit()
            .opacity(opacity)
            .blendMode(.screen)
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

    /// ~5 s Übertragungsdauer pro Ziffer.
    private let travelDuration: Double = 5.0

    var body: some View {
        Canvas { context, size in
            // Lesbare Ziffern auf dem Weg Scooter → Phone (~3,2 % der Szenenbreite).
            let digitSize = size.width * 0.032
            var occupied: [CGPoint] = []

            for (pathIndex, path) in paths.enumerated() {
                let samples = arcLengthSamples(path: path, steps: 80)
                let pathLen = max(1, samples.last?.s ?? 1)
                // 5–7 Ziffern, gleichmäßige Bogenlänge, kein Overlap.
                let spacing = max(digitSize * 2.55, pathLen / 7)
                let count = max(5, min(7, Int(pathLen / spacing)))

                var guide = Path()
                guide.move(to: path.start)
                guide.addCurve(to: path.end, control1: path.control1, control2: path.control2)
                // Weichere Lichtspuren (Acceptance 2.9) — keine Kreise.
                context.stroke(guide, with: .color(Color(hex: 0x6BDBC2).opacity(0.05)), lineWidth: 4.0)
                context.stroke(guide, with: .color(Color(hex: 0x6BDBC2).opacity(0.11)), lineWidth: 1.6)

                let pathPhase = Double(pathIndex) * (0.5 / Double(max(count, 1)))

                for i in 0..<count {
                    let slot = Double(i) / Double(count)
                    let progress: Double
                    if staticPose {
                        progress = (slot + pathPhase).truncatingRemainder(dividingBy: 1.0)
                    } else {
                        progress = (time / travelDuration + slot + pathPhase).truncatingRemainder(dividingBy: 1.0)
                    }
                    // Einblenden unmittelbar am Chip, Ausblenden am Smartphone
                    let fadeIn = softstep(0, 0.025, progress)
                    let fadeOut = 1 - softstep(0.86, 0.98, progress)
                    let alpha = fadeIn * fadeOut
                    guard alpha > 0.04 else { continue }

                    let p = pointAtArcLength(samples: samples, fraction: progress)
                    if let recv = receivePulseAt, p.x >= recv.x - 0.5 { continue }

                    let minDist = digitSize * 1.25
                    if occupied.contains(where: { hypot($0.x - p.x, $0.y - p.y) < minDist }) {
                        continue
                    }
                    occupied.append(p)

                    let bit = ((i + pathIndex) % 2 == 0) ? "1" : "0"
                    // Glyph zentriert auf Bahn-Punkt → optischer Ursprung auf dem Chip (nicht darüber).
                    let drawAt = CGPoint(x: p.x - digitSize * 0.30, y: p.y - digitSize * 0.48)
                    let core = Text(bit)
                        .font(.system(size: digitSize, weight: .semibold, design: .monospaced))
                        .foregroundColor(Color(hex: 0x8FEFDD).opacity(min(1, alpha * 1.22)))
                    let resolved = context.resolve(core)

                    // Dezenter, etwas stärkerer Soft-Glow — keine Ellipsen / Kreisscheiben.
                    context.drawLayer { layer in
                        layer.addFilter(
                            .shadow(
                                color: Color(hex: 0x6BDBC2).opacity(0.82 * alpha),
                                radius: digitSize * 0.42,
                                x: 0,
                                y: 0
                            )
                        )
                        layer.draw(resolved, at: drawAt)
                    }
                    context.draw(resolved, at: drawAt)
                }
            }
            // Empfang: nur Masken-Layer (PhoneReceiveGlowLayer) — kein Canvas-Kreis.
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private struct ArcSample {
        let t: Double
        let s: CGFloat
        let point: CGPoint
    }

    private func arcLengthSamples(path: BinaryStreamPath, steps: Int) -> [ArcSample] {
        var out: [ArcSample] = []
        var prev = path.start
        var s: CGFloat = 0
        out.append(ArcSample(t: 0, s: 0, point: prev))
        for i in 1...steps {
            let t = Double(i) / Double(steps)
            let p = cubicPoint(t: t, p0: path.start, p1: path.control1, p2: path.control2, p3: path.end)
            s += hypot(p.x - prev.x, p.y - prev.y)
            out.append(ArcSample(t: t, s: s, point: p))
            prev = p
        }
        return out
    }

    private func pointAtArcLength(samples: [ArcSample], fraction: Double) -> CGPoint {
        guard let last = samples.last, last.s > 0 else {
            return samples.first?.point ?? .zero
        }
        let target = CGFloat(min(1, max(0, fraction))) * last.s
        for i in 1..<samples.count {
            if samples[i].s >= target {
                let a = samples[i - 1]
                let b = samples[i]
                let span = b.s - a.s
                let u = span > 0 ? (target - a.s) / span : 0
                return CGPoint(
                    x: a.point.x + (b.point.x - a.point.x) * u,
                    y: a.point.y + (b.point.y - a.point.y) * u
                )
            }
        }
        return last.point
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

    private func softstep(_ e0: Double, _ e1: Double, _ x: Double) -> Double {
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

/// Klartext-Schritt und Gesamtfortschritt für die Prüfung (5.2).
/// Ersetzt technische Statuszeilen (Register-IDs, Enc2/AUTH, Stack) im Hauptfluss;
/// Details bleiben im Bericht unter Rohdaten. Prozent nur aus echten Dump-Zählern.
enum DiagnosticPlainProgress {
    struct Step: Equatable {
        let title: String
        /// 0…1, `nil` = unbestimmt (kein erfundener Wert).
        let fraction: Double?
    }

    static func step(phase: BleClient.Phase, dumpCurrent: Int?, dumpTotal: Int?) -> Step? {
        switch phase {
        case .connecting, .detecting:
            return Step(title: "Verbinde mit dem Scooter…", fraction: nil)
        case .handshake:
            return Step(title: "Sichere Verbindung wird aufgebaut…", fraction: nil)
        case .waitingButton:
            return Step(title: "Bitte Power-Knopf am Scooter drücken", fraction: nil)
        case .dumping:
            guard let cur = dumpCurrent, let tot = dumpTotal, tot > 0 else {
                return Step(title: "Fahrzeugdaten werden gelesen…", fraction: nil)
            }
            let f = min(1, max(0, Double(cur) / Double(tot)))
            return Step(title: "Fahrzeugdaten werden gelesen", fraction: f)
        case .done:
            return Step(title: "Auslesen abgeschlossen", fraction: 1)
        case .idle, .scanning, .failed:
            return nil
        }
    }
}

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
