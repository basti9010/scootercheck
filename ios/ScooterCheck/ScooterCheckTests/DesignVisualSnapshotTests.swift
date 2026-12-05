import XCTest
import SwiftUI
import UIKit
@testable import ScooterCheck

/// Simulator-rendered SwiftUI `ImageRenderer` snapshots (not XCUIApplication full-app screenshots).
///
/// Writes PNGs + `screenshot-manifest.json` under `UI_VISUAL_SNAPSHOT_DIR`
/// (CI sets this via `SIMCTL_CHILD_UI_VISUAL_SNAPSHOT_DIR`) or a temp fallback.
@MainActor
final class DesignVisualSnapshotTests: XCTestCase {

    private static let canvasWidth: CGFloat = 390

    func testRenderKeyChromeSnapshotsToPNG() throws {
        let outDir = try Self.prepareOutputDirectory()
        var entries: [[String: Any]] = []

        entries.append(try render(
            id: "wordmark",
            file: "wordmark.png",
            width: Self.canvasWidth,
            height: 80,
            to: outDir
        ) {
            WordmarkSnapshotHost()
        })

        entries.append(try render(
            id: "home-header",
            file: "home-header.png",
            width: Self.canvasWidth,
            height: 220,
            to: outDir
        ) {
            HomeHeaderSnapshotHost()
        })

        entries.append(try render(
            id: "settings-chrome",
            file: "settings-chrome.png",
            width: Self.canvasWidth,
            height: 320,
            to: outDir
        ) {
            SettingsChromeSnapshotHost()
        })

        entries.append(try render(
            id: "adaptive-tab-bar",
            file: "adaptive-tab-bar.png",
            width: Self.canvasWidth,
            height: 96,
            to: outDir
        ) {
            AdaptiveTabBarSnapshotHost()
        })

        entries.append(try render(
            id: "faq-collapsed",
            file: "faq-collapsed.png",
            width: Self.canvasWidth,
            height: 420,
            to: outDir
        ) {
            FAQCollapsedSnapshotHost()
        })

        let manifest: [String: Any] = [
            "schemaVersion": 1,
            "kind": "simulator-imagerenderer-view-snapshots",
            "note": "ImageRenderer snapshots are SIMULATOR-RENDERED view snapshots (not XCUIApplication full-app screenshots).",
            "outputDirectory": outDir.path,
            "screenshots": entries,
            "matrix": [
                "imagerenderer_key_chrome": "RUN",
                "xcuiapplication_full_app": "NOT_RUN",
                "device_pixel_acceptance": "NOT_RUN",
                "testflight_visual": "NOT_RUN",
            ],
        ]
        let manifestURL = outDir.appendingPathComponent("screenshot-manifest.json")
        let data = try JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted, .sortedKeys])
        try data.write(to: manifestURL, options: .atomic)

        let summary = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        summary.name = "screenshot-manifest.json"
        summary.lifetime = .keepAlways
        add(summary)

        XCTAssertEqual(entries.count, 5)
        for entry in entries {
            let file = try XCTUnwrap(entry["file"] as? String)
            let path = outDir.appendingPathComponent(file)
            XCTAssertTrue(FileManager.default.fileExists(atPath: path.path), "missing \(file)")
            let bytes = try Data(contentsOf: path)
            XCTAssertGreaterThan(bytes.count, 1_000, file)
        }
    }

    // MARK: - Render helper

    private func render<V: View>(
        id: String,
        file: String,
        width: CGFloat,
        height: CGFloat,
        to directory: URL,
        @ViewBuilder content: () -> V
    ) throws -> [String: Any] {
        let root = content()
            .frame(width: width, height: height)
            .background(Theme.bg)
            .environment(\.colorScheme, .dark)
            .preferredColorScheme(.dark)

        let renderer = ImageRenderer(content: root)
        renderer.scale = 2.0
        renderer.proposedSize = ProposedViewSize(width: width, height: height)

        guard let image = renderer.uiImage else {
            XCTFail("ImageRenderer failed for \(id)")
            throw SnapshotError.renderFailed(id)
        }
        guard let png = image.pngData() else {
            XCTFail("PNG encode failed for \(id)")
            throw SnapshotError.pngFailed(id)
        }

        let url = directory.appendingPathComponent(file)
        try png.write(to: url, options: .atomic)

        let attachment = XCTAttachment(image: image)
        attachment.name = id
        attachment.lifetime = .keepAlways
        add(attachment)

        return [
            "id": id,
            "file": file,
            "width": Int(width),
            "height": Int(height),
            "scale": 2,
            "byteCount": png.count,
            "method": "SwiftUI.ImageRenderer",
            "kind": "simulator-view-snapshot",
        ]
    }

    private static func prepareOutputDirectory() throws -> URL {
        let fm = FileManager.default
        let preferred = ProcessInfo.processInfo.environment["UI_VISUAL_SNAPSHOT_DIR"]
        let base: URL
        if let preferred, !preferred.isEmpty {
            base = URL(fileURLWithPath: preferred, isDirectory: true)
        } else {
            base = fm.temporaryDirectory.appendingPathComponent("ui-visual-validation", isDirectory: true)
        }
        let snapshots = base.appendingPathComponent("snapshots", isDirectory: true)
        try fm.createDirectory(at: snapshots, withIntermediateDirectories: true)
        return snapshots
    }

    private enum SnapshotError: Error {
        case renderFailed(String)
        case pngFailed(String)
    }
}

