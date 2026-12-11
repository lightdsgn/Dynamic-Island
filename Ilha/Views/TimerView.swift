import SwiftUI

struct TimerView: View {
    @EnvironmentObject private var timer: FocusTimerService
    @AppStorage(Prefs.focusMinutes) private var focusMinutes = 25
    @AppStorage(Prefs.breakMinutes) private var breakMinutes = 5
    @State private var customMinutes = 10

    private var ringColor: Color {
        switch timer.phase {
        case .focus: return .orange
        case .rest: return .green
        case .custom: return .cyan
        }
    }

    var body: some View {
        HStack(spacing: 26) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.1), lineWidth: 8)
                Circle()
                    .trim(from: 0, to: timer.isActive ? timer.progress : 0)
                    .stroke(ringColor, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.25), value: timer.progress)
                VStack(spacing: 2) {
                    Text(timer.isActive ? formatClock(timer.remaining) : "00:00")
                        .font(.system(size: 26, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Text(timer.isActive ? timer.phase.label : "Pronto")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
            .frame(width: 118, height: 118)

            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 8) {
                    PillButton(title: "Foco \(focusMinutes) min", icon: "brain.head.profile", prominent: true, tint: .orange) {
                        timer.start(minutes: focusMinutes, phase: .focus)
                    }
                    PillButton(title: "Pausa \(breakMinutes) min", icon: "cup.and.saucer.fill", prominent: true, tint: .green) {
                        timer.start(minutes: breakMinutes, phase: .rest)
                    }
                }

                HStack(spacing: 8) {
                    IconButton(systemName: "minus", size: 10, help: "Menos 5 min") {
                        customMinutes = max(1, customMinutes - 5)
                    }
                    Text("\(customMinutes) min")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .frame(width: 56)
                    IconButton(systemName: "plus", size: 10, help: "Mais 5 min") {
                        customMinutes = min(180, customMinutes + 5)
                    }
                    PillButton(title: "Iniciar", icon: "play.fill", prominent: true, tint: .cyan) {
                        timer.start(minutes: customMinutes, phase: .custom)
                    }
                }

                if timer.isActive {
                    HStack(spacing: 8) {
                        PillButton(title: timer.isPaused ? "Continuar" : "Pausar",
                                   icon: timer.isPaused ? "play.fill" : "pause.fill") {
                            timer.isPaused ? timer.resume() : timer.pause()
                        }
                        PillButton(title: "Cancelar", icon: "xmark") {
                            timer.reset()
                        }
                    }
                }

                Text("🍅 \(timer.completedToday) foco(s) concluído(s) hoje")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.55))
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 12)
        .frame(maxHeight: .infinity)
    }
}
