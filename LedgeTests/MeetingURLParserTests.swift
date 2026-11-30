import XCTest
@testable import Ledge

final class MeetingURLParserTests: XCTestCase {
    func testParsesSupportedProviders() {
        let providers = [
            "https://us02web.zoom.us/j/1234567890",
            "https://meet.google.com/abc-defg-hij",
            "https://teams.microsoft.com/l/meetup-join/19%3ameeting_123",
            "https://facetime.apple.com/join#v=1&p=abc",
            "https://company.webex.com/meet/alex"
        ]

        for link in providers {
            let parsed = MeetingURLParser.parse(url: nil, location: link, notes: nil)
            XCTAssertEqual(parsed?.absoluteString, link, "Failed to parse \(link)")
        }
    }

    func testRespectsPriorityOrderURLOverLocationOverNotes() {
        let primaryURL = URL(string: "https://meet.google.com/primary-url")!
        let locationText = "Room 4B or https://zoom.us/j/999888777"
        let notesText = "Backup: https://company.webex.com/meet/backup"

        let fromURL = MeetingURLParser.parse(url: primaryURL, location: locationText, notes: notesText)
        XCTAssertEqual(fromURL, primaryURL)

        let nonMeetingURL = URL(string: "https://calendar.example.com/event/42")!
        let fromLocation = MeetingURLParser.parse(url: nonMeetingURL, location: locationText, notes: notesText)
        XCTAssertEqual(fromLocation?.absoluteString, "https://zoom.us/j/999888777")

        let fromNotes = MeetingURLParser.parse(url: nil, location: "Conference Room A", notes: notesText)
        XCTAssertEqual(fromNotes?.absoluteString, "https://company.webex.com/meet/backup")
    }

    func testReturnsNilForNonMeetingLinks() {
        let parsed = MeetingURLParser.parse(
            url: URL(string: "https://example.com/agenda"),
            location: "Building 2, Floor 3",
            notes: "See https://docs.example.com/notes for details"
        )
        XCTAssertNil(parsed)
    }
}
