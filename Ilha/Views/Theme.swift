import SwiftUI

/// Sistema visual da Ilha: cores, tipografia, espaçamentos e movimentos num só lugar.
enum Theme {
    // MARK: Cores (sempre sobre preto)
    static let primary = Color.white
    static let secondary = Color.white.opacity(0.6)
    static let tertiary = Color.white.opacity(0.36)
    static let fill = Color.white.opacity(0.08)
    static let fillStrong = Color.white.opacity(0.14)
    static let separator = Color.white.opacity(0.07)

    // MARK: Tipografia (SF Pro, hierarquia curta)
    enum Typo {
        static let title = Font.system(size: 15, weight: .semibold)
        static let headline = Font.system(size: 13, weight: .semibold)
        static let body = Font.system(size: 13, weight: .regular)
        static let caption = Font.system(size: 11, weight: .medium)
        static let micro = Font.system(size: 10, weight: .semibold)
        static let display = Font.system(size: 30, weight: .semibold, design: .rounded)
        static let numeric = Font.system(size: 11, weight: .medium).monospacedDigit()
    }

    // MARK: Espaços e cantos
    static let padding: CGFloat = 20
    static let radiusLarge: CGFloat = 18
    static let radius: CGFloat = 14
    static let radiusSmall: CGFloat = 10

    // MARK: Movimento
    /// Abrir: mola com um leve quique, como a Dynamic Island.
    static let openSpring = Animation.spring(response: 0.5, dampingFraction: 0.78)
    /// Fechar: rápido e firme, sem quicar.
    static let closeSpring = Animation.spring(response: 0.34, dampingFraction: 0.95)
    static let quick = Animation.spring(response: 0.3, dampingFraction: 0.85)
}

/// Botão de controle sem fundo (estilo player do iOS): cresce no hover, encolhe no clique.
struct ControlButton: View {
    let systemName: String
    var size: CGFloat = 18
    var help: String = ""
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size, weight: .semibold))
                .frame(width: size * 1.9, height: size * 1.9)
                .contentShape(Circle())
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(PressableStyle())
        .foregroundStyle(hovering ? Theme.primary : Theme.primary.opacity(0.86))
        .scaleEffect(hovering ? 1.06 : 1)
        .animation(Theme.quick, value: hovering)
        .onHover { hovering = $0 }
        .help(help)
    }
}

/// Botão redondo com fundo (ações principais).
struct CircleButton: View {
    let systemName: String
    var diameter: CGFloat = 36
    var prominent: Bool = false
    var tint: Color = .white
    var help: String = ""
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: diameter * 0.38, weight: .bold))
                .foregroundStyle(prominent ? Color.black : Theme.primary)
                .frame(width: diameter, height: diameter)
                .background(
                    Circle().fill(prominent ? tint.opacity(hovering ? 1 : 0.92)
                                            : (hovering ? Theme.fillStrong : Theme.fill))
                )
                .contentShape(Circle())
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(PressableStyle())
        .animation(Theme.quick, value: hovering)
        .onHover { hovering = $0 }
        .help(help)
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Título de seção pequeno, em caixa alta suave.
struct SectionLabel: View {
    let text: String
    var body: some View {
        Text(text)
            .font(Theme.Typo.micro)
            .foregroundStyle(Theme.tertiary)
            .textCase(.uppercase)
            .tracking(0.6)
    }
}
