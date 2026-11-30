# Ledge — Complete Application Specification

## 1. Overview & Naming
- **Name:** **Ledge** (`com.aakaash.Ledge`)
- **Concept:** A quiet, hardware-native macOS notch utility that keeps your **calendar** and **to-do list** one glance away, surfaces **15-minute pre-event** and **due-task** alerts in the notch, and shows **Now Playing** controls *only* when audio is actively playing.
- **Target:** macOS 14.0+ (Apple Silicon & Intel), native Swift + SwiftUI + AppKit, `LSUIElement = YES` (menu bar + notch only, no Dock icon).

---

## 2. Notch State Machine & Priority Rules

Ledge operates in three crisp visual states governed by `NotchCoordinator`:

### State A: `.idle` (Hardware-Flush)
- **When:** No event within 15 minutes, no newly due to-do alert, and no audio playing.
- **Visual:** Completely invisible / flush inside the physical notch (`0pt` protrusion). Zero visual noise.
- **Non-Notch Display Fallback:** Optional ultra-slim `10pt × 4pt` pill handle at top-center (or hidden until hover/alert, user-configurable).

### State B: `.wingAlert` / `.wingActivity` (Compact Side-Wings)
The notch widens horizontally by `32pt–140pt` on the left/right wings (respecting `auxiliaryTopLeftArea` and `auxiliaryTopRightArea`) without dropping down over app content.
Priority order (highest wins the primary wing):
1. **15-Minute Pre-Event Alert (`<= 15m` before start):**
   - Left wing: Calendar color dot (`6pt`) + concise event title (truncated cleanly).
   - Right wing: Live `.monospacedDigit()` countdown (`14m`, `02:15`, or `NOW`).
   - At `T-15m` (and optionally `T-2m`), Ledge briefly pulses open `.expanded` for `4.5s` (dismissible or auto-collapses unless hovered) so you never miss a meeting.
2. **Due / Overdue To-Do Alert:**
   - Triggered when a `EKReminder` due date arrives (or is overdue and unacknowledged).
   - Left wing: Amber dot (`#F59E0B`) + task title.
   - Right wing: `DUE` or relative time (`-10m`).
3. **Contextual Now Playing (Strictly When Playing):**
   - **Rule:** Visible **only** when `playbackState == .playing`. Disappears completely on pause/stop (with a subtle `0.25s` fade-collapse).
   - Left wing: Tiny `14pt × 14pt` rounded-square album art (`3pt` radius).
   - Right wing: Subtle 3-bar equalizer (`white.opacity(0.85)`) or track progress arc.

### State C: `.expanded` (The Tray)
Triggered by hovering the notch (`0.15s` hover intent delay), clicking the notch, pressing a global hotkey (`⌥Space` configurable), or during a `T-15m` alert peek.
- **Dimensions:** `380pt–420pt` wide, dynamic height (`180pt–340pt`), `14pt` padding, `20pt` continuous bottom corners, concave top-ear fillets at `y = 0`.
- **Layout (Top-to-Bottom Priority):**
  1. **Active Alert Banner (Conditional):** Appears only if an event is `<= 15m` away or currently in progress. Includes event title, calendar name, live countdown, and a crisp **Join** button if a meeting link exists.
  2. **Up Next (Calendar):** Next 2–3 events for today with `2.5pt × 14pt` calendar-colored bar, title, and right-aligned `.monospacedDigit()` time (`2:30 PM`).
  3. **To-Do List:** Due today + overdue reminders (up to 4 visible, scrollable if more). Interactive circular checkboxes (`14pt`) that mark `EKReminder.isCompleted = true` immediately with subtle haptic/visual feedback, plus a compact `+` quick-add field at the bottom of the section.
  4. **Now Playing Strip (Conditional):** Appears **only** when `playbackState == .playing`. Compact single-row strip (`44pt` tall) at the bottom of the tray: `32pt` album art, track + artist, play/pause + next buttons, and a `2pt` progress bar. **Completely hidden when nothing is playing.**

---

## 3. Windowing & Hit-Testing Architecture (Critical macOS Details)

