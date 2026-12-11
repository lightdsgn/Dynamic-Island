import AppKit
import ImageIO
import UniformTypeIdentifiers

enum ImageFormat: String, CaseIterable, Identifiable, Sendable {
    case png, jpeg, heic, tiff, webp

    var id: String { rawValue }

    var label: String {
        switch self {
        case .png: return "PNG"
        case .jpeg: return "JPG"
        case .heic: return "HEIC"
        case .tiff: return "TIFF"
        case .webp: return "WebP"
        }
    }

    var utType: UTType {
        switch self {
        case .png: return .png
        case .jpeg: return .jpeg
        case .heic: return .heic
        case .tiff: return .tiff
        case .webp: return .webP
        }
    }

    var fileExtension: String {
        switch self {
        case .png: return "png"
        case .jpeg: return "jpg"
        case .heic: return "heic"
        case .tiff: return "tiff"
        case .webp: return "webp"
        }
    }

    var isLossy: Bool { self == .jpeg || self == .heic || self == .webp }
    var supportsAlpha: Bool { self != .jpeg }

    /// Formatos que o macOS consegue gravar nesta máquina.
    static var available: [ImageFormat] {
        let ids = (CGImageDestinationCopyTypeIdentifiers() as NSArray) as? [String] ?? []
        return allCases.filter { ids.contains($0.utType.identifier) }
    }
}

enum ConversionError: LocalizedError {
    case notAnImage
    case unreadable
    case cannotWrite

    var errorDescription: String? {
        switch self {
        case .notAnImage: return "O arquivo não é uma imagem."
        case .unreadable: return "Não consegui ler a imagem."
        case .cannotWrite: return "Não consegui salvar o arquivo convertido."
        }
    }
}

/// Converte imagens (WebP, AVIF, HEIC, PNG, JPG, TIFF, GIF, SVG, PDF…) usando o ImageIO do macOS.
enum ImageConverter {
    static func isImage(_ url: URL) -> Bool {
        if let type = UTType(filenameExtension: url.pathExtension) {
            return type.conforms(to: .image) || type.conforms(to: .pdf)
        }
        return false
    }

    /// Converte e devolve a URL do novo arquivo.
    static func convert(_ url: URL,
                        to format: ImageFormat,
                        quality: Double,
                        maxPixelSize: Int,
                        toDownloads: Bool) throws -> URL {
        guard isImage(url) else { throw ConversionError.notAnImage }
        guard let image = loadImage(url, maxPixelSize: maxPixelSize) else { throw ConversionError.unreadable }
        let finalImage = format.supportsAlpha ? image : flattened(image)

        let fm = FileManager.default
        var folder = url.deletingLastPathComponent()
        if toDownloads || !fm.isWritableFile(atPath: folder.path) || folder.path.hasPrefix(ShelfStore.dropsFolder.path) {
            folder = fm.urls(for: .downloadsDirectory, in: .userDomainMask).first ?? fm.temporaryDirectory
        }

        let base = url.deletingPathExtension().lastPathComponent
        let output = uniqueURL(in: folder, base: base, ext: format.fileExtension)

        guard let destination = CGImageDestinationCreateWithURL(output as CFURL,
                                                                format.utType.identifier as CFString,
                                                                1, nil) else {
            throw ConversionError.cannotWrite
        }
        var props: [CFString: Any] = [:]
        if format.isLossy {
            props[kCGImageDestinationLossyCompressionQuality] = quality
        }
        CGImageDestinationAddImage(destination, finalImage, props as CFDictionary)
        guard CGImageDestinationFinalize(destination) else { throw ConversionError.cannotWrite }
        return output
    }

    static func loadImage(_ url: URL, maxPixelSize: Int) -> CGImage? {
        if let source = CGImageSourceCreateWithURL(url as CFURL, nil), CGImageSourceGetCount(source) > 0 {
            if maxPixelSize > 0 {
                let options: [CFString: Any] = [
                    kCGImageSourceCreateThumbnailFromImageAlways: true,
                    kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
                    kCGImageSourceCreateThumbnailWithTransform: true
                ]
                if let thumb = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
                    return thumb
                }
            }
            if let full = CGImageSourceCreateImageAtIndex(source, 0, nil) {
                return full
            }
        }
        // Formatos vetoriais (SVG, PDF) passam pelo NSImage.
        guard let vector = NSImage(contentsOf: url), vector.size.width > 0, vector.size.height > 0 else { return nil }
        let longest = max(vector.size.width, vector.size.height)
        let target = maxPixelSize > 0 ? CGFloat(maxPixelSize) : max(longest * 2, 1024)
        let scale = target / longest
        return render(vector, width: Int(vector.size.width * scale), height: Int(vector.size.height * scale))
    }

    private static func render(_ image: NSImage, width: Int, height: Int) -> CGImage? {
        guard width > 0, height > 0,
              let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let graphics = NSGraphicsContext(cgContext: ctx, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = graphics
        image.draw(in: CGRect(x: 0, y: 0, width: width, height: height))
        NSGraphicsContext.restoreGraphicsState()
        return ctx.makeImage()
    }

    /// JPG não tem transparência: aplica fundo branco.
    private static func flattened(_ image: CGImage) -> CGImage {
        let rect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        guard let ctx = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return image }
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        ctx.fill(rect)
        ctx.draw(image, in: rect)
        return ctx.makeImage() ?? image
    }

    static func uniqueURL(in folder: URL, base: String, ext: String) -> URL {
        let fm = FileManager.default
        var candidate = folder.appendingPathComponent(base).appendingPathExtension(ext)
        var i = 2
        while fm.fileExists(atPath: candidate.path) {
            candidate = folder.appendingPathComponent("\(base) \(i)").appendingPathExtension(ext)
            i += 1
        }
        return candidate
    }

    /// Miniatura pequena para mostrar na shelf.
    static func thumbnail(for url: URL, maxPixelSize: Int = 160) -> NSImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceCreateThumbnailWithTransform: true
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }
}
