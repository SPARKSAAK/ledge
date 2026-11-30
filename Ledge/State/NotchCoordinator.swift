import Foundation
import Observation

/// Governs the visual state and hover/click/alert transitions of the Ledge notch surface.
@Observable
@MainActor
final class NotchCoordinator {
    enum NotchState: String, Equatable, CaseIterable {
        case idle
        case wingAlert
        case expanded
    }

    private(set) var state: NotchState = .idle
    private(set) var isPointerInside: Bool = false

    /// Tracks whether an unacknowledged alert (or manual test wing alert) is active.
    private(set) var activeAlertEventID: String?
    private(set) var activeTodoAlertID: String?
    private(set) var hasActiveNowPlaying: Bool = false
    var hasPlaceholderWingAlert: Bool = false
    var isEditingTodo: Bool = false

    private var peekedAlertEventIDs: Set<String> = []
    private var hoverEnterTask: Task<Void, Never>?
    private var hoverExitTask: Task<Void, Never>?
    private var peekTask: Task<Void, Never>?

    private let hoverEnterDelay: Duration
    private let hoverExitDelay: Duration
    private let alertPeekDuration: Duration

    init(
        hoverEnterDelay: Duration = .milliseconds(150),
        hoverExitDelay: Duration = .milliseconds(250),
        alertPeekDuration: Duration = .milliseconds(4500)
    ) {
        self.hoverEnterDelay = hoverEnterDelay
        self.hoverExitDelay = hoverExitDelay
        self.alertPeekDuration = alertPeekDuration
    }

    var collapsedState: NotchState {
        (activeAlertEventID != nil || activeTodoAlertID != nil || hasActiveNowPlaying || hasPlaceholderWingAlert)
            ? .wingAlert
            : .idle
    }

    /// Updates the coordinator when `NowPlayingService` transitions to or from `.playing`.
    func updateNowPlaying(_ track: NowPlayingTrack?) {
        hasActiveNowPlaying = (track != nil)
        if track != nil {
            if state == .idle {
                state = .wingAlert
            }
        } else if state == .wingAlert && collapsedState == .idle {
            state = .idle
        }
    }

    /// Updates the coordinator when `TodoService` surfaces or clears a due/overdue reminder.
    func updateTodoAlert(_ item: TodoItem?) {
        activeTodoAlertID = item?.id
        if item != nil {
            if state == .idle {
                state = .wingAlert
            }
        } else if state == .wingAlert && collapsedState == .idle {
            state = .idle
        }
    }

    /// Updates the coordinator when `CalendarService` surfaces or clears a `<= 15m` event alert.
    func updateCalendarAlert(_ alert: CalendarEventItem?) {
        if let alert {
            let isNewAlert = activeAlertEventID != alert.id
            activeAlertEventID = alert.id

            if isNewAlert && !peekedAlertEventIDs.contains(alert.id) {
                peekedAlertEventIDs.insert(alert.id)
                triggerAlertPeek(for: alert.id)
            } else if state == .idle {
                state = .wingAlert
            }
        } else {
            activeAlertEventID = nil
            peekTask?.cancel()
            peekTask = nil
            if state == .wingAlert && !hasPlaceholderWingAlert {
                state = .idle
            }
        }
    }

    /// Updates pointer presence and applies 150ms enter / 250ms exit hover debouncing.
    func handleHoverChanged(_ inside: Bool) {
        isPointerInside = inside

        if inside {
            hoverExitTask?.cancel()
            hoverExitTask = nil

            guard state != .expanded, hoverEnterTask == nil else { return }
            hoverEnterTask = Task { [weak self] in
                guard let self else { return }
                try? await Task.sleep(for: self.hoverEnterDelay)
                guard !Task.isCancelled else { return }
                self.hoverEnterTask = nil
                if self.isPointerInside {
                    self.state = .expanded
                }
            }
        } else {
            hoverEnterTask?.cancel()
            hoverEnterTask = nil

            guard state == .expanded, !isEditingTodo, hoverExitTask == nil else { return }
            hoverExitTask = Task { [weak self] in
                guard let self else { return }
                try? await Task.sleep(for: self.hoverExitDelay)
                guard !Task.isCancelled else { return }
                self.hoverExitTask = nil
                if !self.isPointerInside {
                    self.state = self.collapsedState
                }
            }
        }
    }

    /// Toggles between `.expanded` and the current collapsed state (`.idle` or `.wingAlert`).
    func toggleExpanded() {
        cancelHoverTasks()
        peekTask?.cancel()
        peekTask = nil

        if state == .expanded {
            state = collapsedState
        } else {
            state = .expanded
        }
    }

    /// Explicitly sets the notch state (used by MenuBarExtra and tests).
    func setState(_ newState: NotchState) {
        cancelHoverTasks()
        peekTask?.cancel()
        peekTask = nil

        switch newState {
        case .idle:
            hasPlaceholderWingAlert = false
            state = .idle
        case .wingAlert:
            hasPlaceholderWingAlert = true
            state = .wingAlert
        case .expanded:
            state = .expanded
        }
    }

    private func triggerAlertPeek(for eventID: String) {
        peekTask?.cancel()
        state = .expanded

        peekTask = Task { [weak self] in
            guard let self else { return }
            try? await Task.sleep(for: self.alertPeekDuration)
            guard !Task.isCancelled else { return }
            self.peekTask = nil

            if !self.isPointerInside && self.activeAlertEventID == eventID {
                self.state = self.collapsedState
            }
        }
    }

    private func cancelHoverTasks() {
        hoverEnterTask?.cancel()
        hoverEnterTask = nil
        hoverExitTask?.cancel()
        hoverExitTask = nil
    }
}
