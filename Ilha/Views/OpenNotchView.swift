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
                case .home: HomeView().transition(.tab)
                case .shelf: ShelfView().transition(.tab)
                case .clipboard: ClipboardView().transition(.tab)
                case .timer: TimerView().transition(.tab)
                }
            }
            .animation(Theme.quick, value: vm.tab)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.horizontal, Theme.padding)
            .padding(.top, 10)
            .padding(.bottom, Theme.padding)
        }
        .foregroundStyle(Theme.primary)
    }

    private var header: some View {
        HStack(spacing: 0) {
            HStack(spacing: 2) {
                ForEach(NotchTab.allCases) { tab in
                    TabIcon(tab: tab, selected: vm.tab == tab, namespace: tabNamespace) {
                        vm.tab = tab
                    }
                }
            }
            .padding(3)
            .islandGlass(in: Capsule())
            .padding(.leading, 16)
            .frame(maxWidth: .infinity, alignment: .leading)

            Color.clear.frame(width: vm.notchSize.width + 8)

            HStack(spacing: 4) {
                WeatherBadge()
                HeaderIcon(systemName: vm.isPinned ? "pin.fill" : "pin",
                           active: vm.isPinned,
                           help: vm.isPinned ? "Soltar" : "Manter aberta") {
                    vm.isPinned.toggle()
                }
                HeaderIcon(systemName: "gearshape.fill", help: "Ajustes") {
                    env.openSettings()
                }
            }
            .padding(.trailing, 16)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }
}

private struct TabIcon: View {
    let tab: NotchTab
    let selected: Bool
    let namespace: Namespace.ID
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: tab.icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(selected ? Theme.primary : (hovering ? Theme.secondary : Theme.tertiary))
                .frame(width: 30, height: 22)
                .background {
                    if selected {
                        Capsule()
                            .fill(Theme.fillStrong)
                            .matchedGeometryEffect(id: "selectedTab", in: namespace)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
        .animation(Theme.quick, value: selected)
        .onHover { hovering = $0 }
        .help(tab.title)
    }
}

private struct HeaderIcon: View {
    let systemName: String
    var active: Bool = false
    var help: String = ""
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(active || hovering ? Theme.primary : Theme.tertiary)
                .frame(width: 26, height: 26)
                .background(Circle().fill(active ? Theme.fillStrong : (hovering ? Theme.fill : .clear)))
                .contentShape(Circle())
        }
        .buttonStyle(PressableStyle())
        .animation(Theme.quick, value: hovering)
        .onHover { hovering = $0 }
        .help(help)
    }
}

struct WeatherBadge: View {
    @EnvironmentObject private var weather: WeatherService
    @AppStorage(Prefs.weatherEnabled) private var enabled = true

    var body: some View {
        if enabled, let now = weather.current {
            HStack(spacing: 5) {
                Image(systemName: WeatherService.symbol(for: now.code, isDay: now.isDay))
                    .symbolRenderingMode(.multicolor)
                    .font(.system(size: 11))
                Text("\(Int(now.temperature.rounded()))°")
                    .font(Theme.Typo.headline)
                    .monospacedDigit()
            }
            .help("\(now.city) · \(WeatherService.describe(now.code))")
            .padding(.trailing, 6)
        }
    }
}
