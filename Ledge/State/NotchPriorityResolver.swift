import Foundation

/// Lightweight summary of active audio playback for priority arbitration.
struct NowPlayingSummary: Equatable, Sendable {
    let title: String
    let artist: String
}

/// Strict priority arbiter for the compact notch wing state:
/// Calendar `<= 15m` > Due / Overdue To-Do > Contextual Now Playing (`.playing` only).
enum WingContent: Equatable, Sendable {
    case none
    case calendarAlert(CalendarEventItem)
    case todoAlert(TodoItem)
    case nowPlaying(NowPlayingSummary)
}

struct NotchPriorityResolver: Sendable {
    static func resolve(
        calendarAlert: CalendarEventItem?,
        todoAlert: TodoItem?,
        nowPlaying: NowPlayingSummary?
    ) -> WingContent {
        if let calendarAlert {
            return .calendarAlert(calendarAlert)
        }
        if let todoAlert {
            return .todoAlert(todoAlert)
        }
        if let nowPlaying {
            return .nowPlaying(nowPlaying)
        }
        return .none
    }
}
