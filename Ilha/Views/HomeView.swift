import SwiftUI

struct HomeView: View {
    @AppStorage(Prefs.calendarEnabled) private var calendarEnabled = true

    var body: some View {
        HStack(alignment: .top, spacing: 22) {
            NowPlayingView()
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            if calendarEnabled {
                CalendarWidget()
                    .frame(width: 140)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
        }
    }
}

// MARK: - Tocando agora (inspirado na Live Activity de música do iPhone)

struct NowPlayingView: View {
    @EnvironmentObject private var music: MusicService
    @AppStorage(Prefs.showMascot) private var showMascot = true

    var body: some View {
        if let track = music.track {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Artwork(image: music.artwork, size: 56, radius: 12)
                        .onTapGesture { music.openCurrentPlayer() }
                        .help("Abrir \(track.appName)")

                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.appName.uppercased())
                            .font(Theme.Typo.micro)
                            .tracking(0.5)
                            .foregroundStyle(Theme.tertiary)
                            .lineLimit(1)
                        Text(track.title)
                            .font(Theme.Typo.title)
                            .lineLimit(1)
                        Text(track.artist)
                            .font(Theme.Typo.body)
                            .foregroundStyle(Theme.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 8)

                    AudioBars(color: music.accent, isPlaying: track.isPlaying, height: 16)
                        .frame(width: 22)
                }

                Spacer(minLength: 10)

                PlaybackProgress(track: track) { seconds in
                    music.seek(to: seconds)
                }

                Spacer(minLength: 6)

                HStack(spacing: 30) {
                    ControlButton(systemName: "backward.fill", size: 17, help: "Anterior") { music.previous() }
                    ControlButton(systemName: track.isPlaying ? "pause.fill" : "play.fill", size: 24,
                                  help: track.isPlaying ? "Pausar" : "Tocar") { music.playPause() }
                    ControlButton(systemName: "forward.fill", size: 17, help: "Próxima") { music.next() }
                }
                .frame(maxWidth: .infinity)
            }
        } else {
            HStack(spacing: 18) {
                if showMascot {
                    MascotView(size: 36)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("Nada tocando")
                        .font(Theme.Typo.title)
                    Text("Toque algo em qualquer player ou site.")
                        .font(Theme.Typo.body)
                        .foregroundStyle(Theme.secondary)
                    HStack(spacing: 8) {
                        GlassPill(title: "YouTube Music", icon: "play.fill") { music.openYouTubeMusic() }
                        GlassPill(title: "Spotify", icon: "play.fill") { music.openSpotify() }
                    }
                    .padding(.top, 8)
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
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon { Image(systemName: icon).font(.system(size: 9, weight: .bold)) }
                Text(title).font(Theme.Typo.caption)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .contentShape(Capsule())
        }
        .buttonStyle(PressableStyle())
        .foregroundStyle(Theme.primary)
        .islandGlass(in: Capsule(), tint: tint, interactive: true)
        .brightness(hovering ? 0.06 : 0)
        .onHover { hovering = $0 }
    }
}

/// Barra de progresso no estilo Apple: branca, fina, engrossa no hover.
struct PlaybackProgress: View {
    let track: NowPlaying
    let onSeek: (Double) -> Void

    @State private var dragValue: Double?
    @State private var hovering = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let elapsed = track.isPlaying ? context.date.timeIntervalSince(track.fetchedAt) : 0
            let position = min(track.duration, track.position + elapsed)
            let fraction = dragValue ?? (track.duration > 0 ? position / track.duration : 0)
            let active = hovering || dragValue != nil

            HStack(spacing: 10) {
                Text(formatClock(fraction * track.duration))
                    .frame(width: 34, alignment: .leading)

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.18))
                        Capsule()
                            .fill(Color.white.opacity(active ? 1 : 0.85))
                            .frame(width: max(0, min(1, fraction)) * geo.size.width)
                    }
                    .frame(height: active ? 7 : 4)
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
                .frame(height: 14)
                .onHover { inside in withAnimation(Theme.quick) { hovering = inside } }

                Text("-" + formatClock(max(0, track.duration - fraction * track.duration)))
                    .frame(width: 38, alignment: .trailing)
            }
            .font(Theme.Typo.numeric)
            .foregroundStyle(Theme.tertiary)
        }
    }
}

