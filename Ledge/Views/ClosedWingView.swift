import SwiftUI

/// Compact side-wing content flanking the physical notch (or inside the floating pill)
/// when an event is within 15 minutes of starting.
struct ClosedWingView: View {
    let calendarService: CalendarService
    let metrics: NotchDisplayMetrics

    var body: some View {
        let alert = calendarService.activeAlertEvent

        HStack(spacing: 0) {
            HStack(spacing: 6) {
                Circle()
                    .fill(alert?.color ?? Color.white.opacity(0.45))
                    .frame(width: 6, height: 6)
                Text(alert?.title ?? "No Active Alert")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.90))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, metrics.isFloatingPill ? 12 : 14)

            if !metrics.isFloatingPill {
                Spacer()
                    .frame(width: metrics.notchWidth)
            }

            HStack(spacing: 4) {
                Text(countdownText(for: alert))
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(Color.white.opacity(0.90))
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.trailing, metrics.isFloatingPill ? 12 : 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func countdownText(for alert: CalendarEventItem?) -> String {
        guard let alert else { return "—" }
        return AlertScheduler.formattedCountdown(to: alert.startDate, now: calendarService.now)
    }
}
