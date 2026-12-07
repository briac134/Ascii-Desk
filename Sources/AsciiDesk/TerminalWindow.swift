import AppKit

final class TerminalWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class TitleBarView: NSView {
    var title: String = "" { didSet { needsDisplay = true } }
    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        let c = Settings.shared.terminalTextColor
        let border = Settings.shared.terminalBorderColor
        c.withAlphaComponent(0.12).setFill()
        bounds.fill()

        let settings = Settings.shared
        let titleSize = CGFloat(settings.terminalTitleFontSize)
        let base = NSFont(name: settings.fontName, size: titleSize)
            ?? NSFont.monospacedSystemFont(ofSize: titleSize, weight: .regular)
        let f = NSFontManager.shared.convert(base, toHaveTrait: .boldFontMask)
        let str = NSAttributedString(string: title, attributes: [.font: f, .foregroundColor: c])
        let h = str.size().height
        let titleX: CGFloat = settings.terminalButtonStyle == .trafficLights
            ? 20 + CGFloat(settings.terminalButtonSize) * 3 + max(3, CGFloat(settings.terminalButtonSize) * 0.2) * 2
            : 10
        let highlight = Settings.shared.terminalTitleHighlightColor
        let pillRect = NSRect(x: titleX - 6, y: (bounds.height - h) / 2 - 2, width: str.size().width + 12, height: h + 4)
        highlight.withAlphaComponent(0.24).setFill()
        NSBezierPath(roundedRect: pillRect, xRadius: 5, yRadius: 5).fill()
        str.draw(at: NSPoint(x: titleX, y: (bounds.height - h) / 2))

        // Decorative only: styles change appearance, never window behavior.
        let buttonStyle = settings.terminalButtonStyle
        if buttonStyle != .none {
            let size = CGFloat(settings.terminalButtonSize)
            let gap = max(3, size * 0.2)
            let leftAligned = buttonStyle == .trafficLights
            let totalWidth = size * 3 + gap * 2
            var x = leftAligned ? 10 : bounds.width - 8 - totalWidth
            let symbols: [String] = buttonStyle == .minimal ? ["_", "O", "X"] : ["_", "□", "X"]
            for index in 0..<3 {
                let r = NSRect(x: x, y: (bounds.height - size) / 2, width: size, height: size)
                switch buttonStyle {
                case .trafficLights:
                    let colors: [NSColor] = [.systemRed, .systemYellow, .systemGreen]
                    colors[index].setFill()
                    NSBezierPath(ovalIn: r.insetBy(dx: size * 0.16, dy: size * 0.16)).fill()
                case .classicASCII:
                    let glyph = "[ \(symbols[index]) ]"
                    let a = NSAttributedString(string: glyph, attributes: [.font: NSFont.monospacedSystemFont(ofSize: max(8, size * 0.56), weight: .regular), .foregroundColor: c])
                    let glyphSize = a.size()
                    a.draw(at: NSPoint(x: r.midX - glyphSize.width / 2, y: r.midY - glyphSize.height / 2))
                case .minimal:
                    let a = NSAttributedString(string: symbols[index], attributes: [.font: NSFont.monospacedSystemFont(ofSize: max(8, size * 0.7), weight: .regular), .foregroundColor: c])
                    let glyphSize = a.size()
                    a.draw(at: NSPoint(x: r.midX - glyphSize.width / 2, y: r.midY - glyphSize.height / 2))
                case .square, .round:
                    c.withAlphaComponent(0.18).setFill()
                    if buttonStyle == .square {
                        NSBezierPath(rect: r.insetBy(dx: 1, dy: 1)).fill()
                    } else {
                        NSBezierPath(ovalIn: r.insetBy(dx: 1, dy: 1)).fill()
                    }
                    let a = NSAttributedString(string: symbols[index], attributes: [.font: NSFont.monospacedSystemFont(ofSize: max(8, size * 0.58), weight: .regular), .foregroundColor: c])
                    let glyphSize = a.size()
                    a.draw(at: NSPoint(x: r.midX - glyphSize.width / 2, y: r.midY - glyphSize.height / 2))
                case .none:
                    break
                }
                x += size + gap
            }
        }
        border.setStroke()
        let p = NSBezierPath()
        p.move(to: NSPoint(x: 0, y: bounds.height - 0.5))
        p.line(to: NSPoint(x: bounds.width, y: bounds.height - 0.5))
        p.stroke()
    }
}

final class TerminalWindowController: NSObject, NSWindowDelegate {
    let window: TerminalWindow
    let terminal: TerminalView
    private let titleBar = TitleBarView()
    private let container = NSView()
    private let blurView = NSVisualEffectView()
    private weak var manager: WallpaperManager?
    private let titleHeight: CGFloat = 32

