import XCTest
@testable import Ledge

final class NowPlayingServiceTests: XCTestCase {
    func testParsesAppleMusicPlayingNotification() {
        let userInfo: [AnyHashable: Any] = [
            "Player State": "Playing",
            "Name": "Nights",
            "Artist": "Frank Ocean",
            "Album": "Blonde",
            "Total Time": 307_000
        ]

        let parsed = NowPlayingPayloadParser.parse(
            notificationName: NowPlayingPayloadParser.appleMusicNotification,
            userInfo: userInfo
        )

        XCTAssertEqual(parsed?.state, .playing)
        XCTAssertEqual(parsed?.track?.title, "Nights")
        XCTAssertEqual(parsed?.track?.artist, "Frank Ocean")
        XCTAssertEqual(parsed?.track?.source, .appleMusic)
        XCTAssertEqual(parsed?.track?.duration ?? 0, 307, accuracy: 0.1)
    }

    func testParsesSpotifyPlayingNotification() {
        let userInfo: [AnyHashable: Any] = [
            "Player State": "Playing",
            "Name": "Midnight City",
            "Artist": "M83",
            "Album": "Hurry Up, We're Dreaming",
            "Duration": 243.0
        ]

        let parsed = NowPlayingPayloadParser.parse(
            notificationName: NowPlayingPayloadParser.spotifyNotification,
            userInfo: userInfo
        )

        XCTAssertEqual(parsed?.state, .playing)
        XCTAssertEqual(parsed?.track?.title, "Midnight City")
        XCTAssertEqual(parsed?.track?.source, .spotify)
        XCTAssertEqual(parsed?.track?.duration ?? 0, 243, accuracy: 0.1)
    }

    func testStrictVisibilityHidesTrackWhenPausedOrStopped() {
        let pausedInfo: [AnyHashable: Any] = [
            "Player State": "Paused",
            "Name": "Nights",
            "Artist": "Frank Ocean"
        ]
        let paused = NowPlayingPayloadParser.parse(
            notificationName: NowPlayingPayloadParser.appleMusicNotification,
            userInfo: pausedInfo
        )
        XCTAssertEqual(paused?.state, .paused)
        XCTAssertNil(paused?.track)

        let stoppedInfo: [AnyHashable: Any] = [
            "Player State": "Stopped",
            "Name": "Nights"
        ]
        let stopped = NowPlayingPayloadParser.parse(
            notificationName: NowPlayingPayloadParser.spotifyNotification,
            userInfo: stoppedInfo
        )
        XCTAssertEqual(stopped?.state, .stopped)
        XCTAssertNil(stopped?.track)
    }

    @MainActor
    func testInitialServiceStateHasNoTrack() {
        let service = NowPlayingService()
        XCTAssertEqual(service.playbackState, .stopped)
        XCTAssertNil(service.activeTrack)
        XCTAssertNil(service.prioritySummary)
    }
}
