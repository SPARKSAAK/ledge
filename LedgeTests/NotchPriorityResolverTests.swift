import XCTest
@testable import Ledge

final class NotchPriorityResolverTests: XCTestCase {
    private let sampleEvent = CalendarEventItem(
        id: "evt-1",
        title: "Design Review",
        startDate: Date().addingTimeInterval(600),
        endDate: Date().addingTimeInterval(2400),
        isAllDay: false,
        calendarTitle: "Work",
        colorRed: 0.2,
        colorGreen: 0.6,
        colorBlue: 1.0,
        meetingURL: nil
    )

    private let sampleTodo = TodoItem(
        id: "todo-1",
        title: "Submit expense report",
        dueDate: Date().addingTimeInterval(-600),
        hasExplicitTime: true,
        isCompleted: false,
        isOverdue: true,
        isDueToday: true
    )

    private let sampleNowPlaying = NowPlayingSummary(
        title: "Midnight City",
        artist: "M83"
    )

    func testCalendarAlertWinsOverTodoAndNowPlaying() {
        let result = NotchPriorityResolver.resolve(
            calendarAlert: sampleEvent,
            todoAlert: sampleTodo,
            nowPlaying: sampleNowPlaying
        )
        XCTAssertEqual(result, .calendarAlert(sampleEvent))
    }

    func testDueTodoWinsOverNowPlayingWhenNoCalendarAlert() {
        let result = NotchPriorityResolver.resolve(
            calendarAlert: nil,
            todoAlert: sampleTodo,
            nowPlaying: sampleNowPlaying
        )
        XCTAssertEqual(result, .todoAlert(sampleTodo))
    }

    func testNowPlayingShownOnlyWhenNoCalendarOrTodoAlert() {
        let result = NotchPriorityResolver.resolve(
            calendarAlert: nil,
            todoAlert: nil,
            nowPlaying: sampleNowPlaying
        )
        XCTAssertEqual(result, .nowPlaying(sampleNowPlaying))
    }

    func testReturnsNoneWhenAllSourcesEmpty() {
        let result = NotchPriorityResolver.resolve(
            calendarAlert: nil,
            todoAlert: nil,
            nowPlaying: nil
        )
        XCTAssertEqual(result, .none)
    }
}
