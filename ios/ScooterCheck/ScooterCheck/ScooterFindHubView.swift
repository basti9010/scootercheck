import SwiftUI

/// Unterziele innerhalb von „E-Scooter finden“.
enum ScooterFindDestination: Equatable {
    case hub
    case radar
    case radarMap
    case watch
    case signalFinder
}

/// Zentrale Übersicht: E-Scooter-Radar (inkl. Karte), Geräte-Wächter, Signal-Finder.
///
/// Unterseiten gleiten lokal im Inhaltsbereich — **ohne** verschachtelten
/// `NavigationStack`, damit App-Header / ScooterCheck-Wordmark und Side-Menü
/// fest bleiben und nicht mitrutschen.
struct ScooterFindHubView: View {
    @ObservedObject var ble: BleClient
    @Binding var destination: ScooterFindDestination
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            // Hub bleibt gemountet unter den Unterseiten → Zurückwischen zeigt ihn,
            // Chrome darüber (ContentView) wird nicht mitanimiert.
            hubContent
                .opacity(destination == .hub ? 1 : 0)
                .allowsHitTesting(destination == .hub)
                .accessibilityHidden(destination != .hub)

            if destination != .hub {
                findDestinationContent
                    .scootPushTransition(reduceMotion: reduceMotion)
                    // Edge-Zurück nur für Wächter. Radar/Signal-Finder haben eigene Geste —
                    // sonst springt ein Wisch über die Live-Suche direkt zum Hub und verwirft Daten.
                    .scootEdgeBackGesture(isEnabled: destination == .watch || destination == .radarMap) {
                        destination = .hub
                    }
                    .zIndex(1)
            }
        }
        .animation(reduceMotion ? Theme.Motion.reduced : Theme.Motion.page, value: destination)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        // Kein Überlaufen unter Header/Menü während der Slide-Animation.
        .clipped()
    }

    @ViewBuilder
    private var findDestinationContent: some View {
        switch destination {
        case .hub:
            EmptyView()
        case .radar:
            ScooterFinderView(
                ble: ble,
                mode: .radar,
                onBackToHub: { destination = .hub },
                onOpenRadarMap: { destination = .radarMap }
            )
        case .radarMap:
            // Zurück zum Radar (nicht zum Hub) — Karte ist Unterpunkt des Radars.
            RadarMapView(onBack: { destination = .radar })
        case .watch:
            BLEWatchListScreen(
                onSelect: nil,
                onBack: { destination = .hub }
            )
        case .signalFinder:
            ScooterFinderView(
                ble: ble,
                mode: .signalPicker,
                onBackToHub: { destination = .hub }
            )
        }
    }

    private var hubContent: some View {
        ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.section) {
                VStack(alignment: .leading, spacing: Theme.Space.titleStack) {
                    PageTitle(text: "E-Scooter finden")
                    Text("Wähle eine Such- oder Analysefunktion")
                        .font(Theme.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(spacing: Theme.Space.listGap) {
                    if AppFeatureFlags.scooterRadarEnabled {
                        ScootFunctionCard(
                            title: "E-Scooter-Radar",
                            subtitle: "Erkennt automatisch E-Scooter in der Nähe · Karte und Einstellungen im Radar.",
                            systemImage: "dot.radiowaves.left.and.right"
                        ) {
                            destination = .radar
                        }
                    }
                    if AppFeatureFlags.geraetewaechterEnabled {
                        ScootFunctionCard(
                            title: "Geräte-Wächter",
                            subtitle: "Benachrichtigt dich, wenn gespeicherte Geräte wieder erkannt werden.",
                            systemImage: "bell.badge"
                        ) {
                            destination = .watch
                        }
                    }
                    if AppFeatureFlags.signalFinderEnabled {
                        ScootFunctionCard(
                            title: "Signal-Finder",
                            subtitle: "Untersuche Signalstärken, um dich einem Gerät anzunähern.",
                            systemImage: "viewfinder"
                        ) {
                            destination = .signalFinder
                        }
                    }
                }

                AppCopyrightFooter()
                    .frame(maxWidth: .infinity)
                    .padding(.top, Theme.Space.sm)
                    .padding(.bottom, Theme.Space.xxl)
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
        }
    }
}
