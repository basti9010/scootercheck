import SwiftUI

/// UI 5.0 adaptive tab bar — Theme.meta (~11 medium), accent when selected, matte card, no glow/neon.
struct AdaptiveTabBar<Tab>: View where Tab: Hashable & Identifiable & RawRepresentable, Tab.RawValue == String {
    let tabs: [Tab]
    @Binding var selection: Tab
    let title: (Tab) -> String
    let systemImage: (Tab) -> String

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs) { tab in
                let selected = selection.id == tab.id
                Button {
                    selection = tab
                } label: {
                    VStack(spacing: Theme.Space.xs) {
                        Image(systemName: systemImage(tab))
                            .font(.system(size: Theme.Icon.nav, weight: selected ? .semibold : .regular))
                        Text(title(tab))
                            .font(Theme.meta)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(selected ? Theme.accent : Theme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: Theme.Control.buttonMinHeight)
                    .padding(.vertical, Theme.Space.xs)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(title(tab))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.horizontal, Theme.Space.sm)
        .padding(.top, Theme.Space.xs)
        .padding(.bottom, Theme.Space.sm)
        .background(Theme.card)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.line)
                .frame(height: Theme.Control.hairline)
        }
    }
}

struct DesignPendingBanner: View {
    /// Prefer not showing on APPROVED surfaces; keep for IN_REVIEW / DRAFT only.
    var message: String = "Design noch nicht freigegeben — Theme-Tokens aktiv"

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
            tabs: Array(GeneralTab.allCases),
            selection: $selection,
            title: { $0.title },
            systemImage: { $0.systemImage }
        )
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
