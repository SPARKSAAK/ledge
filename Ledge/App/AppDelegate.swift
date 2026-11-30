import AppKit
import EventKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let sharedEventStore = EKEventStore()
    let coordinator = NotchCoordinator()
    lazy var calendarService = CalendarService(eventStore: sharedEventStore)
    lazy var todoService = TodoService(eventStore: sharedEventStore)
    private var windowController: NotchWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        calendarService.onActiveAlertChanged = { [weak coordinator] alert in
            coordinator?.updateCalendarAlert(alert)
        }
        todoService.onDueAlertChanged = { [weak coordinator] item in
            coordinator?.updateTodoAlert(item)
        }

        calendarService.start()
        todoService.start()

        let controller = NotchWindowController(
            coordinator: coordinator,
            calendarService: calendarService,
            todoService: todoService
        )
        controller.show()
        self.windowController = controller
    }

    func applicationWillTerminate(_ notification: Notification) {
        calendarService.teardown()
        todoService.teardown()
        windowController?.teardown()
    }
}
