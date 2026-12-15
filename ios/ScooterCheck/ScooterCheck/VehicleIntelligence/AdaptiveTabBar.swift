import SwiftUI

/// Kompakte Bottom-Navigation — Tokens in `Theme.Chrome.TabBar`.
/// Höhe ohne Safe Area: 54–58 pt. Safe Area nur einmal via `safeAreaInset` / System.
struct AdaptiveTabBar<Tab>: View where Tab: Hashable & Identifiable & RawRepresentable, Tab.RawValue == String {
    let tabs: [Tab]
    @Binding var selection: Tab
    let title: (Tab) -> String
    let systemImage: (Tab) -> String

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs) { tab in
                let active = selection.id == tab.id
                Button {
                    selection = tab
                } label: {
                    VStack(spacing: Theme.Chrome.TabBar.iconLabelSpacing) {
                        Image(systemName: systemImage(tab))
                            .font(.system(size: Theme.Chrome.TabBar.iconSize, weight: .medium))
                            .symbolRenderingMode(.monochrome)
                        Text(title(tab))
                            .font(Theme.tabLabel)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                    .foregroundStyle(active ? Theme.accent : Theme.Chrome.TabBar.inactive)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                    .frame(minHeight: Theme.Control.buttonMinHeight)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(title(tab))
                .accessibilityAddTraits(active ? .isSelected : [])
            }
        }
        .padding(.horizontal, Theme.Chrome.TabBar.horizontalInset)
        .frame(height: Theme.Chrome.TabBar.contentHeight)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.line)
                .frame(height: Theme.Control.hairline)
        }
        // Safe Area: Aufrufer platziert die Bar in `safeAreaInset(edge: .bottom)`.
        // Hintergrund füllt Home-Indicator; kein extra bottom-Padding (keine Doppel-Insets).
        .background(Theme.card.opacity(0.96).ignoresSafeArea(edges: .bottom))
    }
}

struct DesignPendingBanner: View {
    var message: String = "Design 5.0 ausstehend — technisches Scaffold mit Theme-Tokens"

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.sm) {
            Image(systemName: "paintpalette")
                .font(.system(size: Theme.Icon.compact))
                .foregroundStyle(Theme.warn)
                .accessibilityHidden(true)
            Text(message)
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(Theme.Space.md)
        .background(Theme.surfaceSecondary)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous)
                .stroke(Theme.line, lineWidth: Theme.Control.hairline)
        )
        .accessibilityElement(children: .combine)
    }
}

struct ConnectionInterruptedBanner: View {
    var onOfferReconnect: (() -> Void)?

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Space.sm) {
            Image(systemName: "wifi.slash")
                .foregroundStyle(Theme.danger)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Verbindung unterbrochen")
                    .font(Theme.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text("Fahrzeugmodus bleibt aktiv — Werte als veraltet markiert.")
                    .font(Theme.caption)
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer(minLength: 0)
            if let onOfferReconnect {
                Button("Reconnect") { onOfferReconnect() }
                    .font(Theme.buttonSecondary)
                    .foregroundStyle(Theme.accent)
            }
        }
        .padding(Theme.Space.md)
        .background(Theme.danger.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.small, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

struct GeneralChromeTabBar: View {
    @Binding var selection: GeneralTab

    var body: some View {
        AdaptiveTabBar(
            tabs: AppFeatureFlags.visibleGeneralTabs,
            selection: $selection,
            title: { $0.title },
            systemImage: { $0.systemImage }
        )
        .onAppear { clampSelectionIfNeeded() }
        .onChange(of: selection) { _ in clampSelectionIfNeeded() }
    }

    private func clampSelectionIfNeeded() {
        let allowed = AppFeatureFlags.visibleGeneralTabs
        let resolved = selection.resolvedVisible
        if allowed.contains(resolved) {
            if selection != resolved { selection = resolved }
            return
        }
        guard let first = allowed.first else { return }
        selection = first
    }
}

struct VehicleChromeTabBar: View {
    @Binding var selection: VehicleTab

    var body: some View {
        AdaptiveTabBar(
            tabs: Array(VehicleTab.allCases),
            selection: $selection,
            title: { $0.title },
            systemImage: { $0.systemImage }
        )
    }
}
