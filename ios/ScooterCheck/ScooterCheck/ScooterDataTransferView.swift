import SwiftUI

/// Freigegebene Datenübertragungs-Animation (ScooterCheck 5.1).
/// Scooter links (Lenker rechts), Smartphone rechts, binärer Datenstrom dazwischen.
/// Nur Strom + Fortschrittsbalken animieren — Geräte bleiben statisch.
struct ScooterDataTransferView: View {
    /// Drei Balken: Steuergeräte / Fahrzeugdaten / Batteriedaten. `nil` = unbestimmt.
    var ecuProgress: Double?
    var vehicleProgress: Double?
    var batteryProgress: Double?
    /// Laufende Auslese — steuert Strom-Animation.
    var isTransferring: Bool = true
    /// Statuszeile unter der Grafik (echter BLE-Status).
    var statusText: String = ""
    var height: CGFloat = 200

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private var animateStream: Bool {
        isTransferring && !reduceMotion && scenePhase == .active
    }

    var body: some View {
        VStack(spacing: Theme.Space.md) {
            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                ZStack {
                    Color(hex: 0x12171C)

                    stylizedScooter
                        .frame(width: w * 0.42, height: h * 0.78)
                        .position(x: w * 0.22, y: h * 0.52)

                    phonePanel
                        .frame(width: min(118, w * 0.28), height: h * 0.88)
                        .position(x: w * 0.78, y: h * 0.50)

                    if animateStream {
                        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
                            BinaryDataStreamCanvas(
                                time: timeline.date.timeIntervalSinceReferenceDate,
                                start: CGPoint(x: w * 0.38, y: h * 0.42),
                                end: CGPoint(x: w * 0.64, y: h * 0.38)
                            )
                        }
                    } else if isTransferring {
                        BinaryDataStreamCanvas(
                            time: 0,
                            start: CGPoint(x: w * 0.38, y: h * 0.42),
                            end: CGPoint(x: w * 0.64, y: h * 0.38),
                            staticPose: true
                        )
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
        .accessibilityValue(statusText)
    }

    // MARK: - Scooter (statisch, Lenker rechts)

    private var stylizedScooter: some View {
        Canvas { context, size in
            // Metallische Grautöne — technisches Seitenprofil, Lenker/Vorderrad rechts.
            let ink = Color(red: 0.62, green: 0.65, blue: 0.69)
            let inkMid = Color(red: 0.48, green: 0.51, blue: 0.55)
            let inkDim = Color(red: 0.34, green: 0.36, blue: 0.40)
            let deckY = size.height * 0.64
            let wheelR = size.width * 0.095
            let rear = CGPoint(x: size.width * 0.20, y: deckY)
            let front = CGPoint(x: size.width * 0.80, y: deckY)
            let stemTop = CGPoint(x: front.x + 6, y: size.height * 0.14)

            // Deck / Fußbrett
            var deck = Path()
            deck.move(to: CGPoint(x: rear.x + wheelR * 0.55, y: deckY - 5))
            deck.addLine(to: CGPoint(x: front.x - wheelR * 0.35, y: deckY - 7))
            deck.addLine(to: CGPoint(x: front.x - wheelR * 0.25, y: deckY + 5))
            deck.addLine(to: CGPoint(x: rear.x + wheelR * 0.55, y: deckY + 5))
            deck.closeSubpath()
            context.fill(deck, with: .color(inkDim))
            context.stroke(deck, with: .color(inkMid), lineWidth: 1)

            // Heckstoß / Batteriegehäuse-Andeutung
            var rearBody = Path()
            rearBody.addRoundedRect(
                in: CGRect(x: rear.x + wheelR * 0.2, y: deckY - 22, width: size.width * 0.22, height: 16),
                cornerSize: CGSize(width: 4, height: 4)
            )
            context.fill(rearBody, with: .color(inkMid.opacity(0.55)))

            // Gabelschaft / Lenksäule
            var stem = Path()
            stem.move(to: CGPoint(x: front.x - 1, y: deckY - 5))
            stem.addLine(to: stemTop)
            context.stroke(stem, with: .color(ink), lineWidth: 4.5)

            // Lenker (zeigt nach rechts)
            var bar = Path()
            bar.move(to: CGPoint(x: stemTop.x - 14, y: stemTop.y + 2))
            bar.addLine(to: CGPoint(x: stemTop.x + 22, y: stemTop.y - 2))
            context.stroke(bar, with: .color(ink), lineWidth: 3.2)
            let gripL = Path(ellipseIn: CGRect(x: stemTop.x - 17, y: stemTop.y - 1, width: 6, height: 6))
            let gripR = Path(ellipseIn: CGRect(x: stemTop.x + 18, y: stemTop.y - 5, width: 6, height: 6))
            context.fill(gripL, with: .color(inkMid))
            context.fill(gripR, with: .color(inkMid))

            // Display-Andeutung am Lenker
            var dash = Path()
            dash.addRoundedRect(
                in: CGRect(x: stemTop.x - 6, y: stemTop.y + 8, width: 14, height: 8),
                cornerSize: CGSize(width: 2, height: 2)
            )
            context.fill(dash, with: .color(inkDim))

            // Räder
            for c in [rear, front] {
                let tire = Path(ellipseIn: CGRect(x: c.x - wheelR, y: c.y - wheelR, width: wheelR * 2, height: wheelR * 2))
                context.stroke(tire, with: .color(ink), lineWidth: 3.5)
                let rim = Path(ellipseIn: CGRect(
                    x: c.x - wheelR * 0.55, y: c.y - wheelR * 0.55,
                    width: wheelR * 1.1, height: wheelR * 1.1
                ))
                context.stroke(rim, with: .color(inkMid), lineWidth: 1.2)
                let hub = Path(ellipseIn: CGRect(x: c.x - 3.5, y: c.y - 3.5, width: 7, height: 7))
                context.fill(hub, with: .color(inkDim))
            }

            // Hinterer Kotflügel
            var fender = Path()
            fender.addArc(
                center: rear,
                radius: wheelR + 5,
                startAngle: .degrees(205),
                endAngle: .degrees(325),
                clockwise: false
            )
            context.stroke(fender, with: .color(inkMid), lineWidth: 2.2)

            // Vorderer Kotflügel (klein)
            var frontFender = Path()
            frontFender.addArc(
                center: front,
                radius: wheelR + 4,
                startAngle: .degrees(230),
                endAngle: .degrees(310),
                clockwise: false
            )
            context.stroke(frontFender, with: .color(inkDim), lineWidth: 1.8)
        }
        .accessibilityHidden(true)
    }

    // MARK: - Phone (statisch)

    private var phonePanel: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color(red: 0.12, green: 0.14, blue: 0.16))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color(red: 0.35, green: 0.38, blue: 0.42), lineWidth: 2)
                )

            VStack(spacing: 8) {
                HStack(spacing: 0) {
                    Text("Scooter")
                        .foregroundStyle(Color(hex: 0xF4F7FA))
                    Text("Check")
                        .foregroundStyle(Color(hex: 0x6BDBC2))
                }
                .font(.system(size: 11, weight: .semibold))
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .padding(.top, 10)

                VStack(alignment: .leading, spacing: 7) {
                    transferBar(title: "Steuergeräte", value: ecuProgress)
                    transferBar(title: "Fahrzeugdaten", value: vehicleProgress)
                    transferBar(title: "Batteriedaten", value: batteryProgress)
                }
                .padding(.horizontal, 10)

                Spacer(minLength: 0)
            }
            .padding(6)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color(hex: 0x1D232A))
                    .padding(5)
            )
        }
        .accessibilityHidden(true)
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
                    } else {
                        IndeterminateBarCapsule(active: animateStream)
                            .frame(width: g.size.width * 0.38)
                    }
                }
            }
            .frame(height: 5)
        }
    }
}