    init(manager: WallpaperManager) {
        self.manager = manager
        let screen = NSScreen.main ?? NSScreen.screens.first
        let screenFrame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1200, height: 800)
        let defaultFrame = NSRect(x: screenFrame.midX - 300, y: screenFrame.midY - 200,
                                  width: 600, height: 400)
        let s = Settings.shared
        var frame = s.rememberPosition ? (s.savedTerminalFrame ?? defaultFrame) : defaultFrame
        if let vf = screen?.visibleFrame, !vf.intersects(frame) { frame.origin = defaultFrame.origin }

        window = TerminalWindow(contentRect: frame, styleMask: [.borderless, .resizable],
                                backing: .buffered, defer: false)
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        window.collectionBehavior = [.canJoinAllSpaces, .ignoresCycle, .fullScreenAuxiliary]
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.isMovableByWindowBackground = false
        window.minSize = NSSize(width: 300, height: 160)
        window.isReleasedWhenClosed = false

        terminal = TerminalView(frame: .zero)
        super.init()
        window.delegate = self

        container.wantsLayer = true
        container.layer?.borderWidth = 2
        container.layer?.borderColor = s.terminalBorderColor.cgColor
        container.layer?.cornerRadius = CGFloat(s.terminalCornerRadius)
        container.layer?.masksToBounds = true
        window.contentView = container

        titleBar.title = s.terminalTitle
        // Kept behind the terminal for systems where the compositor supports it;
        // TerminalView also applies a visible, deterministic focus veil.
        blurView.blendingMode = .behindWindow
        blurView.material = .hudWindow
        blurView.state = .inactive
        blurView.alphaValue = 0
        container.addSubview(blurView)
        container.addSubview(titleBar)
        container.addSubview(terminal)
        layoutSubviews()

        terminal.wallpaperProvider = { [weak self] in self?.currentWallpaper() }

        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged),
                                               name: Settings.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(clearNotification),
                                               name: Notification.Name("AsciiDeskClearTerminal"), object: nil)
        applyVisibility(makeKey: true)
    }

    private func layoutSubviews() {
        let b = container.bounds
        titleBar.frame = NSRect(x: 0, y: b.height - titleHeight, width: b.width, height: titleHeight)
        titleBar.autoresizingMask = [.width, .minYMargin]
        blurView.frame = NSRect(x: 0, y: 0, width: b.width, height: b.height - titleHeight)
        blurView.autoresizingMask = [.width, .height]
        terminal.frame = NSRect(x: 0, y: 0, width: b.width, height: b.height - titleHeight)
        terminal.autoresizingMask = [.width, .height]
    }

    /// Returns the wallpaper view and the rect (in its flipped coordinates) under the terminal area.
    private func currentWallpaper() -> (AsciiWallpaperView, NSRect)? {
        guard let (view, screen) = manager?.view(for: window.screen) else { return nil }
        let termRectInWindow = terminal.convert(terminal.bounds, to: nil)
        let onScreen = window.convertToScreen(termRectInWindow)
        let x = onScreen.minX - screen.frame.minX
        let yFromTop = screen.frame.maxY - onScreen.maxY
        return (view, NSRect(x: x, y: yFromTop, width: onScreen.width, height: onScreen.height))
    }

    @objc private func clearNotification() { clear() }

    @objc private func settingsChanged() {
        titleBar.title = Settings.shared.terminalTitle
        titleBar.needsDisplay = true
        container.layer?.borderColor = Settings.shared.terminalBorderColor.cgColor
        container.layer?.cornerRadius = CGFloat(Settings.shared.terminalCornerRadius)
        updateFocus(window.isKeyWindow)
        applyVisibility(makeKey: false)
    }

    func applyVisibility(makeKey: Bool = false) {
        if Settings.shared.showTerminal {
            if !window.isVisible { window.orderFront(nil) }
            if makeKey {
                window.makeKey()
                window.makeFirstResponder(terminal)
            }
        } else {
            window.orderOut(nil)
        }
    }

    func toggle() { Settings.shared.showTerminal.toggle() }
    func clear() { terminal.clearTerminal() }

    // MARK: NSWindowDelegate
    func windowDidMove(_ notification: Notification) {
        persist()
        // The ASCII grid is already cached by AsciiWallpaperView. Only invalidate
        // this window's composited filter/text region; never regenerate the grid here.
        terminal.setNeedsDisplay(terminal.bounds)
    }
    func windowDidResize(_ notification: Notification) { persist(); layoutSubviews(); terminal.needsDisplay = true }
    func windowDidBecomeKey(_ notification: Notification) { updateFocus(true) }
    func windowDidResignKey(_ notification: Notification) { updateFocus(false) }

    private func updateFocus(_ focused: Bool) {
        terminal.needsDisplay = true
        blurView.state = focused ? .active : .inactive
        blurView.alphaValue = focused ? CGFloat(Settings.shared.blurIntensity) : 0
        terminal.setFocusBlurIntensity(focused ? Settings.shared.blurIntensity : 0)
    }

    private func persist() {
        if Settings.shared.rememberPosition { Settings.shared.savedTerminalFrame = window.frame }
    }
}
