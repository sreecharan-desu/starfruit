import AppKit

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
// Menu-bar / accessory app: no Dock icon, does not steal focus.
app.setActivationPolicy(.accessory)
app.run()
