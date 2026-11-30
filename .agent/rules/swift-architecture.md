# Ledge Swift & macOS Architecture Rules

## Project Structure
Keep modules small, single-responsibility, and decoupled:
- `App/`: `LedgeApp.swift` (`@main`, `MenuBarExtra` / `NSApplicationDelegateAdaptor`), `AppDelegate.swift`
- `Window/`: `NotchPanel.swift` (`NSPanel` subclass), `NotchWindowController.swift` (screen tracking & hit-testing), `NotchShape.swift` (concave ear + continuous bottom squircle `Shape`)
- `Services/`:
  - `CalendarService.swift` (`EKEventStore`, 15-min alert scheduler, meeting URL parser)
  - `TodoService.swift` (`EKReminder` sync + toggle completion)
  - `NowPlayingService.swift` (protocol + AppleScript/DistributedNotification provider for Music & Spotify)
- `State/`: `NotchCoordinator.swift` (`@Observable @MainActor` state machine governing `.idle`, `.wingAlert`, `.expanded`)
- `Views/`: `NotchContainerView.swift`, `ClosedWingView.swift`, `ExpandedTrayView.swift`, `CalendarSectionView.swift`, `TodoSectionView.swift`, `NowPlayingStripView.swift`, `SettingsView.swift`

## Concurrency & State
- Use Swift Observation (`@Observable`) on `@MainActor` for UI state.
- Run `EKEventStore` queries and `NSAppleScript` / `Process` calls off the main actor, then hop back to `@MainActor` to update published state.
- Never block the main thread with synchronous `osascript` calls.

## Meeting URL Extraction
Parse meeting links in priority order from `EKEvent`:
1. `event.url`
2. `event.location`
3. `event.notes`
Match: `zoom.us/j/`, `meet.google.com/`, `teams.microsoft.com/l/meetup-join/`, `facetime.apple.com/`, `webex.com/`.

## Testing
- Unit test `MeetingURLParser`, `AlertScheduler` (15-minute window calculation), and `NotchPriorityResolver` (alert > todo > now playing) in `LedgeTests/`.
