import AppKit
import EventKit
import Foundation
import Observation
import SwiftUI

/// Lightweight, `Sendable` representation of an `EKEvent` for UI and scheduling.
struct CalendarEventItem: Identifiable, Equatable, Sendable {
    let id: String
    let title: String
    let startDate: Date
    let endDate: Date
    let isAllDay: Bool
    let calendarTitle: String
    let colorRed: Double
    let colorGreen: Double
    let colorBlue: Double
    let meetingURL: URL?

    var color: Color {
        Color(red: colorRed, green: colorGreen, blue: colorBlue)
    }
}

/// Extracts supported video-conferencing URLs from `EKEvent` fields in strict priority order:
/// `event.url` -> `event.location` -> `event.notes`.
struct MeetingURLParser: Sendable {
    static let supportedPatterns: [String] = [
        "zoom.us/j/",
        "meet.google.com/",
        "teams.microsoft.com/l/meetup-join/",
        "facetime.apple.com/",
        "webex.com/"
    ]

    static func parse(url: URL?, location: String?, notes: String?) -> URL? {
        if let url, isSupportedMeetingURL(url) {
            return url
        }
        if let location, let found = extractFirstMeetingURL(from: location) {
            return found
        }
        if let notes, let found = extractFirstMeetingURL(from: notes) {
            return found
        }
        return nil
    }

    static func isSupportedMeetingURL(_ url: URL) -> Bool {
        let lower = url.absoluteString.lowercased()
        return supportedPatterns.contains { lower.contains($0) }
    }

    private static func extractFirstMeetingURL(from text: String) -> URL? {
        guard !text.isEmpty else { return nil }
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return nil
        }

        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        let matches = detector.matches(in: text, options: [], range: range)

        for match in matches {
            guard let url = match.url else { continue }
            if isSupportedMeetingURL(url) {
                return url
            }
        }
        return nil
    }
}

/// Pure time-window calculator for 15-minute pre-event alerts and countdown formatting.
struct AlertScheduler: Sendable {
    static let defaultAlertWindow: TimeInterval = 15 * 60

    static func activeAlertEvent(
        from events: [CalendarEventItem],
        now: Date,
        dismissedEventIDs: Set<String>,
        alertWindow: TimeInterval = defaultAlertWindow
    ) -> CalendarEventItem? {
        events
            .filter { event in
                !event.isAllDay
                    && event.endDate > now
                    && !dismissedEventIDs.contains(event.id)
                    && event.startDate.timeIntervalSince(now) <= alertWindow
            }
            .sorted { $0.startDate < $1.startDate }
            .first
    }

    static func nextAlertTriggerDate(
        from events: [CalendarEventItem],
        now: Date,
        dismissedEventIDs: Set<String>,
        alertWindow: TimeInterval = defaultAlertWindow
    ) -> Date? {
        events
            .filter { event in
                !event.isAllDay
                    && !dismissedEventIDs.contains(event.id)
                    && event.startDate.timeIntervalSince(now) > alertWindow
            }
            .sorted { $0.startDate < $1.startDate }
            .first?
            .startDate
            .addingTimeInterval(-alertWindow)
    }

    static func formattedCountdown(to startDate: Date, now: Date) -> String {
        let remaining = startDate.timeIntervalSince(now)
        if remaining <= 0 {
            return "NOW"
        }
        if remaining < 5 * 60 {
            let totalSeconds = Int(ceil(remaining))
            let minutes = totalSeconds / 60
            let seconds = totalSeconds % 60
            return String(format: "%02d:%02d", minutes, seconds)
        }
        let minutes = Int(ceil(remaining / 60))
        return "\(minutes)m"
    }
}

/// Manages `EKEventStore` access, background event fetching, `EKEventStoreChangedNotification`,
/// and the 15-minute pre-event alert timer.
@Observable
@MainActor
final class CalendarService {
    private let eventStore: EKEventStore

    init(eventStore: EKEventStore = EKEventStore()) {
        self.eventStore = eventStore
    }

    private(set) var authorizationStatus: EKAuthorizationStatus = EKEventStore.authorizationStatus(for: .event)
    private(set) var upcomingEvents: [CalendarEventItem] = []
    private(set) var activeAlertEvent: CalendarEventItem?
    private(set) var now: Date = Date()

    private var allTodayEvents: [CalendarEventItem] = []
    private var dismissedAlertEventIDs: Set<String> = []

    private var storeObserver: NSObjectProtocol?
    private var nextAlertTask: Task<Void, Never>?
    private var countdownTickTask: Task<Void, Never>?

    var onActiveAlertChanged: ((CalendarEventItem?) -> Void)?

    var hasFullAccess: Bool {
        authorizationStatus == .fullAccess
    }

