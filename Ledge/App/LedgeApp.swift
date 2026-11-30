import SwiftUI

@main
struct LedgeApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra("Ledge", systemImage: "menubar.rectangle") {
            let coordinator = appDelegate.coordinator
            let calendarService = appDelegate.calendarService

            Button("Toggle Tray") {
                coordinator.toggleExpanded()
            }

            Button("Refresh Calendar") {
                calendarService.refresh()
            }

            Divider()

            Button("Idle (.idle)") {
                coordinator.setState(.idle)
            }
            Button("Wing Alert (.wingAlert)") {
                coordinator.setState(.wingAlert)
            }
            Button("Expanded (.expanded)") {
                coordinator.setState(.expanded)
            }

            Divider()

            Button("Quit Ledge") {
                NSApp.terminate(nil)
            }
            .keyboardShortcut("q")
        }
    }
}
