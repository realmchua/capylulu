import AppKit
import CoreGraphics

/// Input triggers for the animation. At Realm's request (18 Dec 2026) a
/// key event also carries a display label — the letter on the key, or a
/// name like "Space" — used ONLY to draw the floating keycap on screen,
/// the way the cat pet in his video does. The label lives in memory for
/// under a second while it floats and fades; it is never stored, logged,
/// written to disk, or sent anywhere. The app has no networking code.
enum PetInputEvent {
    case keyDown(label: String)
    case mouseMoved(dx: Double, dy: Double) // deltas drive Lulu's lean
    case mouseClicked(label: String)
}

final class InputMonitor {
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private let onEvent: (PetInputEvent) -> Void

    init(onEvent: @escaping (PetInputEvent) -> Void) { self.onEvent = onEvent }

    /// Names for keys that have no printable character.
    private static let specialKeyNames: [Int: String] = [
        36: "Return", 48: "Tab", 49: "Space", 51: "Delete", 53: "Esc",
        117: "Del", 115: "Home", 119: "End", 116: "PgUp", 121: "PgDn",
        123: "←", 124: "→", 125: "↓", 126: "↑",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6",
        98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12",
    ]

    /// Display label for one key event, resolved in memory only.
    private static func keyLabel(for event: CGEvent) -> String {
        let keyCode = Int(event.getIntegerValueField(.keyboardEventKeycode))
        if let special = specialKeyNames[keyCode] { return special }
        if let nsEvent = NSEvent(cgEvent: event),
           let chars = nsEvent.charactersIgnoringModifiers,
           let first = chars.first,
           first.isLetter || first.isNumber || ".,/'-=[]\\;`".contains(first) {
            return String(first).uppercased()
        }
        return "•"
    }

    func start() {
        guard eventTap == nil else { return }

        // Proper permission flow: ask the system to prompt for Input Monitoring.
        // If already granted this returns true silently; if denied, macOS shows
        // LuluPet in System Settings > Privacy & Security > Input Monitoring.
        if !CGPreflightListenEventAccess() {
            _ = CGRequestListenEventAccess()
        }

        let mask: CGEventMask =
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.mouseMoved.rawValue) |
            (1 << CGEventType.leftMouseDown.rawValue) |
            (1 << CGEventType.rightMouseDown.rawValue) |
            (1 << CGEventType.otherMouseDown.rawValue)

        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            guard let userInfo else { return nil }
            let monitor = Unmanaged<InputMonitor>.fromOpaque(userInfo).takeUnretainedValue()
            switch type {
            case .keyDown:
                monitor.onEvent(.keyDown(label: InputMonitor.keyLabel(for: event)))
            case .mouseMoved:
                monitor.onEvent(.mouseMoved(
                    dx: event.getDoubleValueField(.mouseEventDeltaX),
                    dy: event.getDoubleValueField(.mouseEventDeltaY)))
            case .leftMouseDown:
                monitor.onEvent(.mouseClicked(label: "Left click"))
            case .rightMouseDown:
                monitor.onEvent(.mouseClicked(label: "Right click"))
            case .otherMouseDown:
                monitor.onEvent(.mouseClicked(label: "Middle click"))
            case .tapDisabledByTimeout, .tapDisabledByUserInput:
                if let tap = monitor.eventTap { CGEvent.tapEnable(tap: tap, enable: true) }
            default: break
            }
            return nil // listen-only tap: events are never modified or blocked
        }

        guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap,
                                          place: .headInsertEventTap,
                                          options: .listenOnly,
                                          eventsOfInterest: mask,
                                          callback: callback,
                                          userInfo: Unmanaged.passUnretained(self).toOpaque()) else {
            // Tap creation fails when Input Monitoring is not granted yet.
            // The app keeps running (idle Lulu); sync begins once the user
            // grants permission and toggles Stop/Start Sync, or relaunches.
            return
        }
        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
    }

    func stop() {
        if let tap = eventTap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let source = runLoopSource { CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes) }
        eventTap = nil
        runLoopSource = nil
    }
}
