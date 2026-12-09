import AppKit

/// Convert recorded mouse events without reading the current pointer position.
enum PopupMouseEvent {
    /// All mouse buttons can dismiss a popup or cancel a pending capture.
    static let monitoredMouseDowns: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]

    /// Return the event position in AppKit screen coordinates.
    static func screenPoint(for event: NSEvent) -> NSPoint {
        // Global monitor events have no local window and already use screen coordinates.
        event.window?.convertPoint(toScreen: event.locationInWindow) ?? event.locationInWindow
    }
}
