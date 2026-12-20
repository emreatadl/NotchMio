import AppKit
import EventKit

/// Upcoming events from every calendar the user has in Calendar.app, via EventKit.
@MainActor
final class CalendarService: ObservableObject {
    struct Event: Identifiable, Equatable {
        let id: String
        let title: String
        let start: Date
        let end: Date
        let isAllDay: Bool
        let color: NSColor
        let location: String?
    }

    enum Access: Equatable { case unknown, granted, denied }

    @Published private(set) var events: [Event] = []
    @Published private(set) var access: Access = .unknown

    var onReminder: (@MainActor (Event) -> Void)?
    var reminderMinutes: (@MainActor () -> Int)?

    private var enabled = false
    private var permissionTask: Task<Void, Never>?
    private let store = EKEventStore()
    private var refreshTask: Task<Void, Never>?
    private var changeObserver: NSObjectProtocol?
    private var reminded: Set<String> = []

    func start() {
        guard !enabled else { return }
        enabled = true
        permissionTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(5))
                guard !Task.isCancelled, let self else { return }
                let status = EKEventStore.authorizationStatus(for: .event)
                if status == .fullAccess && self.access != .granted {
                    self.access = .granted
                    self.begin()
                } else if status != .fullAccess && self.access == .granted {
                    self.endUpdates()
                    self.access = .denied
                }
            }
        }
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess:
            access = .granted
            begin()
        case .notDetermined:
            store.requestFullAccessToEvents { [weak self] granted, _ in
                onMain {
                    guard let self, self.enabled else { return }
                    self.access = granted ? .granted : .denied
                    if granted { self.begin() }
                }
            }
        default:
            access = .denied
        }
    }

    func stop() {
        enabled = false
        permissionTask?.cancel()
        permissionTask = nil
        access = .unknown
        endUpdates()
    }

    private func endUpdates() {
        refreshTask?.cancel()
        refreshTask = nil
        if let changeObserver { NotificationCenter.default.removeObserver(changeObserver) }
        changeObserver = nil
        events = []
    }

    static func openPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
            NSWorkspace.shared.open(url)
        }
    }

    private func begin() {
        guard refreshTask == nil else { return }
        changeObserver = NotificationCenter.default.addObserver(forName: .EKEventStoreChanged, object: store, queue: .main) { [weak self] _ in
            onMain { self?.reload() }
        }
        refreshTask = Task { [weak self] in
            while !Task.isCancelled {
                self?.reload()
                self?.checkReminders(self?.events ?? [])
                try? await Task.sleep(for: .seconds(30))
            }
        }
    }

    private func reload() {
        guard enabled, access == .granted else { return }
        let now = Date()
        let predicate = store.predicateForEvents(
            withStart: now.addingTimeInterval(-12 * 3600),
            end: now.addingTimeInterval(36 * 3600),
            calendars: nil
        )
        let upcoming = store.events(matching: predicate)
            .filter { $0.endDate > now && $0.status != .canceled }
            .sorted { lhs, rhs in
                if lhs.isAllDay != rhs.isAllDay { return !lhs.isAllDay }
                return lhs.startDate < rhs.startDate
            }
            .prefix(8)
            .map { event in
                Event(
                    id: (event.eventIdentifier ?? UUID().uuidString) + "@\(event.startDate.timeIntervalSince1970)",
                    title: event.title ?? "Untitled",
                    start: event.startDate,
                    end: event.endDate,
                    isAllDay: event.isAllDay,
                    color: event.calendar.map { NSColor(cgColor: $0.cgColor) ?? .systemBlue } ?? .systemBlue,
                    location: event.location
                )
            }
        if upcoming != events { events = upcoming }
    }

    func checkReminders(_ events: [Event]) {
        let lead = TimeInterval((reminderMinutes?() ?? 5) * 60)
        guard lead > 0 else { return }
        let now = Date()
        for event in events where !event.isAllDay && !reminded.contains(event.id) {
            let untilStart = event.start.timeIntervalSince(now)
            if untilStart > 0 && untilStart <= lead {
                reminded.insert(event.id)
                onReminder?(event)
            }
        }
    }
}
