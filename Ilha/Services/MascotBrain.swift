import SwiftUI

enum MascotMood: String {
    case idle, happy, dancing, sleepy, focused, surprised, alert, celebrating

    var caption: String {
        switch self {
        case .idle: return "Pingo está de olho"
        case .happy: return "Oi! 👋"
        case .dancing: return "Curtindo o som"
        case .sleepy: return "Zzz…"
        case .focused: return "Modo foco"
        case .surprised: return "Opa, chegou coisa!"
        case .alert: return "Bateria baixa!"
        case .celebrating: return "Mandou bem!"
        }
    }
}

/// Decide o humor do mascote "Pingo" a partir do que está acontecendo no Mac.
@MainActor
final class MascotBrain: ObservableObject {
    @Published private(set) var mood: MascotMood = .idle
    /// Direção do olhar, de -1 a 1 em cada eixo.
    @Published private(set) var look: CGSize = .zero

    private var base: MascotMood = .idle
    private var flashTask: Task<Void, Never>?
    private var lastActivity = Date()
    private var ticker: Timer?

    private var playing = false
    private var focusing = false
    private var lowBattery = false

    func start() {
        ticker = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { _ in
            Task { @MainActor in self.recompute() }
        }
        recompute()
    }

    func update(playing: Bool, focusing: Bool, lowBattery: Bool) {
        self.playing = playing
        self.focusing = focusing
        self.lowBattery = lowBattery
        recompute()
    }

    func follow(_ point: CGPoint, from origin: CGPoint) {
        lastActivity = Date()
        let dx = max(-1, min(1, (point.x - origin.x) / 450))
        let dy = max(-1, min(1, (origin.y - point.y) / 350))
        let new = CGSize(width: dx, height: dy)
        if abs(new.width - look.width) > 0.05 || abs(new.height - look.height) > 0.05 {
            look = new
        }
        if base == .sleepy { recompute() }
    }

    /// Mostra uma emoção por alguns segundos e depois volta ao normal.
    func flash(_ newMood: MascotMood, seconds: Double = 2.5) {
        flashTask?.cancel()
        mood = newMood
        flashTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard let self, !Task.isCancelled else { return }
            self.flashTask = nil
            self.mood = self.base
        }
    }

    private func recompute() {
        let idleFor = Date().timeIntervalSince(lastActivity)
        let hour = Calendar.current.component(.hour, from: Date())
        let night = hour >= 23 || hour < 6

        if lowBattery {
            base = .alert
        } else if focusing {
            base = .focused
        } else if playing {
            base = .dancing
        } else if idleFor > 120 || (night && idleFor > 20) {
            base = .sleepy
        } else {
            base = .idle
        }

        if flashTask == nil && mood != base {
            mood = base
        }
    }
}
