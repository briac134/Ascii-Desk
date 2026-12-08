import AppKit

/// Renders the ASCII wallpaper. Can render in two modes:
/// - full: white ASCII on background
/// - filtered: ASCII drawn in green but only inside a clip rect (used by the terminal)
final class AsciiWallpaperView: NSView {

    private var grid: AsciiGrid?
    private var cellSize = NSSize(width: 5, height: 9)
    private var terminalRect: NSRect?
    private var timer: Timer?
    private var mouseLocation = NSPoint(x: -1000, y: -1000)
    private var phase: Double = 0
    private var rebuildToken = 0

    override var isFlipped: Bool { true }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged),
                                               name: Settings.changed, object: nil)
        rebuild()
        restartTimer()
    }
    required init?(coder: NSCoder) { fatalError() }

    deinit { timer?.invalidate() }

    override func layout() {
        super.layout()
        rebuild()
    }

    @objc private func settingsChanged() {
        rebuild()
        restartTimer()
        needsDisplay = true
    }

    private func restartTimer() {
        timer?.invalidate()
        let s = Settings.shared
        guard s.animation != .none else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 20.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.phase += 0.05
            self.needsDisplay = true
        }
    }

    /// Called by the manager when the global mouse moves.
    func updateMouse(_ screenPoint: NSPoint) {
        guard let w = window else { return }
        let inWindow = w.convertFromScreen(NSRect(origin: screenPoint, size: .zero)).origin
        mouseLocation = convert(inWindow, from: nil)
        if Settings.shared.animation == .mouseReveal { needsDisplay = true }
    }

    private func font() -> NSFont {
        let s = Settings.shared
        return NSFont(name: s.fontName, size: CGFloat(s.fontSize))
            ?? NSFont.monospacedSystemFont(ofSize: CGFloat(s.fontSize), weight: .regular)
    }

    private func rebuild() {
        let s = Settings.shared
        let f = font()
        let advance = f.maximumAdvancement.width
        let lineHeight = f.ascender - f.descender + f.leading
        cellSize = NSSize(width: max(2, advance), height: max(3, lineHeight))

        let cols = max(1, Int(bounds.width / cellSize.width))
        let rows = max(1, Int(bounds.height / cellSize.height))
        let cellAspect = cellSize.height / max(1, cellSize.width)

        rebuildToken += 1
        let token = rebuildToken
        guard s.convertToASCII else { grid = nil; needsDisplay = true; return }
        let image = sourceImage()
        let style = s.style, contrast = s.contrast, invert = s.invert
        let isolate = s.subjectDetection, threshold = s.subjectMaskThreshold
        let crop = s.cropRect, path = s.sourceImagePath ?? "<placeholder>"
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = AsciiGenerator.generate(image: image, cols: cols, rows: rows,
                                                 style: style, contrast: contrast, invert: invert,
                                                 subjectDetection: isolate, subjectMaskThreshold: threshold,
                                                 cropRect: crop, cellAspect: cellAspect, maskCacheKey: path)
            DispatchQueue.main.async {
                guard let self, self.rebuildToken == token else { return }
                self.grid = result
                self.needsDisplay = true
            }
        }
    }

    /// Keep the wallpaper glyph layer out from underneath the terminal. The terminal
    /// draws the same cached grid in this screen-space rectangle, recolored only.
    func setTerminalRect(_ rect: NSRect?) {
        guard terminalRect != rect else { return }
        terminalRect = rect
        needsDisplay = true
    }

    private func sourceImage() -> NSImage {
        if let p = Settings.shared.sourceImagePath, let img = NSImage(contentsOfFile: p) { return img }
        return AsciiGenerator.placeholderImage(size: NSSize(width: 1600, height: 900))
    }

    private func croppedImage(_ cg: CGImage, normalizedRect: CGRect?) -> CGImage {
        guard let r = normalizedRect else { return cg }
        let x = min(1, max(0, r.minX)), y = min(1, max(0, r.minY))
        let w = min(1 - x, max(0.01, r.width)), h = min(1 - y, max(0.01, r.height))
        let pixelRect = CGRect(x: x * CGFloat(cg.width), y: (1 - y - h) * CGFloat(cg.height),
                               width: w * CGFloat(cg.width), height: h * CGFloat(cg.height)).integral
            .intersection(CGRect(x: 0, y: 0, width: CGFloat(cg.width), height: CGFloat(cg.height)))
        guard !pixelRect.isEmpty else { return cg }
        return cg.cropping(to: pixelRect) ?? cg
    }

    /// Draw the source image aspect-fill aligned to the full wallpaper view.
    private func drawSourceImage(in dirty: NSRect) {
        guard let cg = sourceImage().cgImage(forProposedRect: nil, context: nil, hints: nil),
              bounds.width > 0, bounds.height > 0 else { return }
        let cropped = croppedImage(cg, normalizedRect: Settings.shared.cropRect)
        let iw = CGFloat(cropped.width), ih = CGFloat(cropped.height)
        let scale = max(bounds.width / iw, bounds.height / ih)
        let size = NSSize(width: iw * scale, height: ih * scale)
        let rect = NSRect(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2,
                          width: size.width, height: size.height)
        NSGraphicsContext.current?.saveGraphicsState()
        NSBezierPath(rect: dirty).addClip()
        NSImage(cgImage: cropped, size: NSSize(width: iw, height: ih)).draw(in: rect)
        NSGraphicsContext.current?.restoreGraphicsState()
    }

    // MARK: - Drawing

    /// Draw the grid with the given color. `clip` limits drawing (in view coords).
    func drawGrid(in dirty: NSRect, color: NSColor, clip: NSRect? = nil, useSourceColors: Bool = true) {
        guard let grid else { return }
        let f = font()
        let s = Settings.shared
        let useOriginal = useSourceColors && s.wallpaperColorMode == .original
        var colorCache: [UInt32: NSColor] = [:]

        let startCol = max(0, Int(dirty.minX / cellSize.width))
        let endCol = min(grid.cols - 1, Int(dirty.maxX / cellSize.width))
        let startRow = max(0, Int(dirty.minY / cellSize.height))
        let endRow = min(grid.rows - 1, Int(dirty.maxY / cellSize.height))
        guard startCol <= endCol, startRow <= endRow else { return }

        // Each row is emitted as attributed string batches. Adjacent cells of the same
        // quantized source color share a single draw call; the grid/color work is done
        // once during generation, never in the animation timer.
        for row in startRow...endRow {
            var run = NSMutableAttributedString(string: "")
            var runColor: UInt32? = nil
            var runStart = startCol
            func flushRun() {
                guard run.length > 0 else { return }
                run.draw(at: NSPoint(x: CGFloat(runStart) * cellSize.width,
                                     y: CGFloat(row) * cellSize.height))
                run = NSMutableAttributedString(string: "")
            }
            for col in startCol...endCol {
                let i = row * grid.cols + col
                let ch = grid.chars[i]
                let visible = ch != " " && (clip == nil || clip!.intersects(NSRect(x: CGFloat(col) * cellSize.width,
                    y: CGFloat(row) * cellSize.height, width: cellSize.width, height: cellSize.height)))
                if !visible {
                    flushRun(); runColor = nil
                    continue
                }
                var drawChar = ch
                var alpha: CGFloat = 0.35 + 0.65 * CGFloat(grid.brightness[i])
                switch s.animation {
                case .flicker:
                    let n = sin(phase * 3 + Double(col) * 0.7 + Double(row) * 1.3)
                    alpha *= CGFloat(0.75 + 0.25 * n)
                case .glitch:
                    let h = (col &* 73856093) ^ (row &* 19349663) ^ Int(phase * 4)
                    if h % 97 == 0 {
                        let ramp = s.style.ramp
                        drawChar = ramp[Int(UInt(bitPattern: h) % UInt(ramp.count))]
                    }
                case .mouseReveal:
                    let x = CGFloat(col) * cellSize.width
                    let y = CGFloat(row) * cellSize.height
                    let dx = Double(x - mouseLocation.x), dy = Double(y - mouseLocation.y)
                    let dist = sqrt(dx * dx + dy * dy)
                    let wave = sin(dist * 0.05 - phase * 6) * exp(-dist / 250)
                    alpha = min(1, max(0.1, alpha + CGFloat(wave) * 0.6))
                    if dist < 80 {
                        let ramp = s.style.ramp
                        drawChar = ramp[(Int(dist) + Int(phase * 10)) % ramp.count]
                    }
                case .none: break
                }
                let packed = grid.colors[i]
                if useOriginal, runColor != packed {
                    flushRun(); runColor = packed; runStart = col
                } else if run.length == 0 {
                    runStart = col; runColor = useOriginal ? packed : 0
                }
                let glyphColor: NSColor
                if useOriginal {
                    if let cached = colorCache[packed] {
                        glyphColor = cached
                    } else {
                        let r = CGFloat((packed >> 10) & 31) / 31
                        let g = CGFloat((packed >> 5) & 31) / 31
                        let b = CGFloat(packed & 31) / 31
                        let sampled = NSColor(calibratedRed: r, green: g, blue: b, alpha: 1)
                        colorCache[packed] = sampled
                        glyphColor = sampled
                    }
                } else {
                    // Preserve the wallpaper grid's per-cell opacity/infill; the
                    // filtered pass changes only glyph color, not its appearance.
                    glyphColor = color
                }
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: f,
                    .foregroundColor: glyphColor.withAlphaComponent(alpha)
                ]
                run.append(NSAttributedString(string: String(drawChar), attributes: attrs))
            }
            flushRun()
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let s = Settings.shared
        if s.convertToASCII {
            (s.wallpaperColor.blended(withFraction: CGFloat(s.backgroundWhite), of: .white) ?? s.wallpaperColor).setFill()
            dirtyRect.fill()
            // The terminal redraws this exact grid in green. Omit wallpaper glyphs
            // beneath it so blank cells in the shared grid cannot reveal dark glyphs.
            NSGraphicsContext.current?.saveGraphicsState()
            let glyphClip = NSBezierPath()
            glyphClip.windingRule = .evenOdd
            glyphClip.appendRect(dirtyRect)
            if let terminalRect, terminalRect.intersects(dirtyRect) {
                glyphClip.appendRect(terminalRect.intersection(dirtyRect))
            }
            glyphClip.addClip()
            drawGrid(in: dirtyRect, color: s.asciiColor)
            NSGraphicsContext.current?.restoreGraphicsState()
        } else {
            drawSourceImage(in: dirtyRect)
        }
    }

    // MARK: - Filtered snapshot for terminal

    /// Draws the green-filtered portion of the wallpaper corresponding to a screen rect.
    func drawFiltered(into rect: NSRect, from wallpaperRect: NSRect, color: NSColor) {
        // `wallpaperRect` is in this view's (flipped) coordinates; `rect` is the destination.
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.saveGState()
        ctx.clip(to: rect)
        // Keep the screen-to-terminal transform fixed while drawing a dirty subregion.
        // Shifting by rect.minX/minY would make the wallpaper jump during partial redraws.
        ctx.translateBy(x: -wallpaperRect.minX, y: -wallpaperRect.minY)
        let sourceDirty = rect.offsetBy(dx: wallpaperRect.minX, dy: wallpaperRect.minY)
        if Settings.shared.convertToASCII {
            drawGrid(in: sourceDirty, color: Settings.shared.filterColor, clip: sourceDirty, useSourceColors: false)
        } else {
            drawSourceImage(in: sourceDirty)
            color.withAlphaComponent(Settings.shared.terminalBackgroundOpacity).setFill()
            sourceDirty.fill()
        }
        ctx.restoreGState()
    }
}
