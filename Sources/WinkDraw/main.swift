import Cocoa

let app = NSApplication.shared
// Menu-bar / agent app: no Dock icon, no main menu focus stealing.
app.setActivationPolicy(.accessory)

let delegate = AppDelegate()
app.delegate = delegate
app.run()
