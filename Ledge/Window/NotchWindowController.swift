import AppKit
import SwiftUI

/// Display metrics resolved from `NSScreen` safe area and auxiliary top areas.
struct NotchDisplayMetrics: Equatable {
    let screenFrame: CGRect
    let notchWidth: CGFloat
    let notchHeight: CGFloat
    let isFloatingPill: Bool
    let topInset: CGFloat

    static let defaultFallback = NotchDisplayMetrics(
        screenFrame: CGRect(x: 0, y: 0, width: 1440, height: 900),
        notchWidth: 180,
        notchHeight: 32,
        isFloatingPill: true,
        topInset: 6
    )

    static func resolve(from screen: NSScreen) -> NotchDisplayMetrics {
        resolve(
            screenFrame: screen.frame,
            safeAreaTop: screen.safeAreaInsets.top,
            auxiliaryTopLeft: screen.auxiliaryTopLeftArea,
            auxiliaryTopRight: screen.auxiliaryTopRightArea
        )
    }

    static func resolve(
        screenFrame: CGRect,
        safeAreaTop: CGFloat,
        auxiliaryTopLeft: CGRect?,
        auxiliaryTopRight: CGRect?
    ) -> NotchDisplayMetrics {
        if safeAreaTop > 0 {
            let leftWidth = auxiliaryTopLeft?.width ?? 0
            let rightWidth = auxiliaryTopRight?.width ?? 0
            let computedWidth: CGFloat
            if leftWidth > 0, rightWidth > 0 {
                computedWidth = max(140, screenFrame.width - leftWidth - rightWidth)
            } else {
                computedWidth = 180
            }

            return NotchDisplayMetrics(
                screenFrame: screenFrame,
                notchWidth: computedWidth,
                notchHeight: safeAreaTop,
                isFloatingPill: false,
                topInset: 0
            )
        }

        return NotchDisplayMetrics(
            screenFrame: screenFrame,
            notchWidth: 180,
            notchHeight: 32,
            isFloatingPill: true,
            topInset: 6
        )
    }

    /// Returns the rendered notch/tray size for a given state.
    func contentSize(
        for state: NotchCoordinator.NotchState,
        hasActiveAlert: Bool = false,
        upcomingCount: Int = 0,
        todoCount: Int = 0,
        hasNowPlaying: Bool = false
    ) -> CGSize {
        switch state {
        case .idle:
            if isFloatingPill {
                return CGSize(width: 48, height: 6)
            }
            return CGSize(width: notchWidth, height: notchHeight)
        case .wingAlert:
            if isFloatingPill {
                return CGSize(width: 260, height: 32)
            }
            return CGSize(width: notchWidth + 196, height: notchHeight)
        case .expanded:
            let topOffset: CGFloat = isFloatingPill ? 2 : max(16, notchHeight - 10)
            let alertHeight: CGFloat = hasActiveAlert ? 58 : 0
            let calRowsHeight: CGFloat = CGFloat(max(1, min(3, upcomingCount))) * 28
            let todoRowsHeight: CGFloat = CGFloat(max(1, min(4, todoCount))) * 26
            let todoSectionChrome: CGFloat = 68
            let nowPlayingHeight: CGFloat = hasNowPlaying ? 58 : 0
            let totalHeight = min(
                360,
                max(220, topOffset + 96 + alertHeight + calRowsHeight + todoSectionChrome + todoRowsHeight + nowPlayingHeight)
            )
            return CGSize(width: 400, height: totalHeight)
        }
    }

    /// Returns the hover trigger size (slightly more forgiving for the slim floating pill handle).
    func hoverTriggerSize(for state: NotchCoordinator.NotchState) -> CGSize {
        if isFloatingPill && state == .idle {
            return CGSize(width: 84, height: 24)
        }
        return contentSize(for: state)
    }
}

/// Custom flipped container view that limits hit-testing strictly to the active rendered notch rect,
/// allowing clicks in transparent regions to pass straight through to underlying apps.
final class NotchHostingContainerView: NSView {
    var activeHitRectProvider: (() -> CGRect)?

    override var isFlipped: Bool { true }

    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let activeRect = activeHitRectProvider?(), activeRect.contains(point) else {
            return nil
        }
        return super.hitTest(point)
    }
}

/// Manages the `NotchPanel`, screen parameter changes, dynamic hit-testing, and global hover detection.
@MainActor
final class NotchWindowController {
    static let maxPanelSize = CGSize(width: 460, height: 380)

    private let coordinator: NotchCoordinator
    private let calendarService: CalendarService
    private let todoService: TodoService
    private let nowPlayingService: NowPlayingService
    private let panel: NotchPanel
    private let containerView: NotchHostingContainerView
    private var hostingView: NSHostingView<NotchContainerView>?

    private(set) var currentMetrics: NotchDisplayMetrics = .defaultFallback

    private var screenObserver: NSObjectProtocol?
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?

