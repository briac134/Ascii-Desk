import AppKit

final class TerminalWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

final class TerminalChromeView: NSView {
    var titleHeight: CGFloat = 32
    override func draw(_ dirtyRect: NSRect) {
        guard Settings.shared.profile == .vintage else { return }
        let face = Settings.shared.vintageFaceColor
        face.setFill(); bounds.fill()
        drawBevel(bounds.insetBy(dx: 1, dy: 1), raised: true, thickness: 2)
        let client = NSRect(x: 4, y: 4, width: max(0, bounds.width - 8), height: max(0, bounds.height - titleHeight - 12))
        drawBevel(client, raised: false, thickness: 2)
    }

    private func drawBevel(_ rect: NSRect, raised: Bool, thickness: CGFloat) {
        let light = NSColor(calibratedWhite: 1, alpha: 1)
        let dark = NSColor(calibratedWhite: 0.25, alpha: 1)
        let topLeft = raised ? light : dark
        let bottomRight = raised ? dark : light
        for i in 0..<Int(thickness) {
            let r = rect.insetBy(dx: CGFloat(i), dy: CGFloat(i))
            topLeft.setStroke()
            let a = NSBezierPath(); a.move(to: NSPoint(x: r.minX, y: r.maxY)); a.line(to: NSPoint(x: r.minX, y: r.minY)); a.line(to: NSPoint(x: r.maxX, y: r.minY)); a.stroke()
            bottomRight.setStroke()
            let b = NSBezierPath(); b.move(to: NSPoint(x: r.maxX, y: r.minY)); b.line(to: NSPoint(x: r.maxX, y: r.maxY)); b.line(to: NSPoint(x: r.minX, y: r.maxY)); b.stroke()
        }
    }
}

final class TitleBarView: NSView {
    var title: String = "" { didSet { needsDisplay = true } }
    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { true }

    override func mouseDown(with event: NSEvent) {
        window?.performDrag(with: event)
    }

    override func draw(_ dirtyRect: NSRect) {
        let settings = Settings.shared
        if settings.profile == .vintage {
            let titleColor = settings.vintageTitleColor
            titleColor.setFill(); bounds.fill()
            let titleSize = CGFloat(settings.terminalTitleFontSize)
            let base = NSFont(name: settings.fontName, size: titleSize) ?? NSFont.monospacedSystemFont(ofSize: titleSize, weight: .bold)
            let font = NSFontManager.shared.convert(base, toHaveTrait: .boldFontMask)
            let label = NSAttributedString(string: title, attributes: [.font: font, .foregroundColor: settings.vintageTitleTextColor])
            let labelSize = label.size()
            label.draw(at: NSPoint(x: 8, y: (bounds.height - labelSize.height) / 2))
            let face = settings.vintageFaceColor
            let size: CGFloat = 16, gap: CGFloat = 4
            let symbols = ["_", "□", "×"]
            for i in 0..<3 {
                let r = NSRect(x: bounds.width - 7 - (size + gap) * CGFloat(3 - i), y: (bounds.height - size) / 2, width: size, height: size)
                face.setFill(); NSBezierPath(rect: r).fill()
                bevelButton(r, raised: true)
                let buttonLabel = NSAttributedString(string: symbols[i], attributes: [.font: NSFont.monospacedSystemFont(ofSize: 12, weight: .bold), .foregroundColor: NSColor.black])
                let bs = buttonLabel.size(); buttonLabel.draw(at: NSPoint(x: r.midX - bs.width / 2, y: r.midY - bs.height / 2))
            }
            return
        }
        let c = settings.terminalTextColor
        let border = settings.terminalBorderColor
        c.withAlphaComponent(0.12).setFill()
        bounds.fill()


        let titleSize = CGFloat(settings.terminalTitleFontSize)
        let base = NSFont(name: settings.fontName, size: titleSize)
            ?? NSFont.monospacedSystemFont(ofSize: titleSize, weight: .regular)
        let f = NSFontManager.shared.convert(base, toHaveTrait: .boldFontMask)
        let str = NSAttributedString(string: title, attributes: [.font: f, .foregroundColor: c])
        let h = str.size().height
        let titleX: CGFloat = settings.terminalButtonStyle == .trafficLights
            ? 20 + CGFloat(settings.terminalButtonSize) * 3 + max(3, CGFloat(settings.terminalButtonSize) * 0.2) * 2
            : 10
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

    private func bevelButton(_ rect: NSRect, raised: Bool) {
        let light = raised ? NSColor.white : NSColor.darkGray
        let dark = raised ? NSColor.darkGray : NSColor.white
        light.setStroke(); let a = NSBezierPath(); a.move(to: NSPoint(x: rect.minX, y: rect.maxY)); a.line(to: NSPoint(x: rect.minX, y: rect.minY)); a.line(to: NSPoint(x: rect.maxX, y: rect.minY)); a.stroke()
        dark.setStroke(); let b = NSBezierPath(); b.move(to: NSPoint(x: rect.maxX, y: rect.minY)); b.line(to: NSPoint(x: rect.maxX, y: rect.maxY)); b.line(to: NSPoint(x: rect.minX, y: rect.maxY)); b.stroke()
    }
}

final class TerminalWindowController: NSObject, NSWindowDelegate {
    let window: TerminalWindow
    let terminal: TerminalView
    private let titleBar = TitleBarView()
    private let container = TerminalChromeView()
    private let blurView = NSVisualEffectView()
    private weak var manager: WallpaperManager?
    private weak var excludedWallpaperView: AsciiWallpaperView?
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
        window.hasShadow = s.profile == .vintage
        window.isMovableByWindowBackground = false
        window.ignoresMouseEvents = false
        window.acceptsMouseMovedEvents = true
        window.minSize = NSSize(width: 300, height: 160)
        window.isReleasedWhenClosed = false

