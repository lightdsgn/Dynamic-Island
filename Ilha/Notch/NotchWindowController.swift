import AppKit
import SwiftUI
import Combine

/// Posiciona a janela no notch e decide quando abrir/fechar com base no mouse.
@MainActor
final class NotchWindowController {
    private let env: AppEnvironment
    private let vm: NotchViewModel
    private let screen: NSScreen
    private let panel: NotchPanel
    private var monitors: [Any] = []
    private var observers: [NSObjectProtocol] = []
    private var cancellables = Set<AnyCancellable>()

    private var openTask: Task<Void, Never>?
    private var closeTask: Task<Void, Never>?
    private var menuTracking = false
    private var dragChangeCount = 0
    private var notchRect: CGRect = .zero

    static let windowSize = CGSize(width: 800, height: 330)

    init(env: AppEnvironment, screen: NSScreen) {
        self.env = env
        self.screen = screen
        self.vm = env.makeNotch()
        panel = NotchPanel(contentRect: CGRect(origin: .zero, size: Self.windowSize))

        let hosting = FirstMouseHostingView(rootView: NotchRootView().injectEnvironment(env, notch: vm))
        hosting.sizingOptions = []
        hosting.frame = CGRect(origin: .zero, size: Self.windowSize)
        hosting.autoresizingMask = [.width, .height]
        panel.contentView = hosting
        panel.ignoresMouseEvents = true

        reposition()
        installMonitors()

        observers.append(NotificationCenter.default.addObserver(
            forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main
        ) { _ in
            Task { @MainActor in self.menuTracking = true }
        })
        observers.append(NotificationCenter.default.addObserver(
            forName: NSMenu.didEndTrackingNotification, object: nil, queue: .main
        ) { _ in
            Task { @MainActor in self.menuTracking = false }
        })

        // Quando o estado muda por código (menu, atalho), atualiza se a janela recebe cliques.
        vm.$state
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.updateMouseIgnoring()
            }
            .store(in: &cancellables)
    }

    func show() {
        panel.orderFrontRegardless()
    }

    /// Desmonta tudo (monitor desconectado ou telas reorganizadas).
    func destroy() {
        monitors.forEach { NSEvent.removeMonitor($0) }
        monitors.removeAll()
        observers.forEach { NotificationCenter.default.removeObserver($0) }
        observers.removeAll()
        cancellables.removeAll()
        cancelOpen()
        cancelClose()
        panel.orderOut(nil)
        panel.close()
        env.removeNotch(vm)
    }

    func reposition() {
        let notch = screen.notchRect
        notchRect = notch
        vm.notchSize = notch.size
        vm.screenFrame = screen.frame
        vm.hasPhysicalNotch = screen.hasNotch

        let size = Self.windowSize
        let origin = CGPoint(x: notch.midX - size.width / 2, y: screen.frame.maxY - size.height)
        panel.setFrame(CGRect(origin: origin, size: size), display: true)
    }

    // MARK: - Geometria

    /// Retângulo atual do formato preto, em coordenadas de tela.
    private func shapeRect() -> CGRect {
        let s = vm.currentSize
        return CGRect(x: notchRect.midX - s.width / 2,
                      y: notchRect.maxY - s.height,
                      width: s.width,
                      height: s.height)
    }

    private func interactiveRect() -> CGRect {
        let margin: CGFloat = vm.state == .open ? 10 : 6
        return shapeRect().insetBy(dx: -margin, dy: -margin)
    }

    private func updateMouseIgnoring() {
        let inside = interactiveRect().contains(NSEvent.mouseLocation)
        panel.ignoresMouseEvents = !inside
    }

    // MARK: - Mouse

    private func installMonitors() {
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .leftMouseDown, .leftMouseUp]

        // O controlador vive o app inteiro, então capturar self de forma forte é seguro.
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { event in
            let type = event.type
            Task { @MainActor in self.handle(type, global: true) }
        }) {
            monitors.append(global)
        }

        if let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { event in
            let type = event.type
            Task { @MainActor in self.handle(type, global: false) }
            return event
        }) {
            monitors.append(local)
        }
    }

    private func handle(_ type: NSEvent.EventType, global: Bool) {
        let p = NSEvent.mouseLocation
        let inside = interactiveRect().contains(p)

        // Os olhinhos seguem o mouse a partir da ilha do monitor em que ele está.
        if screen.frame.contains(p) {
            env.mascot.follow(p, from: CGPoint(x: notchRect.midX, y: notchRect.minY))
        }

        switch type {
        case .leftMouseDown:
            dragChangeCount = NSPasteboard(name: .drag).changeCount
            if vm.state == .open && !inside && !menuTracking {
                cancelOpen()
                vm.close()
            }

        case .leftMouseDragged:
            // Arrastando arquivos de outro app até o notch: abre a shelf.
            if global,
               NSPasteboard(name: .drag).changeCount != dragChangeCount,
               dragCarriesDroppable(),
               shapeRect().insetBy(dx: -40, dy: -40).contains(p) {
                cancelClose()
                if vm.state == .closed || vm.tab != .shelf {
                    vm.open(tab: .shelf)
                }
                panel.ignoresMouseEvents = false
                return
            }

        case .leftMouseUp:
            break

        default:
            if menuTracking { return }
            if vm.state == .closed {
                if inside && Prefs.bool(Prefs.openOnHover) {
                    scheduleOpen()
                } else if !inside {
                    cancelOpen()
                }
            } else {
                if inside || vm.isPinned || vm.holdOpen || vm.isDropTargeted {
                    cancelClose()
                } else {
                    scheduleClose()
                }
            }
        }

        panel.ignoresMouseEvents = !(interactiveRect().contains(p))
    }

    private func dragCarriesDroppable() -> Bool {
        let types = NSPasteboard(name: .drag).types ?? []
        return types.contains(.fileURL) || types.contains(.png) || types.contains(.tiff)
            || types.contains(NSPasteboard.PasteboardType("public.image"))
            || types.contains(NSPasteboard.PasteboardType("public.jpeg"))
            || types.contains(NSPasteboard.PasteboardType("org.webmproject.webp"))
    }

    private func scheduleOpen() {
        guard openTask == nil else { return }
        openTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 140_000_000)
            guard let self, !Task.isCancelled else { return }
            self.openTask = nil
            if self.vm.state == .closed,
               self.interactiveRect().contains(NSEvent.mouseLocation) {
                self.vm.open()
                self.panel.ignoresMouseEvents = false
            }
        }
    }

    private func cancelOpen() {
        openTask?.cancel()
        openTask = nil
    }

    private func scheduleClose() {
        guard closeTask == nil else { return }
        closeTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 280_000_000)
            guard let self, !Task.isCancelled else { return }
            self.closeTask = nil
            let vm = self.vm
            if vm.state == .open,
               !self.interactiveRect().contains(NSEvent.mouseLocation),
               !vm.isPinned, !vm.holdOpen, !vm.isDropTargeted, !self.menuTracking {
                vm.close()
                self.updateMouseIgnoring()
            }
        }
    }

    private func cancelClose() {
        closeTask?.cancel()
        closeTask = nil
    }
}
