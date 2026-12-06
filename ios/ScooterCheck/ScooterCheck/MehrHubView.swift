import SwiftUI

/// Tab „Mehr“ — FAQ, Einstellungen, Admin (rollengebunden), Konto-Hinweise.
struct MehrHubView: View {
    @EnvironmentObject private var auth: AuthSessionStore
    @State private var path = NavigationPath()

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.section) {
                    VStack(alignment: .leading, spacing: Theme.Space.titleStack) {
                        PageTitle(text: "Mehr")
                        Text("Wissensbasis, Einstellungen und Administration.")
                            .font(Theme.caption)
                            .foregroundStyle(Theme.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(spacing: Theme.Space.listGap) {
                        NavigationLink {
                            FAQView(embeddedInNavigation: true)
                        } label: {
                            mehrRow(
                                title: "Wissensbasis",
                                subtitle: "FAQ zur Diagnose und Bewertung",
                                systemImage: "questionmark.circle"
                            )
                        }
                        .buttonStyle(.plain)

                        NavigationLink {
                            SettingsView(embeddedInNavigation: true)
                        } label: {
                            mehrRow(
                                title: "Einstellungen",
                                subtitle: "Darstellung, Auslesen, Datenschutz, Konto",
                                systemImage: "gearshape"
                            )
                        }
                        .buttonStyle(.plain)

                        // AUTH-UI-01: Shell nur bei Live-Admin-Tier — nicht nur cached isAdmin.
                        if auth.requireAdmin() {
                            NavigationLink {
                                AdminHubView(auth: auth)
                            } label: {
                                mehrRow(
                                    title: "Administration",
                                    subtitle: "Benutzer, Domains und Systemstatus",
                                    systemImage: "lock.shield"
                                )
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("mehr-admin-entry")
                        } else if auth.isAdmin, !auth.requireAdmin() {
                            Text("Administration erfordert eine Online-Session mit gültiger Admin-Rolle.")
                                .font(Theme.meta)
                                .foregroundStyle(Theme.textSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    if let user = auth.user {
                        VStack(alignment: .leading, spacing: Theme.Space.sm) {
                            Text("Angemeldet")
                                .font(Theme.sectionTitle)
                                .foregroundStyle(Theme.textPrimary)
                            Text(user.displayName?.isEmpty == false ? user.displayName! : user.email)
                                .font(Theme.cardTitle)
                                .foregroundStyle(Theme.textPrimary)
                            Text(auth.isAdmin ? "Rolle: Administrator" : "Rolle: Benutzer")
                                .font(Theme.meta)
                                .foregroundStyle(Theme.textSecondary)
                        }
                        .padding(Theme.Space.cardPadding)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.card)
                        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
                    }

                    AppCopyrightFooter()
                        .frame(maxWidth: .infinity)
                        .padding(.top, Theme.Space.sm)
                        .padding(.bottom, Theme.Space.xxl)
                }
                .scootPagePadding()
                .padding(.top, Theme.Space.sm)
            }
            .background(Theme.bg.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
            .task {
                // Rollen nach Session-Restore aktualisieren (Admin-Sichtbarkeit).
                await auth.refreshMe()
            }
        }
    }

    private func mehrRow(title: String, subtitle: String, systemImage: String) -> some View {
        HStack(spacing: Theme.Space.md) {
            Image(systemName: systemImage)
                .font(.system(size: Theme.Icon.standard, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.cardTitle)
                    .foregroundStyle(Theme.textPrimary)
                Text(subtitle)
                    .font(Theme.meta)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.system(size: Theme.Icon.chevron, weight: .semibold))
                .foregroundStyle(Theme.textMuted)
        }
        .padding(Theme.Space.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.medium, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title). \(subtitle)")
    }
}
