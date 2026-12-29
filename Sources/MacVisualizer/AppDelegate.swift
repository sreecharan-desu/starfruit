import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {

    private let model = VisualizerModel()
    private let capture = SystemAudioCapture()
    private var panel: OverlayPanel?
    private var statusItem: NSStatusItem?
    private var isVisible = true
    private var idleTimer: Timer?

    private var lastBandTime = Date.distantPast
    private var statusText = "starting…"

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        setupPanel()
        wireCapture()
        capture.start()
        startIdleWatchdog()

        // Keep the overlay covering the full screen if the display config changes.
        NotificationCenter.default.addObserver(
            self, selector: #selector(screenChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
    }

    func applicationWillTerminate(_ notification: Notification) {
        capture.stop()
        idleTimer?.invalidate()
    }

    @objc private func screenChanged() { positionPanel() }

    // MARK: - Menu bar

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "waveform",
                                   accessibilityDescription: "Visualizer")
            button.image?.isTemplate = true
        }
        item.menu = buildMenu()
        self.statusItem = item
    }

    private func buildMenu() -> NSMenu {
        let menu = NSMenu()

        let toggle = NSMenuItem(title: isVisible ? "Hide Visualizer" : "Show Visualizer",
                                action: #selector(toggleVisible), keyEquivalent: "h")
        toggle.target = self
        menu.addItem(toggle)

        menu.addItem(.separator())

        let status = NSMenuItem(title: "Status: \(statusText)", action: nil, keyEquivalent: "")
        status.tag = 99
        status.isEnabled = false
        menu.addItem(status)

        let reconnect = NSMenuItem(title: "Restart Audio Capture",
                                   action: #selector(restartCapture), keyEquivalent: "r")
        reconnect.target = self
        menu.addItem(reconnect)

        let openSettings = NSMenuItem(title: "Open Screen Recording Settings…",
                                      action: #selector(openScreenRecordingSettings),
                                      keyEquivalent: "")
        openSettings.target = self
        menu.addItem(openSettings)

        menu.addItem(.separator())

        let quit = NSMenuItem(title: "Quit", action: #selector(quit), keyEquivalent: "q")
        quit.target = self
        menu.addItem(quit)

        return menu
    }

    private func setStatusText(_ text: String) {
        statusText = text
        statusItem?.menu?.item(withTag: 99)?.title = "Status: \(text)"
    }

    private func refreshMenuTitles() {
        statusItem?.menu = buildMenu()
    }

    // MARK: - Panel

    private func setupPanel() {
        let frame = (NSScreen.main ?? NSScreen.screens.first)?.frame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let panel = OverlayPanel(contentRect: frame)
        let host = NSHostingView(rootView: VisualizerView(model: model))
        host.frame = panel.contentView?.bounds ?? .zero
        host.autoresizingMask = [.width, .height]
        panel.contentView?.addSubview(host)
        self.panel = panel
        positionPanel()
        panel.orderFrontRegardless()
    }

    /// Cover the entire screen (including under the menu bar / notch area).
    private func positionPanel() {
        guard let panel, let screen = NSScreen.main else { return }
        panel.setFrame(screen.frame, display: true)
    }

    // MARK: - Capture wiring

    private func wireCapture() {
        capture.onBands = { [weak self] bands in
            guard let self else { return }
            self.model.setTargets(bands)
            self.lastBandTime = Date()
        }
        capture.onState = { [weak self] state in
            guard let self else { return }
            switch state {
            case .idle:
                self.setStatusText("stopped")
            case .running:
                self.setStatusText("listening")
            case .needsPermission:
                self.setStatusText("needs Screen Recording permission")
                self.promptForPermission()
            case .failed(let msg):
                self.setStatusText("error: \(msg)")
            }
        }
    }

    /// Fade to transparent if the output stops delivering samples.
    private func startIdleWatchdog() {
        idleTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            guard let self else { return }
            if Date().timeIntervalSince(self.lastBandTime) > 0.35 {
                self.model.setTargets([Float](repeating: 0, count: VisualizerModel.bandCount))
            }
        }
    }

    private func promptForPermission() {
        let alert = NSAlert()
        alert.messageText = "Enable Screen Recording"
        alert.informativeText = """
        MacVisualizer captures your Mac's audio output using ScreenCaptureKit, \
        which requires Screen Recording permission.

        Open System Settings › Privacy & Security › Screen Recording, enable \
        MacVisualizer, then quit and relaunch the app.
        """
        alert.addButton(withTitle: "Open Settings")
        alert.addButton(withTitle: "Later")
        NSApp.activate(ignoringOtherApps: true)
        if alert.runModal() == .alertFirstButtonReturn {
            openScreenRecordingSettings()
        }
    }

    // MARK: - Actions

    @MainActor @objc private func restartCapture() {
        capture.stop()
        capture.start()
    }

    @objc private func toggleVisible() {
        isVisible.toggle()
        if isVisible { panel?.orderFrontRegardless() } else { panel?.orderOut(nil) }
        refreshMenuTitles()
    }

    @objc private func openScreenRecordingSettings() {
        let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!
        NSWorkspace.shared.open(url)
    }

    @objc private func quit() {
        NSApp.terminate(nil)
    }
}
