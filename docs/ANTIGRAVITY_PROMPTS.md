# Prompting Antigravity on Google AI Pro (Ledge Playbook)

This guide is tuned for **Google AI Pro** (which refreshes agent quota every **5 hours** up to a weekly ceiling and meters *agent work performed*, not just prompt count).

## How to Maximize Antigravity & Save Quota
1. **Use `/plan` before coding each milestone:** Ask Antigravity for an Implementation Plan Artifact first. Catching a wrong `NSPanel` or `EventKit` assumption in a 10-line plan saves 5x the quota of refactoring 8 files later.
2. **Use `@` file mentions:** Always reference `@docs/APP_SPEC.md`, `@.agent/rules/design-system.md`, or specific Swift files with `@` so the agent doesn't waste tokens searching the repo.
3. **Run `/build-verify` after every slice:** Antigravity's self-healing loop (`xcodebuild ...`) catches Swift compiler and concurrency errors in one turn.
4. **Use `/compact <next-step>` between milestones:** Clears stale transcript weight while preserving key decisions.
5. **Attach screenshots (`Ctrl + V`) for UI polish:** When the notch alignment, ear curves, or spacing look off by 2px, paste a screenshot of your menu bar directly into Antigravity—it fixes visual geometry far faster than text descriptions.
6. **Commit every milestone with `/commit-milestone`:** Keeps clean rollback points (`/rewind` or `git reset`).

---

## Copy-Paste Prompts (Run in Order)

### Prompt 1 — Milestone 1: Xcode Project, Notch Panel & Hardware Geometry
> Read `@docs/APP_SPEC.md`, `@.agent/rules/design-system.md`, and `@.agent/rules/swift-architecture.md`.
> Let's build Milestone 1 only. First, generate an Implementation Plan Artifact before writing code.
> Create a native macOS 14+ Xcode project named `Ledge` (`LSUIElement = YES`) with:
> 1. `NotchPanel` (`NSPanel` with `.borderless`, `.nonactivatingPanel`, `.statusBar + 1`, `.canJoinAllSpaces`, `.stationary`, `.ignoresCycle`, `.fullScreenAuxiliary`).
> 2. `NotchWindowController` that reads `NSScreen.safeAreaInsets` and `auxiliaryTopLeftArea` / `auxiliaryTopRightArea`, observes `NSApplication.didChangeScreenParametersNotification`, and falls back to a top-center floating pill on non-notch displays.
> 3. Dynamic hit-testing so transparent areas pass clicks through to underlying apps, plus a global `mouseMoved` monitor with 150ms hover-enter and 250ms hover-exit debounce.
> 4. `NotchShape` with pure `#000000` fill, concave top-ear fillets flush to `y = 0`, and continuous squircle bottom corners (`20pt` expanded), using `spring(response: 0.34, dampingFraction: 0.82)`.
> 5. Placeholder `.idle`, `.wingAlert`, and `.expanded` states so I can test hover/click expansion right away.
> Wait for my approval on the plan before editing files, then verify with `/build-verify`.

### Prompt 2 — Milestone 2: Calendar & 15-Minute Pre-Event Alerts
> Run `/compact` if needed, then implement Milestone 2 from `@docs/APP_SPEC.md` using `@.agent/rules/swift-architecture.md` and `@.agent/rules/design-system.md`.
> Build `CalendarService` (`EKEventStore`), `MeetingURLParser` (with unit tests in `LedgeTests/`), and `AlertScheduler` for the 15-minute pre-event notch alert:
> - Request calendar access cleanly and observe `EKEventStoreChangedNotification`.
> - When an event is `<= 15m` away, transition `NotchCoordinator` to `.wingAlert` (calendar color dot + title on left wing, `.monospacedDigit()` countdown on right wing) and briefly peek `.expanded` at `T-15m` for 4.5 seconds unless hovered.
> - Build `CalendarSectionView` inside `.expanded` showing up to 3 upcoming events with `2.5pt × 14pt` calendar color pills, `13pt` titles, `.monospacedDigit()` times, and a one-click **Join** button when a meeting URL is present.
> - No emojis, no gradients, no generic card-grid clutter.
> Run `/build-verify` when done, then `/commit-milestone`.

### Prompt 3 — Milestone 3: To-Do List & Due Task Alerts
> Implement Milestone 3 from `@docs/APP_SPEC.md` while strictly following `@.agent/rules/design-system.md`.
> Build `TodoService` backed by `EKReminder`:
> - Surface due today and overdue reminders in `TodoSectionView` (max 4 visible, clean hairline dividers, `#F59E0B` dot for overdue, interactive `14pt` circular checkboxes that complete the reminder in EventKit).
> - Add a compact inline `+ Add to-do` row that temporarily allows `NotchPanel` to become key window while typing, then resigns key status on submit or `Esc`.
> - Surface newly due reminders in `.wingAlert` whenever no `<= 15m` calendar event is active.
> - Add unit tests for `NotchPriorityResolver` verifying Calendar `<= 15m` > Due To-Do > Now Playing.
> Run `/build-verify` and `/commit-milestone`.

### Prompt 4 — Milestone 4: Conditional Now Playing (Only When Playing)
> Implement Milestone 4 from `@docs/APP_SPEC.md`.
> Build `NowPlayingService` using `NSDistributedNotificationCenter` + async AppleScript/JXA **only** for already-running Apple Music (`com.apple.Music`) and Spotify (`com.spotify.client`)—do NOT use private `MediaRemote.framework` `dlopen` (broken on macOS 15.4+) and never launch a player if it isn't running.
> - Strict visibility rule: When `playbackState != .playing`, Now Playing must be 100% absent from both the closed wings and the expanded tray.
> - When `.playing` and no higher-priority alert is active, show `14pt` album art + 3-bar equalizer in the wings, and a `44pt` `NowPlayingStripView` at the bottom of `.expanded` with play/pause, next, and a `2pt` progress bar.
> Run `/build-verify` and `/commit-milestone`.

### Prompt 5 — Milestone 5: Visual Polish, Settings & Menu Bar Extra
> *(Optional: paste a screenshot of the running notch with `Ctrl + V` first if spacing/ear curves need tuning.)*
> Implement Milestone 5:
> - Add a clean `MenuBarExtra` popover with `SettingsView`: Launch at Login (`SMAppService`), Alert lead-time (`5m / 10m / 15m / 30m`), Calendar filter toggles, and Now Playing toggle.
> - Audit every view against `@.agent/rules/design-system.md` (pure `#000000` fill, `0.5pt` `white.opacity(0.08)` rim, `.monospacedDigit()` on all numbers, `accessibilityReduceMotion` fallback, zero emojis/gradients).
> Run `/build-verify` and `/commit-milestone`.
