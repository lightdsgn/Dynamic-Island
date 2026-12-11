import SwiftUI

/// HUD de volume, brilho, bateria, fones e avisos, nas asas do notch.
struct HUDView: View {
    let event: HUDEvent
    @EnvironmentObject private var vm: NotchViewModel

    var body: some View {
        HStack(spacing: 0) {
            HStack {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(tint)
                    .symbolRenderingMode(.hierarchical)
                    .contentTransition(.symbolEffect(.replace))
                Spacer(minLength: 0)
            }
            .padding(.leading, 14)
            .frame(width: NotchViewModel.hudWing, height: vm.notchSize.height)

            Color.clear.frame(width: vm.notchSize.width)

            trailing
                .padding(.trailing, 14)
                .frame(width: NotchViewModel.hudWing, height: vm.notchSize.height, alignment: .trailing)
        }
        .frame(height: vm.notchSize.height)
    }

    private var icon: String {
        switch event {
        case .volume(let level, let muted):
            if muted || level <= 0.001 { return "speaker.slash.fill" }
            if level < 0.34 { return "speaker.wave.1.fill" }
            if level < 0.67 { return "speaker.wave.2.fill" }
            return "speaker.wave.3.fill"
        case .brightness(let level):
            return level < 0.5 ? "sun.min.fill" : "sun.max.fill"
        case .battery(let level, let charging, _):
            if charging { return "battery.100.bolt" }
            if level <= 10 { return "battery.0" }
            if level <= 30 { return "battery.25" }
            return "battery.50"
        case .audioDevice(_, let icon):
            return icon
        case .message(let icon, _, _):
            return icon
        }
    }

    private var tint: Color {
        switch event {
        case .battery(_, let charging, let low):
            if charging { return .green }
            return low ? .red : .white
        case .message(_, _, let tint):
            return tint
        case .audioDevice:
            return .white
        default:
            return .white
        }
    }

    @ViewBuilder
    private var trailing: some View {
        switch event {
        case .volume(let level, let muted):
            levelRow(muted ? 0 : Double(level))
        case .brightness(let level):
            levelRow(Double(level))
        case .battery(let level, let charging, _):
            HStack(spacing: 4) {
                if charging {
                    Text("Carregando")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.6))
                }
                Text("\(level)%")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(tint)
            }
        case .audioDevice(let name, _):
            Text(name)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .truncationMode(.tail)
        case .message(_, let text, _):
            Text(text)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
    }

    private func levelRow(_ value: Double) -> some View {
        HStack(spacing: 6) {
            ProgressBar(value: value, color: .white, height: 5)
                .animation(.easeOut(duration: 0.15), value: value)
            Text("\(Int((value * 100).rounded()))")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white.opacity(0.8))
                .frame(width: 24, alignment: .trailing)
        }
    }
}
