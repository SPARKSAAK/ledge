import AppKit
import EventKit
import SwiftUI

/// Displays the conditional 15-minute pre-event alert banner and up to 3 upcoming events for today.
struct CalendarSectionView: View {
    let calendarService: CalendarService

    @State private var hoveredEventID: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let alert = calendarService.activeAlertEvent {
                activeAlertBanner(for: alert)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("UP NEXT")
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(Color.white.opacity(0.40))

                if !calendarService.hasFullAccess {
                    permissionRow
                } else if calendarService.upcomingEvents.isEmpty {
                    emptyRow
                } else {
                    ForEach(calendarService.upcomingEvents.prefix(3)) { event in
                        eventRow(for: event)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func activeAlertBanner(for alert: CalendarEventItem) -> some View {
        HStack(spacing: 10) {
            Circle()
                .fill(alert.color)
                .frame(width: 7, height: 7)

            VStack(alignment: .leading, spacing: 2) {
                Text(alert.title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.95))
                    .lineLimit(1)

                HStack(spacing: 6) {
                    Text(alert.calendarTitle)
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundStyle(Color.white.opacity(0.55))
                        .lineLimit(1)

                    Text("·")
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundStyle(Color.white.opacity(0.35))

                    Text(AlertScheduler.formattedCountdown(to: alert.startDate, now: calendarService.now))
                        .font(.system(size: 11.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(Color.white.opacity(0.85))
                }
            }

            Spacer(minLength: 4)

            if let meetingURL = alert.meetingURL {
                Button {
                    NSWorkspace.shared.open(meetingURL)
                } label: {
                    Text("Join")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(Color.black)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color.white.opacity(0.92))
                        )
                }
                .buttonStyle(.plain)
            }

            Button {
                calendarService.dismissActiveAlert()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.45))
                    .frame(width: 20, height: 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Dismiss alert")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color.white.opacity(0.06))
        )
    }

    @ViewBuilder
    private func eventRow(for event: CalendarEventItem) -> some View {
        let isHovered = hoveredEventID == event.id

        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 1.25, style: .continuous)
                .fill(event.color)
                .frame(width: 2.5, height: 14)

            Text(event.title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.95))
                .lineLimit(1)

            Spacer(minLength: 6)

            Text(event.startDate, format: .dateTime.hour().minute())
                .font(.system(size: 11.5, weight: .regular))
                .monospacedDigit()
                .foregroundStyle(Color.white.opacity(0.55))

            if let meetingURL = event.meetingURL {
                Button {
                    NSWorkspace.shared.open(meetingURL)
                } label: {
                    Text("Join")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.white.opacity(0.90))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color.white.opacity(0.12))
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(isHovered ? Color.white.opacity(0.08) : Color.clear)
        )
        .onHover { hovering in
            hoveredEventID = hovering ? event.id : nil
        }
    }

    private var permissionRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "calendar.badge.exclamationmark")
                .font(.system(size: 13, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Color.white.opacity(0.60))

            Text("Calendar access needed for upcoming meetings")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(Color.white.opacity(0.65))
                .lineLimit(1)

            Spacer(minLength: 4)

            Button {
                if calendarService.authorizationStatus == .notDetermined {
                    Task { await calendarService.requestAccess() }
                } else {
                    calendarService.openCalendarPrivacySettings()
                }
            } label: {
                Text(calendarService.authorizationStatus == .notDetermined ? "Allow" : "Settings")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.90))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.white.opacity(0.10))
                    )
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 4)
    }

    private var emptyRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "calendar")
                .font(.system(size: 12, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(Color.white.opacity(0.40))

            Text("No upcoming events today")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(Color.white.opacity(0.50))
        }
        .padding(.vertical, 4)
    }
}
