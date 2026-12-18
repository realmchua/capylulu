import AppKit

// LuluPet — original macOS desktop pet.
// Privacy by construction: input events are used ONLY as animation triggers
// (event type + timing). No key codes are stored, logged, or transmitted.
// There is no networking code in this app at all.

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
