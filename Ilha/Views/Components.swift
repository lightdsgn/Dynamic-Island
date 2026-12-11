import SwiftUI
import AppKit

let ptBR = Locale(identifier: "pt_BR")

func formatClock(_ seconds: Double) -> String {
    let total = max(0, Int(seconds.rounded(.up)))
    let h = total / 3600
    let m = (total % 3600) / 60
    let s = total % 60
    if h > 0 { return String(format: "%d:%02d:%02d", h, m, s) }
    return String(format: "%d:%02d", m, s)
}

/// Botão redondo só com ícone, com destaque ao passar o mouse.
struct IconButton: View {
    let systemName: String
    var size: CGFloat = 13
    var help: String = ""
    var active: Bool = false
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: size, weight: .semibold))
                .frame(width: size + 14, height: size + 14)
                .background(
                    Circle().fill(Color.white.opacity(active ? 0.2 : (hovering ? 0.12 : 0)))
                )
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.white.opacity(active || hovering ? 1 : 0.8))
        .onHover { hovering = $0 }
        .help(help)
    }
}

/// Botão em cápsula com texto.
struct PillButton: View {
    let title: String
    var icon: String? = nil
    var prominent: Bool = false
    var tint: Color = .white
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon { Image(systemName: icon).font(.system(size: 10, weight: .bold)) }
                Text(title).font(.system(size: 11, weight: .semibold))
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                Capsule().fill(prominent ? tint.opacity(hovering ? 1 : 0.85)
                                         : Color.white.opacity(hovering ? 0.16 : 0.09))
            )
            .foregroundStyle(prominent ? Color.black : Color.white)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

struct ProgressBar: View {
    var value: Double
    var color: Color = .white
    var height: CGFloat = 4

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.15))
                Capsule()
                    .fill(color)
                    .frame(width: max(0, min(1, value)) * geo.size.width)
            }
        }
        .frame(height: height)
    }
}

struct Artwork: View {
    let image: NSImage?
    var size: CGFloat
    var radius: CGFloat = 10

    var body: some View {
        Group {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                ZStack {
                    LinearGradient(colors: [Color.purple.opacity(0.7), Color.blue.opacity(0.6)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: "music.note")
                        .font(.system(size: size * 0.4, weight: .bold))
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }
}

/// Barrinhas animadas de "tocando agora".
struct AudioBars: View {
    var color: Color
    var isPlaying: Bool
    var height: CGFloat = 14

    var body: some View {
        TimelineView(.animation(minimumInterval: 0.11, paused: !isPlaying)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            HStack(alignment: .center, spacing: 2) {
                ForEach(0..<4, id: \.self) { i in
                    let phase = t * (2.3 + Double(i) * 0.85) + Double(i) * 1.3
                    let level = isPlaying ? 0.28 + 0.72 * abs(sin(phase)) : 0.2
                    Capsule()
                        .fill(color)
                        .frame(width: 3, height: max(3, height * level))
                }
            }
            .frame(height: height)
        }
    }
}

/// Fundo padrão dos cartões dentro da ilha.
struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.06))
            )
    }
}

extension View {
    func card() -> some View { modifier(CardBackground()) }
}

/// Borda tracejada usada nas áreas de soltar arquivos.
struct DropZoneBorder: View {
    var active: Bool
    var tint: Color = .teal

    var body: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .strokeBorder(active ? tint : Color.white.opacity(0.18),
                          style: StrokeStyle(lineWidth: active ? 2 : 1.2, dash: [6, 5]))
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(active ? tint.opacity(0.12) : Color.white.opacity(0.03))
            )
    }
}

// MARK: - Liquid Glass

extension View {
    /// Vidro do macOS 26 (Liquid Glass) quando disponível; em sistemas mais antigos, um vidro escuro simples.
    @ViewBuilder
    func islandGlass<S: Shape>(in shape: S, tint: Color? = nil, interactive: Bool = false) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            self.glassEffect(Self.makeGlass(tint: tint, interactive: interactive), in: shape)
        } else {
            self.modifier(FallbackGlass(shape: shape, tint: tint))
        }
        #else
        self.modifier(FallbackGlass(shape: shape, tint: tint))
        #endif
    }
}

#if compiler(>=6.2)
@available(macOS 26.0, *)
private extension View {
    static func makeGlass(tint: Color?, interactive: Bool) -> Glass {
        var glass = Glass.regular
        if let tint { glass = glass.tint(tint) }
        if interactive { glass = glass.interactive() }
        return glass
    }
}
#endif

private struct FallbackGlass<S: Shape>: ViewModifier {
    let shape: S
    let tint: Color?

    func body(content: Content) -> some View {
        content
            .background(
                shape
                    .fill((tint ?? Color.white).opacity(tint == nil ? 0.09 : 0.25))
                    .overlay(
                        shape.stroke(
                            LinearGradient(colors: [Color.white.opacity(0.28), Color.white.opacity(0.04)],
                                           startPoint: .top, endPoint: .bottom),
                            lineWidth: 0.7
                        )
                    )
            )
    }
}

// MARK: - Transições estilo Dynamic Island

private struct IslandBlur: ViewModifier {
    let active: Bool
    var blur: CGFloat = 8
    var scale: CGFloat = 0.94

    func body(content: Content) -> some View {
        content
            .blur(radius: active ? blur : 0)
            .opacity(active ? 0 : 1)
            .scaleEffect(active ? scale : 1, anchor: .top)
    }
}

extension AnyTransition {
    /// Conteúdo da ilha aberta: entra depois que a forma começa a crescer; sai bem rápido.
    static var island: AnyTransition {
        .asymmetric(
            insertion: .modifier(active: IslandBlur(active: true), identity: IslandBlur(active: false))
                .animation(.spring(response: 0.42, dampingFraction: 0.9).delay(0.1)),
            removal: .modifier(active: IslandBlur(active: true, blur: 4, scale: 0.97),
                               identity: IslandBlur(active: false, blur: 4, scale: 0.97))
                .animation(.easeOut(duration: 0.1))
        )
    }

    /// Asas do notch fechado: aparecem quando a forma já quase fechou.
    static var wing: AnyTransition {
        .asymmetric(
            insertion: .modifier(active: IslandBlur(active: true, blur: 4, scale: 0.9),
                                 identity: IslandBlur(active: false, blur: 4, scale: 0.9))
                .animation(.easeOut(duration: 0.22).delay(0.16)),
            removal: .opacity.animation(.easeOut(duration: 0.08))
        )
    }

    /// Troca de aba.
    static var tab: AnyTransition {
        .modifier(active: IslandBlur(active: true, blur: 6, scale: 0.98),
                  identity: IslandBlur(active: false, blur: 6, scale: 0.98))
    }
}
