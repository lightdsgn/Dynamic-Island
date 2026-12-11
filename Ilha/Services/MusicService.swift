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
}

struct NowPlaying: Equatable {
    var title: String
    var artist: String
    var album: String
    var isPlaying: Bool
    var duration: Double
    var position: Double
    var fetchedAt: Date
    /// App que está tocando (Safari, Chrome, Spotify, Música…).
    var bundleID: String
    var appName: String
    /// true = veio do "Tocando agora" do macOS (qualquer player, inclusive navegador).
    var viaSystem: Bool
    var artworkURL: String?

    var key: String { "\(bundleID)|\(title)|\(artist)|\(album)" }
}

/// Mostra o que está tocando em QUALQUER player: YouTube Music, YouTube, SoundCloud, Deezer,
/// Spotify (grátis ou pago), Música… inclusive no navegador.
///
/// Usa o "Tocando agora" do macOS através do projeto aberto mediaremote-adapter
/// (o mesmo truque usado por apps como boring.notch). Se ele não estiver disponível,
/// cai para AppleScript, que só funciona com Spotify e Música.
@MainActor
final class MusicService: ObservableObject {
    @Published private(set) var track: NowPlaying?
    @Published private(set) var artwork: NSImage?
    @Published private(set) var accent: Color = .white

    private var artworkKey = ""

    // Adaptador do sistema
    private var adapter: Process?
    private var adapterAlive = false
    private var buffer = Data()
    private var state: [String: Any] = [:]

    // Fallback AppleScript
    private var poll: Timer?
    private var observers: [NSObjectProtocol] = []
    private var compiled: [String: NSAppleScript] = [:]

    private var scriptURL: URL? { Bundle.main.url(forResource: "mediaremote-adapter", withExtension: "pl") }
    private var frameworkURL: URL? { Bundle.main.url(forResource: "MediaRemoteAdapter", withExtension: "framework") }

