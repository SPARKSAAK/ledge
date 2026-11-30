# Ledge — macOS Notch Utility

> A native macOS utility that turns the MacBook hardware notch into a quiet, high-signal surface for your calendar, to-dos, and active media.

## Product Identity
- **App Name:** Ledge
- **Platform:** macOS 14.0+ (Sonoma / Sequoia / Tahoe)
- **Stack:** 100% Native Swift, SwiftUI + AppKit (`NSPanel`), EventKit, Zero third-party dependencies unless explicitly approved.
- **Role:** Menu-bar accessory app (`LSUIElement = YES`, no Dock icon).

## Core Priority Hierarchy (Strict Order)
1. **15-Minute Pre-Event Alert (Highest Priority):** Automatically expands or surfaces a compact pill badge 15 minutes before any `EKEvent` starts, showing live `.monospacedDigit()` countdown (`14m`), calendar color dot, event title, and a one-click **Join** button when a meeting URL (Zoom, Google Meet, Teams, FaceTime, Webex) is detected.
2. **To-Do List & Due Reminders:** Native `EKReminder` integration (with optional local quick-add items). Surfaces due/overdue items and lets the user check off tasks directly from the notch without switching apps.
3. **Contextual Now Playing (Lowest Priority, Strictly Conditional):** Appears **only** when audio is actively playing (`playbackState == .playing`). When nothing is playing, Now Playing is completely absent—no empty player, no placeholder artwork.

## Mandatory Technical Architecture
- **Notch Window:** Use a borderless `NSPanel` with `.nonactivatingPanel` style mask, `.statusBar + 1` (or `.screenSaver`) window level, and `[.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]`.
- **Notch Geometry:** Measure `NSScreen.safeAreaInsets.top > 0`, `auxiliaryTopLeftArea`, and `auxiliaryTopRightArea`. Observe `NSApplication.didChangeScreenParametersNotification` to reposition immediately when displays connect/disconnect or lid closes. On non-notch screens / external monitors, render a clean top-center floating pill.
- **Click-Through & Hover:** Keep transparent regions click-through (`hitTest` limited to the rendered notch shape). Use `NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved)` for hover detection (SwiftUI `.onHover` is unreliable for background accessory apps).
- **Now Playing (macOS 15.4+ Safe):** Do **NOT** `dlopen` private `MediaRemote.framework` directly (broken by entitlement checks since macOS 15.4). Use `NSDistributedNotificationCenter` + targeted AppleScript/JXA (`osascript`) **only** for already-running players (`NSRunningApplication.runningApplications(withBundleIdentifier:)`) such as Apple Music and Spotify—never launch a media app just to check state.
- **Permissions:** Request `EKEventStore.requestFullAccessToEvents()` and `requestFullAccessToReminders()` gracefully with clear `Info.plist` usage descriptions.

## Anti-Vibe-Coding Design Mandate
Follow `.agent/rules/design-system.md` strictly:
- **Zero AI tropes:** No purple/cyan gradients, no glowing rainbow borders, no pulsing orbs, no emojis in UI chrome, no generic card-grid clutter.
- **Hardware Continuity:** True `#000000` background matching the physical bezel, continuous squircle corners, and concave top-ear fillets that merge into the top screen edge.
- **Typography:** Native `SF Pro` with `.monospacedDigit()` on every countdown, clock, and duration.
- **Color Discipline:** Monochrome UI; color appears only for `EKCalendar` dots, subtle amber for overdue tasks, and muted album-art tint on the Now Playing progress bar.

## Verification Loop (Mandatory Before Every Commit)
After any code change, run:
```bash
xcodebuild -scheme Ledge -configuration Debug build
```
(Or `swift build && swift test` for SwiftPM targets.)
Fix all compiler warnings and errors before reporting completion.

## Git Workflow
- Commit in small, working vertical slices using Conventional Commits (`feat:`, `fix:`, `ui:`, `chore:`).
- Never commit `DerivedData/`, `.build/`, or broken builds.
