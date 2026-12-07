import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var wallpaper: WallpaperManager!
    private var terminalController: TerminalWindowController!
    private var settingsController: SettingsWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        wallpaper = WallpaperManager()
        terminalController = TerminalWindowController(manager: wallpaper)
        buildStatusItem()
    }

    private func buildStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let b = statusItem.button {
            b.image = NSImage(systemSymbolName: "terminal", accessibilityDescription: "AsciiDesk")
            if b.image == nil { b.title = ">_" }
        }
        let menu = NSMenu()
        menu.addItem(withTitle: "Show / Hide Terminal", action: #selector(toggleTerminal), keyEquivalent: "t").target = self
        menu.addItem(withTitle: "Clear Terminal", action: #selector(clearTerminal), keyEquivalent: "k").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit AsciiDesk", action: #selector(quit), keyEquivalent: "q").target = self
        statusItem.menu = menu
    }

    @objc private func toggleTerminal() { terminalController.toggle() }
    @objc private func clearTerminal() { terminalController.clear() }
    @objc private func openSettings() {
        if settingsController == nil { settingsController = SettingsWindowController() }
        settingsController?.show()
    }
    @objc private func quit() { NSApp.terminate(nil) }
}