// MARK: - Binary stream along cubic Bézier

private struct BinaryDataStreamCanvas: View {
    let time: TimeInterval
    let start: CGPoint
    let end: CGPoint
    var staticPose: Bool = false

    private let particleCount = 18

    var body: some View {
        Canvas { context, _ in
            let ctrl1 = CGPoint(x: start.x + (end.x - start.x) * 0.35, y: start.y - 36)
            let ctrl2 = CGPoint(x: start.x + (end.x - start.x) * 0.7, y: end.y + 28)

            var guide = Path()
            guide.move(to: start)
            guide.addCurve(to: end, control1: ctrl1, control2: ctrl2)
            context.stroke(guide, with: .color(Color(hex: 0x6BDBC2).opacity(0.18)), lineWidth: 1.5)

            for i in 0..<particleCount {
                let cycle = 2.4
                let phase = Double(i) / Double(particleCount)
                let t: Double
                if staticPose {
                    if i % 3 != 0 { continue }
                    t = phase
                } else {
                    t = (time / cycle + phase).truncatingRemainder(dividingBy: 1.0)
                }
                let p = cubicPoint(t: t, p0: start, p1: ctrl1, p2: ctrl2, p3: end)
                let fadeIn = smoothstep(0, 0.12, t)
                let fadeOut = 1 - smoothstep(0.82, 1.0, t)
                let alpha = fadeIn * fadeOut * 0.95
                let bit = ((i + Int(floor(time * 3))) % 2 == 0) ? "1" : "0"

                let label = Text(bit)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundColor(Color(hex: 0x6BDBC2).opacity(alpha))
                context.draw(context.resolve(label), at: CGPoint(x: p.x - 3, y: p.y - 7))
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