    init(
        coordinator: NotchCoordinator,
        calendarService: CalendarService,
        todoService: TodoService,
        nowPlayingService: NowPlayingService
    ) {
        self.coordinator = coordinator
        self.calendarService = calendarService
        self.todoService = todoService
        self.nowPlayingService = nowPlayingService
        self.panel = NotchPanel(
            contentRect: CGRect(origin: .zero, size: Self.maxPanelSize)
        )
        self.containerView = NotchHostingContainerView(
            frame: CGRect(origin: .zero, size: Self.maxPanelSize)
        )

        self.containerView.activeHitRectProvider = { [weak self] in
            self?.activeRect(useHoverPadding: false) ?? .zero
        }

        setupHostingView()
        repositionPanel()
        installScreenObserver()
        installMouseMonitors()
    }

    func show() {
        panel.orderFrontRegardless()
    }

    /// Temporarily grants or revokes key-window focus for the inline `+ Add to-do` input.
    func setAllowsKeyFocus(_ allow: Bool) {
        panel.allowsKeyWindowFocus = allow
        coordinator.isEditingTodo = allow
        if allow {
            NSApp.activate(ignoringOtherApps: true)
            panel.makeKeyAndOrderFront(nil)
        } else {
            panel.resignKey()
        }
    }

    func teardown() {
        if let screenObserver {
            NotificationCenter.default.removeObserver(screenObserver)
            self.screenObserver = nil
        }
        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
            self.globalMouseMonitor = nil
        }
        if let localMouseMonitor {
            NSEvent.removeMonitor(localMouseMonitor)
            self.localMouseMonitor = nil
        }
        panel.close()
    }

    func repositionPanel() {
        let preferredScreen = Self.selectPreferredScreen()
        if let preferredScreen {
            currentMetrics = NotchDisplayMetrics.resolve(from: preferredScreen)
        } else {
            currentMetrics = .defaultFallback
        }

        let origin = CGPoint(
            x: currentMetrics.screenFrame.midX - Self.maxPanelSize.width / 2,
            y: currentMetrics.screenFrame.maxY - Self.maxPanelSize.height
        )
        panel.setFrame(CGRect(origin: origin, size: Self.maxPanelSize), display: true)
        updateHostingRootView()
    }

    static func selectPreferredScreen(from screens: [NSScreen] = NSScreen.screens) -> NSScreen? {
        if let notched = screens.first(where: { $0.safeAreaInsets.top > 0 }) {
            return notched
        }
        return NSScreen.main ?? screens.first
    }

    private func setupHostingView() {
        let rootView = NotchContainerView(
            coordinator: coordinator,
            calendarService: calendarService,
            todoService: todoService,
            nowPlayingService: nowPlayingService,
            metrics: currentMetrics,
            onKeyFocusChange: { [weak self] allow in
                self?.setAllowsKeyFocus(allow)
            }
        )
        let hosting = NSHostingView(rootView: rootView)
        hosting.frame = containerView.bounds
        hosting.autoresizingMask = [.width, .height]
        containerView.addSubview(hosting)
        panel.contentView = containerView
        self.hostingView = hosting
    }

    private func updateHostingRootView() {
        hostingView?.rootView = NotchContainerView(
            coordinator: coordinator,
            calendarService: calendarService,
            todoService: todoService,
            nowPlayingService: nowPlayingService,
            metrics: currentMetrics,
            onKeyFocusChange: { [weak self] allow in
                self?.setAllowsKeyFocus(allow)
            }
        )
    }

    private func installScreenObserver() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.repositionPanel()
            }
        }
    }

    private func installMouseMonitors() {
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.evaluatePointerLocation()
            }
        }

        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: .mouseMoved) { [weak self] event in
            Task { @MainActor [weak self] in
                self?.evaluatePointerLocation()
            }
            return event
        }
    }

    private func evaluatePointerLocation() {
        let screenPoint = NSEvent.mouseLocation
        let windowPoint = panel.convertPoint(fromScreen: screenPoint)
        let viewPoint = containerView.convert(windowPoint, from: nil)
        let triggerRect = activeRect(useHoverPadding: true)
        coordinator.handleHoverChanged(triggerRect.contains(viewPoint))
    }

    private func activeRect(useHoverPadding: Bool) -> CGRect {
        let size: CGSize
        if useHoverPadding {
            if currentMetrics.isFloatingPill && coordinator.state == .idle {
                size = currentMetrics.hoverTriggerSize(for: .idle)
            } else {
                size = currentMetrics.contentSize(
                    for: coordinator.state,
                    hasActiveAlert: calendarService.activeAlertEvent != nil,
                    upcomingCount: calendarService.upcomingEvents.count,
                    todoCount: todoService.items.count,
                    hasNowPlaying: nowPlayingService.playbackState == .playing && nowPlayingService.activeTrack != nil
                )
            }
        } else {
            size = currentMetrics.contentSize(
                for: coordinator.state,
                hasActiveAlert: calendarService.activeAlertEvent != nil,
                upcomingCount: calendarService.upcomingEvents.count,
                todoCount: todoService.items.count,
                hasNowPlaying: nowPlayingService.playbackState == .playing && nowPlayingService.activeTrack != nil
            )
        }

        let originX = (Self.maxPanelSize.width - size.width) / 2
        let originY = currentMetrics.topInset
        return CGRect(x: originX, y: originY, width: size.width, height: size.height)
    }
}
