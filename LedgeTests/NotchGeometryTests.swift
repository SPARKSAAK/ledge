import XCTest
@testable import Ledge

final class NotchGeometryTests: XCTestCase {
    func testNotchedDisplayMetricsUsesAuxiliaryAreas() {
        let screenFrame = CGRect(x: 0, y: 0, width: 1512, height: 982)
        let leftAux = CGRect(x: 0, y: 945, width: 660, height: 37)
        let rightAux = CGRect(x: 852, y: 945, width: 660, height: 37)

        let metrics = NotchDisplayMetrics.resolve(
            screenFrame: screenFrame,
            safeAreaTop: 37,
            auxiliaryTopLeft: leftAux,
            auxiliaryTopRight: rightAux
        )

        XCTAssertFalse(metrics.isFloatingPill)
        XCTAssertEqual(metrics.notchWidth, 192)
        XCTAssertEqual(metrics.notchHeight, 37)
        XCTAssertEqual(metrics.topInset, 0)
    }

    func testNonNotchDisplayFallsBackToFloatingPill() {
        let screenFrame = CGRect(x: 0, y: 0, width: 2560, height: 1440)

        let metrics = NotchDisplayMetrics.resolve(
            screenFrame: screenFrame,
            safeAreaTop: 0,
            auxiliaryTopLeft: nil,
            auxiliaryTopRight: nil
        )

        XCTAssertTrue(metrics.isFloatingPill)
        XCTAssertEqual(metrics.topInset, 6)
        XCTAssertEqual(metrics.contentSize(for: .expanded), CGSize(width: 400, height: 220))
        XCTAssertGreaterThan(
            metrics.contentSize(for: .expanded, hasActiveAlert: true, upcomingCount: 3, todoCount: 4).height,
            220
        )
    }

    func testNotchShapeGeneratesNonEmptyPathForNotchAndPill() {
        let notchPath = NotchShape(earRadius: 7, bottomCornerRadius: 20, isFloatingPill: false)
            .path(in: CGRect(x: 0, y: 0, width: 400, height: 220))
        XCTAssertFalse(notchPath.isEmpty)

        let pillPath = NotchShape(earRadius: 0, bottomCornerRadius: 16, isFloatingPill: true)
            .path(in: CGRect(x: 0, y: 0, width: 400, height: 220))
        XCTAssertFalse(pillPath.isEmpty)
    }

    @MainActor
    func testCoordinatorToggleAndHoverDebounce() async throws {
        let coordinator = NotchCoordinator(
            hoverEnterDelay: .milliseconds(30),
            hoverExitDelay: .milliseconds(30)
        )

        XCTAssertEqual(coordinator.state, .idle)

        coordinator.toggleExpanded()
        XCTAssertEqual(coordinator.state, .expanded)

        coordinator.toggleExpanded()
        XCTAssertEqual(coordinator.state, .idle)

        coordinator.setState(.wingAlert)
        XCTAssertEqual(coordinator.state, .wingAlert)
        XCTAssertTrue(coordinator.hasPlaceholderWingAlert)

        coordinator.handleHoverChanged(true)
        try await Task.sleep(for: .milliseconds(80))
        XCTAssertEqual(coordinator.state, .expanded)

        coordinator.handleHoverChanged(false)
        try await Task.sleep(for: .milliseconds(80))
        XCTAssertEqual(coordinator.state, .wingAlert)
    }
}
