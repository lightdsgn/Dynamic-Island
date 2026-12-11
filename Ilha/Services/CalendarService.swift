import AppKit
import SwiftUI
import EventKit

struct CalendarEvent: Identifiable, Equatable {
    let id: String
    let title: String
    let start: Date
    let end: Date
    let allDay: Bool
    let color: Color

    var isNow: Bool {
        let now = Date()
        return !allDay && start <= now && end > now
    }
}

@MainActor
final class CalendarService: ObservableObject {
    enum Access { case unknown, granted, denied }

    @Published private(set) var events: [CalendarEvent] = []
    @Published private(set) var access: Access = .unknown

    private let store = EKEventStore()
    private var observer: NSObjectProtocol?
    private var refreshTimer: Timer?

    func start() {
        observer = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { _ in
            Task { @MainActor in self.reload() }
        }
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { _ in
            Task { @MainActor in self.reload() }
        }

        guard Prefs.bool(Prefs.calendarEnabled) else { return }
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess:
            access = .granted
            reload()
        case .notDetermined:
            requestAccess()
        default:
            access = .denied
        }
    }

    func requestAccess() {
        Task {
            do {
                let granted = try await store.requestFullAccessToEvents()
                self.access = granted ? .granted : .denied
                if granted { self.reload() }
            } catch {
                self.access = .denied
            }
        }
    }

    func openPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
            NSWorkspace.shared.open(url)
        }
    }

    func reload() {
        guard access == .granted, Prefs.bool(Prefs.calendarEnabled) else { return }
        let calendar = Calendar.current
        let now = Date()
        let startOfDay = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: 2, to: startOfDay) ?? now.addingTimeInterval(172_800)
        let predicate = store.predicateForEvents(withStart: startOfDay, end: end, calendars: nil)

        events = store.events(matching: predicate)
            .filter { $0.endDate > now }
            .sorted { lhs, rhs in
                if lhs.isAllDay != rhs.isAllDay { return !lhs.isAllDay }
                return lhs.startDate < rhs.startDate
            }
            .prefix(6)
            .map { event in
                let identifier = event.eventIdentifier ?? UUID().uuidString
                return CalendarEvent(
                    id: "\(identifier)-\(event.startDate.timeIntervalSince1970)",
                    title: event.title ?? "Sem título",
                    start: event.startDate,
                    end: event.endDate,
                    allDay: event.isAllDay,
                    color: Color(nsColor: event.calendar?.color ?? .systemBlue)
                )
            }
    }
}
