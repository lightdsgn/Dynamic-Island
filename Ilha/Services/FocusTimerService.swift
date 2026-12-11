import AppKit

/// Timer / pomodoro com contagem visível no notch fechado.
@MainActor
final class FocusTimerService: ObservableObject {
    enum Phase: String {
        case focus, rest, custom

        var label: String {
            switch self {
            case .focus: return "Foco"
            case .rest: return "Pausa"
            case .custom: return "Timer"
            }
        }
    }

    @Published private(set) var remaining: TimeInterval = 0
    @Published private(set) var total: TimeInterval = 0
    @Published private(set) var isRunning = false
    @Published private(set) var isPaused = false
    @Published private(set) var phase: Phase = .focus
    @Published private(set) var completedToday = 0
    /// Quando o último timer terminou (para a animação de "concluído").
    @Published private(set) var lastFinishedAt: Date?

    var onFinish: ((Phase) -> Void)?

    private var endDate: Date?
    private var ticker: Timer?

    var isActive: Bool { isRunning || isPaused }
    var progress: Double { total > 0 ? max(0, min(1, 1 - remaining / total)) : 0 }

    init() {
        loadCount()
    }

    func start(minutes: Int, phase: Phase) {
        lastFinishedAt = nil
        self.phase = phase
        total = Double(max(1, minutes) * 60)
        remaining = total
        endDate = Date().addingTimeInterval(total)
        isPaused = false
        isRunning = true
        startTicker()
    }

    func pause() {
        guard isRunning else { return }
        remaining = max(0, endDate?.timeIntervalSinceNow ?? 0)
        ticker?.invalidate()
        isRunning = false
        isPaused = true
    }

    func resume() {
        guard isPaused else { return }
        endDate = Date().addingTimeInterval(remaining)
        isPaused = false
        isRunning = true
        startTicker()
    }

    func reset() {
        ticker?.invalidate()
        ticker = nil
        endDate = nil
        isRunning = false
        isPaused = false
        remaining = 0
        total = 0
    }

    private func startTicker() {
        ticker?.invalidate()
        let timer = Timer(timeInterval: 0.25, repeats: true) { _ in
            Task { @MainActor in self.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
    }

    private func tick() {
        guard isRunning, let endDate else { return }
        remaining = max(0, endDate.timeIntervalSinceNow)
        if remaining <= 0 { finish() }
    }

    private func finish() {
        let finished = phase
        reset()
        lastFinishedAt = Date()
        if finished == .focus {
            loadCount()
            completedToday += 1
            saveCount()
        }
        NSSound(named: NSSound.Name("Glass"))?.play()
        onFinish?(finished)
    }

    // MARK: - Contador diário

    private var todayKey: String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: Date())
    }

    private func loadCount() {
        let defaults = UserDefaults.standard
        if defaults.string(forKey: Prefs.timerCountDate) == todayKey {
            completedToday = defaults.integer(forKey: Prefs.timerCount)
        } else {
            completedToday = 0
        }
    }

    private func saveCount() {
        UserDefaults.standard.set(todayKey, forKey: Prefs.timerCountDate)
        UserDefaults.standard.set(completedToday, forKey: Prefs.timerCount)
    }
}
