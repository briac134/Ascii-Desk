import AppKit

/// Terminal content area. Draws:
///  1. a configurable translucent dark backdrop
///  2. the wallpaper ASCII in green (the "filter" effect)
///  3. the shell text on top
/// Includes a small ANSI/VT100 interpreter (sufficient for common CLI usage).
final class TerminalView: NSView {

    // Terminal buffer
    struct Cell { var ch: Character = " "; var fg: NSColor? = nil; var bg: NSColor? = nil; var bold = false; var italic = false; var underline = false; var reversed = false }

    private(set) var cols = 80
    private(set) var rows = 24
    private var buffer: [[Cell]] = []
    private let scrollbackLimit = 5000
    private var scrollback: [[Cell]] = []
    /// Number of rows above the live bottom currently being viewed.
    private var scrollbackOffset = 0
    private var cursorX = 0
    private var cursorY = 0
    private var currentFG: NSColor? = nil
    private var currentBG: NSColor? = nil
    private var currentBold = false
    private var currentItalic = false
    private var currentUnderline = false
    private var currentReverse = false
    private var escapeState = 0 // 0 none, 1 ESC, 2 CSI, 3 OSC
    private var csiParams = ""
    private var utf8Pending: [UInt8] = []
    private var scrollTop = 0
    private var scrollBottom = 23
    private var savedCursor: (x: Int, y: Int)?
    private var primaryBuffer: [[Cell]]?
    private var primaryCursor: (x: Int, y: Int)?
    private var cursorVisible = true

    private let session = PTYSession()
    private var cellW: CGFloat = 7
    private var cellH: CGFloat = 14
    private var blink = true
    private var blinkTimer: Timer?
    private var focusBlurIntensity: CGFloat = 0
    private var selectionAnchor: (row: Int, col: Int)?
    private var selectionExtent: (row: Int, col: Int)?
    private var clickCount = 0

    var wallpaperProvider: (() -> (AsciiWallpaperView, NSRect)?)?

    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        recomputeMetrics()
        resetBuffer()
        session.onData = { [weak self] d in self?.handleOutput(d) }
        session.onExit = { [weak self] in self?.handleOutput(Data("\r\n[process exited]\r\n".utf8)) }
        session.start(cols: cols, rows: rows)