1. **`NotchPanel: NSPanel`**
   - `styleMask: [.borderless, .nonactivatingPanel]` (clicking the notch never steals focus from Xcode, Safari, etc.—except briefly when the user clicks the quick-add to-do text field).
   - `level: .statusBar + 1` (renders cleanly above the macOS menu bar).
   - `collectionBehavior: [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]`.
   - `backgroundColor = .clear`, `isOpaque = false`, `hasShadow = false` (SwiftUI renders the exact `#000000` notch shape + shadow).
2. **Dynamic Hit-Testing**
   - The `NSPanel` frame covers the maximum expanded tray bounding box so SwiftUI springs never clip.
   - Override `NSView.hitTest(_:)` (or update `ignoresMouseEvents`) so any mouse click outside the **current** rendered `NotchShape` path passes straight through to the menu bar or underlying windows.
3. **Hover Detection**
   - Background accessory apps (`LSUIElement = YES`) do not reliably receive SwiftUI `.onHover` events when another app is active.
   - Use `NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved)` + local monitor, checking `NSPointInRect` against the current notch trigger rect with a `150ms` enter / `250ms` exit debounce.
4. **Multi-Display & Lid-Close Resilience**
   - Subscribe to `NSApplication.didChangeScreenParametersNotification`.
   - Prefer the built-in display with `safeAreaInsets.top > 0`; if closed or absent, center on `NSScreen.main` using a floating pill (`topInset: 6pt`, `cornerRadius: 16pt` all around).

---

## 4. Data & Service Layer

### Calendar & Reminders (`EventKit`)
- Single shared `EKEventStore` instance.
- Observe `EKEventStoreChangedNotification` to refresh automatically whenever Apple Calendar, Google Calendar (synced to Apple Calendar), or Apple Reminders updates.
- **15-Minute Alert Scheduler:**
  - Computes `event.startDate.timeIntervalSinceNow`.
  - Schedules a `DispatchSourceTimer` / `Task.sleep` for the exact `T - 15:00` mark of the next upcoming event (ignoring all-day events by default, configurable in Settings).
  - Tracks `dismissedAlertEventIDs` in memory so dismissing a 15-minute alert doesn't re-pop it 5 seconds later.
- **Meeting URL Parser:**
  - Scans `event.url`, `event.location`, and `event.notes` for `zoom.us/j/`, `meet.google.com/`, `teams.microsoft.com/l/meetup-join/`, `facetime.apple.com/`, and `webex.com/`.

### Now Playing (`NowPlayingService`)
- **Why not private `MediaRemote.framework`?** Since macOS 15.4, `mediaremoted` enforces private entitlements and blocks direct `MediaRemote` calls from third-party apps.
- **Reliable Architecture:**
  1. Check `NSRunningApplication.runningApplications(withBundleIdentifier:)` for `com.apple.Music` and `com.spotify.client` (never launch them if closed).
  2. Listen to `NSDistributedNotificationCenter` (`com.apple.Music.playerInfo` and `com.spotify.client.PlaybackStateChanged`) for instant state updates.
  3. Fetch artwork/position asynchronously via lightweight `NSAppleScript` / `osascript` only while `.playing`.
  4. Design behind a `NowPlayingProvider` protocol so an optional `mediaremote-adapter` bridge can be added later for browser/YouTube playback if desired.

---

## 5. Build & Milestone Plan
1. **Milestone 1 — Shell & Notch Geometry:** Xcode project, `LSUIElement`, `NotchPanel`, `NotchShape` (concave ears + continuous squircle), global hover + click-through hit-testing, multi-screen listener.
2. **Milestone 2 — Calendar & 15-Min Alert Engine:** `CalendarService` (`EventKit`), `MeetingURLParser`, `AlertScheduler`, and `.wingAlert` + `CalendarSectionView` UI.
3. **Milestone 3 — To-Do List & Due Alerts:** `TodoService` (`EKReminder`), interactive checkboxes, quick-add input (temporary key-window focus), and due-task wing priority.
4. **Milestone 4 — Conditional Now Playing:** `NowPlayingService` (Music + Spotify, strictly visible only when `.playing`), `NowPlayingStripView`, and priority arbitration with Calendar/To-Dos.
5. **Milestone 5 — Polish, Settings & Packaging:** `MenuBarExtra` settings popover (launch at login via `SMAppService`, alert lead-time, calendar filter, `reduceMotion` check), unit tests, and Release `.app` build.