// MARK: - Snapshot hosts (chrome-only compositions; avoid Auth/BLE dependencies)

private struct WordmarkSnapshotHost: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            Wordmark()
            Text("Brand wordmark — no version")
                .font(Theme.caption)
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .padding(Theme.Space.lg)
    }
}

private struct HomeHeaderSnapshotHost: View {
    var body: some View {
        VStack(spacing: 0) {
            AppChromeHeaderBar {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: Theme.Icon.standard, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 44, height: 44)
            }
            VStack(alignment: .leading, spacing: Theme.Space.md) {
                // D2 left-aligned brand (sheet/header pattern) for stable ImageRenderer layout.
                Wordmark()
                ScootPageHeader(
                    title: "Home",
                    subtitle: "Kein Scooter verbunden"
                )
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.Space.lg)
            .padding(.top, Theme.Space.sm)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

private struct SettingsChromeSnapshotHost: View {
    var body: some View {
        VStack(spacing: 0) {
            AppChromeSheetHeader(onClose: {})
            VStack(alignment: .leading, spacing: Theme.Space.xxl) {
                ScootPageHeader(
                    title: "Einstellungen",
                    subtitle: "App-Konfiguration und Verbindungen"
                )
                ScootGroupedListCard(sectionTitle: "Allgemein") {
                    ScootNavRow(
                        icon: "textformat.size",
                        title: "Schriftgröße",
                        subtitle: "Gilt für die gesamte App",
                        showsChevron: false
                    )
                    ScootGroupedRowDivider()
                    ScootNavRow(
                        icon: "questionmark.circle",
                        title: "FAQ & Wissensbasis",
                        subtitle: "Hilfe und unterstützte Fahrzeugtypen"
                    )
                }
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

private struct AdaptiveTabBarSnapshotHost: View {
    @State private var selection: GeneralTab = .home

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            GeneralChromeTabBar(selection: $selection)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
    }
}

private struct FAQCollapsedSnapshotHost: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            AppChromeSheetHeader(onClose: {})
            VStack(alignment: .leading, spacing: 0) {
                ScootPageHeader(
                    title: "FAQ & Wissensbasis",
                    subtitle: "Hilfe und unterstützte Fahrzeugtypen"
                )
                .padding(.bottom, Theme.Space.md)

                // Collapsed categories only (expandedCategoryID == nil).
                ForEach(Array(FAQCatalog.categories.prefix(5).enumerated()), id: \.element.id) { index, category in
                    HStack(spacing: Theme.Space.md) {
                        Image(systemName: category.symbolName)
                            .font(.system(size: Theme.Icon.standard, weight: .medium))
                            .foregroundStyle(Theme.accent)
                            .frame(width: Theme.Icon.nav, alignment: .center)
                        Text(category.title)
                            .font(Theme.sectionTitle)
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(1)
                        Spacer(minLength: Theme.Space.sm)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Theme.textMuted)
                    }
                    .padding(.vertical, 14)
                    if index < min(4, FAQCatalog.categories.count - 1) {
                        Rectangle()
                            .fill(Theme.line)
                            .frame(height: Theme.Control.hairline)
                            .padding(.leading, Theme.Icon.nav + Theme.Space.md)
                    }
                }
            }
            .scootPagePadding()
            .padding(.top, Theme.Space.sm)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