// MARK: - Calendário (estilo widget da Apple)

struct CalendarWidget: View {
    @EnvironmentObject private var calendar: CalendarService

    private let cal = Calendar.current
    private let red = Color(red: 1, green: 0.27, blue: 0.23)

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let today = context.date
            VStack(alignment: .leading, spacing: 6) {
                Text(today.formatted(.dateTime.month(.wide).locale(ptBR)).uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(red)

                monthGrid(for: today)

                Spacer(minLength: 0)

                nextEvent
            }
        }
    }

    private func monthGrid(for today: Date) -> some View {
        let days = cells(for: today)
        let todayNumber = cal.component(.day, from: today)
        let rows = days.count / 7

        return Grid(horizontalSpacing: 0, verticalSpacing: 1) {
            GridRow {
                ForEach(0..<7, id: \.self) { index in
                    Text(weekdaySymbols[index])
                        .font(.system(size: 8.5, weight: .semibold))
                        .foregroundStyle(Theme.tertiary)
                        .frame(width: 20, height: 12)
                }
            }
            ForEach(0..<rows, id: \.self) { row in
                GridRow {
                    ForEach(0..<7, id: \.self) { column in
                        dayCell(days[row * 7 + column], today: todayNumber)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func dayCell(_ day: Int?, today: Int) -> some View {
        if let day {
            let isToday = day == today
            ZStack {
                if isToday {
                    Circle().fill(red).frame(width: 16, height: 16)
                }
                Text("\(day)")
                    .font(.system(size: 9.5, weight: isToday ? .bold : .medium))
                    .monospacedDigit()
                    .foregroundStyle(isToday ? Color.white : (day < today ? Theme.tertiary : Theme.primary.opacity(0.9)))
            }
            .frame(width: 20, height: 15)
            .overlay(alignment: .bottom) {
                if !isToday && calendar.eventDays.contains(day) {
                    Circle().fill(Theme.secondary).frame(width: 2.5, height: 2.5).offset(y: 1)
                }
            }
        } else {
            Color.clear.frame(width: 20, height: 15)
        }
    }

    @ViewBuilder
    private var nextEvent: some View {
        switch calendar.access {
        case .granted:
            if let next = calendar.events.first {
                EventRow(event: next)
            } else {
                Text("Nada na agenda")
                    .font(Theme.Typo.caption)
                    .foregroundStyle(Theme.tertiary)
            }
        case .denied:
            GlassPill(title: "Permitir agenda", icon: "lock.open.fill") { calendar.openPrivacySettings() }
        case .unknown:
            GlassPill(title: "Conectar agenda", icon: "calendar") { calendar.requestAccess() }
        }
    }

    /// Letras dos dias da semana começando pelo primeiro dia configurado no Mac.
    private var weekdaySymbols: [String] {
        var formatter = Calendar(identifier: .gregorian)
        formatter.locale = ptBR
        let symbols = formatter.veryShortStandaloneWeekdaySymbols
        let start = cal.firstWeekday - 1
        return Array(symbols[start...] + symbols[..<start])
    }

    /// Dias do mês distribuídos numa grade de 7 colunas (nil = vazio).
    private func cells(for date: Date) -> [Int?] {
        guard let first = cal.date(from: cal.dateComponents([.year, .month], from: date)),
              let range = cal.range(of: .day, in: .month, for: first) else { return [] }
        let offset = (cal.component(.weekday, from: first) - cal.firstWeekday + 7) % 7
        var result: [Int?] = Array(repeating: nil, count: offset) + range.map { Optional($0) }
        while result.count % 7 != 0 { result.append(nil) }
        return result
    }
}

struct EventRow: View {
    let event: CalendarEvent

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Capsule()
                .fill(event.color)
                .frame(width: 3)
                .frame(maxHeight: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(event.title)
                    .font(Theme.Typo.headline)
                    .lineLimit(1)
                Text(timeText)
                    .font(Theme.Typo.caption)
                    .foregroundStyle(event.isNow ? Color.green : Theme.secondary)
                    .lineLimit(1)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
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