        terminal = TerminalView(frame: .zero)
        super.init()
        window.delegate = self

        container.wantsLayer = true
        container.layer?.borderWidth = s.profile == .modern ? 2 : 0
        container.layer?.borderColor = s.terminalBorderColor.cgColor
        container.layer?.cornerRadius = s.profile == .modern ? CGFloat(s.terminalCornerRadius) : 0
        container.layer?.masksToBounds = true
        container.titleHeight = titleHeight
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
        let vintage = Settings.shared.profile == .vintage
        let inset: CGFloat = vintage ? 6 : 0
        titleBar.frame = NSRect(x: inset, y: b.height - titleHeight - inset, width: max(0, b.width - inset * 2), height: titleHeight)
        titleBar.autoresizingMask = [.width, .minYMargin]
        let content = NSRect(x: vintage ? 6 : 0, y: vintage ? 6 : 0, width: max(0, b.width - (vintage ? 12 : 0)), height: max(0, b.height - titleHeight - (vintage ? 12 : 0)))
        blurView.frame = content
        blurView.autoresizingMask = [.width, .height]
        terminal.frame = content
        terminal.autoresizingMask = [.width, .height]
        container.needsDisplay = true
    }

    /// Returns the wallpaper view and the rect (in its flipped coordinates) under the terminal area.
    private func currentWallpaper() -> (AsciiWallpaperView, NSRect)? {
        guard let (view, screen) = manager?.view(for: window.screen) else {
            excludedWallpaperView?.setTerminalRect(nil)
            excludedWallpaperView = nil
            return nil
        }
        if excludedWallpaperView !== view {
            excludedWallpaperView?.setTerminalRect(nil)
            excludedWallpaperView = view
        }
        let termRectInWindow = terminal.convert(terminal.bounds, to: nil)
        let onScreen = window.convertToScreen(termRectInWindow)
        let x = onScreen.minX - screen.frame.minX
        let yFromTop = screen.frame.maxY - onScreen.maxY
        let wallpaperRect = NSRect(x: x, y: yFromTop, width: onScreen.width, height: onScreen.height)
        view.setTerminalRect(window.isVisible ? wallpaperRect : nil)
        return (view, wallpaperRect)
    }

    @objc private func clearNotification() { clear() }

    @objc private func settingsChanged() {
        titleBar.title = Settings.shared.terminalTitle
        titleBar.needsDisplay = true
        let settings = Settings.shared
        container.layer?.borderWidth = settings.profile == .modern ? 2 : 0
        container.layer?.borderColor = settings.terminalBorderColor.cgColor
        container.layer?.cornerRadius = settings.profile == .modern ? CGFloat(settings.terminalCornerRadius) : 0
        window.hasShadow = settings.profile == .vintage
        container.needsDisplay = true
        titleBar.needsDisplay = true
        layoutSubviews()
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
        // Removing/hiding the terminal restores wallpaper glyphs in its old area.
        _ = currentWallpaper()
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
