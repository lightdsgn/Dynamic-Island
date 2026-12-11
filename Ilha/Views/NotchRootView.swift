import SwiftUI

struct NotchRootView: View {
    @EnvironmentObject private var vm: NotchViewModel
    @EnvironmentObject private var music: MusicService


    var body: some View {
        let size = vm.currentSize
        let isOpen = vm.state == .open
        let top: CGFloat = isOpen ? NotchViewModel.openEar : NotchViewModel.closedEar
        let bottom: CGFloat = isOpen ? 36 : (vm.hasPhysicalNotch ? 11 : vm.notchSize.height / 2)
        let shape = NotchShape(topRadius: top, bottomRadius: bottom)
        let glow = (isOpen && music.track?.isPlaying == true) ? music.accent : Color.clear

        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                shape
                    .fill(Color.black)
                    .overlay(
                        // Brilho sutil da cor da música no fundo da ilha aberta.
                        RadialGradient(colors: [glow.opacity(0.16), .clear],
                                       center: .bottom, startRadius: 0, endRadius: size.width * 0.55)
                            .clipShape(shape)
                    )
                    .overlay(
                        shape.stroke(Color.white.opacity(isOpen ? 0.05 : 0), lineWidth: 0.5)
                    )
                    .shadow(color: .black.opacity(isOpen ? 0.45 : 0), radius: 22, x: 0, y: 10)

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
        .animation(isOpen ? Theme.openSpring : Theme.closeSpring, value: vm.state)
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
