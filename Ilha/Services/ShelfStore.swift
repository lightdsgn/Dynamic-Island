import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ShelfItem: Identifiable, Equatable {
    let id = UUID()
    let url: URL
    let thumbnail: NSImage?
    let icon: NSImage

    var name: String { url.lastPathComponent }
    var isImage: Bool { ImageConverter.isImage(url) }
    var fileExtension: String { url.pathExtension.uppercased() }

    static func == (lhs: ShelfItem, rhs: ShelfItem) -> Bool { lhs.id == rhs.id }
}

enum ShelfEvent {
    case added(count: Int)
    case converted(count: Int, failures: Int)
}

/// Prateleira temporária de arquivos + conversor de imagens.
@MainActor
final class ShelfStore: ObservableObject {
    @Published private(set) var items: [ShelfItem] = []
    @Published var selection: Set<UUID> = []
    @Published private(set) var isConverting = false
    @Published var statusMessage: String?

    var onEvent: ((ShelfEvent) -> Void)?

    static let dropTypes: [UTType] = [.fileURL, .image]

    /// Onde ficam imagens soltas vindas do navegador (sem arquivo de origem).
    nonisolated static var dropsFolder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("Ilha/Drops", isDirectory: true)
    }

    private var messageTask: Task<Void, Never>?

    // MARK: - Itens

    func load() {
        let paths = UserDefaults.standard.stringArray(forKey: Prefs.shelfPaths) ?? []
        let urls = paths.map { URL(fileURLWithPath: $0) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
        items = urls.map(makeItem)
    }

    @discardableResult
    func add(_ urls: [URL]) -> [ShelfItem] {
        var added: [ShelfItem] = []
        for url in urls where !items.contains(where: { $0.url == url }) {
            let item = makeItem(url)
            items.append(item)
            added.append(item)
        }
        save()
        return added
    }

    func remove(_ item: ShelfItem) {
        items.removeAll { $0.id == item.id }
        selection.remove(item.id)
        save()
    }

    func clear() {
        items.removeAll()
        selection.removeAll()
        save()
    }

    func toggleSelection(_ item: ShelfItem) {
        if selection.contains(item.id) { selection.remove(item.id) } else { selection.insert(item.id) }
    }

    /// Itens selecionados, ou todos se nada estiver selecionado.
    var targetItems: [ShelfItem] {
        let selected = items.filter { selection.contains($0.id) }
        return selected.isEmpty ? items : selected
    }

    private func makeItem(_ url: URL) -> ShelfItem {
        ShelfItem(url: url,
                  thumbnail: ImageConverter.isImage(url) ? ImageConverter.thumbnail(for: url) : nil,
                  icon: NSWorkspace.shared.icon(forFile: url.path))
    }

    private func save() {
        UserDefaults.standard.set(items.map { $0.url.path }, forKey: Prefs.shelfPaths)
    }

    // MARK: - Ações

    func open(_ item: ShelfItem) {
        NSWorkspace.shared.open(item.url)
    }

    func reveal(_ items: [ShelfItem]) {
        NSWorkspace.shared.activateFileViewerSelecting(items.map(\.url))
    }

    func airDrop(_ items: [ShelfItem]) {
        guard !items.isEmpty, let service = NSSharingService(named: .sendViaAirDrop) else { return }
        service.perform(withItems: items.map(\.url))
    }

    func copyToPasteboard(_ items: [ShelfItem]) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects(items.map { $0.url as NSURL })
        showMessage("Copiado")
    }

    // MARK: - Soltar arquivos

    func handleDrop(_ providers: [NSItemProvider], convertTo format: ImageFormat?) {
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    guard let url else { return }
                    Task { @MainActor in self.receive([url], convertTo: format) }
                }
            } else if provider.hasItemConformingToTypeIdentifier(UTType.image.identifier) {
                let suggested = provider.suggestedName ?? "imagem"
                provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                    guard let data else { return }
                    Task { @MainActor in self.receive(imageData: data, name: suggested, convertTo: format) }
                }
            }
        }
    }

    private func receive(_ urls: [URL], convertTo format: ImageFormat?) {
        let added = add(urls)
        if let format {
            convert(urls, to: format)
        } else if !added.isEmpty {
            onEvent?(.added(count: added.count))
        }
    }

    private func receive(imageData: Data, name: String, convertTo format: ImageFormat?) {
        let folder = Self.dropsFolder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        var ext = "png"
        if let source = CGImageSourceCreateWithData(imageData as CFData, nil),
           let typeID = CGImageSourceGetType(source) as String?,
           let type = UTType(typeID),
           let preferred = type.preferredFilenameExtension {
            ext = preferred
        }
        let base = (name as NSString).deletingPathExtension
        let url = ImageConverter.uniqueURL(in: folder, base: base.isEmpty ? "imagem" : base, ext: ext)
        do {
            try imageData.write(to: url)
            receive([url], convertTo: format)
        } catch {
            showMessage("Não consegui salvar a imagem")
        }
    }

    // MARK: - Conversão

    func convert(_ urls: [URL], to format: ImageFormat) {
        let images = urls.filter { ImageConverter.isImage($0) }
        let skipped = urls.count - images.count
        guard !images.isEmpty else {
            showMessage("Nenhuma imagem para converter")
            return
        }

        let defaults = UserDefaults.standard
        let quality = defaults.double(forKey: Prefs.converterQuality)
        let maxSize = defaults.integer(forKey: Prefs.converterMaxSize)
        let toDownloads = defaults.bool(forKey: Prefs.converterToDownloads)

        isConverting = true
        Task {
            var outputs: [URL] = []
            var failures = skipped
            for url in images {
                do {
                    let output = try await Task.detached(priority: .userInitiated) {
                        try ImageConverter.convert(url, to: format, quality: quality,
                                                   maxPixelSize: maxSize, toDownloads: toDownloads)
                    }.value
                    outputs.append(output)
                } catch {
                    failures += 1
                }
            }
            self.isConverting = false
            self.add(outputs)
            if !outputs.isEmpty {
                self.showMessage("\(outputs.count) → \(format.label) salvo(s)")
            } else {
                self.showMessage("Não foi possível converter")
            }
            self.onEvent?(.converted(count: outputs.count, failures: failures))
        }
    }

    func showMessage(_ text: String) {
        statusMessage = text
        messageTask?.cancel()
        messageTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_500_000_000)
            guard !Task.isCancelled else { return }
            self?.statusMessage = nil
        }
    }
}
