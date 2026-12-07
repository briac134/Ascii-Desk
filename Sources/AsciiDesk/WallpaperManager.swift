import AppKit

/// Manages one desktop-level window per screen.
final class WallpaperManager {
    private var windows: [NSWindow] = []
    private(set) var views: [AsciiWallpaperView] = []
    private var mouseMonitor: Any?
    private var localMouseMonitor: Any?

    init() {
        rebuild()
        NotificationCenter.default.addObserver(self, selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)

        let update: (NSEvent) -> Void = { [weak self] _ in
            let p = NSEvent.mouseLocation
            DispatchQueue.main.async { [weak self] in self?.views.forEach { $0.updateMouse(p) } }
        }
        mouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged], handler: update)
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { event in
            update(event)
            return event
        }
    }

    deinit {
        if let mouseMonitor { NSEvent.removeMonitor(mouseMonitor) }
        if let localMouseMonitor { NSEvent.removeMonitor(localMouseMonitor) }
    }

    @objc private func screensChanged() { rebuild() }

    func rebuild() {
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
        views.removeAll()

        for screen in NSScreen.screens {
            let w = NSWindow(contentRect: screen.frame, styleMask: .borderless,
                             backing: .buffered, defer: false, screen: screen)
            w.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
            w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
            w.isOpaque = true
            w.backgroundColor = .black
            w.hasShadow = false
            w.ignoresMouseEvents = true
            w.isReleasedWhenClosed = false

            let v = AsciiWallpaperView(frame: NSRect(origin: .zero, size: screen.frame.size))
            v.autoresizingMask = [.width, .height]
            w.contentView = v
            w.setFrame(screen.frame, display: true)
            w.orderBack(nil)

            windows.append(w)
            views.append(v)
        }
    }

    /// Returns the wallpaper view and screen that contains a given window.
    func view(for screen: NSScreen?) -> (AsciiWallpaperView, NSScreen)? {
        guard let screen, let i = NSScreen.screens.firstIndex(of: screen), i < views.count else { return nil }
        return (views[i], screen)
    }
}
