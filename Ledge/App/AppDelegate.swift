import AppKit
import EventKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let sharedEventStore = EKEventStore()
    let coordinator = NotchCoordinator()
    lazy var calendarService = CalendarService(eventStore: sharedEventStore)
    lazy var todoService = TodoService(eventStore: sharedEventStore)
    let nowPlayingService = NowPlayingService()
    private var windowController: NotchWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        calendarService.onActiveAlertChanged = { [weak coordinator] alert in
            coordinator?.updateCalendarAlert(alert)
        }
        todoService.onDueAlertChanged = { [weak coordinator] item in
            coordinator?.updateTodoAlert(item)
        }
        nowPlayingService.onStateChanged = { [weak coordinator] track in
            coordinator?.updateNowPlaying(track)
        }

        calendarService.start()
        todoService.start()
        nowPlayingService.start()

        let controller = NotchWindowController(
            coordinator: coordinator,
            calendarService: calendarService,
            todoService: todoService,
            nowPlayingService: nowPlayingService
        )
        controller.show()
        self.windowController = controller
    }

    func applicationWillTerminate(_ notification: Notification) {
        calendarService.teardown()
        todoService.teardown()
        nowPlayingService.teardown()
        windowController?.teardown()
    }
}