        blinkTimer = Timer.scheduledTimer(withTimeInterval: 0.55, repeats: true) { [weak self] _ in
            self?.blink.toggle(); self?.needsDisplay = true
        }
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged),
                                               name: Settings.changed, object: nil)
    }
    required init?(coder: NSCoder) { fatalError() }
    deinit { blinkTimer?.invalidate(); session.stop() }

    @objc private func settingsChanged() {
        recomputeMetrics()
        needsLayout = true
        needsDisplay = true
    }

    private func termFont(bold: Bool = false) -> NSFont {
        let s = Settings.shared
        let size = max(10, CGFloat(s.fontSize) + 4)
        let base = NSFont(name: s.fontName, size: size) ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        let weight: CGFloat
        switch s.terminalFontWeight {
        case .light: weight = -0.4
        case .regular: weight = 0.0
        case .medium: weight = 0.23
        case .bold: weight = 0.4
        }
        let descriptor = base.fontDescriptor.addingAttributes([
            .traits: [NSFontDescriptor.TraitKey.weight: NSNumber(value: Double(weight))]
        ])
        let weighted = NSFont(descriptor: descriptor, size: size) ?? base
        return bold ? NSFontManager.shared.convert(weighted, toHaveTrait: .boldFontMask) : weighted
    }

    private func recomputeMetrics() {
        let f = termFont()
        let settings = Settings.shared
        cellW = ceil(f.maximumAdvancement.width + CGFloat(settings.terminalCharacterSpacing))
        cellH = ceil(f.ascender - f.descender + f.leading + CGFloat(settings.terminalLineSpacing))
    }

    override func layout() {
        super.layout()
        let newCols = max(10, Int((bounds.width - 8) / cellW))
        let newRows = max(3, Int((bounds.height - 8) / cellH))
        if newCols != cols || newRows != rows {
            cols = newCols; rows = newRows
            resizeBuffer()
            session.resize(cols: cols, rows: rows)
        }
    }

    // MARK: Buffer ops

    private func blankRow() -> [Cell] { [Cell](repeating: Cell(), count: cols) }

    private func resetBuffer() {
        buffer = [[Cell]](repeating: blankRow(), count: rows)
        cursorX = 0; cursorY = 0
        scrollTop = 0; scrollBottom = rows - 1
    }

    private func resizeBuffer() {
        var nb = [[Cell]]()
        for y in 0..<rows {
            if y < buffer.count {
                var r = buffer[y]
                if r.count < cols { r += [Cell](repeating: Cell(), count: cols - r.count) }
                else if r.count > cols { r = Array(r[0..<cols]) }
                nb.append(r)
            } else { nb.append(blankRow()) }
        }
        buffer = nb
        scrollback = scrollback.map { oldRow in
            if oldRow.count < cols { return oldRow + [Cell](repeating: Cell(), count: cols - oldRow.count) }
            return Array(oldRow.prefix(cols))
        }
        scrollbackOffset = min(scrollbackOffset, scrollback.count)
        cursorX = min(cursorX, cols - 1); cursorY = min(cursorY, rows - 1)
        scrollTop = 0; scrollBottom = rows - 1
    }

    /// Public: clear terminal content (menu + settings use this).
    func clearTerminal() {
        scrollback.removeAll()
        scrollbackOffset = 0
        resetBuffer()
        session.write(Data([0x0c])) // Ctrl-L: ask shell to redraw prompt
        needsDisplay = true
    }

    private func scrollUp() {
        guard scrollTop >= 0, scrollBottom < rows, scrollTop <= scrollBottom else { return }
        // Only a primary-screen full-screen scroll pushes a row into history. Partial
        // regions and alternate-screen applications (vim, cmatrix, etc.) stay local.
        if primaryBuffer == nil && scrollTop == 0 && scrollBottom == rows - 1 {
            scrollback.append(buffer[scrollTop])
            if scrollback.count > scrollbackLimit {
                scrollback.removeFirst(scrollback.count - scrollbackLimit)
            }
            // Keep the same historical content in view as new rows are added below it.
            if scrollbackOffset > 0 { scrollbackOffset = min(scrollback.count, scrollbackOffset + 1) }
        }
        buffer.remove(at: scrollTop)
        buffer.insert(blankRow(), at: scrollBottom)
    }

    /// Rows currently presented in the viewport, oldest to newest.
    private func visibleRows() -> [[Cell]] {
        let historyCount = scrollback.count
        let totalCount = historyCount + buffer.count
        let end = max(rows, totalCount - scrollbackOffset)
        let start = max(0, end - rows)
        return (start..<min(end, totalCount)).map { index in
            index < historyCount ? scrollback[index] : buffer[index - historyCount]
        }
    }

    private func scrollHistory(by amount: Int) {
        guard primaryBuffer == nil, !scrollback.isEmpty else { return }
        scrollbackOffset = min(scrollback.count, max(0, scrollbackOffset + amount))
        selectionAnchor = nil
        selectionExtent = nil
        needsDisplay = true
    }

    private func snapToBottom() {
        if scrollbackOffset != 0 {
            scrollbackOffset = 0
            selectionAnchor = nil
            selectionExtent = nil
            needsDisplay = true
        }
    }

    private func scrollDown() {
        guard scrollTop >= 0, scrollBottom < rows, scrollTop <= scrollBottom else { return }
        buffer.remove(at: scrollBottom)
        buffer.insert(blankRow(), at: scrollTop)
    }

    private func newline() {
        if cursorY == scrollBottom { scrollUp() }
        else if cursorY < rows - 1 { cursorY += 1 }
    }

    // MARK: Output parsing

    private func handleOutput(_ data: Data) {
        selectionAnchor = nil
        selectionExtent = nil
        for b in data { feed(b) }
        needsDisplay = true
    }

    private func feed(_ b: UInt8) {
        switch escapeState {
        case 1:
            if b == 0x5B { escapeState = 2; csiParams = "" }
            else if b == 0x5D { escapeState = 3 }
            else if (0x20...0x2F).contains(b) { escapeState = 4 } // ESC intermediate (e.g. charset)
            else {
                switch b {
                case 0x37: savedCursor = (cursorX, cursorY) // ESC 7
                case 0x38: if let savedCursor { cursorX = savedCursor.x; cursorY = savedCursor.y } // ESC 8
                case 0x44: newline() // IND
                case 0x45: cursorX = 0; newline() // NEL
                case 0x4D: // RI
                    if cursorY == scrollTop { scrollDown() } else { cursorY = max(0, cursorY - 1) }
                case 0x63: resetBuffer() // RIS
                default: break // includes charset selectors such as ESC ( B
                }
                escapeState = 0
            }
            return
        case 4: // Consume the final byte of ESC intermediate sequences like ESC ( B.
            escapeState = 0
            return
        case 2:
            if (0x30...0x3F).contains(b) { csiParams.append(Character(UnicodeScalar(b))); return }
            if (0x20...0x2F).contains(b) { return }
            executeCSI(Character(UnicodeScalar(b)))
            escapeState = 0
            return
        case 3: // OSC: ignore until BEL or ESC
            if b == 0x07 || b == 0x1B { escapeState = (b == 0x1B) ? 1 : 0 }
            return
        default: break
        }

        switch b {
        case 0x1B: escapeState = 1
        case 0x0A: newline()
        case 0x0D: cursorX = 0
        case 0x08: if cursorX > 0 { cursorX -= 1 }
        case 0x09: cursorX = min(cols - 1, (cursorX / 8 + 1) * 8)
        case 0x07: break
        case 0x00...0x1F: break
        case 0x7F: if cursorX > 0 { cursorX -= 1; buffer[cursorY][cursorX] = Cell() }
        default:
            // UTF-8 reassembly
            utf8Pending.append(b)
            if let s = String(bytes: utf8Pending, encoding: .utf8) {
                utf8Pending.removeAll()
                for ch in s { put(ch) }
            } else if utf8Pending.count >= 4 { utf8Pending.removeAll() }
        }
    }

    private func put(_ ch: Character) {
        if cursorX >= cols { cursorX = 0; newline() }
        buffer[cursorY][cursorX] = Cell(ch: ch, fg: currentFG, bg: currentBG, bold: currentBold, italic: currentItalic, underline: currentUnderline, reversed: currentReverse)
        cursorX += 1
    }

    private func executeCSI(_ cmd: Character) {
        let privateMode = csiParams.contains("?")
        let raw = csiParams.replacingOccurrences(of: "?", with: "")
        let p = Array(raw.split(separator: ";", omittingEmptySubsequences: false).prefix(16).map { min(10_000, max(0, Int($0) ?? 0)) })
        func n(_ i: Int, _ d: Int = 1) -> Int { (i < p.count && p[i] != 0) ? p[i] : d }

        switch cmd {
        case "A": cursorY = max(0, cursorY - n(0))
        case "B": cursorY = min(rows - 1, cursorY + n(0))
        case "C": cursorX = min(cols - 1, cursorX + n(0))
        case "D": cursorX = max(0, cursorX - n(0))
        case "G": cursorX = min(cols - 1, max(0, n(0) - 1))
        case "H", "f":
            cursorY = min(rows - 1, max(0, n(0) - 1))
            cursorX = min(cols - 1, max(0, n(1) - 1))
        case "d": cursorY = min(rows - 1, max(0, n(0) - 1))
        case "r":
            let top = max(0, min(rows - 1, n(0) - 1))
            let bottom = max(top, min(rows - 1, n(1, rows) - 1))
            scrollTop = top; scrollBottom = bottom; cursorX = 0; cursorY = top
        case "L":
            guard cursorY >= scrollTop && cursorY <= scrollBottom else { break }
            for _ in 0..<min(n(0), rows) { buffer.remove(at: scrollBottom); buffer.insert(blankRow(), at: cursorY) }
        case "M":
            guard cursorY >= scrollTop && cursorY <= scrollBottom else { break }
            for _ in 0..<min(n(0), rows) { buffer.remove(at: cursorY); buffer.insert(blankRow(), at: scrollBottom) }
        case "S": for _ in 0..<min(n(0), rows) { scrollUp() }
        case "T": for _ in 0..<min(n(0), rows) { scrollDown() }
        case "s": savedCursor = (cursorX, cursorY)
        case "u": if let savedCursor { cursorX = savedCursor.x; cursorY = savedCursor.y }
        case "h", "l":
            if privateMode {
                let enable = cmd == "h"
                for mode in p {
                    switch mode {
                    case 25: cursorVisible = enable
                    case 47, 1047, 1049: setAlternateScreen(enable, clear: mode != 47)
                    default: break // mouse modes and application cursor mode are not rendered
                    }
                }
            }
        case "J":
            let m = p.first ?? 0
            let cx = min(cursorX, cols - 1)
            if m == 2 || m == 3 {
                buffer = [[Cell]](repeating: blankRow(), count: rows)
            }
            else if m == 0 {
                for x in cx..<cols { buffer[cursorY][x] = Cell() }
                if cursorY + 1 < rows { for y in (cursorY + 1)..<rows { buffer[y] = blankRow() } }
            } else if m == 1 {
                for y in 0..<cursorY { buffer[y] = blankRow() }
                for x in 0...cx { buffer[cursorY][x] = Cell() }
            }
        case "K":
            let m = p.first ?? 0
            let cx = min(cursorX, cols - 1)
            if m == 0 { for x in cx..<cols { buffer[cursorY][x] = Cell() } }
            else if m == 1 { for x in 0...cx { buffer[cursorY][x] = Cell() } }
            else { buffer[cursorY] = blankRow() }
        case "P":
            let cx = min(cursorX, cols - 1)
            for _ in 0..<min(n(0), cols) {
                buffer[cursorY].remove(at: cx)
                buffer[cursorY].append(Cell())
            }
        case "@":
            let cx = min(cursorX, cols - 1)
            for _ in 0..<min(n(0), cols) {
                buffer[cursorY].insert(Cell(), at: cx)
                buffer[cursorY].removeLast()
            }
        case "m": applySGR(p.isEmpty ? [0] : p)
        default: break
        }
    }

    private func setAlternateScreen(_ enabled: Bool, clear: Bool) {
        if enabled {
            if primaryBuffer == nil {
                primaryBuffer = buffer
                primaryCursor = (cursorX, cursorY)
            }
            scrollbackOffset = 0
            if clear { resetBuffer() }
        } else if let saved = primaryBuffer {
            buffer = saved
            if let position = primaryCursor { cursorX = position.x; cursorY = position.y }
            primaryBuffer = nil
            primaryCursor = nil
            scrollbackOffset = 0
        }
    }

    private func applySGR(_ p: [Int]) {
        var i = 0
        while i < p.count {
            let v = p[i]
            switch v {
            case 0: currentFG = nil; currentBG = nil; currentBold = false; currentItalic = false; currentUnderline = false; currentReverse = false
            case 1: currentBold = true
            case 2: currentBold = false // dim is approximated as regular weight
            case 21, 22: currentBold = false
            case 3: currentItalic = true
            case 23: currentItalic = false
            case 4: currentUnderline = true
            case 24: currentUnderline = false
            case 7: currentReverse = true
            case 27: currentReverse = false
            case 39: currentFG = nil
            case 49: currentBG = nil
            case 30...37: currentFG = ansi(v - 30, bright: false)
            case 90...97: currentFG = ansi(v - 90, bright: true)
            case 40...47: currentBG = ansi(v - 40, bright: false)
            case 100...107: currentBG = ansi(v - 100, bright: true)
            case 38, 48:
                let isBackground = v == 48
                if i + 2 < p.count, p[i + 1] == 5 {
                    let color = xterm256(min(255, p[i + 2]))
                    if isBackground { currentBG = color } else { currentFG = color }
                    i += 2
                } else if i + 4 < p.count, p[i + 1] == 2 {
                    let color = NSColor(calibratedRed: CGFloat(min(255, p[i + 2])) / 255,
                                        green: CGFloat(min(255, p[i + 3])) / 255,
                                        blue: CGFloat(min(255, p[i + 4])) / 255, alpha: 1)
                    if isBackground { currentBG = color } else { currentFG = color }
                    i += 4
                }
            default: break
            }
            i += 1
        }
    }

    private func ansi(_ i: Int, bright: Bool) -> NSColor {
        // Tinted by theme: keep it readable but still "terminal green" flavored.
        let palette: [NSColor] = [
            NSColor(calibratedWhite: 0.0, alpha: 1), NSColor(calibratedRed: 0.80, green: 0.16, blue: 0.16, alpha: 1),
            NSColor(calibratedRed: 0.20, green: 0.72, blue: 0.24, alpha: 1), NSColor(calibratedRed: 0.82, green: 0.68, blue: 0.18, alpha: 1),
            NSColor(calibratedRed: 0.22, green: 0.40, blue: 0.85, alpha: 1), NSColor(calibratedRed: 0.72, green: 0.30, blue: 0.76, alpha: 1),
            NSColor(calibratedRed: 0.20, green: 0.68, blue: 0.72, alpha: 1), NSColor(calibratedWhite: 0.78, alpha: 1)
        ]
        let c = palette[min(7, max(0, i))]
        return bright ? (c.blended(withFraction: 0.30, of: .white) ?? c) : c
    }

    /// ANSI palettes can request near-black foregrounds that disappear against the
    /// terminal's dark translucent tint. Preserve hue while lifting dark text.
    private func readableForeground(_ color: NSColor) -> NSColor {
        guard let rgb = color.usingColorSpace(.deviceRGB) else { return color }
        let luminance = 0.2126 * rgb.redComponent + 0.7152 * rgb.greenComponent + 0.0722 * rgb.blueComponent
        let minimumLuminance: CGFloat = 0.42
        guard luminance < minimumLuminance else { return color }
        let amount = (minimumLuminance - luminance) / max(0.001, 1 - luminance)
        return color.blended(withFraction: amount, of: .white) ?? color
    }

    private func xterm256(_ value: Int) -> NSColor {
        let n = min(255, max(0, value))
        if n < 8 { return ansi(n, bright: false) }
        if n < 16 { return ansi(n - 8, bright: true) }
        if n >= 232 { let g = CGFloat(n - 232) / 23; return NSColor(white: 0.1 + g * 0.85, alpha: 1) }
        let k = n - 16
        func lv(_ x: Int) -> CGFloat { x == 0 ? 0 : (CGFloat(x) * 40 + 55) / 255 }
        return NSColor(calibratedRed: lv(k / 36), green: lv((k / 6) % 6), blue: lv(k % 6), alpha: 1)
    }

    private func promptUserHostLength(in row: [Cell]) -> Int {
        var length = 0
        var atCount = 0
        var hostHasCharacter = false
        for cell in row {
            let character = cell.ch
            if character == "@" {
                atCount += 1
                if atCount > 1 || length == 0 { return 0 }
            } else if character.isLetter || character.isNumber || character == "." || character == "_" || character == "-" {
                length += 1
                if atCount == 1 { hostHasCharacter = true }
            } else {
                break
            }
        }
        return atCount == 1 && hostHasCharacter ? length + 1 : 0
    }

    // MARK: Drawing

    /// Focus effect intentionally lives in this view instead of relying on
    /// NSVisualEffectView behindWindow, which is not composited reliably at desktop level.
    func setFocusBlurIntensity(_ intensity: Double) {
        focusBlurIntensity = CGFloat(min(1, max(0, intensity)))
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let s = Settings.shared
        let vintage = s.profile == .vintage
        let color = vintage ? s.vintageTextColor : s.terminalTextColor
        let rowsToDraw = visibleRows()

        let tint = vintage ? s.vintageClientColor : s.terminalTintColor
        let opacity = vintage ? s.vintageClientOpacity : s.terminalBackgroundOpacity
        tint.withAlphaComponent(opacity).setFill()
        dirtyRect.fill()

        // 1. Filter effect: wallpaper ASCII in green, aligned with the real wallpaper
        if let (wall, wallRect) = wallpaperProvider?() {
            wall.drawFiltered(into: dirtyRect, from: wallRect, color: s.filterColor)
        }

        // A guaranteed, intensity-scaled veil makes the focused state legible even
        // when macOS does not blur behind desktop-level windows.
        if focusBlurIntensity > 0 {
            NSColor(calibratedWhite: 0.08, alpha: focusBlurIntensity * 0.88).setFill()
            dirtyRect.fill()
        }

        // 2. Terminal text; visit only cells intersecting this invalidated area.
        let inset: CGFloat = 4
        let firstCol = max(0, Int((dirtyRect.minX - inset) / max(1, cellW)))
        let lastCol = min(cols - 1, Int((dirtyRect.maxX - inset) / max(1, cellW)))
        let firstRow = max(0, Int((dirtyRect.minY - inset) / max(1, cellH)))
        let lastRow = min(rows - 1, Int((dirtyRect.maxY - inset) / max(1, cellH)))
        if firstCol <= lastCol && firstRow <= lastRow {
            for y in firstRow...lastRow {
                let promptLength = s.promptUserHostHighlight ? promptUserHostLength(in: rowsToDraw[y]) : 0
                for x in firstCol...lastCol {
                    let c = rowsToDraw[y][x]
                    let selected = isSelected(row: y, col: x)
                    let isPromptUserHost = x < promptLength
                    let cellRect = NSRect(x: inset + CGFloat(x) * cellW, y: inset + CGFloat(y) * cellH, width: cellW, height: cellH)
                    if c.ch == " " && !selected && c.bg == nil && !isPromptUserHost { continue }
                    let showANSI = window?.isKeyWindow ?? false
                    let baseFG = showANSI ? (c.fg ?? color) : color
                    let normalFG = (showANSI && c.bold && c.fg != nil)
                        ? (baseFG.blended(withFraction: 0.22, of: .white) ?? baseFG)
                        : baseFG
                    let normalBG = showANSI ? c.bg : nil
                    let bg = showANSI && c.reversed ? (c.fg ?? color) : normalBG
                    if let background = bg {
                        background.setFill()
                        cellRect.fill()
                    }
                    if isPromptUserHost {
                        s.promptUserHostHighlightColor.withAlphaComponent(0.34).setFill()
                        cellRect.fill()
                    }
                    // A reversed cell without an explicit ANSI background uses the
                    // configured terminal foreground rather than hard-coded black.
                    var effectiveFG = showANSI && c.reversed ? (normalBG ?? color) : normalFG
                    if selected {
                        NSColor.selectedTextBackgroundColor.withAlphaComponent(0.8).setFill()
                        NSRect(x: inset + CGFloat(x) * cellW, y: inset + CGFloat(y) * cellH, width: cellW, height: cellH).fill()
                        effectiveFG = NSColor.selectedTextColor
                    }
                    effectiveFG = readableForeground(effectiveFG)
                    let font = c.italic
                        ? NSFontManager.shared.convert(termFont(bold: c.bold), toHaveTrait: .italicFontMask)
                        : termFont(bold: c.bold)
                    var attrs: [NSAttributedString.Key: Any] = [
                        .font: font,
                        .foregroundColor: effectiveFG,
                        .kern: CGFloat(s.terminalCharacterSpacing)
                    ]
                    if c.underline { attrs[.underlineStyle] = NSUnderlineStyle.single.rawValue }
                    String(c.ch).draw(at: NSPoint(x: inset + CGFloat(x) * cellW,
                                                  y: inset + CGFloat(y) * cellH), withAttributes: attrs)
                }
            }
        }

        // 3. Scrollback status (drawn above terminal content, not into the buffer).
        if scrollbackOffset > 0 {
            let label = "[scrollback \(scrollbackOffset)]"
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.monospacedSystemFont(ofSize: 10, weight: .regular),
                .foregroundColor: color.withAlphaComponent(0.8)
            ]
            let size = (label as NSString).size(withAttributes: attrs)
            (label as NSString).draw(at: NSPoint(x: max(inset, bounds.width - size.width - 8), y: 2), withAttributes: attrs)
        }

        // 4. Cursor is visible only at the live bottom of the primary screen.
        let cursorRect = NSRect(x: inset + CGFloat(cursorX) * cellW, y: inset + CGFloat(cursorY) * cellH,
                                width: cellW, height: cellH)
        if scrollbackOffset == 0 && cursorVisible && blink && dirtyRect.intersects(cursorRect) {
            color.setFill()
            cursorRect.fill()
        }

        // 5. Scanlines
        if s.scanlines {
            NSColor.black.withAlphaComponent(0.18).setFill()
            var y = max(0, floor(dirtyRect.minY / 3) * 3)
            while y < min(bounds.height, dirtyRect.maxY) {
                NSRect(x: dirtyRect.minX, y: y, width: dirtyRect.width, height: 1).fill()
                y += 3
            }
        }
    }

    // MARK: Input

    private func isSelected(row: Int, col: Int) -> Bool {
        guard let anchor = selectionAnchor, let extent = selectionExtent else { return false }
        let a = anchor.row * cols + anchor.col
        let b = extent.row * cols + extent.col
        let point = row * cols + col
        return point >= min(a, b) && point <= max(a, b)
    }

    private func cell(at point: NSPoint) -> (row: Int, col: Int) {
        let inset: CGFloat = 4
        return (min(rows - 1, max(0, Int((point.y - inset) / max(1, cellH)))),
                min(cols - 1, max(0, Int((point.x - inset) / max(1, cellW)))))
    }

    private func selectWord(at point: (row: Int, col: Int)) {
        let row = visibleRows()[point.row]
        func word(_ ch: Character) -> Bool { ch.isLetter || ch.isNumber || ch == "_" }
        guard word(row[point.col].ch) else { selectionAnchor = point; selectionExtent = point; return }
        var first = point.col, last = point.col
        while first > 0 && word(row[first - 1].ch) { first -= 1 }
        while last + 1 < cols && word(row[last + 1].ch) { last += 1 }
        selectionAnchor = (point.row, first); selectionExtent = (point.row, last)
    }

    override func mouseDragged(with event: NSEvent) {
        guard selectionAnchor != nil else { return }
        selectionExtent = cell(at: convert(event.locationInWindow, from: nil))
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        if let anchor = selectionAnchor, let extent = selectionExtent,
           anchor.row == extent.row && anchor.col == extent.col {
            selectionAnchor = nil
            selectionExtent = nil
        }
        needsDisplay = true
    }

    override func scrollWheel(with event: NSEvent) {
        guard primaryBuffer == nil else { return }
        let delta = event.scrollingDeltaY
        if delta > 0 { scrollHistory(by: max(1, Int(ceil(delta / 3)))) }
        else if delta < 0 { scrollHistory(by: -max(1, Int(ceil(-delta / 3)))) }
    }

    override func keyDown(with event: NSEvent) {
        // Shift+PageUp/PageDown browse history rather than sending page keys to the shell.
        if event.modifierFlags.contains(.shift) && primaryBuffer == nil {
            if event.keyCode == 116 { scrollHistory(by: max(1, rows - 1)); return } // Page Up
            if event.keyCode == 121 { scrollHistory(by: -max(1, rows - 1)); return } // Page Down
        }
        // Cmd shortcuts
        if event.modifierFlags.contains(.command) {
            if event.charactersIgnoringModifiers == "c", let text = selectedText() {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
                return
            }
            if event.charactersIgnoringModifiers == "k" { clearTerminal(); return }
            if event.charactersIgnoringModifiers == "v",
               let s = NSPasteboard.general.string(forType: .string) {
                snapToBottom()
                session.write(Data(s.replacingOccurrences(of: "\n", with: "\r").utf8))
                return
            }
        }

        if event.modifierFlags.contains(.control),
           let c = event.charactersIgnoringModifiers?.unicodeScalars.first?.value, c >= 97, c <= 122 {
            snapToBottom()
            session.write(Data([UInt8(c - 96)])); return
        }

        snapToBottom()
        switch event.keyCode {
        case 126: session.write(Data("\u{1B}[A".utf8))
        case 125: session.write(Data("\u{1B}[B".utf8))
        case 124: session.write(Data("\u{1B}[C".utf8))
        case 123: session.write(Data("\u{1B}[D".utf8))
        case 51:  session.write(Data([0x7F]))
        case 36, 76: session.write(Data([0x0D]))
        case 48:  session.write(Data([0x09]))
        case 53:  session.write(Data([0x1B]))
        case 117: session.write(Data("\u{1B}[3~".utf8))
        case 115: session.write(Data("\u{1B}[H".utf8))
        case 119: session.write(Data("\u{1B}[F".utf8))
        default:
            if let chars = event.characters { session.write(Data(chars.utf8)) }
        }
    }

    private func selectedText() -> String? {
        guard let anchor = selectionAnchor, let extent = selectionExtent else { return nil }
        let first = min(anchor.row * cols + anchor.col, extent.row * cols + extent.col)
        let last = max(anchor.row * cols + anchor.col, extent.row * cols + extent.col)
        var lines: [String] = []
        var line = ""
        let displayed = visibleRows()
        for index in first...last {
            if index > first && index % cols == 0 {
                lines.append(line.trimmingCharacters(in: .whitespaces))
                line = ""
            }
            line.append(displayed[index / cols][index % cols].ch)
        }
        lines.append(line.trimmingCharacters(in: .whitespaces))
        return lines.joined(separator: "\n")
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        let point = cell(at: convert(event.locationInWindow, from: nil))
        if event.clickCount >= 3 {
            selectionAnchor = (point.row, 0); selectionExtent = (point.row, cols - 1)
        } else if event.clickCount == 2 {
            selectWord(at: point)
        } else {
            selectionAnchor = point; selectionExtent = point
        }
        needsDisplay = true
    }
}
