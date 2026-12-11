import SwiftUI
import Combine

/// Junta todos os serviços e liga uns aos outros.
@MainActor
final class AppEnvironment: ObservableObject {
    let notch: NotchViewModel
    let music: MusicService
    let hud: SystemHUDService
    let shelf: ShelfStore
    let calendar: CalendarService
    let timer: FocusTimerService
    let weather: WeatherService
    let clipboard: ClipboardService
    let mascot: MascotBrain
    let updater: UpdateService

    var openSettings: () -> Void = {}

    private var cancellables = Set<AnyCancellable>()
    private var lastPlaying = false
    private var lastTimerActive = false
    private var lastLowBattery = false

    init() {
        Prefs.registerDefaults()
        notch = NotchViewModel()
        music = MusicService()
        hud = SystemHUDService()
        shelf = ShelfStore()
        calendar = CalendarService()
        timer = FocusTimerService()
        weather = WeatherService()
        clipboard = ClipboardService()
        mascot = MascotBrain()
        updater = UpdateService()
    }

    func start() {
        hud.onEvent = { [weak self] event in
            self?.notch.presentHUD(event)
            if case .battery(_, _, let low) = event, low {
                self?.mascot.flash(.alert, seconds: 3)
            }
        }

        timer.onFinish = { [weak self] phase in
            guard let self else { return }
            let text = phase == .focus ? "Foco concluído!" : "Fim do timer"
            self.notch.presentHUD(.message(icon: "bell.fill", text: text, tint: .orange), duration: 3.5)
            self.mascot.flash(.celebrating, seconds: 4)
        }

        shelf.onEvent = { [weak self] event in
            guard let self else { return }
            switch event {
            case .added(let count):
                self.mascot.flash(.surprised, seconds: 1.6)
                self.notch.presentHUD(.message(icon: "tray.and.arrow.down.fill",
                                               text: count == 1 ? "1 arquivo" : "\(count) arquivos",
                                               tint: .teal))
            case .converted(let count, let failures):
                self.mascot.flash(failures == 0 ? .celebrating : .alert, seconds: 2.5)
                let text = failures == 0 ? "\(count) convertido(s)" : "\(failures) falhou"
                self.notch.presentHUD(.message(icon: failures == 0 ? "checkmark.circle.fill" : "exclamationmark.triangle.fill",
                                               text: text,
                                               tint: failures == 0 ? .green : .orange), duration: 2.4)
            }
        }

        Publishers.CombineLatest4(music.$track, timer.$isRunning, timer.$isPaused, hud.$lowBattery)
            .sink { [weak self] track, running, paused, low in
                self?.refreshLiveState(playing: track?.isPlaying == true,
                                       timerActive: running || paused,
                                       lowBattery: low)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                self.refreshLiveState(playing: self.lastPlaying,
                                      timerActive: self.lastTimerActive,
                                      lowBattery: self.lastLowBattery)
            }
            .store(in: &cancellables)

        notch.$state
            .removeDuplicates()
            .sink { [weak self] state in
                if state == .open { self?.mascot.flash(.happy, seconds: 1.2) }
            }
            .store(in: &cancellables)

        updater.onUpdateFound = { [weak self] release in
            self?.notch.presentHUD(.message(icon: "arrow.down.circle.fill",
                                            text: "Nova versão \(release.version)",
                                            tint: .blue), duration: 4)
        }

        music.start()
        hud.start()
        shelf.load()
        calendar.start()
        weather.start()
        clipboard.start()
        mascot.start()
        updater.start()
    }

    private func refreshLiveState(playing: Bool, timerActive: Bool, lowBattery: Bool) {
        lastPlaying = playing
        lastTimerActive = timerActive
        lastLowBattery = lowBattery

        let mascotClosed = Prefs.bool(Prefs.showMascot) && Prefs.bool(Prefs.mascotInClosed)
        let live = playing || timerActive || mascotClosed
        if notch.liveActivity != live { notch.liveActivity = live }

        mascot.update(playing: playing, focusing: timerActive, lowBattery: lowBattery)
    }
}

extension View {
    /// Injeta todos os serviços como EnvironmentObject.
    func injectEnvironment(_ env: AppEnvironment) -> some View {
        self
            .environmentObject(env)
            .environmentObject(env.notch)
            .environmentObject(env.music)
            .environmentObject(env.hud)
            .environmentObject(env.shelf)
            .environmentObject(env.calendar)
            .environmentObject(env.timer)
            .environmentObject(env.weather)
            .environmentObject(env.clipboard)
            .environmentObject(env.mascot)
            .environmentObject(env.updater)
    }
}
