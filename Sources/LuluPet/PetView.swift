import AppKit

/// Lulu's state machine + drawing, using the agreed v1 frame set
/// (Resources/, generated 18 Dec 2026 — see docs/ART-FRAMES.md):
///
///   idle_open    eyes open, both paws resting on the keyboard
///   idle_blink   twin of idle_open — only her left eye closes
///   type_left    left paw pressed down on the keys
///   type_right   right paw pressed down on the keys
///   mouse_paw    right paw resting on the mouse (centre)
///   mouse_left   paw + mouse slid left, mouse in front of keyboard corner
///   mouse_right  paw + mouse slid right
///   mouse_click  twin of mouse_paw — paw + mouse dipped (click)
///
/// Frames are full-window images on a shared 1600x1600 canvas with identical
/// character position, so swapping frames never shifts Lulu.
///
/// Drag-to-move (YIERBUBU-style, added 18 Dec 2026): `hitTest` samples the
/// current frame's alpha, so only Lulu's opaque pixels take the mouse —
/// transparent corners pass clicks through to the app below. A left-drag on
/// Lulu moves the window; the new position is reported via
/// `onPositionChanged` and remembered across launches. Right-click on Lulu
/// opens a small menu (Start/Stop Sync, Reset Position, Quit).
///
/// Floating labels (added 18 Dec 2026, Realm's request from his video of the
/// cat pet): each key press floats its letter up from the paw that pressed
/// it, and a click floats a "Left click" / "Right click" pill by the mouse.
/// Labels live in memory for 0.8 s and are never stored anywhere.
///
/// Paw slide (18 Dec 2026, Realm: "I want it to show the hand moving the
/// mouse like using the mouse" — the earlier whole-character lean was
/// explicitly not what he meant and is removed): horizontal mouse travel
/// accumulates into `pawOffset`; past a threshold the frame swaps to
/// mouse_left / mouse_right so the paw and mouse visibly slide together,
/// and the offset springs back to centre when the mouse stops. Only the
/// paw moves — Lulu herself never leans or squashes.
final class PetView: NSView {
    private enum State { case idle, typing, mouseHover, mouseClick }

    private struct FloatingLabel {
        let text: String
        let startedAt: TimeInterval
        let centerX: CGFloat
        let baseY: CGFloat
        let isKey: Bool
    }

    private var state: State = .idle
    private var leftPawDown = false       // alternates per key event
    private var pawDipUntil: TimeInterval = 0
    private var clickUntil: TimeInterval = 0
    private var lastInputAt: TimeInterval = 0
    private var lastMouseAt: TimeInterval = 0
    private var blinking = false
    private var twitchImage: NSImage? = nil // current ear-motion frame, if any
    private var syncPaused = false
    private var floatingLabels: [FloatingLabel] = []

    /// Paw slide, -1 (fully left) ... 1 (fully right). Mouse travel feeds
    /// it; it springs back to 0 when the mouse stops. Frame thresholds at
    /// ±0.35 give left / centre / right without flickering at the edges.
    private var pawOffset: CGFloat = 0

    private let idleOpenImage  = PetView.loadImage("idle_open")
    private let idleBlinkImage = PetView.loadImage("idle_blink")
    private let typeLeftImage  = PetView.loadImage("type_left")
    private let typeRightImage = PetView.loadImage("type_right")
    private let mousePawImage  = PetView.loadImage("mouse_paw")
    private let mouseLeftImage = PetView.loadImage("mouse_left")
    private let mouseRightImage = PetView.loadImage("mouse_right")
    private let mouseClickImage = PetView.loadImage("mouse_click")
    private let twitchLeftImage  = PetView.loadImage("idle_twitch_l")
    private let twitchRightImage = PetView.loadImage("idle_twitch_r")
    private let twitchHalfLeftImage  = PetView.loadImage("idle_twitch_half_l")
    private let twitchHalfRightImage = PetView.loadImage("idle_twitch_half_r")
    private let twitchBothImage      = PetView.loadImage("idle_twitch_both")
    private let twitchHalfBothImage  = PetView.loadImage("idle_twitch_half_both")

    /// Alpha samplers per frame, built lazily for hit-testing.
    private var alphaReps: [ObjectIdentifier: NSBitmapImageRep] = [:]

    // Wired by AppDelegate.
    var onPositionChanged: (() -> Void)?
    var onToggleSync: (() -> Void)?
    var onResetPosition: (() -> Void)?
    var onQuit: (() -> Void)?
    var syncEnabledProvider: (() -> Bool)?

