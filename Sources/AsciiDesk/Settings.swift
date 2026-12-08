import AppKit

enum AsciiStyle: String, CaseIterable {
    case classic = "Classic"
    case silhouette = "Silhouette"
    case dense = "Dense"
    case blocks = "Blocks"

    var ramp: [Character] {
        switch self {
        case .classic: return Array(" .:-=+*#%@$X")
        case .silhouette: return Array(" .:;+xX$")
        case .dense:   return Array(" .'`^\",:;Il!i><~+_-?][}{1)(|/tfjrxnuvczXYUJCLQ0OZmwqpdbkhao*#MW&8%B@$")
        case .blocks:  return Array(" ░▒▓█")
        }
    }
}

enum WallpaperColorMode: String, CaseIterable {
    case monochrome = "Monochrome"
    case original = "Original colors"
}

enum TerminalProfile: String, CaseIterable {
    case modern = "Modern"
    case vintage = "Vintage"
}

enum TerminalButtonStyle: String, CaseIterable {
    case classicASCII = "Classic ASCII"
    case trafficLights = "Mac traffic lights"
    case minimal = "Minimal"
    case square = "Square Windows-like"
    case round = "Round Windows-like"
    case none = "None"
}

enum TerminalFontWeight: String, CaseIterable {
    case light = "Light"
    case regular = "Regular"
    case medium = "Medium"
    case bold = "Bold"

    var fontManagerWeight: Int {
        switch self {
        case .light: return 2
        case .regular: return 5
        case .medium: return 7
        case .bold: return 9
        }
    }
}

enum AnimationMode: String, CaseIterable {
    case none = "Static"
    case flicker = "Flicker"
    case glitch = "Glitch"
    case mouseReveal = "Mouse ripple"
}

final class Settings {
    static let shared = Settings()
    private let d = UserDefaults.standard

    static let changed = Notification.Name("AsciiDeskSettingsChanged")

    private func notify() {
        NotificationCenter.default.post(name: Settings.changed, object: nil)
    }

