import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var petWindow: PetWindow!
    private var petView: PetView!
    private var inputMonitor: InputMonitor!
    private var statusItem: NSStatusItem!
    private var syncMenuItem: NSMenuItem!
    private(set) var syncEnabled = true

    private let originXKey = "petOriginX"
    private let originYKey = "petOriginY"

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory) // menu-bar app, no Dock icon
        if let iconURL = Bundle.main.url(forResource: "icon_1024", withExtension: "png"),
           let icon = NSImage(contentsOf: iconURL) {
            NSApp.applicationIconImage = icon // Lulu head as the app icon
        }

        petView = PetView(frame: NSRect(x: 0, y: 0, width: 280, height: 280))
        petWindow = PetWindow(contentView: petView)
        positionPetWindow()
        petWindow.orderFrontRegardless()

        petView.onPositionChanged = { [weak self] in self?.savePosition() }
        petView.onToggleSync = { [weak self] in self?.toggleSync() }
        petView.onResetPosition = { [weak self] in self?.resetPosition() }
        petView.onQuit = { NSApp.terminate(nil) }
        petView.syncEnabledProvider = { [weak self] in self?.syncEnabled ?? true }

        inputMonitor = InputMonitor { [weak self] event in
            guard let self, self.syncEnabled else { return }
            self.petView.handleInput(event)
        }
        inputMonitor.start() // prompts for Input Monitoring if not yet granted

        buildStatusMenu()
    }

    // MARK: - Positioning (drag-to-move with memory, YIERBUBU-style)

    private func positionPetWindow() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: originXKey) != nil {
            let saved = NSPoint(x: defaults.double(forKey: originXKey),
                                y: defaults.double(forKey: originYKey))
            // Restore only if the saved spot is still on a connected screen.
            if NSScreen.screens.contains(where: { $0.visibleFrame.intersects(NSRect(origin: saved, size: petWindow.frame.size)) }) {
                petWindow.setFrameOrigin(saved)
                return
            }
        }
        resetPosition()
    }

    private func resetPosition() {
        guard let screen = NSScreen.main else { return }
        let visible = screen.visibleFrame
        let size = petWindow.frame.size
        let origin = NSPoint(x: visible.maxX - size.width - 24,
                             y: visible.minY + 24)
        petWindow.setFrameOrigin(origin) // bottom-right, above the Dock
        savePosition()
    }

    private func savePosition() {
        let origin = petWindow.frame.origin
        UserDefaults.standard.set(origin.x, forKey: originXKey)
        UserDefaults.standard.set(origin.y, forKey: originYKey)
    }

    // MARK: - Settings: Start/Stop Sync, Reset Position, Quit

    private func buildStatusMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let iconURL = Bundle.main.url(forResource: "menubar", withExtension: "png"),
           let icon = NSImage(contentsOf: iconURL) {
            icon.size = NSSize(width: 20, height: 20)
            statusItem.button?.image = icon // Lulu head in the menu bar
        } else {
            statusItem.button?.title = "🦫" // fallback if the art is missing
        }

        let menu = NSMenu()
        syncMenuItem = NSMenuItem(title: "Stop Sync", action: #selector(toggleSync), keyEquivalent: "")
        syncMenuItem.target = self
        menu.addItem(syncMenuItem)
        let reset = NSMenuItem(title: "Reset Position", action: #selector(resetPositionMenu), keyEquivalent: "")
        reset.target = self
        menu.addItem(reset)
        menu.addItem(.separator())
        let quit = NSMenuItem(title: "Quit LuluPet", action: #selector(quitApp), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)
        statusItem.menu = menu
    }

    @objc private func toggleSync() {
        syncEnabled.toggle()
        syncMenuItem.title = syncEnabled ? "Stop Sync" : "Start Sync"
        if syncEnabled { inputMonitor.start() } else { inputMonitor.stop() }
        petView.setSyncPaused(!syncEnabled)
    }

    @objc private func resetPositionMenu() { resetPosition() }
    @objc private func quitApp() { NSApp.terminate(nil) }
}
