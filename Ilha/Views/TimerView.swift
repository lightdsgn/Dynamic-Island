import SwiftUI
import AppKit

/// Timer com mostrador giratório: arraste o botão de vidro em volta do anel para escolher os minutos.
struct TimerView: View {
    @EnvironmentObject private var timer: FocusTimerService
    @AppStorage(Prefs.focusMinutes) private var focusMinutes = 25
    @AppStorage(Prefs.breakMinutes) private var breakMinutes = 5
    @State private var minutes = 25
    @State private var phase: FocusTimerService.Phase = .focus

    var body: some View {
        HStack(spacing: 26) {
            TimerDial(minutes: $minutes, onDial: { phase = .custom })
                .frame(width: 156, height: 156)

            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    SectionLabel(text: "Atalhos")
                    HStack(spacing: 6) {
                        preset("Foco", minutes: focusMinutes, phase: .focus, icon: "brain.head.profile")
                        preset("Pausa", minutes: breakMinutes, phase: .rest, icon: "cup.and.saucer.fill")
                        preset("Longo", minutes: 50, phase: .focus, icon: "flame.fill")
                    }
                }

                controls

                Text(timer.completedToday == 1 ? "1 foco concluído hoje" : "\(timer.completedToday) focos concluídos hoje")
                    .font(Theme.Typo.caption)
                    .foregroundStyle(Theme.tertiary)
            }
            Spacer(minLength: 0)
        }
        .frame(maxHeight: .infinity)
        .onAppear { if !timer.isActive { minutes = focusMinutes } }
    }

    private func preset(_ title: String, minutes value: Int, phase newPhase: FocusTimerService.Phase, icon: String) -> some View {
        GlassPill(title: "\(title) \(value)", icon: icon,
                  tint: minutes == value && phase == newPhase && !timer.isActive ? Color.white.opacity(0.25) : nil) {
            if timer.isActive { timer.reset() }
            withAnimation(Theme.openSpring) {
                minutes = value
                phase = newPhase
            }
        }
    }

    /// Botões de vidro: o "Recomeçar" brota do botão principal quando há algo para zerar.
    private var controls: some View {
        HStack(spacing: 10) {
            CircleButton(systemName: timer.isRunning ? "pause.fill" : "play.fill",
                         diameter: 46, prominent: true, tint: tintColor,
                         help: timer.isRunning ? "Pausar" : (timer.isPaused ? "Continuar" : "Começar")) {
                if timer.isRunning {
                    timer.pause()
                } else if timer.isPaused {
                    timer.resume()
                } else {
                    timer.start(minutes: minutes, phase: phase)
                }
            }

            if timer.isActive {
                CircleButton(systemName: "arrow.counterclockwise", diameter: 46, help: "Recomeçar") {
                    timer.reset()
                }
                .transition(.scale(scale: 0.3, anchor: .leading).combined(with: .opacity))
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(statusTitle)
                    .font(Theme.Typo.headline)
                Text(statusSubtitle)
                    .font(Theme.Typo.caption)
                    .foregroundStyle(Theme.tertiary)
            }
            .padding(.leading, 4)
        }
        .animation(Theme.openSpring, value: timer.isActive)
    }

    private var tintColor: Color {
        switch timer.isActive ? timer.phase : phase {
        case .focus: return Color(red: 1, green: 0.58, blue: 0.22)
        case .rest: return Color(red: 0.25, green: 0.84, blue: 0.62)
        case .custom: return Color(red: 0.36, green: 0.78, blue: 1)
        }
    }

    private var statusTitle: String {
        if timer.isRunning { return timer.phase.label }
        if timer.isPaused { return "Pausado" }
        return "\(minutes) min"
    }

    private var statusSubtitle: String {
        if timer.isActive {
            let end = Date().addingTimeInterval(timer.remaining)
            return "Termina às \(end.formatted(.dateTime.hour().minute().locale(ptBR)))"
        }
        return "Arraste o anel para ajustar"
    }
}

// MARK: - Mostrador

struct TimerDial: View {
    @Binding var minutes: Int
    var onDial: () -> Void = {}

    @EnvironmentObject private var timer: FocusTimerService
    @State private var lastTurn: Double?
    @State private var dialing = false

    private let maxMinutes = 60
    private let lineWidth: CGFloat = 13
    private let warningSeconds: Double = 60
    private let sage = Color(red: 0, green: 0.77, blue: 0.65)

