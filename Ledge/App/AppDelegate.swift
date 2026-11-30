import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let coordinator = NotchCoordinator()
    let calendarService = CalendarService()
    private var windowController: NotchWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        calendarService.onActiveAlertChanged = { [weak coordinator] alert in
            coordinator?.updateCalendarAlert(alert)
        }
        calendarService.start()

        let controller = NotchWindowController(
            coordinator: coordinator,
            calendarService: calendarService
        )
        controller.show()
        self.windowController = controller
    }

    func applicationWillTerminate(_ notification: Notification) {
        calendarService.teardown()
        windowController?.teardown()
    }
}