    func start() {
        startAdapter()

        let center = DistributedNotificationCenter.default()
        for name in ["com.spotify.client.PlaybackStateChanged", "com.apple.Music.playerInfo"] {
            let token = center.addObserver(forName: Notification.Name(name), object: nil, queue: .main) { _ in
                Task { @MainActor in self.refreshFallback() }
            }
            observers.append(token)
        }
        poll = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in
            Task { @MainActor in self.refreshFallback() }
        }
    }

    // MARK: - Adaptador do macOS ("Tocando agora")

    private func startAdapter() {
        guard let script = scriptURL, let framework = frameworkURL else { return }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        process.arguments = [script.path, framework.path, "stream", "--micros", "--debounce=80"]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        pipe.fileHandleForReading.readabilityHandler = { handle in
            let data = handle.availableData
            guard !data.isEmpty else { return }
            Task { @MainActor in self.consume(data) }
        }
        process.terminationHandler = { _ in
            Task { @MainActor in
                self.adapterAlive = false
                self.adapter = nil
                // Tenta de novo depois de um tempo (ex.: o sistema matou o processo).
                try? await Task.sleep(nanoseconds: 5_000_000_000)
                if self.adapter == nil { self.startAdapter() }
            }
        }

        do {
            try process.run()
            adapter = process
        } catch {
            adapter = nil
        }
    }

    private func consume(_ data: Data) {
        buffer.append(data)
        while let newline = buffer.firstIndex(of: 0x0A) {
            let line = buffer.subdata(in: buffer.startIndex..<newline)
            buffer.removeSubrange(buffer.startIndex...newline)
            handleLine(line)
        }
    }

    private func handleLine(_ line: Data) {
        guard !line.isEmpty,
              let object = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
              let payload = object["payload"] as? [String: Any] else { return }

        adapterAlive = true
        let isDiff = object["diff"] as? Bool ?? false
        if isDiff {
            for (key, value) in payload {
                if value is NSNull { state.removeValue(forKey: key) } else { state[key] = value }
            }
        } else {
            state = payload
        }
        applySystemState()
    }

    private func applySystemState() {
        guard Prefs.bool(Prefs.musicEnabled),
              let title = state["title"] as? String, !title.isEmpty,
              let bundleID = state["bundleIdentifier"] as? String else {
            setTrack(nil)
            return
        }

        let micros = 1_000_000.0
        let playing = state["playing"] as? Bool ?? false
        let duration = (state["durationMicros"] as? Double ?? 0) / micros
        var position = (state["elapsedTimeMicros"] as? Double ?? 0) / micros
        if playing, let stamp = state["timestampEpochMicros"] as? Double {
            let rate = state["playbackRate"] as? Double ?? 1
            position += max(0, Date().timeIntervalSince1970 - stamp / micros) * max(rate, 0)
        }

        let parent = state["parentApplicationBundleIdentifier"] as? String
        let appBundle = parent ?? bundleID

        let info = NowPlaying(
            title: title,
            artist: state["artist"] as? String ?? "",
            album: state["album"] as? String ?? "",
            isPlaying: playing,
            duration: duration,
            position: min(position, duration > 0 ? duration : position),
            fetchedAt: Date(),
            bundleID: appBundle,
            appName: Self.appName(for: appBundle),
            viaSystem: true,
            artworkURL: nil
        )
        setTrack(info)

        if let base64 = state["artworkData"] as? String,
           let data = Data(base64Encoded: base64),
           let image = NSImage(data: data) {
            if artworkKey != info.key + "|art" {
                artworkKey = info.key + "|art"
                setArtwork(image)
            }
        } else if artworkKey != info.key && !artworkKey.hasPrefix(info.key) {
            artworkKey = info.key
            setArtwork(nil)
        }
    }

    private func sendToAdapter(_ arguments: [String]) {
        guard let script = scriptURL, let framework = frameworkURL else { return }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        process.arguments = [script.path, framework.path] + arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try? process.run()
    }

    /// IDs dos comandos que o player atual aceita (vem junto com o "Tocando agora").
    private var supportedCommands: Set<Int> {
        guard let list = state["supportedCommands"] as? [[String: Any]] else { return [] }
        var result = Set<Int>()
        for item in list {
            guard let id = (item["id"] as? NSNumber)?.intValue else { continue }
            if (item["enabled"] as? Bool) ?? true { result.insert(id) }
        }
        return result
    }

    /// Manda o primeiro comando da lista que o player aceita; se ele não informar nada, força o primeiro.
    private func sendSystemCommand(preferring ids: [Int]) {
        let supported = supportedCommands
        if let id = ids.first(where: { supported.contains($0) }) {
            sendToAdapter(["send", String(id)])
        } else if let first = ids.first {
            sendToAdapter(["send", String(first), "--force"])
        }
    }

    // MARK: - Controles
    // IDs do MediaRemote: 0 tocar, 1 pausar, 2 alternar, 4 próxima, 5 anterior.

    func playPause() {
        guard var current = track else { return }
        if current.viaSystem {
            sendSystemCommand(preferring: current.isPlaying ? [1, 2] : [0, 2])
        } else {
            appleScript("playpause")
        }
        // Resposta imediata na tela; o estado real chega logo em seguida.
        current.isPlaying.toggle()
        current.position = currentPosition(of: current)
        current.fetchedAt = Date()
        track = current
    }

    func next() {
        if track?.viaSystem == true { sendSystemCommand(preferring: [4]) } else { appleScript("next track") }
    }

    func previous() {
        if track?.viaSystem == true { sendSystemCommand(preferring: [5]) } else { appleScript("previous track") }
    }

    func seek(to seconds: Double) {
        guard var current = track else { return }
        if current.viaSystem {
            sendToAdapter(["seek", String(Int(max(0, seconds) * 1_000_000))])
        } else {
            appleScript("set player position to \(String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), seconds))")
        }
        current.position = seconds
        current.fetchedAt = Date()
        track = current
    }

    private func currentPosition(of info: NowPlaying) -> Double {
        guard info.isPlaying else { return info.position }
        let elapsed = Date().timeIntervalSince(info.fetchedAt)
        return info.duration > 0 ? min(info.duration, info.position + elapsed) : info.position + elapsed
    }

    /// Abre o app (ou a aba) que está tocando.
    func openCurrentPlayer() {
        guard let bundleID = track?.bundleID,
              let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }

    func openYouTubeMusic() {
        if let url = URL(string: "https://music.youtube.com") { NSWorkspace.shared.open(url) }
    }

    func openSpotify() {
        if let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: MusicSource.spotify.bundleID) {
            NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
        } else if let url = URL(string: "https://open.spotify.com") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - Fallback: AppleScript (Spotify / Música)

    private func refreshFallback() {
        guard !adapterAlive else { return }
        guard Prefs.bool(Prefs.musicEnabled) else { setTrack(nil); return }

        let running = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        var candidates: [NowPlaying] = []
        for source in MusicSource.allCases where running.contains(source.bundleID) {
            if let info = query(source) { candidates.append(info) }
        }
        let best = candidates.first(where: { $0.isPlaying }) ?? candidates.first
        setTrack(best)

        if let best, best.key != artworkKey {
            artworkKey = best.key
            loadScriptArtwork(for: best)
        }
    }

    private func appleScript(_ command: String) {
        guard let bundleID = track?.bundleID,
              let source = MusicSource.allCases.first(where: { $0.bundleID == bundleID }) else { return }
        _ = run("tell application \"\(source.scriptName)\" to \(command)")
        Task {
            try? await Task.sleep(nanoseconds: 250_000_000)
            self.refreshFallback()
        }
    }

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
            bundleID: source.bundleID,
            appName: Self.appName(for: source.bundleID),
            viaSystem: false,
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

    private func loadScriptArtwork(for info: NowPlaying) {
        if info.bundleID == MusicSource.spotify.bundleID {
            guard let string = info.artworkURL, let url = URL(string: string) else { setArtwork(nil); return }
            let key = info.key
            Task {
                let data = try? await URLSession.shared.data(from: url).0
                guard self.artworkKey == key else { return }
                self.setArtwork(data.flatMap { NSImage(data: $0) })
            }
        } else {
            let descriptor = run("tell application \"Music\" to get raw data of artwork 1 of current track")
                ?? run("tell application \"Music\" to get data of artwork 1 of current track")
            setArtwork(descriptor.flatMap { NSImage(data: $0.data) })
        }
    }

    // MARK: - Helpers

    private func setTrack(_ value: NowPlaying?) {
        if value == nil && track != nil {
            artworkKey = ""
            setArtwork(nil)
        }
        track = value
    }

    private func setArtwork(_ image: NSImage?) {
        artwork = image
        accent = image.map(Self.averageColor) ?? .white
    }

    static func appName(for bundleID: String) -> String {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        }
        return bundleID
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
