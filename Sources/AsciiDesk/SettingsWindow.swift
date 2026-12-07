import AppKit
import UniformTypeIdentifiers

final class SettingsWindowController: NSObject {
    private let window: NSWindow
    private let s = Settings.shared

    private let titleField = NSTextField()
    private let fontPopup = NSPopUpButton()
    private let sizeField = NSTextField()
    private let stylePopup = NSPopUpButton()
    private let animPopup = NSPopUpButton()
    private let contrast = NSSlider(value: 1.2, minValue: 0.5, maxValue: 2.5, target: nil, action: nil)
    private let outlineThreshold = NSSlider(value: 0.12, minValue: 0.02, maxValue: 0.5, target: nil, action: nil)
    private let terminalOpacity = NSSlider(value: 0.78, minValue: 0.25, maxValue: 1, target: nil, action: nil)
    private let convertCheck = NSButton(checkboxWithTitle: "Convert to ASCII", target: nil, action: nil)
    private let invertCheck = NSButton(checkboxWithTitle: "Invert", target: nil, action: nil)
    private let edgeCheck = NSButton(checkboxWithTitle: "Outline only (edge detection)", target: nil, action: nil)
    private let showCheck = NSButton(checkboxWithTitle: "Show terminal window", target: nil, action: nil)
    private let rememberCheck = NSButton(checkboxWithTitle: "Remember terminal position", target: nil, action: nil)
    private let scanCheck = NSButton(checkboxWithTitle: "CRT scanlines", target: nil, action: nil)
    private let colorWell = NSColorWell()
    private let asciiColorWell = NSColorWell()
    private let background = NSSlider(value: 0, minValue: 0, maxValue: 0.5, target: nil, action: nil)
    private let imageLabel = NSTextField(labelWithString: "")

