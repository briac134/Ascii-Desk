import AppKit
import UniformTypeIdentifiers

final class SettingsWindowController: NSObject {
    private let window: NSWindow
    private let s = Settings.shared

    private let titleField = NSTextField()
    private let fontPopup = NSPopUpButton()
    private let sizeField = NSTextField()
    private let stylePopup = NSPopUpButton()
    private let colorModePopup = NSPopUpButton()
    private let animPopup = NSPopUpButton()
    private let contrast = NSSlider(value: 1.2, minValue: 0.5, maxValue: 2.5, target: nil, action: nil)
    private let subjectMaskThreshold = NSSlider(value: 0.12, minValue: 0.02, maxValue: 0.5, target: nil, action: nil)
    private let terminalOpacity = NSSlider(value: 0.78, minValue: 0.25, maxValue: 1, target: nil, action: nil)
    private let terminalCornerRadius = NSSlider(value: 5, minValue: 0, maxValue: 40, target: nil, action: nil)
    private let terminalTitleFontSize = NSSlider(value: 12, minValue: 8, maxValue: 32, target: nil, action: nil)
    private let terminalButtonStylePopup = NSPopUpButton()
    private let terminalButtonSize = NSSlider(value: 20, minValue: 8, maxValue: 32, target: nil, action: nil)
    private let terminalFontWeightPopup = NSPopUpButton()
    private let terminalLineSpacing = NSSlider(value: 0, minValue: -3, maxValue: 8, target: nil, action: nil)
    private let terminalCharacterSpacing = NSSlider(value: 0, minValue: -3, maxValue: 4, target: nil, action: nil)
    private let terminalTitleHighlightWell = NSColorWell()
    private let profilePopup = NSPopUpButton()
    private let vintageFaceWell = NSColorWell()
    private let vintageTitleWell = NSColorWell()
    private let vintageTitleTextWell = NSColorWell()
    private let vintageTextWell = NSColorWell()
    private let vintageClientWell = NSColorWell()
    private let vintageClientOpacity = NSSlider(value: 0.42, minValue: 0, maxValue: 1, target: nil, action: nil)
    private let promptHighlightCheck = NSButton(checkboxWithTitle: "Highlight prompt user@host", target: nil, action: nil)
    private let convertCheck = NSButton(checkboxWithTitle: "Convert to ASCII", target: nil, action: nil)
    private let invertCheck = NSButton(checkboxWithTitle: "Invert", target: nil, action: nil)
    private let subjectDetectionCheck = NSButton(checkboxWithTitle: "Subject detection (isolate main subject)", target: nil, action: nil)
    private let showCheck = NSButton(checkboxWithTitle: "Show terminal window", target: nil, action: nil)
    private let rememberCheck = NSButton(checkboxWithTitle: "Remember terminal position", target: nil, action: nil)
    private let scanCheck = NSButton(checkboxWithTitle: "CRT scanlines", target: nil, action: nil)
    private let colorWell = NSColorWell()
    private let terminalTintWell = NSColorWell()
    private let terminalBorderWell = NSColorWell()
    private let filterColorWell = NSColorWell()
    private let wallpaperColorWell = NSColorWell()
    private let blurSlider = NSSlider(value: 0.55, minValue: 0, maxValue: 1, target: nil, action: nil)
    private let asciiColorWell = NSColorWell()
    private let background = NSSlider(value: 0, minValue: 0, maxValue: 0.5, target: nil, action: nil)
    private let imageLabel = NSTextField(labelWithString: "")
    private let cropPreview = CropPreviewView(frame: NSRect(x: 0, y: 0, width: 360, height: 200), image: nil)
    private let cropZoom = NSSlider(value: 1, minValue: 1, maxValue: 4, target: nil, action: nil)
    private let cropHorizontal = NSSlider(value: 0.5, minValue: 0, maxValue: 1, target: nil, action: nil)
    private let cropVertical = NSSlider(value: 0.5, minValue: 0, maxValue: 1, target: nil, action: nil)

