import SwiftUI

struct OpenNotchView: View {
    @EnvironmentObject private var vm: NotchViewModel
    @EnvironmentObject private var env: AppEnvironment
    @Namespace private var tabNamespace

    var body: some View {
        VStack(spacing: 0) {
            header
                .frame(height: max(vm.notchSize.height, 32))

            ZStack {
                switch vm.tab {
                case .home: HomeView().transition(.wing)
                case .shelf: ShelfView().transition(.wing)
                case .clipboard: ClipboardView().transition(.wing)
                case .timer: TimerView().transition(.wing)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 18)
        }
        .foregroundStyle(.white)
    }

    private var header: some View {
        HStack(spacing: 0) {
            // Abas numa cápsula de vidro.
            HStack(spacing: 0) {
                ForEach(NotchTab.allCases) { tab in
                    Button {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.8)) { vm.tab = tab }
                    } label: {
                        Image(systemName: tab.icon)
                            .font(.system(size: 11, weight: .semibold))
                            .frame(width: 30, height: 22)
                            .foregroundStyle(vm.tab == tab ? Color.white : Color.white.opacity(0.5))
                            .background {
                                if vm.tab == tab {
                                    Capsule()
                                        .fill(Color.white.opacity(0.18))
                                        .matchedGeometryEffect(id: "tab", in: tabNamespace)
                                }
                            }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .help(tab.title)
                }
            }
            .padding(2)
            .islandGlass(in: Capsule())
            .padding(.leading, 14)
            .frame(maxWidth: .infinity, alignment: .leading)

            Color.clear.frame(width: vm.notchSize.width + 8)

            HStack(spacing: 2) {
                WeatherBadge()
                IconButton(systemName: vm.isPinned ? "pin.fill" : "pin",
                           size: 10,
                           help: vm.isPinned ? "Soltar (fecha ao sair com o mouse)" : "Fixar aberta",
                           active: vm.isPinned) {
                    vm.isPinned.toggle()
                }
                IconButton(systemName: "gearshape.fill", size: 10, help: "Ajustes") {
                    env.openSettings()
                }
            }
            .padding(.trailing, 14)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
}

struct WeatherBadge: View {
    @EnvironmentObject private var weather: WeatherService
    @AppStorage(Prefs.weatherEnabled) private var enabled = true

    var body: some View {
        if enabled, let now = weather.current {
            HStack(spacing: 4) {
                Image(systemName: WeatherService.symbol(for: now.code, isDay: now.isDay))
                    .symbolRenderingMode(.multicolor)
                    .font(.system(size: 11))
                Text("\(Int(now.temperature.rounded()))°")
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
            }
            .help("\(now.city) · \(WeatherService.describe(now.code))")
            .padding(.trailing, 6)
        }
    }
}