    var body: some View {
        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !timer.isRunning && !recentlyFinished)) { context in
                dial(side: side, now: context.date)
            }
            .frame(width: side, height: side)
            .contentShape(Circle())
            .gesture(dragGesture(side: side))
        }
    }

    // MARK: Estado

    private var recentlyFinished: Bool {
        guard let done = timer.lastFinishedAt else { return false }
        return Date().timeIntervalSince(done) < 3
    }

    private var seconds: Double {
        timer.isActive ? timer.remaining : Double(minutes * 60)
    }

    private var fraction: Double {
        if recentlyFinished && !timer.isActive { return 1 }
        return max(0, min(1, seconds / Double(maxMinutes * 60)))
    }

    private var inWarning: Bool { timer.isRunning && timer.remaining <= warningSeconds }

    private var ringColor: Color {
        if recentlyFinished && !timer.isActive { return sage }
        switch timer.isActive ? timer.phase : .custom {
        case .focus: return Color(red: 1, green: 0.58, blue: 0.22)
        case .rest: return Color(red: 0.25, green: 0.84, blue: 0.62)
        case .custom: return Color(red: 0.36, green: 0.78, blue: 1)
        }
    }

    private var caption: String {
        if recentlyFinished && !timer.isActive { return "Concluído" }
        if timer.isRunning { return "Restante" }
        if timer.isPaused { return "Pausado" }
        return "Pronto"
    }

    // MARK: Desenho

    private func dial(side: CGFloat, now: Date) -> some View {
        let radius = side / 2 - lineWidth / 2
        let angle = Angle.degrees(fraction * 360)
        let beat: CGFloat = inWarning ? 1 + 0.012 * CGFloat(max(0, sin(now.timeIntervalSinceReferenceDate * .pi * 2))) : 1
        let litTicks = Int((fraction * 60).rounded(.down))

        return ZStack {
            // Trilho
            Circle()
                .stroke(Color.white.opacity(0.09), lineWidth: lineWidth)

            // Marcas
            ForEach(0..<60, id: \.self) { index in
                let major = index % 5 == 0
                Capsule()
                    .fill(Color.white.opacity(index < litTicks ? 0.75 : 0.22))
                    .frame(width: major ? 2 : 1, height: major ? 7 : 4)
                    .offset(y: -(radius - lineWidth / 2 - (major ? 9 : 7.5)))
                    .rotationEffect(.degrees(Double(index) * 6))
            }

            // Anel
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(ringColor, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: ringColor.opacity(0.45), radius: 8)

            if inWarning {
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(Color(red: 1, green: 0.27, blue: 0.23), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .transition(.opacity)
            }

            // Números
            VStack(spacing: 3) {
                clockText
                    .font(.system(size: side * 0.2, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(inWarning ? Color(red: 1, green: 0.35, blue: 0.3) : Theme.primary)
                    .contentTransition(.numericText(countsDown: timer.isRunning))
                    .animation(Theme.quick, value: minutes)
                Text(caption)
                    .font(.system(size: 9, weight: .semibold))
                    .textCase(.uppercase)
                    .tracking(1)
                    .foregroundStyle(Theme.tertiary)
            }

            // Botão de vidro na ponta do anel
            Circle()
                .fill(Color.white.opacity(0.06))
                .islandGlass(in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.35), lineWidth: 0.6))
                .frame(width: knobSize, height: knobSize)
                .shadow(color: .black.opacity(dialing ? 0.5 : 0.3), radius: dialing ? 8 : 4, y: dialing ? 4 : 2)
                .scaleEffect(dialing ? 1.12 : 1)
                .offset(x: CGFloat(sin(angle.radians)) * radius, y: -CGFloat(cos(angle.radians)) * radius)
                .opacity(fraction > 0.001 ? 1 : 0.6)
                .animation(.spring(response: 0.25, dampingFraction: 0.65), value: dialing)
        }
        .scaleEffect(beat)
        .animation(timer.isRunning ? nil : .spring(response: 0.3, dampingFraction: 0.75), value: minutes)
    }

    private var knobSize: CGFloat { timer.isRunning ? lineWidth * 1.35 : lineWidth * 1.75 }

    /// "4:59" — com o "0:" apagado quando falta menos de um minuto.
    private var clockText: Text {
        let total = max(0, Int(seconds.rounded(.up)))
        let m = total / 60
        let s = total % 60
        if m == 0 {
            return Text("0:").foregroundColor(Theme.tertiary) + Text(String(format: "%02d", s))
        }
        return Text("\(m):" + String(format: "%02d", s))
    }

    // MARK: Gesto

    private func dragGesture(side: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard !timer.isRunning else { return }
                if !dialing { dialing = true }
                if timer.isPaused { timer.reset() }

                let dx = value.location.x - side / 2
                let dy = value.location.y - side / 2
                var turn = atan2(Double(dx), Double(-dy)) / (2 * .pi)
                if turn < 0 { turn += 1 }

                // Não deixa "pular" de 60 para 0 (ou o contrário) ao passar pelo topo.
                if let last = lastTurn {
                    if last > 0.75 && turn < 0.25 { turn = 1 }
                    else if last < 0.25 && turn > 0.75 { turn = 0 }
                }
                lastTurn = turn

                let newValue = max(1, min(maxMinutes, Int((turn * Double(maxMinutes)).rounded())))
                if newValue != minutes {
                    minutes = newValue
                    onDial()
                    NSHapticFeedbackManager.defaultPerformer.perform(newValue % 5 == 0 ? .levelChange : .alignment,
                                                                     performanceTime: .now)
                }
            }
            .onEnded { _ in
                lastTurn = nil
                dialing = false
            }
    }
}