    private var tickTimer: Timer?
    private var blinkTimer: Timer?
    private var twitchTimer: Timer?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        lastInputAt = ProcessInfo.processInfo.systemUptime
        tickTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
        scheduleBlink()
        scheduleTwitch()
    }
    required init?(coder: NSCoder) { fatalError("not used") }

    private static func loadImage(_ name: String) -> NSImage? {
        if let url = Bundle.main.url(forResource: name, withExtension: "png") {
            return NSImage(contentsOf: url)
        }
        return NSImage(named: name) // dev fallback
    }

    private func displayedImage() -> NSImage? {
        switch state {
        case .typing:     return leftPawDown ? typeLeftImage : typeRightImage
        case .mouseHover: return mouseFrame()
        case .mouseClick:
            // The dipped click twin exists for the centre position; at the
            // sides, stay in the slid frame (the pill still shows) rather
            // than jumping the paw back to centre for every click.
            return abs(pawOffset) <= 0.35 ? mouseClickImage : mouseFrame()
        case .idle:
            if syncPaused { return idleOpenImage }
            if let twitchImage { return twitchImage }
            return blinking ? idleBlinkImage : idleOpenImage
        }
    }

    /// The mouse frame for the current paw slide position.
    private func mouseFrame() -> NSImage? {
        if pawOffset < -0.35 { return mouseLeftImage }
        if pawOffset > 0.35 { return mouseRightImage }
        return mousePawImage
    }

    /// Where the frame is actually drawn: always the full bounds — Lulu
    /// herself never moves; only the paw frame changes. `hitTest` uses the
    /// same rect so the clickable area stays glued to the visible Lulu.
    private func currentDrawRect() -> NSRect {
        return bounds
    }

    // MARK: - Input

    func handleInput(_ event: PetInputEvent) {
        let now = ProcessInfo.processInfo.systemUptime
        lastInputAt = now
        switch event {
        case .keyDown(let label):
            state = .typing
            leftPawDown.toggle() // alternate paws per keystroke
            pawDipUntil = now + 0.12
            // Float the letter from the paw that "pressed" it. Spawn points
            // are in view points on the 280x280 canvas: the keyboard band
            // sits at the bottom, left paw ~x84, right paw ~x158 (small-
            // keyboard scene, frames rebuilt 18 Dec).
            floatingLabels.append(FloatingLabel(
                text: label, startedAt: now,
                centerX: leftPawDown ? 84 : 158, baseY: 54, isKey: true))
        case .mouseMoved(let dx, _):
            lastMouseAt = now
            if state == .idle { state = .mouseHover }
            // Slide the paw with the mouse: ~120 screen points of travel
            // in one direction takes the paw from centre to fully slid.
            // Moving back the other way brings it through centre first,
            // the way a real hand on a mouse would.
            pawOffset = min(max(pawOffset + CGFloat(dx) / 120.0, -1), 1)
        case .mouseClicked(let label):
            state = .mouseClick
            clickUntil = now + 0.25
            lastMouseAt = now
            floatingLabels.append(FloatingLabel(
                text: label, startedAt: now,
                centerX: 204 + pawOffset * 20, baseY: 54, isKey: false))
        }
        if floatingLabels.count > 8 { floatingLabels.removeFirst(floatingLabels.count - 8) }
        needsDisplay = true
    }

    func setSyncPaused(_ paused: Bool) {
        syncPaused = paused
        if paused { state = .idle; pawOffset = 0 }
        needsDisplay = true
    }

    // MARK: - Timers

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        switch state {
        case .typing where now > pawDipUntil && now - lastInputAt > 0.35:
            state = .idle
        case .mouseClick where now > clickUntil:
            state = .mouseHover
        case .mouseHover where now - lastMouseAt > 1.2:
            state = .idle
        default:
            break
        }
        // Paw slide springs back to centre once the mouse has been still
        // for a beat, so she settles with the paw resting on the mouse.
        if now - lastMouseAt > 0.25 {
            pawOffset *= 0.82
            if abs(pawOffset) < 0.02 { pawOffset = 0 }
        }
        floatingLabels.removeAll { now - $0.startedAt > 0.8 }
        needsDisplay = true
    }

    private func scheduleBlink() {
        blinkTimer = Timer.scheduledTimer(withTimeInterval: Double.random(in: 2.4...4.8), repeats: false) { [weak self] _ in
            guard let self else { return }
            self.blinking = true
            self.needsDisplay = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                self.blinking = false
                self.needsDisplay = true
                self.scheduleBlink()
            }
        }
    }

    /// Both of Lulu's ears flick together, the way Realm asked for it:
    /// a fast half → full → half sweep, idle only, every few seconds.
    /// About one time in three it's a double flick — flick, a tiny
    /// pause, flick again.
    private func scheduleTwitch() {
        twitchTimer = Timer.scheduledTimer(withTimeInterval: Double.random(in: 2.8...6.5), repeats: false) { [weak self] _ in
            guard let self else { return }
            if self.state == .idle && !self.syncPaused {
                let oneFlick: [(NSImage?, TimeInterval)] = [
                    (self.twitchHalfBothImage, 0.055),
                    (self.twitchBothImage, 0.085),
                    (self.twitchHalfBothImage, 0.055), (nil, 0),
                ]
                let steps = Double.random(in: 0...1) < 0.3
                    ? oneFlick + [(nil, 0.09)] + oneFlick
                    : oneFlick
                self.playTwitchSteps(steps, at: 0)
            }
            self.scheduleTwitch()
        }
    }

    private func playTwitchSteps(_ steps: [(NSImage?, TimeInterval)], at index: Int) {
        guard index < steps.count else { return }
        let (image, hold) = steps[index]
        twitchImage = image
        needsDisplay = true
        guard index + 1 < steps.count else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + hold) { [weak self] in
            guard let self, self.state == .idle, !self.syncPaused else {
                self?.twitchImage = nil
                self?.needsDisplay = true
                return
            }
            self.playTwitchSteps(steps, at: index + 1)
        }
    }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        displayedImage()?.draw(in: currentDrawRect(), from: .zero, operation: .sourceOver, fraction: 1.0)
        drawFloatingLabels()
    }

    private func drawFloatingLabels() {
        let now = ProcessInfo.processInfo.systemUptime
        for label in floatingLabels {
            let progress = CGFloat((now - label.startedAt) / 0.8)
            guard progress >= 0, progress <= 1 else { continue }
            let alpha = 1 - progress
            let y = label.baseY + progress * 36

            let font = NSFont.systemFont(ofSize: label.isKey ? 15 : 11,
                                         weight: label.isKey ? .bold : .semibold)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: NSColor(white: 0.15, alpha: alpha),
            ]
            let textSize = (label.text as NSString).size(withAttributes: attrs)
            let padX: CGFloat = label.isKey ? 8 : 7
            let pillW = max(textSize.width + padX * 2, label.isKey ? 27 : 0)
            let pillH: CGFloat = label.isKey ? 27 : 20
            let rect = NSRect(x: label.centerX - pillW / 2, y: y,
                              width: pillW, height: pillH)
            let pill = NSBezierPath(roundedRect: rect, xRadius: 6, yRadius: 6)
            NSColor(white: 1, alpha: 0.92 * alpha).setFill()
            pill.fill()
            NSColor(white: 0.6, alpha: 0.5 * alpha).setStroke()
            pill.lineWidth = 0.5
            pill.stroke()
            let textOrigin = NSPoint(x: label.centerX - textSize.width / 2,
                                     y: y + (pillH - textSize.height) / 2)
            (label.text as NSString).draw(at: textOrigin, withAttributes: attrs)
        }
    }

    // MARK: - Drag-to-move + right-click menu

    /// Only Lulu's opaque pixels claim the mouse; transparent areas return
    /// nil so the event falls through to the window below.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard let image = displayedImage(), bounds.contains(point) else { return nil }
        return alpha(atViewPoint: point, in: image) > 0.04 ? self : nil
    }

    private func alpha(atViewPoint point: NSPoint, in image: NSImage) -> CGFloat {
        let key = ObjectIdentifier(image)
        let rep: NSBitmapImageRep
        if let cached = alphaReps[key] {
            rep = cached
        } else {
            var proposed = NSRect(origin: .zero, size: image.size)
            guard let cg = image.cgImage(forProposedRect: &proposed, context: nil, hints: nil) else { return 1 }
            rep = NSBitmapImageRep(cgImage: cg)
            alphaReps[key] = rep
        }
        let drawRect = currentDrawRect()
        let w = CGFloat(rep.pixelsWide), h = CGFloat(rep.pixelsHigh)
        guard drawRect.width > 0, drawRect.height > 0, w > 0, h > 0 else { return 1 }
        // Map the view point through the draw rect actually on screen;
        // view coords are bottom-left origin, bitmap rows top-left origin.
        let fracX = (point.x - drawRect.minX) / drawRect.width
        let fracY = (point.y - drawRect.minY) / drawRect.height
        guard fracX >= 0, fracX <= 1, fracY >= 0, fracY <= 1 else { return 0 }
        let px = min(max(Int(fracX * w), 0), rep.pixelsWide - 1)
        let py = min(max(Int((1 - fracY) * h), 0), rep.pixelsHigh - 1)
        return rep.colorAt(x: px, y: py)?.alphaComponent ?? 1
    }

    override func mouseDown(with event: NSEvent) {
        // Native window drag from Lulu's body; returns when the mouse is
        // released, at which point the final origin is worth remembering.
        window?.performDrag(with: event)
        onPositionChanged?()
    }

    override func rightMouseDown(with event: NSEvent) {
        let menu = NSMenu()
        let syncTitle = (syncEnabledProvider?() ?? true) ? "Stop Sync" : "Start Sync"
        menu.addItem(withTitle: syncTitle, action: #selector(menuToggleSync), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Reset Position", action: #selector(menuResetPosition), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit LuluPet", action: #selector(menuQuit), keyEquivalent: "").target = self
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }

    @objc private func menuToggleSync() { onToggleSync?() }
    @objc private func menuResetPosition() { onResetPosition?() }
    @objc private func menuQuit() { onQuit?() }
}