    func start() {
        authorizationStatus = EKEventStore.authorizationStatus(for: .event)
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
        nextAlertTask?.cancel()
        nextAlertTask = nil
        countdownTickTask?.cancel()
        countdownTickTask = nil
    }

    func requestAccess() async {
        do {
            let granted = try await eventStore.requestFullAccessToEvents()
            authorizationStatus = EKEventStore.authorizationStatus(for: .event)
            if granted {
                refresh()
            }
        } catch {
            authorizationStatus = EKEventStore.authorizationStatus(for: .event)
        }
    }

    func refresh() {
        guard hasFullAccess else {
            allTodayEvents = []
            upcomingEvents = []
            updateActiveAlert(nil)
            return
        }

        let store = eventStore
        let fetchNow = Date()
        let endOfDay = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: fetchNow))
            ?? fetchNow.addingTimeInterval(24 * 60 * 60)

        Task.detached(priority: .userInitiated) {
            let predicate = store.predicateForEvents(withStart: fetchNow.addingTimeInterval(-3600), end: endOfDay, calendars: nil)
            let ekEvents = store.events(matching: predicate)
                .filter { $0.endDate > fetchNow }
                .sorted { $0.startDate < $1.startDate }

            let mapped: [CalendarEventItem] = ekEvents.map { event in
                let rgb = Self.extractRGB(from: event.calendar.cgColor)
                let meetingURL = MeetingURLParser.parse(
                    url: event.url,
                    location: event.location,
                    notes: event.notes
                )
                let baseID = event.eventIdentifier ?? UUID().uuidString
                let occurrenceID = "\(baseID)_\(Int(event.startDate.timeIntervalSince1970))"

                return CalendarEventItem(
                    id: occurrenceID,
                    title: event.title ?? "Untitled Event",
                    startDate: event.startDate,
                    endDate: event.endDate,
                    isAllDay: event.isAllDay,
                    calendarTitle: event.calendar.title,
                    colorRed: rgb.red,
                    colorGreen: rgb.green,
                    colorBlue: rgb.blue,
                    meetingURL: meetingURL
                )
            }

            await MainActor.run { [weak self] in
                guard let self else { return }
                self.allTodayEvents = mapped
                self.upcomingEvents = Array(mapped.filter { !$0.isAllDay }.prefix(3))
                self.recomputeAlertState()
            }
        }
    }

    func dismissActiveAlert() {
        guard let active = activeAlertEvent else { return }
        dismissedAlertEventIDs.insert(active.id)
        recomputeAlertState()
    }

    func openCalendarPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars") {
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

    private func recomputeAlertState() {
        let currentNow = Date()
        now = currentNow

        let nextAlert = AlertScheduler.activeAlertEvent(
            from: allTodayEvents,
            now: currentNow,
            dismissedEventIDs: dismissedAlertEventIDs
        )
        updateActiveAlert(nextAlert)
        scheduleNextAlertTimer(now: currentNow)
    }

    private func updateActiveAlert(_ newAlert: CalendarEventItem?) {
        let changed = activeAlertEvent != newAlert
        activeAlertEvent = newAlert

        if newAlert != nil {
            startCountdownTickIfNeeded()
        } else {
            countdownTickTask?.cancel()
            countdownTickTask = nil
        }

        if changed {
            onActiveAlertChanged?(newAlert)
        }
    }

    private func scheduleNextAlertTimer(now currentNow: Date) {
        nextAlertTask?.cancel()
        nextAlertTask = nil

        guard let fireDate = AlertScheduler.nextAlertTriggerDate(
            from: allTodayEvents,
            now: currentNow,
            dismissedEventIDs: dismissedAlertEventIDs
        ) else {
            return
        }

        let delay = max(1, fireDate.timeIntervalSince(currentNow))
        nextAlertTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            self?.recomputeAlertState()
        }
    }

    private func startCountdownTickIfNeeded() {
        guard countdownTickTask == nil else { return }
        countdownTickTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self else { break }
                self.now = Date()
                // Re-evaluate in case the active event just ended.
                if let active = self.activeAlertEvent, active.endDate <= self.now {
                    self.refresh()
                }
            }
        }
    }

    private nonisolated static func extractRGB(from cgColor: CGColor?) -> (red: Double, green: Double, blue: Double) {
        guard let cgColor,
              let srgb = CGColorSpace(name: CGColorSpace.sRGB),
              let converted = cgColor.converted(to: srgb, intent: .defaultIntent, options: nil),
              let components = converted.components,
              components.count >= 3 else {
            return (0.35, 0.65, 1.0)
        }
        return (Double(components[0]), Double(components[1]), Double(components[2]))
    }
}
