import SwiftUI

struct HomeView: View {
    @AppStorage(Prefs.calendarEnabled) private var calendarEnabled = true

    var body: some View {
        HStack(spacing: 16) {
            MusicCard()
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 1)
                .padding(.vertical, 6)

            UpNextColumn(showEvents: calendarEnabled)
                .frame(width: 150)
                .frame(maxHeight: .infinity, alignment: .top)
        }
    }
}

// MARK: - Música

struct MusicCard: View {
    @EnvironmentObject private var music: MusicService
    @AppStorage(Prefs.showMascot) private var showMascot = true

    var body: some View {
        if let track = music.track {
            HStack(spacing: 14) {
                Artwork(image: music.artwork, size: 88, radius: 18)
                    .shadow(color: music.accent.opacity(0.5), radius: 16, x: 0, y: 6)
                    .onTapGesture { music.openPlayer(track.source) }
                    .help("Abrir \(track.source.displayName)")

                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(track.title)
                            .font(.system(size: 15, weight: .semibold))
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        AudioBars(color: music.accent, isPlaying: track.isPlaying, height: 12)
                    }
                    Text(track.artist)
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.55))
                        .lineLimit(1)

                    Spacer(minLength: 6)

                    PlaybackProgress(track: track, accent: music.accent) { seconds in
                        music.seek(to: seconds)
                    }

                    HStack(spacing: 6) {
                        Spacer(minLength: 0)
                        IconButton(systemName: "backward.fill", size: 13, help: "Anterior") { music.previous() }
                        IconButton(systemName: track.isPlaying ? "pause.fill" : "play.fill", size: 19,
                                   help: track.isPlaying ? "Pausar" : "Tocar") { music.playPause() }
                            .contentTransition(.symbolEffect(.replace))
                        IconButton(systemName: "forward.fill", size: 13, help: "Próxima") { music.next() }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 1)
                    .islandGlass(in: Capsule(), interactive: true)
                    .padding(.top, 2)
                }
            }
        } else {
            HStack(spacing: 16) {
                if showMascot {
                    MascotView(size: 40)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Nada tocando agora")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Abra um player e a música aparece aqui.")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.5))
                    HStack(spacing: 6) {
                        GlassPill(title: "Spotify", icon: "play.fill") { music.openPlayer(.spotify) }
                        GlassPill(title: "Música", icon: "play.fill") { music.openPlayer(.appleMusic) }
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// Botão em cápsula de vidro.
struct GlassPill: View {
    let title: String
    var icon: String? = nil
    var tint: Color? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon { Image(systemName: icon).font(.system(size: 9, weight: .bold)) }
                Text(title).font(.system(size: 11, weight: .semibold))
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .islandGlass(in: Capsule(), tint: tint, interactive: true)
    }
}

/// Barra de progresso com tempo correndo e clique/arraste para avançar.
struct PlaybackProgress: View {
    let track: NowPlaying
    let accent: Color
    let onSeek: (Double) -> Void

    @State private var dragValue: Double?
    @State private var hovering = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let elapsed = track.isPlaying ? context.date.timeIntervalSince(track.fetchedAt) : 0
            let position = min(track.duration, track.position + elapsed)
            let fraction = dragValue ?? (track.duration > 0 ? position / track.duration : 0)

            HStack(spacing: 8) {
                Text(formatClock(fraction * track.duration))
                    .frame(width: 32, alignment: .leading)
                GeometryReader { geo in
                    ProgressBar(value: fraction, color: accent, height: hovering || dragValue != nil ? 6 : 4)
                        .frame(maxHeight: .infinity)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    dragValue = max(0, min(1, value.location.x / max(geo.size.width, 1)))
                                }
                                .onEnded { value in
                                    let f = max(0, min(1, value.location.x / max(geo.size.width, 1)))
                                    dragValue = nil
                                    onSeek(f * track.duration)
                                }
                        )
                }
                .frame(height: 12)
                .onHover { inside in withAnimation(.easeOut(duration: 0.15)) { hovering = inside } }
                Text("-" + formatClock(max(0, track.duration - fraction * track.duration)))
                    .frame(width: 36, alignment: .trailing)
            }
            .font(.system(size: 9, weight: .medium, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(.white.opacity(0.45))
        }
    }
}

// MARK: - Hora, próximos eventos e clima

struct UpNextColumn: View {
    let showEvents: Bool
    @EnvironmentObject private var calendar: CalendarService
    @EnvironmentObject private var weather: WeatherService

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                VStack(alignment: .leading, spacing: 0) {
                    Text(context.date.formatted(.dateTime.hour().minute().locale(ptBR)))
                        .font(.system(size: 26, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    HStack(spacing: 4) {
                        Text(context.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(ptBR)).capitalized)
                        if let now = weather.current {
                            Text("·")
                            Image(systemName: WeatherService.symbol(for: now.code, isDay: now.isDay))
                                .symbolRenderingMode(.multicolor)
                            Text("\(Int(now.low.rounded()))°/\(Int(now.high.rounded()))°")
                                .monospacedDigit()
                        }
                    }
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.5))
                    .lineLimit(1)
                }
            }

            if showEvents {
                switch calendar.access {
                case .granted:
                    if calendar.events.isEmpty {
                        Text("Agenda livre ✨")
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.5))
                    } else {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(calendar.events.prefix(2)) { event in
                                EventRow(event: event)
                            }
                        }
                    }
                case .denied:
                    GlassPill(title: "Permitir calendário", icon: "lock.open.fill") { calendar.openPrivacySettings() }
                case .unknown:
                    GlassPill(title: "Conectar calendário", icon: "calendar") { calendar.requestAccess() }
                }
            }
            Spacer(minLength: 0)
        }
    }
}

struct EventRow: View {
    let event: CalendarEvent

    var body: some View {
        HStack(spacing: 7) {
            Capsule()
                .fill(event.color)
                .frame(width: 3, height: 24)
            VStack(alignment: .leading, spacing: 1) {
                Text(event.title)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
                Text(timeText)
                    .font(.system(size: 10))
                    .foregroundStyle(event.isNow ? Color.green : Color.white.opacity(0.5))
                    .lineLimit(1)
            }
        }
    }

    private var timeText: String {
        if event.isNow { return "Agora" }
        if event.allDay { return "Dia todo" }
        let cal = Calendar.current
        let time = event.start.formatted(.dateTime.hour().minute().locale(ptBR))
        if cal.isDateInToday(event.start) { return time }
        if cal.isDateInTomorrow(event.start) { return "Amanhã, \(time)" }
        return event.start.formatted(.dateTime.weekday(.abbreviated).hour().minute().locale(ptBR))
    }
}
