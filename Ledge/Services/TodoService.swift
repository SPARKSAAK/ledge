import AppKit
import EventKit
import Foundation
import Observation

/// Lightweight, `Sendable` representation of an `EKReminder` for the notch UI.
struct TodoItem: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let dueDate: Date?
    let hasExplicitTime: Bool
    let isCompleted: Bool
    let isOverdue: Bool
    let isDueToday: Bool

    /// Concise `.monospacedDigit()` badge for `.wingAlert` (e.g., `-10m`, `-2h`, or `DUE`).
    func wingBadge(now: Date) -> String {
        guard let dueDate, hasExplicitTime else {
            return "DUE"
        }
        let delta = now.timeIntervalSince(dueDate)
        if delta >= 3600 {
            return "-\(Int(delta / 3600))h"
        } else if delta >= 60 {
            return "-\(Int(delta / 60))m"
        }
        return "DUE"
    }
}

/// Manages `EKReminder` syncing, inline completion, and quick-add creation via the shared `EKEventStore`.
@Observable
@MainActor
final class TodoService {
    private let eventStore: EKEventStore

    private(set) var authorizationStatus: EKAuthorizationStatus = EKEventStore.authorizationStatus(for: .reminder)
    private(set) var items: [TodoItem] = []
    private(set) var dueAlertItem: TodoItem?

    private var dismissedAlertIDs: Set<String> = []
    private var storeObserver: NSObjectProtocol?

    var onDueAlertChanged: ((TodoItem?) -> Void)?

    var hasFullAccess: Bool {
        authorizationStatus == .fullAccess
    }

    init(eventStore: EKEventStore = EKEventStore()) {
        self.eventStore = eventStore
    }

    func start() {
        authorizationStatus = EKEventStore.authorizationStatus(for: .reminder)
        installStoreObserver()

        if authorizationStatus == .notDetermined {
            Task {
                await requestAccess()
            }
        } else if hasFullAccess {
            refresh()
        }
    }

    func teardown() {
        if let storeObserver {
            NotificationCenter.default.removeObserver(storeObserver)
            self.storeObserver = nil
        }
    }

    func requestAccess() async {
        do {
            let granted = try await eventStore.requestFullAccessToReminders()
            authorizationStatus = EKEventStore.authorizationStatus(for: .reminder)
            if granted {
                refresh()
            }
        } catch {
            authorizationStatus = EKEventStore.authorizationStatus(for: .reminder)
        }
    }

    func refresh() {
        guard hasFullAccess else {
            items = []
            updateDueAlert(nil)
            return
        }

        let store = eventStore
        let now = Date()
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: now)

        Task.detached(priority: .userInitiated) {
            let predicate = store.predicateForIncompleteReminders(
                withDueDateStarting: nil,
                ending: nil,
                calendars: nil
            )

            let reminders: [EKReminder] = await withCheckedContinuation { continuation in
                store.fetchReminders(matching: predicate) { fetched in
                    continuation.resume(returning: fetched ?? [])
                }
            }

            let mapped: [TodoItem] = reminders.compactMap { reminder in
                guard let components = reminder.dueDateComponents,
                      let dueDate = calendar.date(from: components) else {
                    return nil
                }

                let hasTime = components.hour != nil && components.minute != nil
                let isDueToday = calendar.isDateInToday(dueDate)
                let isOverdue: Bool
                if hasTime {
                    isOverdue = dueDate < now
                } else {
                    isOverdue = calendar.startOfDay(for: dueDate) < startOfToday
                }

                guard isDueToday || isOverdue else {
                    return nil
                }

                return TodoItem(
                    id: reminder.calendarItemIdentifier,
                    title: reminder.title ?? "Untitled Reminder",
                    dueDate: dueDate,
                    hasExplicitTime: hasTime,
                    isCompleted: reminder.isCompleted,
                    isOverdue: isOverdue,
                    isDueToday: isDueToday
                )
            }
            .sorted { lhs, rhs in
                if lhs.isOverdue != rhs.isOverdue {
                    return lhs.isOverdue && !rhs.isOverdue
                }
                return (lhs.dueDate ?? .distantFuture) < (rhs.dueDate ?? .distantFuture)
            }

            await MainActor.run { [weak self] in
                guard let self else { return }
                self.items = mapped
                let nextAlert = mapped.first { item in
                    !self.dismissedAlertIDs.contains(item.id)
                        && (item.isOverdue || item.isDueToday)
                }
                self.updateDueAlert(nextAlert)
            }
        }
    }

    func toggleCompletion(for item: TodoItem) {
        guard hasFullAccess else { return }
        let store = eventStore
        let itemID = item.id

        // Optimistically remove from visible active list immediately.
        items.removeAll { $0.id == itemID }
        if dueAlertItem?.id == itemID {
            dismissedAlertIDs.insert(itemID)
            let nextAlert = items.first { !dismissedAlertIDs.contains($0.id) }
            updateDueAlert(nextAlert)
        }

        Task.detached(priority: .userInitiated) {
            if let reminder = store.calendarItem(withIdentifier: itemID) as? EKReminder {
                reminder.isCompleted = true
                reminder.completionDate = Date()
                try? store.save(reminder, commit: true)
            }
            await MainActor.run { [weak self] in
                self?.refresh()
            }
        }
    }

    func addReminder(title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, hasFullAccess else { return }

        let store = eventStore
        Task.detached(priority: .userInitiated) {
            let reminder = EKReminder(eventStore: store)
            reminder.title = trimmed
            reminder.calendar = store.defaultCalendarForNewReminders()
            reminder.dueDateComponents = Calendar.current.dateComponents(
                [.year, .month, .day],
                from: Date()
            )
            try? store.save(reminder, commit: true)

            await MainActor.run { [weak self] in
                self?.refresh()
            }
        }
    }

    func dismissDueAlert() {
        guard let current = dueAlertItem else { return }
        dismissedAlertIDs.insert(current.id)
        let next = items.first { !dismissedAlertIDs.contains($0.id) }
        updateDueAlert(next)
    }

    func openRemindersPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Reminders") {
            NSWorkspace.shared.open(url)
        }
    }

    private func installStoreObserver() {
        guard storeObserver == nil else { return }
        storeObserver = NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged,
            object: eventStore,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refresh()
            }
        }
    }

    private func updateDueAlert(_ newAlert: TodoItem?) {
        let changed = dueAlertItem != newAlert
        dueAlertItem = newAlert
        if changed {
            onDueAlertChanged?(newAlert)
        }
    }
}
