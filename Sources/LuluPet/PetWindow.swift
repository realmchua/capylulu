import AppKit

/// Floating, always-on-top pet window.
///
/// The window itself accepts mouse events, but `PetView.hitTest` only
/// claims points that land on Lulu's opaque pixels — everywhere else the
/// click passes straight through to the app below, so she stays
/// effectively click-through while still being draggable by her body
/// (YIERBUBU-style drag-to-move, added 18 Dec 2026).
final class PetWindow: NSPanel {
    init(contentView: NSView) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 280, height: 280),
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered,
                   defer: false)
        self.contentView = contentView
        isFloatingPanel = true
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = false // PetView.hitTest decides per-pixel instead
        isMovableByWindowBackground = false // dragging starts only on Lulu herself
    }
}
