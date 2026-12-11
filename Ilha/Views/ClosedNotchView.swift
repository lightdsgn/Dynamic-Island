import SwiftUI

/// Notch fechado: "asas" mostram capa da música, timer ou o mascote.
struct ClosedNotchView: View {
    @EnvironmentObject private var vm: NotchViewModel
    @EnvironmentObject private var music: MusicService
    @EnvironmentObject private var timer: FocusTimerService
    @AppStorage(Prefs.showMascot) private var showMascot = true
    @AppStorage(Prefs.mascotInClosed) private var mascotInClosed = true

    private var playing: Bool { music.track?.isPlaying == true }
    private var timerActive: Bool { timer.isRunning || timer.isPaused }

    var body: some View {
        if vm.liveActivity {
            HStack(spacing: 0) {
                leftWing
                    .frame(width: NotchViewModel.liveWing, height: vm.notchSize.height)
                Color.clear
                    .frame(width: vm.notchSize.width)
                rightWing
                    .frame(width: NotchViewModel.liveWing, height: vm.notchSize.height)
            }
            .frame(height: vm.notchSize.height)
        } else {
            Color.clear
        }
    }

    @ViewBuilder
    private var leftWing: some View {
        if playing {
            Artwork(image: music.artwork, size: 22, radius: 6)
        } else if timerActive {
            ZStack {
                Circle().stroke(Color.white.opacity(0.15), lineWidth: 2.5)
                Circle()
                    .trim(from: 0, to: timer.progress)
                    .stroke(Color.orange, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: 16, height: 16)
        } else if showMascot && mascotInClosed {
            MascotView(size: 18)
        }
    }

    @ViewBuilder
    private var rightWing: some View {
        if timerActive {
            Text(formatClock(timer.remaining))
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(timer.isPaused ? Color.white.opacity(0.5) : Color.orange)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        } else if playing {
            AudioBars(color: music.accent, isPlaying: true)
        }
    }
}