    override init() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 780),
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
        let views: [NSView]
        if label.isEmpty {
            // Unlabelled checkboxes should start at the section's leading edge,
            // not inherit a 150-point empty label column.
            views = [control]
        } else {
            let l = NSTextField(labelWithString: label)
            l.alignment = .right
            l.widthAnchor.constraint(equalToConstant: 150).isActive = true
            views = [l, control]
        }
        let r = NSStackView(views: views)
        r.orientation = .horizontal
        r.alignment = .centerY
        r.distribution = .fill
        r.spacing = 8
        r.setContentHuggingPriority(.required, for: .vertical)
        return r
    }

    /// A section is composed entirely of arranged subviews so its title and
    /// controls participate in the same measured, scrollable layout.
    private func section(_ title: String, _ controls: [NSView]) -> NSStackView {
        let heading = NSTextField(labelWithString: title)
        heading.font = .systemFont(ofSize: 13, weight: .semibold)
        let content = NSStackView(views: controls)
        content.orientation = .vertical
        content.alignment = .leading
        content.distribution = .fill
        content.spacing = 9
        content.setContentHuggingPriority(.required, for: .vertical)
        content.setContentCompressionResistancePriority(.required, for: .vertical)

        let group = NSStackView(views: [heading, content])
        group.orientation = .vertical
        group.alignment = .leading
        group.distribution = .fill
        group.spacing = 10
        group.setContentHuggingPriority(.required, for: .vertical)
        group.setContentCompressionResistancePriority(.required, for: .vertical)
        content.widthAnchor.constraint(equalTo: group.widthAnchor).isActive = true
        for control in controls where control is NSTextField {
            control.widthAnchor.constraint(equalTo: content.widthAnchor).isActive = true
        }
        return group
    }

    private func build() {
        let monos = ["Menlo", "Monaco", "Courier New", "SF Mono", "Andale Mono", "Courier"]
        let available = monos.filter { NSFont(name: $0, size: 12) != nil }
        fontPopup.addItems(withTitles: available)
        stylePopup.addItems(withTitles: AsciiStyle.allCases.map { $0.rawValue })
        colorModePopup.addItems(withTitles: WallpaperColorMode.allCases.map { $0.rawValue })
        animPopup.addItems(withTitles: AnimationMode.allCases.map { $0.rawValue })
        terminalButtonStylePopup.addItems(withTitles: TerminalButtonStyle.allCases.map { $0.rawValue })
        terminalFontWeightPopup.addItems(withTitles: TerminalFontWeight.allCases.map { $0.rawValue })
        profilePopup.addItems(withTitles: TerminalProfile.allCases.map { $0.rawValue })

        titleField.widthAnchor.constraint(equalToConstant: 220).isActive = true
        sizeField.widthAnchor.constraint(equalToConstant: 60).isActive = true
        for popup in [fontPopup, stylePopup, colorModePopup, animPopup, terminalButtonStylePopup, terminalFontWeightPopup, profilePopup] {
            popup.widthAnchor.constraint(equalToConstant: 220).isActive = true
        }
        contrast.widthAnchor.constraint(equalToConstant: 220).isActive = true
        for well in [colorWell, terminalTintWell, terminalBorderWell, filterColorWell, wallpaperColorWell, asciiColorWell, terminalTitleHighlightWell, vintageFaceWell, vintageTitleWell, vintageTitleTextWell, vintageTextWell, vintageClientWell] {
            well.widthAnchor.constraint(equalToConstant: 60).isActive = true
        }
        background.widthAnchor.constraint(equalToConstant: 220).isActive = true
        subjectMaskThreshold.widthAnchor.constraint(equalToConstant: 220).isActive = true
        terminalOpacity.widthAnchor.constraint(equalToConstant: 220).isActive = true
        terminalCornerRadius.widthAnchor.constraint(equalToConstant: 220).isActive = true
        terminalTitleFontSize.widthAnchor.constraint(equalToConstant: 220).isActive = true
        terminalButtonSize.widthAnchor.constraint(equalToConstant: 220).isActive = true
        terminalLineSpacing.widthAnchor.constraint(equalToConstant: 220).isActive = true
        terminalCharacterSpacing.widthAnchor.constraint(equalToConstant: 220).isActive = true
        blurSlider.widthAnchor.constraint(equalToConstant: 220).isActive = true
        vintageClientOpacity.widthAnchor.constraint(equalToConstant: 220).isActive = true

        let chooseImage = NSButton(title: "Choose source image…", target: self, action: #selector(pickImage))
        let adjustCrop = NSButton(title: "Adjust crop…", target: self, action: #selector(adjustCropAction))
        let resetImage = NSButton(title: "Reset", target: self, action: #selector(resetImageAction))
        let imageRow = NSStackView(views: [chooseImage, adjustCrop, resetImage])
        let cropTitle = NSTextField(labelWithString: "Image crop preview — drag the rectangle or use the controls")
        cropPreview.widthAnchor.constraint(equalToConstant: 500).isActive = true
        cropPreview.heightAnchor.constraint(equalToConstant: 240).isActive = true
        for slider in [cropZoom, cropHorizontal, cropVertical] {
            slider.widthAnchor.constraint(equalToConstant: 340).isActive = true
            slider.target = self
            slider.action = #selector(cropControlsChanged)
        }
        cropPreview.onDrag = { [weak self] dx, dy in self?.moveSettingsCrop(dx: dx, dy: dy) }
        let clearBtn = NSButton(title: "Clear terminal content", target: self, action: #selector(clearAction))

        for c in [titleField] { c.target = self; c.action = #selector(changed) }
        for p in [fontPopup, stylePopup, colorModePopup, animPopup, terminalButtonStylePopup, terminalFontWeightPopup, profilePopup] { p.target = self; p.action = #selector(changed) }
        sizeField.target = self; sizeField.action = #selector(changed)
        contrast.target = self; contrast.action = #selector(changed)
        subjectMaskThreshold.target = self; subjectMaskThreshold.action = #selector(changed)
        terminalOpacity.target = self; terminalOpacity.action = #selector(changed)
        terminalCornerRadius.target = self; terminalCornerRadius.action = #selector(changed)
        terminalTitleFontSize.target = self; terminalTitleFontSize.action = #selector(changed)
        terminalButtonSize.target = self; terminalButtonSize.action = #selector(changed)
        terminalLineSpacing.target = self; terminalLineSpacing.action = #selector(changed)
        terminalCharacterSpacing.target = self; terminalCharacterSpacing.action = #selector(changed)
        terminalTitleHighlightWell.target = self; terminalTitleHighlightWell.action = #selector(changed)
        for well in [vintageFaceWell, vintageTitleWell, vintageTitleTextWell, vintageTextWell, vintageClientWell] { well.target = self; well.action = #selector(changed) }
        vintageClientOpacity.target = self; vintageClientOpacity.action = #selector(changed)
        promptHighlightCheck.target = self; promptHighlightCheck.action = #selector(changed)
        for c in [invertCheck, subjectDetectionCheck, showCheck, rememberCheck, scanCheck, convertCheck] {
            c.target = self; c.action = #selector(changed)
        }
        colorWell.target = self; colorWell.action = #selector(changed)
        asciiColorWell.target = self; asciiColorWell.action = #selector(changed)
        terminalTintWell.target = self; terminalTintWell.action = #selector(changed)
        terminalBorderWell.target = self; terminalBorderWell.action = #selector(changed)
        filterColorWell.target = self; filterColorWell.action = #selector(changed)
        wallpaperColorWell.target = self; wallpaperColorWell.action = #selector(changed)
        blurSlider.target = self; blurSlider.action = #selector(changed)
        background.target = self; background.action = #selector(changed)

        let categories: [(String, [NSView])] = [
            ("Wallpaper", [
                section("Source image & crop", [
                    row("Source image", imageRow), row("", imageLabel), cropTitle, cropPreview,
                    row("Crop zoom", cropZoom), row("Crop horizontal", cropHorizontal), row("Crop vertical", cropVertical)
                ]),
                section("ASCII appearance", [
                    row("Color mode", colorModePopup), row("ASCII style", stylePopup), row("ASCII font", fontPopup),
                    row("Font size (pt)", sizeField), row("Contrast", contrast), row("Background level", background),
                    row("Custom ASCII color", asciiColorWell), row("Wallpaper background", wallpaperColorWell), row("Animation", animPopup)
                ]),
                section("Subject detection", [
                    row("", subjectDetectionCheck), row("Mask threshold", subjectMaskThreshold),
                    row("", convertCheck), row("", invertCheck)
                ])
            ]),
            ("Terminal", [
                section("Profile & shell display", [
                    row("Profile", profilePopup), row("Window title / prompt", titleField),
                    row("Prompt highlight", terminalTitleHighlightWell), row("", promptHighlightCheck), row("", clearBtn)
                ]),
                section("Modern profile", [
                    row("Terminal text color", colorWell), row("Terminal tint", terminalTintWell),
                    row("Filter color", filterColorWell), row("Border color", terminalBorderWell),
                    row("Backdrop opacity", terminalOpacity), row("Focus blur", blurSlider),
                    row("Corner radius", terminalCornerRadius), row("Header size", terminalTitleFontSize),
                    row("Header button style", terminalButtonStylePopup), row("Header button size", terminalButtonSize),
                    row("Text weight", terminalFontWeightPopup), row("Line spacing", terminalLineSpacing),
                    row("Character spacing", terminalCharacterSpacing)
                ]),
                section("Vintage profile", [
                    row("Window face", vintageFaceWell), row("Title bar", vintageTitleWell),
                    row("Title text", vintageTitleTextWell), row("Terminal text", vintageTextWell),
                    row("Client tint", vintageClientWell), row("Client opacity", vintageClientOpacity)
                ])
            ]),
            ("Behavior & Advanced", [
                section("Window behavior", [row("", showCheck), row("", rememberCheck)]),
                section("Display effects", [row("", scanCheck)]),
                section("Notes", [NSTextField(wrappingLabelWithString: "Changes apply immediately. Original colors use each sampled image cell's cached color; the terminal filter remains independently tinted.")])
            ])
        ]

        let tabs = NSTabView(frame: NSRect(x: 0, y: 0, width: 720, height: 620))
        tabs.tabViewType = .topTabsBezelBorder
        tabs.autoresizingMask = [.width, .height]
        for (title, controls) in categories {
            let stack = FlippedSettingsStackView(views: controls)
            stack.translatesAutoresizingMaskIntoConstraints = false
            stack.orientation = .vertical
            stack.alignment = .leading
            stack.distribution = .fill
            stack.spacing = 14
            stack.edgeInsets = NSEdgeInsets(top: 16, left: 16, bottom: 16, right: 16)
            stack.setContentHuggingPriority(.required, for: .vertical)
            stack.setContentCompressionResistancePriority(.required, for: .vertical)
            for section in controls {
                section.widthAnchor.constraint(equalTo: stack.widthAnchor, constant: -32).isActive = true
            }

            let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 720, height: 590))
            scroll.autoresizingMask = [.width, .height]
            scroll.hasVerticalScroller = true
            scroll.autohidesScrollers = true
            scroll.borderType = .noBorder
            let documentView = FlippedSettingsDocumentView(
                frame: NSRect(x: 0, y: 0, width: 680, height: 590)
            )
            documentView.translatesAutoresizingMaskIntoConstraints = false
            documentView.addSubview(stack)
            scroll.documentView = documentView
            NSLayoutConstraint.activate([
                documentView.widthAnchor.constraint(equalTo: scroll.contentView.widthAnchor, constant: 0),
                documentView.heightAnchor.constraint(greaterThanOrEqualTo: scroll.contentView.heightAnchor, constant: 0),
                stack.leadingAnchor.constraint(equalTo: documentView.leadingAnchor),
                stack.trailingAnchor.constraint(equalTo: documentView.trailingAnchor),
                stack.topAnchor.constraint(equalTo: documentView.topAnchor),
                stack.bottomAnchor.constraint(equalTo: documentView.bottomAnchor)
            ])
            let item = NSTabViewItem(identifier: title)
            item.label = title
            item.view = scroll
            tabs.addTabViewItem(item)
        }
        window.contentView = tabs
        window.setContentSize(NSSize(width: 720, height: 620))
    }

    private func load() {
        profilePopup.selectItem(withTitle: s.profile.rawValue)
        let vintageEnabled = s.profile == .vintage
        vintageFaceWell.isEnabled = vintageEnabled
        vintageTitleWell.isEnabled = vintageEnabled
        vintageTitleTextWell.isEnabled = vintageEnabled
        vintageTextWell.isEnabled = vintageEnabled
        vintageClientWell.isEnabled = vintageEnabled
        vintageClientOpacity.isEnabled = vintageEnabled
        colorWell.isEnabled = !vintageEnabled
        vintageTextWell.isEnabled = vintageEnabled
        terminalTintWell.isEnabled = !vintageEnabled
        filterColorWell.isEnabled = true
        terminalBorderWell.isEnabled = !vintageEnabled
        terminalOpacity.isEnabled = !vintageEnabled
        terminalCornerRadius.isEnabled = !vintageEnabled
        terminalTitleFontSize.isEnabled = !vintageEnabled
        terminalButtonStylePopup.isEnabled = !vintageEnabled
        terminalButtonSize.isEnabled = !vintageEnabled
        terminalFontWeightPopup.isEnabled = !vintageEnabled
        terminalLineSpacing.isEnabled = !vintageEnabled
        terminalCharacterSpacing.isEnabled = !vintageEnabled
        terminalTitleHighlightWell.isEnabled = !vintageEnabled
        vintageFaceWell.color = s.vintageFaceColor
        vintageTitleWell.color = s.vintageTitleColor
        vintageTitleTextWell.color = s.vintageTitleTextColor
        vintageTextWell.color = s.vintageTextColor
        vintageClientWell.color = s.vintageClientColor
        vintageClientOpacity.doubleValue = s.vintageClientOpacity
        titleField.stringValue = s.terminalTitle
        fontPopup.selectItem(withTitle: s.fontName)
        sizeField.stringValue = String(format: "%.0f", s.fontSize)
        stylePopup.selectItem(withTitle: s.style.rawValue)
        colorModePopup.selectItem(withTitle: s.wallpaperColorMode.rawValue)
        asciiColorWell.isEnabled = s.wallpaperColorMode == .monochrome
        animPopup.selectItem(withTitle: s.animation.rawValue)
        contrast.doubleValue = s.contrast
        subjectMaskThreshold.doubleValue = s.subjectMaskThreshold
        subjectMaskThreshold.isEnabled = s.subjectDetection
        terminalOpacity.doubleValue = s.terminalBackgroundOpacity
        terminalCornerRadius.doubleValue = s.terminalCornerRadius
        terminalTitleFontSize.doubleValue = s.terminalTitleFontSize
        terminalButtonStylePopup.selectItem(withTitle: s.terminalButtonStyle.rawValue)
        terminalButtonSize.doubleValue = s.terminalButtonSize
        terminalFontWeightPopup.selectItem(withTitle: s.terminalFontWeight.rawValue)
        terminalLineSpacing.doubleValue = s.terminalLineSpacing
        terminalCharacterSpacing.doubleValue = s.terminalCharacterSpacing
        terminalTitleHighlightWell.color = s.promptUserHostHighlightColor
        promptHighlightCheck.state = s.promptUserHostHighlight ? .on : .off
        convertCheck.state = s.convertToASCII ? .on : .off
        invertCheck.state = s.invert ? .on : .off
        subjectDetectionCheck.state = s.subjectDetection ? .on : .off
        scanCheck.state = s.scanlines ? .on : .off
        showCheck.state = s.showTerminal ? .on : .off
        rememberCheck.state = s.rememberPosition ? .on : .off
        colorWell.color = s.terminalTextColor
        terminalTintWell.color = s.terminalTintColor
        terminalBorderWell.color = s.terminalBorderColor
        filterColorWell.color = s.filterColor
        wallpaperColorWell.color = s.wallpaperColor
        blurSlider.doubleValue = s.blurIntensity
        asciiColorWell.color = s.asciiColor
        background.doubleValue = s.backgroundWhite
        let image = s.sourceImagePath.flatMap { NSImage(contentsOfFile: $0) }
        if s.sourceImagePath.flatMap({ NSImage(contentsOfFile: $0) }) != nil {
            imageLabel.stringValue = s.sourceImagePath.map { ($0 as NSString).lastPathComponent } ?? "Source image"
        } else if let path = s.sourceImagePath {
            imageLabel.stringValue = "Image unavailable: \((path as NSString).lastPathComponent) — placeholder shown"
        } else {
            imageLabel.stringValue = "Built-in placeholder (preview shown below)"
        }
        cropPreview.image = image
        let crop = s.cropRect ?? defaultCrop(for: image)
        cropPreview.crop = crop
        let base = baseCropSize(for: image)
        let zoom = min(4, max(1, min(base.width / max(0.01, crop.width), base.height / max(0.01, crop.height))))
        cropZoom.doubleValue = Double(zoom)
        let w = base.width / zoom, h = base.height / zoom
        cropHorizontal.doubleValue = Double(min(1, max(0, crop.minX / max(0.0001, 1 - w))))
        cropVertical.doubleValue = Double(min(1, max(0, crop.minY / max(0.0001, 1 - h))))
        cropPreview.needsDisplay = true
    }

    private func baseCropSize(for image: NSImage?) -> CGSize {
        let screen = NSScreen.main?.frame.size ?? NSSize(width: 16, height: 9)
        let imageSize = image?.size ?? screen
        let aspect = (screen.width / max(1, screen.height)) * (imageSize.height / max(1, imageSize.width))
        return aspect >= 1 ? CGSize(width: 1, height: 1 / aspect) : CGSize(width: aspect, height: 1)
    }

    private func defaultCrop(for image: NSImage?) -> CGRect {
        let size = baseCropSize(for: image)
        return CGRect(x: (1 - size.width) / 2, y: (1 - size.height) / 2, width: size.width, height: size.height)
    }

    @objc private func cropControlsChanged() {
        let base = baseCropSize(for: cropPreview.image)
        let w = base.width / CGFloat(cropZoom.doubleValue)
        let h = base.height / CGFloat(cropZoom.doubleValue)
        let x = CGFloat(cropHorizontal.doubleValue) * (1 - w)
        let y = CGFloat(cropVertical.doubleValue) * (1 - h)
        cropPreview.crop = CGRect(x: x, y: y, width: w, height: h)
        cropPreview.needsDisplay = true
        s.cropRect = cropPreview.crop
    }

    private func moveSettingsCrop(dx: CGFloat, dy: CGFloat) {
        let maxX = max(0, 1 - cropPreview.crop.width)
        let maxY = max(0, 1 - cropPreview.crop.height)
        cropHorizontal.doubleValue = Double(min(1, max(0, cropPreview.crop.minX + dx)) / max(0.0001, maxX))
        cropVertical.doubleValue = Double(min(1, max(0, cropPreview.crop.minY + dy)) / max(0.0001, maxY))
        cropControlsChanged()
    }

    @objc private func changed() {
        if let raw = profilePopup.titleOfSelectedItem, let profile = TerminalProfile(rawValue: raw), profile != s.profile {
            s.profile = profile
            load()
        }
        s.vintageFaceColor = vintageFaceWell.color
        s.vintageTitleColor = vintageTitleWell.color
        s.vintageTitleTextColor = vintageTitleTextWell.color
        s.vintageTextColor = vintageTextWell.color
        s.vintageClientColor = vintageClientWell.color
        s.vintageClientOpacity = vintageClientOpacity.doubleValue
        s.terminalTitle = titleField.stringValue
        if let t = fontPopup.titleOfSelectedItem { s.fontName = t }
        s.fontSize = max(4, min(32, sizeField.doubleValue))
        if let t = stylePopup.titleOfSelectedItem, let v = AsciiStyle(rawValue: t) { s.style = v }
        if let t = colorModePopup.titleOfSelectedItem, let v = WallpaperColorMode(rawValue: t) { s.wallpaperColorMode = v }
        asciiColorWell.isEnabled = s.wallpaperColorMode == .monochrome
        if let t = animPopup.titleOfSelectedItem, let v = AnimationMode(rawValue: t) { s.animation = v }
        s.contrast = contrast.doubleValue
        s.subjectMaskThreshold = subjectMaskThreshold.doubleValue
        s.terminalBackgroundOpacity = terminalOpacity.doubleValue
        s.terminalCornerRadius = terminalCornerRadius.doubleValue
        s.terminalTitleFontSize = terminalTitleFontSize.doubleValue
        if let t = terminalButtonStylePopup.titleOfSelectedItem, let v = TerminalButtonStyle(rawValue: t) { s.terminalButtonStyle = v }
        s.terminalButtonSize = terminalButtonSize.doubleValue
        if let t = terminalFontWeightPopup.titleOfSelectedItem, let v = TerminalFontWeight(rawValue: t) { s.terminalFontWeight = v }
        s.terminalLineSpacing = terminalLineSpacing.doubleValue
        s.terminalCharacterSpacing = terminalCharacterSpacing.doubleValue
        s.promptUserHostHighlightColor = terminalTitleHighlightWell.color
        s.promptUserHostHighlight = promptHighlightCheck.state == .on
        s.convertToASCII = convertCheck.state == .on
        s.invert = invertCheck.state == .on
        s.subjectDetection = subjectDetectionCheck.state == .on
        subjectMaskThreshold.isEnabled = s.subjectDetection
        s.scanlines = scanCheck.state == .on
        s.showTerminal = showCheck.state == .on
        s.rememberPosition = rememberCheck.state == .on
        if !s.rememberPosition { s.savedTerminalFrame = nil }
        s.terminalTextColor = colorWell.color
        s.terminalTintColor = terminalTintWell.color
        s.terminalBorderColor = terminalBorderWell.color
        s.filterColor = filterColorWell.color
        s.wallpaperColor = wallpaperColorWell.color
        s.blurIntensity = blurSlider.doubleValue
        s.asciiColor = asciiColorWell.color
        s.backgroundWhite = background.doubleValue
    }

    @objc private func pickImage() {
        let p = NSOpenPanel()
        p.allowedContentTypes = [.image]
        p.canChooseDirectories = false
        if p.runModal() == .OK, let url = p.url, let image = NSImage(contentsOf: url) {
            let crop = CropSelectionController(image: image).run()
            if let crop { s.sourceImagePath = url.path; s.cropRect = crop; load() }
        }
    }

    @objc private func adjustCropAction() {
        guard let path = s.sourceImagePath, let image = NSImage(contentsOfFile: path) else { return }
        if let crop = CropSelectionController(image: image, initialCrop: s.cropRect).run() {
            s.cropRect = crop
            load()
        }
    }

    @objc private func resetImageAction() { s.sourceImagePath = nil; s.cropRect = nil; load() }

    @objc private func clearAction() {
        NotificationCenter.default.post(name: Notification.Name("AsciiDeskClearTerminal"), object: nil)
    }
}

/// Simple crop picker: zoom plus horizontal/vertical positioning with a live overlay preview.
private final class CropSelectionController: NSObject {
    private let image: NSImage
    private let panel: NSWindow
    private let preview: CropPreviewView
    private let zoom = NSSlider(value: 1, minValue: 1, maxValue: 4, target: nil, action: nil)
    private let horizontal = NSSlider(value: 0.5, minValue: 0, maxValue: 1, target: nil, action: nil)
    private let vertical = NSSlider(value: 0.5, minValue: 0, maxValue: 1, target: nil, action: nil)
    private var result: CGRect?

    init(image: NSImage, initialCrop: CGRect? = nil) {
        self.image = image
        preview = CropPreviewView(frame: NSRect(x: 0, y: 0, width: 360, height: 200), image: image)
        panel = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 370),
                         styleMask: [.titled], backing: .buffered, defer: false)
        super.init()
        panel.title = "Choose image crop"
        zoom.target = self; zoom.action = #selector(sliderChanged)
        horizontal.target = self; horizontal.action = #selector(sliderChanged)
        vertical.target = self; vertical.action = #selector(sliderChanged)
        let ok = NSButton(title: "Use crop", target: self, action: #selector(accept))
        let cancel = NSButton(title: "Cancel", target: self, action: #selector(cancel))
        let buttons = NSStackView(views: [cancel, ok]); buttons.orientation = .horizontal; buttons.alignment = .centerY
        let stack = NSStackView(views: [preview, row("Zoom", zoom), row("Horizontal", horizontal), row("Vertical", vertical), buttons])
        stack.orientation = .vertical; stack.alignment = .leading; stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 16, left: 20, bottom: 16, right: 20)
        zoom.widthAnchor.constraint(equalToConstant: 340).isActive = true
        horizontal.widthAnchor.constraint(equalToConstant: 340).isActive = true
        vertical.widthAnchor.constraint(equalToConstant: 340).isActive = true
        panel.contentView = stack
        panel.setContentSize(stack.fittingSize)
        if let initialCrop {
            let screen = NSScreen.main?.frame.size ?? NSSize(width: 16, height: 9)
            let size = image.size
            let aspect = (screen.width / max(1, screen.height)) * (size.height / max(1, size.width))
            let baseW: CGFloat = aspect >= 1 ? 1 : aspect
            let baseH: CGFloat = aspect >= 1 ? 1 / aspect : 1
            let cropW = max(0.01, initialCrop.width), cropH = max(0.01, initialCrop.height)
            zoom.doubleValue = min(4, max(1, Double(min(baseW / cropW, baseH / cropH))))
            let w = baseW / CGFloat(zoom.doubleValue), h = baseH / CGFloat(zoom.doubleValue)
            horizontal.doubleValue = Double(min(1, max(0, initialCrop.minX / max(0.0001, 1 - w))))
            vertical.doubleValue = Double(min(1, max(0, initialCrop.minY / max(0.0001, 1 - h))))
        }
        preview.onDrag = { [weak self] dx, dy in
            guard let self else { return }
            self.moveCrop(dx: dx, dy: dy)
        }
        refresh()
    }

    private func row(_ title: String, _ control: NSView) -> NSView {
        let label = NSTextField(labelWithString: title); label.widthAnchor.constraint(equalToConstant: 75).isActive = true
        let stack = NSStackView(views: [label, control]); stack.orientation = .horizontal; stack.spacing = 8
        return stack
    }
    @objc private func sliderChanged() { refresh() }
    private func moveCrop(dx: CGFloat, dy: CGFloat) {
        let maxX = max(0, 1 - preview.crop.width), maxY = max(0, 1 - preview.crop.height)
        horizontal.doubleValue = Double(min(1, max(0, preview.crop.minX + dx)) / max(0.0001, maxX))
        vertical.doubleValue = Double(min(1, max(0, preview.crop.minY + dy)) / max(0.0001, maxY))
        refresh()
    }
    private func refresh() {
        let screen = NSScreen.main?.frame.size ?? NSSize(width: 16, height: 9)
        let imageSize = image.size
        let aspect = (screen.width / max(1, screen.height)) * (imageSize.height / max(1, imageSize.width))
        var w: CGFloat = 1, h: CGFloat = 1
        if aspect >= 1 { h = 1 / aspect } else { w = aspect }
        w /= CGFloat(zoom.doubleValue); h /= CGFloat(zoom.doubleValue)
        let x = CGFloat(horizontal.doubleValue) * (1 - w), y = CGFloat(vertical.doubleValue) * (1 - h)
        preview.crop = CGRect(x: x, y: y, width: w, height: h)
        preview.needsDisplay = true
        result = preview.crop
    }
    func run() -> CGRect? {
        NSApp.activate(ignoringOtherApps: true)
        panel.center()
        let response = NSApp.runModal(for: panel)
        panel.orderOut(nil)
        return response == .OK ? result : nil
    }
    @objc private func accept() { NSApp.stopModal(withCode: .OK) }
    @objc private func cancel() { NSApp.stopModal(withCode: .cancel) }
}

private final class CropPreviewView: NSView {
    var image: NSImage?
    var crop = CGRect(x: 0, y: 0, width: 1, height: 1)
    var onDrag: ((CGFloat, CGFloat) -> Void)?
    private var previousDragPoint: NSPoint?
    init(frame: NSRect, image: NSImage?) { self.image = image; super.init(frame: frame) }
    required init?(coder: NSCoder) { fatalError() }
    override func mouseDown(with event: NSEvent) { previousDragPoint = convert(event.locationInWindow, from: nil) }
    override func mouseDragged(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard let previousDragPoint else { self.previousDragPoint = point; return }
        let sourceSize = image?.size ?? (NSScreen.main?.frame.size ?? NSSize(width: 16, height: 9))
        let sourceAspect = sourceSize.width / max(1, sourceSize.height)
        let boxAspect = bounds.width / max(1, bounds.height)
        var imageRect = bounds
        if sourceAspect > boxAspect { imageRect.size.height = bounds.width / sourceAspect; imageRect.origin.y = bounds.midY - imageRect.height / 2 }
        else { imageRect.size.width = bounds.height * sourceAspect; imageRect.origin.x = bounds.midX - imageRect.width / 2 }
        let dx = (point.x - previousDragPoint.x) / max(1, imageRect.width)
        let dy = (previousDragPoint.y - point.y) / max(1, imageRect.height)
        onDrag?(dx, dy)
        self.previousDragPoint = point
    }
    override func mouseUp(with event: NSEvent) { previousDragPoint = nil }
    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill(); bounds.fill()
        let sourceSize = image?.size ?? (NSScreen.main?.frame.size ?? NSSize(width: 16, height: 9))
        let sourceAspect = sourceSize.width / max(1, sourceSize.height)
        let boxAspect = bounds.width / max(1, bounds.height)
        var imageRect = bounds
        if sourceAspect > boxAspect { imageRect.size.height = bounds.width / sourceAspect; imageRect.origin.y = bounds.midY - imageRect.height / 2 }
        else { imageRect.size.width = bounds.height * sourceAspect; imageRect.origin.x = bounds.midX - imageRect.width / 2 }
        if let image {
            image.draw(in: imageRect, from: .zero, operation: .sourceOver, fraction: 1)
        } else {
            NSColor(calibratedWhite: 0.12, alpha: 1).setFill()
            NSBezierPath(rect: imageRect).fill()
            let message = "No source image selected\nChoose an image to preview its crop"
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 14, weight: .medium), .foregroundColor: NSColor.white, .paragraphStyle: paragraph]
            (message as NSString).draw(in: imageRect.insetBy(dx: 12, dy: 12), withAttributes: attributes)
        }
        let r = NSRect(x: imageRect.minX + crop.minX * imageRect.width,
                       y: imageRect.maxY - (crop.minY + crop.height) * imageRect.height,
                       width: crop.width * imageRect.width, height: crop.height * imageRect.height)
        NSColor.black.withAlphaComponent(0.45).setFill()
        let shade = NSBezierPath(rect: bounds); shade.appendRect(r); shade.windingRule = .evenOdd; shade.fill()
        NSColor.systemGreen.setStroke(); NSBezierPath(rect: r).stroke()
    }
}

/// Gives scrollable settings content a top-origin coordinate system.
private final class FlippedSettingsDocumentView: NSView {
    override var isFlipped: Bool { true }
}

/// Keeps the vertical stack's first arranged control at the top edge.
private final class FlippedSettingsStackView: NSStackView {
    override var isFlipped: Bool { true }
}