    override init() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 440, height: 520),
                          styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.title = "AsciiDesk Settings"
        window.isReleasedWhenClosed = false
        super.init()
        build()
        load()
    }

    func show() {
        load()
        window.center()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private func row(_ label: String, _ control: NSView) -> NSStackView {
        let l = NSTextField(labelWithString: label)
        l.alignment = .right
        l.widthAnchor.constraint(equalToConstant: 130).isActive = true
        let r = NSStackView(views: [l, control])
        r.orientation = .horizontal
        r.alignment = .centerY
        r.spacing = 8
        return r
    }

    private func build() {
        let monos = ["Menlo", "Monaco", "Courier New", "SF Mono", "Andale Mono", "Courier"]
        let available = monos.filter { NSFont(name: $0, size: 12) != nil }
        fontPopup.addItems(withTitles: available)
        stylePopup.addItems(withTitles: AsciiStyle.allCases.map { $0.rawValue })
        animPopup.addItems(withTitles: AnimationMode.allCases.map { $0.rawValue })

        titleField.widthAnchor.constraint(equalToConstant: 220).isActive = true
        sizeField.widthAnchor.constraint(equalToConstant: 60).isActive = true
        contrast.widthAnchor.constraint(equalToConstant: 220).isActive = true
        colorWell.widthAnchor.constraint(equalToConstant: 60).isActive = true
        asciiColorWell.widthAnchor.constraint(equalToConstant: 60).isActive = true
        background.widthAnchor.constraint(equalToConstant: 220).isActive = true
        outlineThreshold.widthAnchor.constraint(equalToConstant: 220).isActive = true
        terminalOpacity.widthAnchor.constraint(equalToConstant: 220).isActive = true

        let chooseImage = NSButton(title: "Choose source image…", target: self, action: #selector(pickImage))
        let resetImage = NSButton(title: "Reset", target: self, action: #selector(resetImageAction))
        let imageRow = NSStackView(views: [chooseImage, resetImage])
        let clearBtn = NSButton(title: "Clear terminal content", target: self, action: #selector(clearAction))

        for c in [titleField] { c.target = self; c.action = #selector(changed) }
        for p in [fontPopup, stylePopup, animPopup] { p.target = self; p.action = #selector(changed) }
        sizeField.target = self; sizeField.action = #selector(changed)
        contrast.target = self; contrast.action = #selector(changed)
        outlineThreshold.target = self; outlineThreshold.action = #selector(changed)
        terminalOpacity.target = self; terminalOpacity.action = #selector(changed)
        for c in [invertCheck, edgeCheck, showCheck, rememberCheck, scanCheck, convertCheck] {
            c.target = self; c.action = #selector(changed)
        }
        colorWell.target = self; colorWell.action = #selector(changed)
        asciiColorWell.target = self; asciiColorWell.action = #selector(changed)
        background.target = self; background.action = #selector(changed)

        let stack = NSStackView(views: [
            row("Terminal title", titleField),
            row("Font", fontPopup),
            row("Font size", sizeField),
            row("ASCII style", stylePopup),
            row("Animation", animPopup),
            row("Contrast", contrast),
            row("Outline threshold", outlineThreshold),
            row("Terminal backdrop opacity", terminalOpacity),
            row("Terminal text/filter color", colorWell),
            row("Wallpaper ASCII color", asciiColorWell),
            row("Background level", background),
            row("Source image", imageRow),
            row("", convertCheck),
            row("", imageLabel),
            row("", invertCheck),
            row("", edgeCheck),
            row("", scanCheck),
            row("", showCheck),
            row("", rememberCheck),
            row("", clearBtn),
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.distribution = .fill
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)

        window.contentView = stack
        window.setContentSize(stack.fittingSize)
    }

    private func load() {
        titleField.stringValue = s.terminalTitle
        fontPopup.selectItem(withTitle: s.fontName)
        sizeField.stringValue = String(format: "%.0f", s.fontSize)
        stylePopup.selectItem(withTitle: s.style.rawValue)
        animPopup.selectItem(withTitle: s.animation.rawValue)
        contrast.doubleValue = s.contrast
        outlineThreshold.doubleValue = s.outlineThreshold
        terminalOpacity.doubleValue = s.terminalBackgroundOpacity
        convertCheck.state = s.convertToASCII ? .on : .off
        invertCheck.state = s.invert ? .on : .off
        edgeCheck.state = s.edgeOnly ? .on : .off
        scanCheck.state = s.scanlines ? .on : .off
        showCheck.state = s.showTerminal ? .on : .off
        rememberCheck.state = s.rememberPosition ? .on : .off
        colorWell.color = s.terminalColor
        asciiColorWell.color = s.asciiColor
        background.doubleValue = s.backgroundWhite
        imageLabel.stringValue = s.sourceImagePath.map { ($0 as NSString).lastPathComponent } ?? "Built-in placeholder"
    }

    @objc private func changed() {
        s.terminalTitle = titleField.stringValue
        if let t = fontPopup.titleOfSelectedItem { s.fontName = t }
        s.fontSize = max(4, min(32, sizeField.doubleValue))
        if let t = stylePopup.titleOfSelectedItem, let v = AsciiStyle(rawValue: t) { s.style = v }
        if let t = animPopup.titleOfSelectedItem, let v = AnimationMode(rawValue: t) { s.animation = v }
        s.contrast = contrast.doubleValue
        s.outlineThreshold = outlineThreshold.doubleValue
        s.terminalBackgroundOpacity = terminalOpacity.doubleValue
        s.convertToASCII = convertCheck.state == .on
        s.invert = invertCheck.state == .on
        s.edgeOnly = edgeCheck.state == .on
        s.scanlines = scanCheck.state == .on
        s.showTerminal = showCheck.state == .on
        s.rememberPosition = rememberCheck.state == .on
        if !s.rememberPosition { s.savedTerminalFrame = nil }
        s.terminalColor = colorWell.color
        s.asciiColor = asciiColorWell.color
        s.backgroundWhite = background.doubleValue
    }

    @objc private func pickImage() {
        let p = NSOpenPanel()
        p.allowedContentTypes = [.image]
        p.canChooseDirectories = false
        if p.runModal() == .OK, let url = p.url {
            s.sourceImagePath = url.path
            load()
        }
    }

    @objc private func resetImageAction() { s.sourceImagePath = nil; load() }

    @objc private func clearAction() {
        NotificationCenter.default.post(name: Notification.Name("AsciiDeskClearTerminal"), object: nil)
    }
}
