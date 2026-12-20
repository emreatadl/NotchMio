import NotchMioCore
import SwiftUI

struct CalendarCard: View {
    @EnvironmentObject private var calendar: CalendarService

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(Date.now, format: .dateTime.weekday(.wide).day().month(.wide))
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            switch calendar.access {
            case .denied:
                Text("NotchMio needs calendar access.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Button("Open Privacy Settings") { CalendarService.openPrivacySettings() }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.blue)
            case .unknown:
                ProgressView().controlSize(.small)
            case .granted:
                if calendar.events.isEmpty {
                    Label("No upcoming events", systemImage: "calendar")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                } else {
                    TimelineView(.periodic(from: .now, by: 30)) { context in
                        VStack(alignment: .leading, spacing: 7) {
                            ForEach(calendar.events.prefix(3)) { event in
                                EventRow(event: event, now: context.date)
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct EventRow: View {
    let event: CalendarService.Event
    let now: Date

    var body: some View {
        HStack(spacing: 7) {
            Capsule()
                .fill(Color(nsColor: event.color))
                .frame(width: 3, height: 28)
            VStack(alignment: .leading, spacing: 1) {
                Text(event.title)
                    .font(.system(size: 12, weight: .medium))
                    .lineLimit(1)
                Text(timeLabel)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    private var timeLabel: String {
        let calendar = Calendar.current
        if event.isAllDay {
            return calendar.isDateInToday(event.start) || event.start < now ? "All day" : "Tomorrow · all day"
        }
        let time = event.start.formatted(date: .omitted, time: .shortened)
        if event.start <= now {
            return "Now · until \(event.end.formatted(date: .omitted, time: .shortened))"
        }
        if calendar.isDateInToday(event.start) {
            return "\(time) · \(DurationFormatter.relative(until: event.start, from: now))"
        }
        if calendar.isDateInTomorrow(event.start) { return "Tomorrow \(time)" }
        return event.start.formatted(date: .abbreviated, time: .shortened)
    }
}