    init() {
        // Migrate persisted settings before registering defaults (registered values mask absent keys).
        let stored = d.dictionaryRepresentation()
        if stored["subjectDetection"] == nil {
            let legacy = (stored["silhouetteOnly"] as? Bool) ?? (stored["edgeOnly"] as? Bool)
            if let legacy { d.set(legacy, forKey: "subjectDetection") }
        }
        if stored["subjectMaskThreshold"] == nil {
            let legacy = (stored["silhouetteThreshold"] as? Double) ?? (stored["outlineThreshold"] as? Double)
            if let legacy { d.set(legacy, forKey: "subjectMaskThreshold") }
        }
        if stored["asciiRed"] == nil, stored["terminalRed"] != nil {
            d.set(d.double(forKey: "terminalRed"), forKey: "asciiRed")
            d.set(d.double(forKey: "terminalGreen"), forKey: "asciiGreen")
            d.set(d.double(forKey: "terminalBlue"), forKey: "asciiBlue")
        }
        if stored["filterRed"] == nil, stored["terminalRed"] != nil {
            d.set(d.double(forKey: "terminalRed"), forKey: "filterRed")
            d.set(d.double(forKey: "terminalGreen"), forKey: "filterGreen")
            d.set(d.double(forKey: "terminalBlue"), forKey: "filterBlue")
        }
        if stored["terminalBorderRed"] == nil {
            d.set((stored["terminalTintRed"] as? Double) ?? 0.0, forKey: "terminalBorderRed")
            d.set((stored["terminalTintGreen"] as? Double) ?? 1.0, forKey: "terminalBorderGreen")
            d.set((stored["terminalTintBlue"] as? Double) ?? 0.2, forKey: "terminalBorderBlue")
        }
        d.register(defaults: [
            "showTerminal": true,
            "terminalProfile": TerminalProfile.modern.rawValue,
            "vintageFaceRed": 0.753, "vintageFaceGreen": 0.753, "vintageFaceBlue": 0.753,
            "vintageTitleRed": 0.0, "vintageTitleGreen": 0.0, "vintageTitleBlue": 0.502,
            "vintageTitleTextRed": 1.0, "vintageTitleTextGreen": 1.0, "vintageTitleTextBlue": 1.0,
            "vintageTextRed": 0.0, "vintageTextGreen": 0.0, "vintageTextBlue": 0.0,
            "vintageClientRed": 0.0, "vintageClientGreen": 0.0, "vintageClientBlue": 0.0,
            "vintageClientOpacity": 0.42,
            "rememberPosition": true,
            "terminalTitle": "my_desktop.exe",
            "terminalTitleHighlightRed": 0.0, "terminalTitleHighlightGreen": 1.0, "terminalTitleHighlightBlue": 0.2,
            "promptUserHostHighlight": true,
            "fontName": "Menlo",
            "fontSize": 8.0,
            "terminalCornerRadius": 5.0,
            "terminalTitleFontSize": 12.0,
            "terminalButtonStyle": TerminalButtonStyle.classicASCII.rawValue,
            "terminalButtonSize": 20.0,
            "terminalFontWeight": TerminalFontWeight.regular.rawValue,
            "terminalLineSpacing": 0.0,
            "terminalCharacterSpacing": 0.0,
            "style": AsciiStyle.classic.rawValue,
            "wallpaperColorMode": WallpaperColorMode.monochrome.rawValue,
            "animation": AnimationMode.none.rawValue,
            "invert": false,
            "subjectDetection": false,
            "subjectMaskThreshold": 0.12,
            "terminalTextRed": 0.0, "terminalTextGreen": 1.0, "terminalTextBlue": 0.2,
            "terminalTintRed": 0.0, "terminalTintGreen": 1.0, "terminalTintBlue": 0.2,
            "filterRed": 0.0, "filterGreen": 1.0, "filterBlue": 0.2,
            "wallpaperRed": 0.0, "wallpaperGreen": 1.0, "wallpaperBlue": 0.2,
            "cropRect": "", "blurIntensity": 0.55,
            "convertToASCII": true,
            "terminalBackgroundOpacity": 0.78,
            "contrast": 1.2,
            "asciiRed": 0.0,
            "asciiGreen": 1.0,
            "asciiBlue": 0.2,
            "backgroundWhite": 0.0,
            "scanlines": true,
            "launchAtLogin": false,
        ])
    }

    var profile: TerminalProfile {
        get { TerminalProfile(rawValue: d.string(forKey: "terminalProfile") ?? "") ?? .modern }
        set { d.set(newValue.rawValue, forKey: "terminalProfile"); notify() }
    }
    var vintageFaceColor: NSColor { get { color("vintageFace", fallback: NSColor(calibratedWhite: 0.753, alpha: 1)) } set { setColor(newValue, prefix: "vintageFace") } }
    var vintageTitleColor: NSColor { get { color("vintageTitle", fallback: NSColor(calibratedRed: 0, green: 0, blue: 0.502, alpha: 1)) } set { setColor(newValue, prefix: "vintageTitle") } }
    var vintageTitleTextColor: NSColor { get { color("vintageTitleText", fallback: .white) } set { setColor(newValue, prefix: "vintageTitleText") } }
    var vintageTextColor: NSColor { get { color("vintageText", fallback: .black) } set { setColor(newValue, prefix: "vintageText") } }
    var vintageClientColor: NSColor { get { color("vintageClient", fallback: .black) } set { setColor(newValue, prefix: "vintageClient") } }
    var vintageClientOpacity: Double { get { d.double(forKey: "vintageClientOpacity") } set { d.set(min(1, max(0, newValue)), forKey: "vintageClientOpacity"); notify() } }

