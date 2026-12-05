import PDFKit
import SwiftUI
import UIKit

/// PDFKit-basierte Ansicht für archivierte Prüfberichte (ohne WebView).
struct AktenPDFKitView: View {
    let fileURL: URL?
    var onShare: ((URL) -> Void)?
    var onPrint: ((URL) -> Void)?

    @State private var searchText = ""
    @State private var showThumbnails = false
    @State private var loadError: String?

    var body: some View {
        VStack(spacing: 0) {
            if let fileURL, loadError == nil {
                toolbar(for: fileURL)
                HStack(spacing: 0) {
                    if showThumbnails {
                        AktenPDFThumbnailSidebar(documentURL: fileURL)
                            .frame(width: 96)
                        Divider().overlay(Theme.line)
                    }
                    AktenPDFKitRepresentable(
                        fileURL: fileURL,
                        searchText: searchText,
                        onLoadError: { loadError = $0 }
                    )
                }
            } else {
                emptyState
            }
        }
        .background(Theme.bg)
    }

    private func toolbar(for url: URL) -> some View {
        HStack(spacing: Theme.Space.sm) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Theme.textMuted)
            TextField("Im PDF suchen", text: $searchText)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .font(Theme.secondary)
                .foregroundStyle(Theme.textPrimary)
            Button {
                showThumbnails.toggle()
            } label: {
                Image(systemName: showThumbnails ? "sidebar.right" : "sidebar.left")
                    .foregroundStyle(Theme.accent)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Miniaturansicht")
            if onShare != nil {
                ScootNavIconButton(systemName: "square.and.arrow.up", accessibilityLabel: "Teilen") {
                    onShare?(url)
                }
            }
            if onPrint != nil {
                ScootNavIconButton(systemName: "printer", accessibilityLabel: "Drucken") {
                    onPrint?(url)
                }
            }
        }
        .padding(.horizontal, Theme.Space.md)
        .padding(.vertical, Theme.Space.sm)
        .background(Theme.card)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Theme.line).frame(height: Theme.Control.hairline)
        }
    }

    private var emptyState: some View {
        VStack(spacing: Theme.Space.md) {
            Image(systemName: "doc.richtext")
                .font(.system(size: 36))
                .foregroundStyle(Theme.textMuted)
            Text(loadError ?? "Kein Prüfbericht vorhanden")
                .font(Theme.cardTitle)
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
            Text("Die archivierte PDF-Datei fehlt oder ist ungültig. Es wird keine neue Version still erzeugt.")
                .font(Theme.caption)
                .foregroundStyle(Theme.textMuted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(Theme.Space.xl)
        .background(Theme.bg)
    }
}

private struct AktenPDFKitRepresentable: UIViewRepresentable {
    let fileURL: URL
    let searchText: String
    var onLoadError: (String) -> Void

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.usePageViewController(true, withViewOptions: nil)
        view.backgroundColor = Theme.UI.bg
        view.pageShadowsEnabled = true
        context.coordinator.pdfView = view
        load(into: view)
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        if context.coordinator.loadedURL != fileURL {
            load(into: uiView)
            context.coordinator.loadedURL = fileURL
        }
        context.coordinator.applySearch(searchText, in: uiView)
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    private func load(into view: PDFView) {
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let doc = PDFDocument(url: fileURL),
              doc.pageCount > 0
        else {
            onLoadError("PDF konnte nicht geladen werden")
            view.document = nil
            return
        }
        view.document = doc
    }

    final class Coordinator {
        weak var pdfView: PDFView?
        var loadedURL: URL?
        private var lastSearch = ""

        func applySearch(_ query: String, in view: PDFView) {
            guard query != lastSearch else { return }
            lastSearch = query
            guard let doc = view.document else { return }
            if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                view.clearSelection()
                return
            }
            let selections = doc.findString(query, withOptions: .caseInsensitive)
            if let first = selections.first {
                view.go(to: first)
                view.setCurrentSelection(first, animate: true)
            } else {
                view.clearSelection()
            }
        }
    }
}

private struct AktenPDFThumbnailSidebar: View {
    let documentURL: URL

    var body: some View {
        ScrollView {
            AktenPDFThumbnailList(documentURL: documentURL)
        }
        .background(Theme.bg)
    }
}

private struct AktenPDFThumbnailList: UIViewRepresentable {
    let documentURL: URL

    func makeUIView(context: Context) -> UITableView {
        let table = UITableView(frame: .zero, style: .plain)
        table.backgroundColor = Theme.UI.bg
        table.separatorStyle = .none
        table.dataSource = context.coordinator
        context.coordinator.load(url: documentURL)
        return table
    }

    func updateUIView(_ uiView: UITableView, context: Context) {
        context.coordinator.load(url: documentURL)
        uiView.reloadData()
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, UITableViewDataSource {
        private var thumbnails: [UIImage] = []

        func load(url: URL) {
            thumbnails = []
            guard let doc = PDFDocument(url: url) else { return }
            for i in 0..<doc.pageCount {
                guard let page = doc.page(at: i) else { continue }
                let thumb = page.thumbnail(of: CGSize(width: 72, height: 96), for: .mediaBox)
                thumbnails.append(thumb)
            }
        }

        func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
            thumbnails.count
        }

        func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
            let id = "thumb"
            let cell = tableView.dequeueReusableCell(withIdentifier: id)
                ?? UITableViewCell(style: .default, reuseIdentifier: id)
            cell.backgroundColor = .clear
            cell.imageView?.image = thumbnails[indexPath.row]
            cell.imageView?.contentMode = .scaleAspectFit
            return cell
        }
    }
}

enum AktenPDFExport {
    static func presentShare(url: URL, from controller: UIViewController?) {
        let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        controller?.present(activity, animated: true)
    }

    static func presentPrint(url: URL, from controller: UIViewController?) {
        guard let doc = PDFDocument(url: url) else { return }
        let printInfo = UIPrintInfo(dictionary: nil)
        printInfo.jobName = url.lastPathComponent
        printInfo.outputType = .general
        let controller = UIPrintInteractionController.shared
        controller.printInfo = printInfo
        controller.printingItem = doc.dataRepresentation()
        controller.present(animated: true)
    }
}