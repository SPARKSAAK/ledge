import XCTest
@testable import Ledge

final class AlertSchedulerTests: XCTestCase {
    private func makeEvent(
        id: String,
        title: String = "Sync",
        startOffset: TimeInterval,
        duration: TimeInterval = 1800,
        isAllDay: Bool = false,
        now: Date
    ) -> CalendarEventItem {
        let start = now.addingTimeInterval(startOffset)
        return CalendarEventItem(
            id: id,
            title: title,
            startDate: start,
            endDate: start.addingTimeInterval(duration),
            isAllDay: isAllDay,
            calendarTitle: "Work",
            colorRed: 0.2,
            colorGreen: 0.6,
            colorBlue: 1.0,
            meetingURL: nil
        )
    }

    func testSelectsEventWithinFifteenMinuteWindow() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let soon = makeEvent(id: "soon", startOffset: 14 * 60, now: now)
        let later = makeEvent(id: "later", startOffset: 45 * 60, now: now)
        let allDay = makeEvent(id: "allday", startOffset: 5 * 60, isAllDay: true, now: now)

        let active = AlertScheduler.activeAlertEvent(
            from: [allDay, later, soon],
            now: now,
            dismissedEventIDs: []
        )
        XCTAssertEqual(active?.id, "soon")
    }

    func testExcludesDismissedAndEndedEvents() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let dismissed = makeEvent(id: "dismissed", startOffset: 5 * 60, now: now)
        let ended = makeEvent(id: "ended", startOffset: -3600, duration: 1800, now: now)
        let valid = makeEvent(id: "valid", startOffset: 10 * 60, now: now)

        let active = AlertScheduler.activeAlertEvent(
            from: [ended, dismissed, valid],
            now: now,
            dismissedEventIDs: ["dismissed"]
        )
        XCTAssertEqual(active?.id, "valid")
    }

    func testComputesNextAlertTriggerDate() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let futureEvent = makeEvent(id: "future", startOffset: 45 * 60, now: now)

        let trigger = AlertScheduler.nextAlertTriggerDate(
            from: [futureEvent],
            now: now,
            dismissedEventIDs: []
        )
        XCTAssertEqual(trigger, now.addingTimeInterval(30 * 60))
    }

    func testFormatsCountdownProperly() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        XCTAssertEqual(AlertScheduler.formattedCountdown(to: now.addingTimeInterval(14 * 60), now: now), "14m")
        XCTAssertEqual(AlertScheduler.formattedCountdown(to: now.addingTimeInterval(135), now: now), "02:15")
        XCTAssertEqual(AlertScheduler.formattedCountdown(to: now.addingTimeInterval(-30), now: now), "NOW")
    }
}
