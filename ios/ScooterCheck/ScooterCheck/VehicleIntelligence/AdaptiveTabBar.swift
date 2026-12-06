import SwiftUI

/// Theme-token tab bar scaffold — no final 5.0 visual redesign (§32 WAITING).
struct AdaptiveTabBar<Tab>: View where Tab: Hashable & Identifiable & RawRepresentable, Tab.RawValue == String {
    let tabs: [Tab]
    @Binding var selection: Tab
    let title: (Tab) -> String
    let systemImage: (Tab) -> String

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs) { tab in
                Button {
                    selection = tab
                } label: {
                    VStack(spacing: Theme.Space.xs) {
                        Image(systemName: systemImage(tab))
                            .font(.system(size: Theme.Icon.nav, weight: .semibold))
                        Text(title(tab))
                            .font(Theme.meta)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(selection.id == tab.id ? Theme.accent : Theme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.Space.sm)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(title(tab))
                .accessibilityAddTraits(selection.id == tab.id ? .isSelected : [])
            }
        }
        .padding(.horizontal, Theme.Space.sm)
        .padding(.top, Theme.Space.xs)
        .padding(.bottom, Theme.Space.sm)
        .background(Theme.card.opacity(0.96))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.line)
                .frame(height: Theme.Control.hairline)
        }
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
        guard !allowed.contains(selection), let first = allowed.first else { return }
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