    var showTerminal: Bool {
        get { d.bool(forKey: "showTerminal") }
        set { d.set(newValue, forKey: "showTerminal"); notify() }
    }
    var rememberPosition: Bool {
        get { d.bool(forKey: "rememberPosition") }
        set { d.set(newValue, forKey: "rememberPosition"); notify() }
    }
    var terminalTitle: String {
        get { d.string(forKey: "terminalTitle") ?? "my_desktop.exe" }
        set { d.set(newValue, forKey: "terminalTitle"); notify() }
    }
    var promptUserHostHighlightColor: NSColor {
        get { color("terminalTitleHighlight", fallback: .green) }
        set { setColor(newValue, prefix: "terminalTitleHighlight") }
    }
    var promptUserHostHighlight: Bool {
        get { d.bool(forKey: "promptUserHostHighlight") }
        set { d.set(newValue, forKey: "promptUserHostHighlight"); notify() }
    }
    var fontName: String {
        get { d.string(forKey: "fontName") ?? "Menlo" }
        set { d.set(newValue, forKey: "fontName"); notify() }
    }
    var fontSize: Double {
        get { d.double(forKey: "fontSize") }
        set { d.set(newValue, forKey: "fontSize"); notify() }
    }
    var terminalCornerRadius: Double {
        get { d.double(forKey: "terminalCornerRadius") }
        set { d.set(min(40, max(0, newValue)), forKey: "terminalCornerRadius"); notify() }
    }
    var terminalTitleFontSize: Double {
        get { d.double(forKey: "terminalTitleFontSize") }
        set { d.set(min(32, max(8, newValue)), forKey: "terminalTitleFontSize"); notify() }
    }
    var terminalButtonStyle: TerminalButtonStyle {
        get { TerminalButtonStyle(rawValue: d.string(forKey: "terminalButtonStyle") ?? "") ?? .classicASCII }
        set { d.set(newValue.rawValue, forKey: "terminalButtonStyle"); notify() }
    }
    var terminalButtonSize: Double {
        get { d.double(forKey: "terminalButtonSize") }
        set { d.set(min(32, max(8, newValue)), forKey: "terminalButtonSize"); notify() }
    }
    var terminalFontWeight: TerminalFontWeight {
        get { TerminalFontWeight(rawValue: d.string(forKey: "terminalFontWeight") ?? "") ?? .regular }
        set { d.set(newValue.rawValue, forKey: "terminalFontWeight"); notify() }
    }
    var terminalLineSpacing: Double {
        get { d.double(forKey: "terminalLineSpacing") }
        set { d.set(min(8, max(-3, newValue)), forKey: "terminalLineSpacing"); notify() }
    }
    var terminalCharacterSpacing: Double {
        get { d.double(forKey: "terminalCharacterSpacing") }
        set { d.set(min(4, max(-3, newValue)), forKey: "terminalCharacterSpacing"); notify() }
    }
    var wallpaperColorMode: WallpaperColorMode {
        get { WallpaperColorMode(rawValue: d.string(forKey: "wallpaperColorMode") ?? "") ?? .monochrome }
        set { d.set(newValue.rawValue, forKey: "wallpaperColorMode"); notify() }
    }
    var style: AsciiStyle {
        get { let raw = d.string(forKey: "style") ?? ""; return AsciiStyle(rawValue: raw) ?? (raw == "Outline" ? .silhouette : .classic) }
        set { d.set(newValue.rawValue, forKey: "style"); notify() }
    }
    var animation: AnimationMode {
        get { AnimationMode(rawValue: d.string(forKey: "animation") ?? "") ?? .none }
        set { d.set(newValue.rawValue, forKey: "animation"); notify() }
    }
    var invert: Bool {
        get { d.bool(forKey: "invert") }
        set { d.set(newValue, forKey: "invert"); notify() }
    }
    var subjectDetection: Bool {
        get { d.bool(forKey: "subjectDetection") }
        set { d.set(newValue, forKey: "subjectDetection"); notify() }
    }
    var subjectMaskThreshold: Double {
        get { d.double(forKey: "subjectMaskThreshold") }
        set { d.set(min(0.5, max(0.02, newValue)), forKey: "subjectMaskThreshold"); notify() }
    }
    var convertToASCII: Bool {
        get { d.bool(forKey: "convertToASCII") }
        set { d.set(newValue, forKey: "convertToASCII"); notify() }
    }
    var terminalBackgroundOpacity: Double {
        get { d.double(forKey: "terminalBackgroundOpacity") }
        set { d.set(min(1, max(0.25, newValue)), forKey: "terminalBackgroundOpacity"); notify() }
    }
    var contrast: Double {
        get { d.double(forKey: "contrast") }
        set { d.set(newValue, forKey: "contrast"); notify() }
    }
    var scanlines: Bool {
        get { d.bool(forKey: "scanlines") }
        set { d.set(newValue, forKey: "scanlines"); notify() }
    }
    /// Backward-compatible alias for the terminal filter tint.
    var terminalColor: NSColor { get { filterColor } set { filterColor = newValue } }
    var asciiColor: NSColor {
        get { NSColor(calibratedRed: d.double(forKey: "asciiRed"), green: d.double(forKey: "asciiGreen"), blue: d.double(forKey: "asciiBlue"), alpha: 1) }
        set {
            let c = newValue.usingColorSpace(.deviceRGB) ?? newValue
            d.set(Double(c.redComponent), forKey: "asciiRed")
            d.set(Double(c.greenComponent), forKey: "asciiGreen")
            d.set(Double(c.blueComponent), forKey: "asciiBlue")
            notify()
        }
    }
    var backgroundWhite: Double {
        get { d.double(forKey: "backgroundWhite") }
        set { d.set(min(1, max(0, newValue)), forKey: "backgroundWhite"); notify() }
    }
    private func color(_ prefix: String, fallback: NSColor) -> NSColor {
        NSColor(calibratedRed: d.double(forKey: "\(prefix)Red"), green: d.double(forKey: "\(prefix)Green"), blue: d.double(forKey: "\(prefix)Blue"), alpha: 1)
    }
    private func setColor(_ color: NSColor, prefix: String) {
        let c = color.usingColorSpace(.deviceRGB) ?? color
        d.set(Double(c.redComponent), forKey: "\(prefix)Red"); d.set(Double(c.greenComponent), forKey: "\(prefix)Green"); d.set(Double(c.blueComponent), forKey: "\(prefix)Blue"); notify()
    }
    var terminalTextColor: NSColor { get { color("terminalText", fallback: .green) } set { setColor(newValue, prefix: "terminalText") } }
    var terminalTintColor: NSColor { get { color("terminalTint", fallback: .green) } set { setColor(newValue, prefix: "terminalTint") } }
    var filterColor: NSColor { get { color("filter", fallback: .green) } set { setColor(newValue, prefix: "filter") } }
    var terminalBorderColor: NSColor { get { color("terminalBorder", fallback: .green) } set { setColor(newValue, prefix: "terminalBorder") } }
    var wallpaperColor: NSColor { get { color("wallpaper", fallback: .green) } set { setColor(newValue, prefix: "wallpaper") } }
    var blurIntensity: Double { get { d.double(forKey: "blurIntensity") } set { d.set(min(1, max(0, newValue)), forKey: "blurIntensity"); notify() } }
    /// Normalized crop (origin at top-left); nil means full image.
    var cropRect: CGRect? {
        get { guard let raw = d.string(forKey: "cropRect"), !raw.isEmpty else { return nil }; let r = NSRectFromString(raw); return r.isEmpty ? nil : r }
        set { d.set(newValue.map { NSStringFromRect($0) } ?? "", forKey: "cropRect"); notify() }
    }

    var sourceImagePath: String? {
        get { d.string(forKey: "sourceImagePath") }
        set { d.set(newValue, forKey: "sourceImagePath"); notify() }
    }

    // Terminal frame persistence
    var savedTerminalFrame: NSRect? {
        get {
            guard let s = d.string(forKey: "terminalFrame") else { return nil }
            let r = NSRectFromString(s)
            return r.isEmpty ? nil : r
        }
        set {
            if let r = newValue { d.set(NSStringFromRect(r), forKey: "terminalFrame") }
            else { d.removeObject(forKey: "terminalFrame") }
        }
    }
}
