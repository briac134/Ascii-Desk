import AppKit

enum AsciiStyle: String, CaseIterable {
    case classic = "Classic"
    case outline = "Outline"
    case dense = "Dense"
    case blocks = "Blocks"

    var ramp: [Character] {
        switch self {
        case .classic: return Array(" .:-=+*#%@$X")
        case .outline: return Array(" .:;+xX$")
        case .dense:   return Array(" .'`^\",:;Il!i><~+_-?][}{1)(|/tfjrxnuvczXYUJCLQ0OZmwqpdbkhao*#MW&8%B@$")
        case .blocks:  return Array(" ░▒▓█")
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
        d.register(defaults: [
            "showTerminal": true,
            "rememberPosition": true,
            "terminalTitle": "my_desktop.exe",
            "fontName": "Menlo",
            "fontSize": 8.0,
            "style": AsciiStyle.classic.rawValue,
            "animation": AnimationMode.none.rawValue,
            "invert": false,
            "edgeOnly": false,
            "outlineThreshold": 0.12,
            "convertToASCII": true,
            "terminalBackgroundOpacity": 0.78,
            "contrast": 1.2,
            "terminalRed": 0.0,
            "terminalGreen": 1.0,
            "terminalBlue": 0.2,
            "asciiRed": 0.85,
            "asciiGreen": 0.9,
            "asciiBlue": 0.85,
            "backgroundWhite": 0.0,
            "scanlines": true,
            "launchAtLogin": false,
        ])
    }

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
    var fontName: String {
        get { d.string(forKey: "fontName") ?? "Menlo" }
        set { d.set(newValue, forKey: "fontName"); notify() }
    }
    var fontSize: Double {
        get { d.double(forKey: "fontSize") }
        set { d.set(newValue, forKey: "fontSize"); notify() }
    }
    var style: AsciiStyle {
        get { AsciiStyle(rawValue: d.string(forKey: "style") ?? "") ?? .classic }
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
    var edgeOnly: Bool {
        get { d.bool(forKey: "edgeOnly") }
        set { d.set(newValue, forKey: "edgeOnly"); notify() }
    }
    var outlineThreshold: Double {
        get { d.double(forKey: "outlineThreshold") }
        set { d.set(min(0.5, max(0.02, newValue)), forKey: "outlineThreshold"); notify() }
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
    var terminalColor: NSColor {
        get {
            NSColor(calibratedRed: d.double(forKey: "terminalRed"),
                    green: d.double(forKey: "terminalGreen"),
                    blue: d.double(forKey: "terminalBlue"), alpha: 1)
        }
        set {
            let c = newValue.usingColorSpace(.deviceRGB) ?? newValue
            d.set(Double(c.redComponent), forKey: "terminalRed")
            d.set(Double(c.greenComponent), forKey: "terminalGreen")
            d.set(Double(c.blueComponent), forKey: "terminalBlue")
            notify()
        }
    }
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
