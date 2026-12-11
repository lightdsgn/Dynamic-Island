import SwiftUI

enum NotchState: Equatable {
    case closed
    case open
}

enum NotchTab: String, CaseIterable, Identifiable {
    case home, shelf, clipboard, timer

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Início"
        case .shelf: return "Shelf"
        case .clipboard: return "Área de transferência"
        case .timer: return "Timer"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .shelf: return "tray.full.fill"
        case .clipboard: return "doc.on.clipboard.fill"
        case .timer: return "timer"
        }
    }
}

/// Eventos rápidos que aparecem nas "asas" do notch fechado.
enum HUDEvent: Equatable {
    case volume(level: Float, muted: Bool)
    case brightness(level: Float)
    case battery(level: Int, charging: Bool, low: Bool)
    case audioDevice(name: String, icon: String)
    case message(icon: String, text: String, tint: Color)
}

@MainActor
final class NotchViewModel: ObservableObject {
    @Published var state: NotchState = .closed
    @Published var tab: NotchTab = .home
    @Published var hud: HUDEvent?
    @Published var liveActivity = false
    @Published var isPinned = false
    @Published var isDropTargeted = false
    @Published var notchSize = CGSize(width: 190, height: 32)

    /// Aberto pelo menu: só fecha com clique fora.
    var holdOpen = false
    /// Tela onde esta ilha vive (cada monitor tem a sua).
    var screenFrame: CGRect = .zero
    /// false em monitores sem notch: a ilha vira uma pílula no topo.
    @Published var hasPhysicalNotch = true

    static let openSize = CGSize(width: 600, height: 224)
    static let liveWing: CGFloat = 48
    static let hudWing: CGFloat = 132
    static let closedEar: CGFloat = 6
    static let openEar: CGFloat = 14

    private var hudTask: Task<Void, Never>?

    var currentSize: CGSize {
        switch state {
        case .open:
            return Self.openSize
        case .closed:
            let baseWidth = notchSize.width + Self.closedEar * 2
            if hud != nil {
                return CGSize(width: baseWidth + Self.hudWing * 2, height: notchSize.height)
            }
            if liveActivity {
                return CGSize(width: baseWidth + Self.liveWing * 2, height: notchSize.height)
            }
            return CGSize(width: baseWidth, height: notchSize.height)
        }
    }

    func open(tab: NotchTab? = nil, hold: Bool = false) {
        if let tab { self.tab = tab }
        hudTask?.cancel()
        hud = nil
        holdOpen = hold
        state = .open
    }

    func close(force: Bool = false) {
        if isPinned && !force { return }
        if force { isPinned = false }
        holdOpen = false
        isDropTargeted = false
        state = .closed
    }

    func toggle() {
        state == .open ? close(force: true) : open()
    }

    func presentHUD(_ event: HUDEvent, duration: Double = 1.8) {
        guard state == .closed else { return }
        hud = event
        hudTask?.cancel()
        hudTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(duration * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.hud = nil
        }
    }
}
