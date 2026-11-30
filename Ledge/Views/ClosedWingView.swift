import SwiftUI

/// Compact side-wing content flanking the physical notch (or inside the floating pill),
/// governed by `NotchPriorityResolver` (Calendar `<= 15m` > Due To-Do > Now Playing).
struct ClosedWingView: View {
    let calendarService: CalendarService
    let todoService: TodoService
    let metrics: NotchDisplayMetrics

    private let amberColor = Color(red: 0.961, green: 0.620, blue: 0.043).opacity(0.85)

    var body: some View {
        let resolved = NotchPriorityResolver.resolve(
            calendarAlert: calendarService.activeAlertEvent,
            todoAlert: todoService.dueAlertItem,
            nowPlaying: nil
        )

        HStack(spacing: 0) {
            leftWing(for: resolved)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, metrics.isFloatingPill ? 12 : 14)

            if !metrics.isFloatingPill {
                Spacer()
                    .frame(width: metrics.notchWidth)
            }

            rightWing(for: resolved)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.trailing, metrics.isFloatingPill ? 12 : 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func leftWing(for content: WingContent) -> some View {
        switch content {
        case .calendarAlert(let event):
            HStack(spacing: 6) {
                Circle()
                    .fill(event.color)
                    .frame(width: 6, height: 6)
                Text(event.title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.90))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        case .todoAlert(let todo):
            HStack(spacing: 6) {
                Circle()
                    .fill(amberColor)
                    .frame(width: 6, height: 6)
                Text(todo.title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.90))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        case .nowPlaying(let track):
            Text(track.title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.90))
                .lineLimit(1)
        case .none:
            Text("Ledge")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.75))
        }
    }

    @ViewBuilder
    private func rightWing(for content: WingContent) -> some View {
        switch content {
        case .calendarAlert(let event):
            Text(AlertScheduler.formattedCountdown(to: event.startDate, now: calendarService.now))
                .font(.system(size: 11, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(Color.white.opacity(0.90))
        case .todoAlert(let todo):
            Text(todo.wingBadge(now: calendarService.now))
                .font(.system(size: 11, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(amberColor)
        case .nowPlaying:
            Image(systemName: "waveform")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.85))
        case .none:
            Text("—")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.55))
        }
    }
}
