import SwiftUI

struct NotchRootView: View {
    @EnvironmentObject private var vm: NotchViewModel
    @EnvironmentObject private var music: MusicService

    /// Mola parecida com a da Dynamic Island do iPhone: rápida, com um leve "quique".
    static let morph = Animation.spring(response: 0.46, dampingFraction: 0.74, blendDuration: 0.1)

    var body: some View {
        let size = vm.currentSize
        let isOpen = vm.state == .open
        let top: CGFloat = isOpen ? NotchViewModel.openEar : NotchViewModel.closedEar
        let bottom: CGFloat = isOpen ? 34 : 11
        let shape = NotchShape(topRadius: top, bottomRadius: bottom)
        let glow = (isOpen && music.track?.isPlaying == true) ? music.accent : Color.clear

        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                shape
                    .fill(Color.black)
                    .overlay(
                        // Brilho sutil da cor da música no fundo da ilha aberta.
                        RadialGradient(colors: [glow.opacity(0.22), .clear],
                                       center: .bottom, startRadius: 0, endRadius: size.width * 0.55)
                            .clipShape(shape)
                    )
                    .overlay(
                        shape.stroke(Color.white.opacity(isOpen ? 0.07 : 0), lineWidth: 0.6)
                    )
                    .shadow(color: .black.opacity(isOpen ? 0.5 : 0), radius: 24, x: 0, y: 12)

                content(isOpen: isOpen)
                    .padding(.horizontal, top)
                    .frame(width: size.width, height: size.height, alignment: .top)
                    .clipShape(shape)
            }
            .frame(width: size.width, height: size.height)
            .contentShape(shape)
            .simultaneousGesture(
                TapGesture().onEnded {
                    if vm.state == .closed { vm.open() }
                }
            )

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(Self.morph, value: vm.state)
        .animation(.spring(response: 0.38, dampingFraction: 0.78), value: vm.hud)
        .animation(.spring(response: 0.38, dampingFraction: 0.78), value: vm.liveActivity)
        .animation(.easeInOut(duration: 0.6), value: glow)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func content(isOpen: Bool) -> some View {
        if isOpen {
            OpenNotchView()
                .transition(.island)
        } else if let hud = vm.hud {
            HUDView(event: hud)
                .transition(.wing)
        } else {
            ClosedNotchView()
                .transition(.wing)
        }
    }
}
