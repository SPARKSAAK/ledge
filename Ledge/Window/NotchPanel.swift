import AppKit

/// Borderless, non-activating floating panel that renders above the macOS menu bar
/// without stealing focus from the active application.
final class NotchPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        collectionBehavior = [
            .canJoinAllSpaces,
            .stationary,
            .ignoresCycle,
            .fullScreenAuxiliary
        ]

        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        isMovable = false
        isMovableByWindowBackground = false
        hidesOnDeactivate = false
        acceptsMouseMovedEvents = true
        ignoresMouseEvents = false
    }

    /// Temporarily enabled when the user clicks the inline `+ Add to-do` field.
    var allowsKeyWindowFocus: Bool = false

    override var canBecomeKey: Bool { allowsKeyWindowFocus }
    override var canBecomeMain: Bool { false }
}
