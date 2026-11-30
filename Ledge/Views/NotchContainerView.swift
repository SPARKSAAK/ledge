import SwiftUI

/// Root SwiftUI surface hosted inside `NotchPanel`.
/// Renders the pure `#000000` `NotchShape` with spring physics and state-driven content.
struct NotchContainerView: View {
    @Bindable var coordinator: NotchCoordinator
    let calendarService: CalendarService
    let todoService: TodoService
    let nowPlayingService: NowPlayingService
    let metrics: NotchDisplayMetrics
    let onKeyFocusChange: (Bool) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var hasNowPlaying: Bool {
        nowPlayingService.playbackState == .playing && nowPlayingService.activeTrack != nil
    }

    private var currentSize: CGSize {
        metrics.contentSize(
            for: coordinator.state,
            hasActiveAlert: calendarService.activeAlertEvent != nil,
            upcomingCount: calendarService.upcomingEvents.count,
            todoCount: todoService.items.count,
            hasNowPlaying: hasNowPlaying
        )
    }

    private var earRadius: CGFloat {
        metrics.isFloatingPill ? 0 : 7
    }

    private var bottomCornerRadius: CGFloat {
        if metrics.isFloatingPill {
            return coordinator.state == .idle ? 3 : 16
        }
        return coordinator.state == .expanded ? 20 : 10
    }

    private var transitionAnimation: Animation {
        reduceMotion
            ? .easeOut(duration: 0.18)
            : .spring(response: 0.34, dampingFraction: 0.82)
    }

    private var shape: NotchShape {
        NotchShape(
            earRadius: earRadius,
            bottomCornerRadius: bottomCornerRadius,
            isFloatingPill: metrics.isFloatingPill
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                shape
                    .fill(Color.black)

                if coordinator.state == .expanded {
                    shape
                        .stroke(Color.white.opacity(0.08), lineWidth: 0.5)
                }

                contentForCurrentState
                    .clipShape(shape)
            }
            .frame(width: currentSize.width, height: currentSize.height)
            .shadow(
                color: coordinator.state == .expanded ? Color.black.opacity(0.45) : .clear,
                radius: coordinator.state == .expanded ? 18 : 0,
                x: 0,
                y: coordinator.state == .expanded ? 8 : 0
            )
            .contentShape(shape)
            .onTapGesture {
                guard !coordinator.isEditingTodo else { return }
                coordinator.toggleExpanded()
            }
            .padding(.top, metrics.topInset)

            Spacer(minLength: 0)
        }
        .frame(
            width: NotchWindowController.maxPanelSize.width,
            height: NotchWindowController.maxPanelSize.height,
            alignment: .top
        )
        .animation(transitionAnimation, value: coordinator.state)
        .animation(transitionAnimation, value: calendarService.activeAlertEvent != nil)
        .animation(transitionAnimation, value: todoService.items.count)
        .animation(.easeOut(duration: 0.25), value: hasNowPlaying)
    }

    @ViewBuilder
    private var contentForCurrentState: some View {
        switch coordinator.state {
        case .idle:
            Color.clear
        case .wingAlert:
            ClosedWingView(
                calendarService: calendarService,
                todoService: todoService,
                nowPlayingService: nowPlayingService,
                metrics: metrics
            )
            .transition(.opacity)
        case .expanded:
            ExpandedTrayView(
                coordinator: coordinator,
                calendarService: calendarService,
                todoService: todoService,
                nowPlayingService: nowPlayingService,
                metrics: metrics,
                onKeyFocusChange: onKeyFocusChange
            )
            .transition(.opacity)
        }
    }
}
