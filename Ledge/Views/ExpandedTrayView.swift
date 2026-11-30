import SwiftUI

/// Expanded notch tray displaying the active pre-event alert banner, upcoming calendar events,
/// due/overdue to-do reminders, and conditional Now Playing controls when `.playing`.
struct ExpandedTrayView: View {
    @Bindable var coordinator: NotchCoordinator
    let calendarService: CalendarService
    let todoService: TodoService
    let nowPlayingService: NowPlayingService
    let metrics: NotchDisplayMetrics
    let onKeyFocusChange: (Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Spacer()
                .frame(height: metrics.isFloatingPill ? 2 : max(16, metrics.notchHeight - 10))

            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "menubar.rectangle")
                        .font(.system(size: 12, weight: .medium))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(Color.white.opacity(0.65))
                    Text("LEDGE")
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(0.6)
                        .foregroundStyle(Color.white.opacity(0.40))
                }

                Spacer()

                Button {
                    calendarService.refresh()
                    todoService.refresh()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 11, weight: .medium))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(Color.white.opacity(0.50))
                        .frame(width: 20, height: 20)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Refresh calendar and reminders")
            }

            Rectangle()
                .fill(Color.white.opacity(0.07))
                .frame(height: 0.5)

            CalendarSectionView(calendarService: calendarService)

            Rectangle()
                .fill(Color.white.opacity(0.07))
                .frame(height: 0.5)

            TodoSectionView(
                todoService: todoService,
                onKeyFocusChange: onKeyFocusChange
            )

            if nowPlayingService.playbackState == .playing,
               nowPlayingService.activeTrack != nil {
                Rectangle()
                    .fill(Color.white.opacity(0.07))
                    .frame(height: 0.5)

                NowPlayingStripView(nowPlayingService: nowPlayingService)
                    .transition(.opacity)
            }

            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
