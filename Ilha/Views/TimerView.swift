import SwiftUI

struct TimerView: View {
    @EnvironmentObject private var timer: FocusTimerService
    @AppStorage(Prefs.focusMinutes) private var focusMinutes = 25
    @AppStorage(Prefs.breakMinutes) private var breakMinutes = 5
    @State private var customMinutes = 10

    private var tint: Color {
        switch timer.phase {
        case .focus: return Color(red: 1, green: 0.6, blue: 0.2)
        case .rest: return Color(red: 0.3, green: 0.85, blue: 0.5)
        case .custom: return Color(red: 0.35, green: 0.8, blue: 1)
        }
    }

    var body: some View {
        HStack(spacing: 26) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.1), lineWidth: 6)
                Circle()
                    .trim(from: 0, to: timer.isActive ? timer.progress : 0)
                    .stroke(tint, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .shadow(color: tint.opacity(0.5), radius: 6)
                    .animation(.linear(duration: 0.25), value: timer.progress)
                VStack(spacing: 2) {
                    Text(timer.isActive ? formatClock(timer.remaining) : "0:00")
                        .font(.system(size: 26, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                    Text(timer.isActive ? timer.phase.label : "Pronto")
                        .font(Theme.Typo.caption)
                        .foregroundStyle(timer.isActive ? tint : Theme.tertiary)
                }
            }
            .frame(width: 120, height: 120)

            VStack(alignment: .leading, spacing: 14) {
                if timer.isActive {
                    HStack(spacing: 12) {
                        CircleButton(systemName: timer.isPaused ? "play.fill" : "pause.fill",
                                     diameter: 44, prominent: true, tint: tint,
                                     help: timer.isPaused ? "Continuar" : "Pausar") {
                            timer.isPaused ? timer.resume() : timer.pause()
                        }
                        CircleButton(systemName: "xmark", diameter: 44, help: "Cancelar") {
                            timer.reset()
                        }
                    }
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionLabel(text: "Começar")
                        HStack(spacing: 8) {
                            GlassPill(title: "Foco \(focusMinutes) min", icon: "brain.head.profile",
                                      tint: Color.orange.opacity(0.45)) {
                                timer.start(minutes: focusMinutes, phase: .focus)
                            }
                            GlassPill(title: "Pausa \(breakMinutes) min", icon: "cup.and.saucer.fill",
                                      tint: Color.green.opacity(0.4)) {
                                timer.start(minutes: breakMinutes, phase: .rest)
                            }
                        }
                    }
                }

                HStack(spacing: 10) {
                    CircleButton(systemName: "minus", diameter: 26, help: "Menos 5 min") {
                        customMinutes = max(1, customMinutes - 5)
                    }
                    Text("\(customMinutes) min")
                        .font(Theme.Typo.headline)
                        .monospacedDigit()
                        .frame(width: 52)
                        .contentTransition(.numericText())
                        .animation(Theme.quick, value: customMinutes)
                    CircleButton(systemName: "plus", diameter: 26, help: "Mais 5 min") {
                        customMinutes = min(180, customMinutes + 5)
                    }
                    GlassPill(title: "Iniciar", icon: "play.fill") {
                        timer.start(minutes: customMinutes, phase: .custom)
                    }
                }

                Text(timer.completedToday == 1 ? "1 foco concluído hoje" : "\(timer.completedToday) focos concluídos hoje")
                    .font(Theme.Typo.caption)
                    .foregroundStyle(Theme.tertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 6)
        .frame(maxHeight: .infinity)
        .animation(Theme.quick, value: timer.isActive)
    }
}
