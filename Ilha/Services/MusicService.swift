import AppKit
import SwiftUI

enum MusicSource: String, CaseIterable {
    case spotify
    case appleMusic

    var bundleID: String {
        switch self {
        case .spotify: return "com.spotify.client"
        case .appleMusic: return "com.apple.Music"
        }
    }

    /// Nome usado no AppleScript.
    var scriptName: String {
        switch self {
        case .spotify: return "Spotify"
        case .appleMusic: return "Music"
        }
    }

    var displayName: String {
        switch self {
        case .spotify: return "Spotify"
        case .appleMusic: return "Música"
        }
    }
}

struct NowPlaying: Equatable {
    var title: String
    var artist: String
    var album: String
    var isPlaying: Bool
    var duration: Double
    var position: Double
    var fetchedAt: Date
    var source: MusicSource
    var artworkURL: String?

    var key: String { "\(source.rawValue)|\(title)|\(artist)|\(album)" }
}

/// Lê o que está tocando no Spotify / Apple Music via AppleScript.
/// (A API privada MediaRemote foi bloqueada para apps de terceiros no macOS 15.4+.)
@MainActor
final class MusicService: ObservableObject {
    @Published private(set) var track: NowPlaying?
    @Published private(set) var artwork: NSImage?
    @Published private(set) var accent: Color = .white

    private var poll: Timer?
    private var observers: [NSObjectProtocol] = []
    private var artworkKey = ""
    private var compiled: [String: NSAppleScript] = [:]

    func start() {
        let center = DistributedNotificationCenter.default()
        for name in ["com.spotify.client.PlaybackStateChanged", "com.apple.Music.playerInfo"] {
            let token = center.addObserver(forName: Notification.Name(name), object: nil, queue: .main) { _ in
                Task { @MainActor in self.refresh() }
            }
            observers.append(token)
        }
        poll = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
            Task { @MainActor in self.refresh() }
        }
        refresh()
    }

    func refresh() {
        guard Prefs.bool(Prefs.musicEnabled) else {
            if track != nil { track = nil; setArtwork(nil); artworkKey = "" }
            return
        }

        let running = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        var candidates: [NowPlaying] = []
        for source in MusicSource.allCases where running.contains(source.bundleID) {
            if let info = query(source) { candidates.append(info) }
        }

        let best = candidates.first(where: { $0.isPlaying }) ?? candidates.first
        track = best

        if let best {
            if best.key != artworkKey {
                artworkKey = best.key
                loadArtwork(for: best)
            }
        } else if !artworkKey.isEmpty {
            artworkKey = ""
            setArtwork(nil)
        }
    }

    // MARK: - Controles

    func playPause() { send("playpause") }
    func next() { send("next track") }
    func previous() { send("previous track") }

    func seek(to seconds: Double) {
        send("set player position to \(String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), seconds))")
    }

    func openPlayer(_ source: MusicSource) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: source.bundleID) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }

    private func send(_ command: String) {
        guard let source = track?.source else { return }
        _ = run("tell application \"\(source.scriptName)\" to \(command)")
        Task {
            try? await Task.sleep(nanoseconds: 250_000_000)
            self.refresh()
        }
    }

    // MARK: - AppleScript

    private func query(_ source: MusicSource) -> NowPlaying? {
        let durationExpr = source == .spotify ? "((duration of t) / 1000)" : "(duration of t)"
        let artExpr = source == .spotify ? "(artwork url of t)" : "\"\""
        let script = """
        tell application "\(source.scriptName)"
            if player state is stopped then return {}
            set t to current track
            return {name of t, artist of t, album of t, (player state as string), \(durationExpr), player position, \(artExpr)}
        end tell
        """
        guard let result = run(script), result.numberOfItems >= 7 else { return nil }

        let title = result.atIndex(1)?.stringValue ?? ""
        guard !title.isEmpty else { return nil }
        let state = result.atIndex(4)?.stringValue ?? ""

        return NowPlaying(
            title: title,
            artist: result.atIndex(2)?.stringValue ?? "",
            album: result.atIndex(3)?.stringValue ?? "",
            isPlaying: state.lowercased().contains("play"),
            duration: result.atIndex(5)?.doubleValue ?? 0,
            position: result.atIndex(6)?.doubleValue ?? 0,
            fetchedAt: Date(),
            source: source,
            artworkURL: result.atIndex(7)?.stringValue
        )
    }

    private func run(_ source: String) -> NSAppleEventDescriptor? {
        let script: NSAppleScript
        if let cached = compiled[source] {
            script = cached
        } else {
            guard let created = NSAppleScript(source: source) else { return nil }
            compiled[source] = created
            script = created
        }
        var error: NSDictionary?
        let result = script.executeAndReturnError(&error)
        return error == nil ? result : nil
    }

    // MARK: - Capa

    private func loadArtwork(for info: NowPlaying) {
        switch info.source {
        case .spotify:
            guard let string = info.artworkURL, let url = URL(string: string) else {
                setArtwork(nil)
                return
            }
            let key = info.key
            Task {
                let data = try? await URLSession.shared.data(from: url).0
                guard self.artworkKey == key else { return }
                self.setArtwork(data.flatMap { NSImage(data: $0) })
            }
        case .appleMusic:
            let descriptor = run("tell application \"Music\" to get raw data of artwork 1 of current track")
                ?? run("tell application \"Music\" to get data of artwork 1 of current track")
            setArtwork(descriptor.flatMap { NSImage(data: $0.data) })
        }
    }

    private func setArtwork(_ image: NSImage?) {
        artwork = image
        accent = image.map(Self.averageColor) ?? .white
    }

    /// Cor média da capa, clareada para servir de destaque.
    static func averageColor(_ image: NSImage) -> Color {
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return .white }
        var pixel = [UInt8](repeating: 0, count: 4)
        let drew: Bool = pixel.withUnsafeMutableBytes { buffer in
            guard let ctx = CGContext(data: buffer.baseAddress, width: 1, height: 1, bitsPerComponent: 8,
                                      bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.interpolationQuality = .medium
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return true
        }
        guard drew else { return .white }

        let ns = NSColor(srgbRed: CGFloat(pixel[0]) / 255,
                         green: CGFloat(pixel[1]) / 255,
                         blue: CGFloat(pixel[2]) / 255,
                         alpha: 1)
        var hue: CGFloat = 0, saturation: CGFloat = 0, brightness: CGFloat = 0, alpha: CGFloat = 0
        ns.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        return Color(hue: Double(hue),
                     saturation: Double(min(1, saturation * 1.25 + 0.1)),
                     brightness: Double(max(0.8, brightness)))
    }
}
