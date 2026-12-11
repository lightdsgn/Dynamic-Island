import SwiftUI

/// Pingo, versão minimalista: só um par de olhos que brilham dentro do notch.
struct MascotView: View {
    /// Altura da área do rosto.
    var size: CGFloat
    @EnvironmentObject private var brain: MascotBrain

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
            EyesFigure(mood: brain.mood,
                       look: brain.look,
                       time: context.date.timeIntervalSinceReferenceDate,
                       size: size)
        }
        .frame(width: size * 1.7, height: size)
        .animation(.spring(response: 0.32, dampingFraction: 0.62), value: brain.mood)
        .animation(.spring(response: 0.25, dampingFraction: 0.8), value: brain.look)
    }
}

struct EyesFigure: View {
    let mood: MascotMood
    let look: CGSize
    let time: Double
    let size: CGFloat

    private var eyeWidth: CGFloat { size * 0.34 }
    private var eyeHeight: CGFloat { size * 0.56 }

    var body: some View {
        ZStack {
            HStack(spacing: size * 0.3) {
                eye(isLeft: true)
                eye(isLeft: false)
            }
            .offset(x: lookOffset.width + jitter, y: lookOffset.height + bounce)

            accessory
        }
        .frame(width: size * 1.7, height: size)
        .shadow(color: color.opacity(0.75), radius: size * 0.16)
        .shadow(color: color.opacity(0.35), radius: size * 0.4)
    }

    // MARK: Olhar e movimento

    /// Segue o mouse e, parado, dá umas olhadinhas sozinho.
    private var lookOffset: CGSize {
        let wanderX = sin(time * 0.45) * 0.25 + sin(time * 1.3) * 0.08
        let wanderY = sin(time * 0.6 + 1) * 0.12
        let lx = mood == .sleepy ? 0 : look.width * 0.85 + CGFloat(wanderX) * 0.4
        let ly = mood == .sleepy ? 0.15 : look.height * 0.7 + CGFloat(wanderY) * 0.4
        return CGSize(width: lx * size * 0.16, height: ly * size * 0.1)
    }

    private var bounce: CGFloat {
        switch mood {
        case .dancing: return CGFloat(-abs(sin(time * 6))) * size * 0.1
        case .celebrating: return CGFloat(-abs(sin(time * 8))) * size * 0.12
        case .surprised: return -size * 0.06
        case .sleepy: return CGFloat(sin(time * 1.2)) * size * 0.03
        default: return 0
        }
    }

    private var jitter: CGFloat {
        mood == .alert ? CGFloat(sin(time * 45)) * size * 0.03 : 0
    }

    private var blinkAmount: CGFloat {
        guard mood == .idle || mood == .focused || mood == .alert else { return 1 }
        let cycle = time.truncatingRemainder(dividingBy: 4.6)
        // Piscada dupla de vez em quando.
        if cycle < 0.11 || (Int(time / 4.6) % 3 == 0 && cycle > 0.24 && cycle < 0.33) { return 0.1 }
        return 1
    }

    private var color: Color {
        switch mood {
        case .alert: return Color(red: 1, green: 0.62, blue: 0.3)
        case .focused: return Color(red: 0.78, green: 0.68, blue: 1)
        case .sleepy: return Color(red: 0.55, green: 0.75, blue: 1).opacity(0.75)
        case .celebrating: return Color(red: 1, green: 0.78, blue: 0.4)
        default: return Color(red: 0.6, green: 0.95, blue: 1)
        }
    }

    // MARK: Olhos

    @ViewBuilder
    private func eye(isLeft: Bool) -> some View {
        let w = eyeWidth
        let h = eyeHeight
        let stroke = StrokeStyle(lineWidth: max(1.6, w * 0.3), lineCap: .round)

        switch mood {
        case .idle, .alert:
            RoundedRectangle(cornerRadius: w * 0.5, style: .continuous)
                .fill(color)
                .frame(width: w, height: max(w * 0.18, h * blinkAmount))

        case .focused:
            // Olhar "concentrado": metade de cima cortada, inclinado para dentro.
            RoundedRectangle(cornerRadius: w * 0.3, style: .continuous)
                .fill(color)
                .frame(width: w, height: max(w * 0.18, h * 0.5 * blinkAmount))
                .rotationEffect(.degrees(isLeft ? 8 : -8))
                .offset(y: h * 0.12)

        case .happy:
            HappyEye()
                .stroke(color, style: stroke)
                .frame(width: w * 1.05, height: w * 0.62)

        case .dancing:
            HappyEye()
                .stroke(color, style: stroke)
                .frame(width: w * 1.05, height: w * 0.62)
                .offset(y: CGFloat(sin(time * 7 + (isLeft ? 0 : .pi))) * size * 0.06)

        case .sleepy:
            Capsule()
                .fill(color)
                .frame(width: w * 1.05, height: max(1.6, w * 0.2))
                .offset(y: h * 0.18)

        case .surprised:
            Circle()
                .fill(color)
                .frame(width: w * 1.2, height: w * 1.2)

        case .celebrating:
            Image(systemName: "star.fill")
                .font(.system(size: w * 1.25, weight: .black))
                .foregroundStyle(color)
                .scaleEffect(1 + CGFloat(sin(time * 9 + (isLeft ? 0 : 1))) * 0.14)
                .rotationEffect(.degrees(sin(time * 3) * 12))
        }
    }

    // MARK: Detalhes

    @ViewBuilder
    private var accessory: some View {
        switch mood {
        case .sleepy:
            let rise = CGFloat((time * 0.5).truncatingRemainder(dividingBy: 1))
            Text("z")
                .font(.system(size: max(6, size * 0.32), weight: .heavy, design: .rounded))
                .foregroundStyle(color.opacity(Double(1 - rise)))
                .offset(x: size * 0.62 + rise * size * 0.12, y: -size * 0.1 - rise * size * 0.35)
        case .dancing:
            Image(systemName: "music.note")
                .font(.system(size: max(6, size * 0.3), weight: .bold))
                .foregroundStyle(color.opacity(0.9))
                .offset(x: size * 0.72, y: -size * 0.28 + CGFloat(sin(time * 4)) * size * 0.06)
        default:
            EmptyView()
        }
    }
}

struct HappyEye: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY),
                       control: CGPoint(x: rect.midX, y: rect.minY - rect.height * 0.7))
        return p
    }
}
