import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @EnvironmentObject private var weather: WeatherService
    @EnvironmentObject private var clipboard: ClipboardService
    @EnvironmentObject private var calendar: CalendarService

    @AppStorage(Prefs.openOnHover) private var openOnHover = true
    @AppStorage(Prefs.allScreens) private var allScreens = true
    @AppStorage(Prefs.showMascot) private var showMascot = true
    @AppStorage(Prefs.mascotInClosed) private var mascotInClosed = true

    @AppStorage(Prefs.musicEnabled) private var musicEnabled = true
    @AppStorage(Prefs.calendarEnabled) private var calendarEnabled = true

    @AppStorage(Prefs.hudVolume) private var hudVolume = true
    @AppStorage(Prefs.hudBrightness) private var hudBrightness = true
    @AppStorage(Prefs.hudBattery) private var hudBattery = true
    @AppStorage(Prefs.hudAudioDevice) private var hudAudioDevice = true

    @AppStorage(Prefs.weatherEnabled) private var weatherEnabled = true
    @AppStorage(Prefs.weatherCity) private var weatherCity = ""
    @AppStorage(Prefs.useFahrenheit) private var useFahrenheit = false

    @AppStorage(Prefs.clipboardEnabled) private var clipboardEnabled = true

    @AppStorage(Prefs.focusMinutes) private var focusMinutes = 25
    @AppStorage(Prefs.breakMinutes) private var breakMinutes = 5

    @AppStorage(Prefs.converterFormat) private var converterFormat = "png"
    @AppStorage(Prefs.converterQuality) private var converterQuality = 0.9
    @AppStorage(Prefs.converterMaxSize) private var converterMaxSize = 0
    @AppStorage(Prefs.converterToDownloads) private var converterToDownloads = false

    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var cityDraft = ""

    var body: some View {
        Form {
            Section("Geral") {
                Toggle("Abrir a ilha ao passar o mouse", isOn: $openOnHover)
                Toggle("Mostrar em todos os monitores", isOn: $allScreens)
                    .onChange(of: allScreens) { _, _ in
                        NotificationCenter.default.post(name: Prefs.rebuildNotification, object: nil)
                    }
                Toggle("Abrir ao iniciar o Mac", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, enabled in
                        do {
                            if enabled {
                                try SMAppService.mainApp.register()
                            } else {
                                try SMAppService.mainApp.unregister()
                            }
                        } catch {
                            launchAtLogin = SMAppService.mainApp.status == .enabled
                        }
                    }
            }

            Section("Mascote") {
                Toggle("Mostrar o Pingo", isOn: $showMascot)
                Toggle("Mostrar o Pingo com a ilha fechada", isOn: $mascotInClosed)
                    .disabled(!showMascot)
            }

            Section("Música e calendário") {
                Toggle("Mostrar o que está tocando (Spotify e Música)", isOn: $musicEnabled)
                Toggle("Mostrar próximos eventos", isOn: $calendarEnabled)
                if calendarEnabled && calendar.access != .granted {
                    Button("Permitir acesso ao calendário") { calendar.requestAccess() }
                }
            }

            Section("HUDs do sistema") {
                Toggle("Volume", isOn: $hudVolume)
                Toggle("Brilho da tela", isOn: $hudBrightness)
                Toggle("Bateria e carregador", isOn: $hudBattery)
                Toggle("Fones e AirPods conectados", isOn: $hudAudioDevice)
            }

            Section("Clima") {
                Toggle("Mostrar clima", isOn: $weatherEnabled)
                TextField("Cidade (vazio = usar localização)", text: $cityDraft)
                    .onSubmit { applyCity() }
                Toggle("Usar Fahrenheit", isOn: $useFahrenheit)
                    .onChange(of: useFahrenheit) { _, _ in weather.refresh() }
                HStack {
                    Text(weather.status)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Atualizar") { applyCity() }
                }
            }

            Section("Timer") {
                Stepper("Foco: \(focusMinutes) min", value: $focusMinutes, in: 5...120, step: 5)
                Stepper("Pausa: \(breakMinutes) min", value: $breakMinutes, in: 1...60)
            }

            Section("Conversor de imagens") {
                Picker("Formato rápido", selection: $converterFormat) {
                    ForEach(ImageFormat.available) { format in
                        Text(format.label).tag(format.rawValue)
                    }
                }
                Picker("Tamanho máximo", selection: $converterMaxSize) {
                    Text("Original").tag(0)
                    Text("4096 px").tag(4096)
                    Text("2048 px").tag(2048)
                    Text("1024 px").tag(1024)
                    Text("512 px").tag(512)
                }
                VStack(alignment: .leading) {
                    Slider(value: $converterQuality, in: 0.5...1.0) {
                        Text("Qualidade (JPG/HEIC/WebP)")
                    }
                    Text("\(Int(converterQuality * 100))%")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Toggle("Salvar sempre em Downloads", isOn: $converterToDownloads)
                Text("Por padrão, o arquivo convertido fica ao lado do original.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Área de transferência") {
                Toggle("Guardar histórico", isOn: $clipboardEnabled)
                Button("Apagar histórico", role: .destructive) { clipboard.clear() }
                Text("Senhas copiadas de gerenciadores de senha são ignoradas.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 500, height: 640)
        .onAppear { cityDraft = weatherCity }
    }

    private func applyCity() {
        weatherCity = cityDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        weather.refresh()
    }
}
