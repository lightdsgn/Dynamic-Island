import AppKit
import SwiftUI
import Combine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let env = AppEnvironment()
    private var notchControllers: [NotchWindowController] = []
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private var updateItem: NSMenuItem?
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        env.openSettings = { [weak self] in self?.showSettings() }
        env.start()

        rebuildNotches()

        setupStatusItem()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensChanged),
            name: Prefs.rebuildNotification,
            object: nil
        )
    }

    @objc private func screensChanged() {
        // Monitor conectado/desconectado ou resolução alterada: refaz uma ilha por tela.
        rebuildNotches()
    }

    private func rebuildNotches() {
        notchControllers.forEach { $0.destroy() }
        let screens = Prefs.bool(Prefs.allScreens)
            ? NSScreen.screens
            : [NSScreen.notchScreen].compactMap { $0 }
        notchControllers = screens.map { screen in
            let controller = NotchWindowController(env: env, screen: screen)
            controller.show()
            return controller
        }
    }

    // MARK: - Menu bar

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "sparkles", accessibilityDescription: "Ilha")

        let menu = NSMenu()

        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let versionItem = NSMenuItem(title: "Ilha — versão \(version)", action: nil, keyEquivalent: "")
        versionItem.isEnabled = false
        menu.addItem(versionItem)

        let update = NSMenuItem(title: "Atualizar", action: #selector(installUpdate), keyEquivalent: "")
        update.target = self
        update.isHidden = true
        menu.addItem(update)
        updateItem = update

        let check = NSMenuItem(title: "Procurar atualizações", action: #selector(checkUpdates), keyEquivalent: "")
        check.target = self
        menu.addItem(check)
        menu.addItem(.separator())

        env.updater.$available
            .combineLatest(env.updater.$isUpdating)
            .receive(on: RunLoop.main)
            .sink { [weak self] release, updating in
                guard let item = self?.updateItem else { return }
                if let release {
                    item.isHidden = false
                    item.isEnabled = !updating
                    item.title = updating ? "Atualizando…" : "⬇︎ Atualizar para a versão \(release.version)"
                } else {
                    item.isHidden = true
                }
            }
            .store(in: &cancellables)

        let open = NSMenuItem(title: "Abrir a ilha", action: #selector(openIsland), keyEquivalent: "")
        open.target = self
        menu.addItem(open)

        let shelf = NSMenuItem(title: "Abrir a shelf", action: #selector(openShelf), keyEquivalent: "")
        shelf.target = self
        menu.addItem(shelf)

        menu.addItem(.separator())

        let settings = NSMenuItem(title: "Ajustes…", action: #selector(openSettingsAction), keyEquivalent: ",")
        settings.target = self
        menu.addItem(settings)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Sair da Ilha", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        item.menu = menu
        statusItem = item
    }

    @objc private func openIsland() {
        env.activeNotch?.open(tab: .home, hold: true)
    }

    @objc private func openShelf() {
        env.activeNotch?.open(tab: .shelf, hold: true)
    }

    @objc private func installUpdate() {
        env.updater.install()
    }

    @objc private func checkUpdates() {
        Task {
            await env.updater.check()
            if env.updater.available == nil {
                env.presentHUD(.message(icon: "checkmark.circle.fill", text: "Você já tem a mais nova", tint: .green), duration: 2.5)
            }
        }
    }

    @objc private func openSettingsAction() {
        showSettings()
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }

    // MARK: - Ajustes

    func showSettings() {
        env.closeAll()
        if settingsWindow == nil {
            let hosting = NSHostingController(rootView: SettingsView().injectEnvironment(env))
            let window = NSWindow(contentViewController: hosting)
            window.title = "Ajustes da Ilha"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }
}
