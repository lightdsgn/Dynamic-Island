import AppKit

/// Procura versões novas nas Releases do GitHub e se atualiza sozinho.
@MainActor
final class UpdateService: ObservableObject {
    static let repository = "lightdsgn/dynamic-island"

    struct Release: Equatable {
        let version: String
        let zipURL: URL
        let notes: String
    }

    enum UpdateError: Error { case badArchive }

    @Published private(set) var available: Release?
    @Published private(set) var isUpdating = false
    @Published private(set) var isChecking = false
    @Published private(set) var lastError: String?

    var onUpdateFound: ((Release) -> Void)?

    private var timer: Timer?
    private var announcedVersion = ""

    var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    func start() {
        Task {
            try? await Task.sleep(nanoseconds: 6_000_000_000)
            await self.check()
        }
        timer = Timer.scheduledTimer(withTimeInterval: 2 * 3600, repeats: true) { _ in
            Task { @MainActor in await self.check() }
        }
    }

    func check() async {
        guard !isChecking, let url = URL(string: "https://api.github.com/repos/\(Self.repository)/releases/latest") else { return }
        isChecking = true
        defer { isChecking = false }

        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.cachePolicy = .reloadIgnoringLocalCacheData

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return }
            let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
            let version = release.tag_name.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))

            guard Self.isNewer(version, than: currentVersion),
                  let asset = release.assets.first(where: { $0.name.hasSuffix(".zip") }),
                  let zipURL = URL(string: asset.browser_download_url) else {
                available = nil
                return
            }

            let found = Release(version: version, zipURL: zipURL, notes: release.body ?? "")
            available = found
            if announcedVersion != version {
                announcedVersion = version
                onUpdateFound?(found)
            }
        } catch {
            // Sem internet ou GitHub fora: tenta de novo mais tarde.
        }
    }

    nonisolated static func isNewer(_ a: String, than b: String) -> Bool {
        let pa = a.split(separator: ".").map { Int($0) ?? 0 }
        let pb = b.split(separator: ".").map { Int($0) ?? 0 }
        for i in 0..<max(pa.count, pb.count) {
            let x = i < pa.count ? pa[i] : 0
            let y = i < pb.count ? pb[i] : 0
            if x != y { return x > y }
        }
        return false
    }

    /// Baixa a versão nova, troca o app e reabre.
    func install() {
        guard let release = available, !isUpdating else { return }
        isUpdating = true
        lastError = nil

        Task {
            do {
                let fm = FileManager.default
                let (downloaded, _) = try await URLSession.shared.download(from: release.zipURL)
                let work = fm.temporaryDirectory.appendingPathComponent("IlhaUpdate-\(UUID().uuidString)", isDirectory: true)
                try fm.createDirectory(at: work, withIntermediateDirectories: true)
                let zip = work.appendingPathComponent("Ilha.zip")
                try fm.moveItem(at: downloaded, to: zip)

                try Self.run("/usr/bin/ditto", ["-x", "-k", zip.path, work.path])
                let newApp = work.appendingPathComponent("Ilha.app")
                guard fm.fileExists(atPath: newApp.path) else { throw UpdateError.badArchive }
                _ = try? Self.run("/usr/bin/xattr", ["-dr", "com.apple.quarantine", newApp.path])

                let target = Bundle.main.bundlePath
                let pid = ProcessInfo.processInfo.processIdentifier
                let script = """
                while kill -0 \(pid) 2>/dev/null; do sleep 0.2; done
                rm -rf "\(target)"
                /usr/bin/ditto "\(newApp.path)" "\(target)"
                open "\(target)"
                """
                let process = Process()
                process.executableURL = URL(fileURLWithPath: "/bin/sh")
                process.arguments = ["-c", script]
                try process.run()

                NSApp.terminate(nil)
            } catch {
                self.isUpdating = false
                self.lastError = "Não consegui atualizar. Tente de novo mais tarde."
            }
        }
    }

    @discardableResult
    private static func run(_ path: String, _ arguments: [String]) throws -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        try process.run()
        process.waitUntilExit()
        if process.terminationStatus != 0 { throw UpdateError.badArchive }
        return process.terminationStatus
    }
}

private struct GitHubRelease: Decodable {
    struct Asset: Decodable {
        let name: String
        let browser_download_url: String
    }

    let tag_name: String
    let body: String?
    let assets: [Asset]
}
