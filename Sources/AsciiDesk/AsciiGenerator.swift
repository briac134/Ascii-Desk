import AppKit
import CoreGraphics

/// Converts an image into a grid of characters.
struct AsciiGrid {
    let cols: Int
    let rows: Int
    let chars: [Character]   // rows * cols
    let brightness: [Float]  // 0...1, same layout (used for alpha/intensity)
}

enum AsciiGenerator {

    static func generate(image: NSImage,
                         cols: Int,
                         rows: Int,
                         style: AsciiStyle,
                         contrast: Double,
                         invert: Bool,
                         edgeOnly: Bool,
                         outlineThreshold: Double = 0.12) -> AsciiGrid? {

        guard cols > 0, rows > 0,
              let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }

        // Render the image "aspect fill" into a cols x rows grayscale buffer.
        let space = CGColorSpaceCreateDeviceGray()
        var buf = [UInt8](repeating: 0, count: cols * rows)
        let rendered = buf.withUnsafeMutableBytes { raw -> Bool in
            guard let base = raw.baseAddress,
                  let ctx = CGContext(data: base, width: cols, height: rows,
                                      bitsPerComponent: 8, bytesPerRow: cols,
                                      space: space, bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            ctx.interpolationQuality = .high
            ctx.setFillColor(gray: invert ? 1 : 0, alpha: 1)
            ctx.fill(CGRect(x: 0, y: 0, width: cols, height: rows))
            let iw = CGFloat(cg.width), ih = CGFloat(cg.height)
            let scale = max(CGFloat(cols) / iw, CGFloat(rows) / ih)
            let w = iw * scale, h = ih * scale
            ctx.draw(cg, in: CGRect(x: (CGFloat(cols) - w) / 2,
                                    y: (CGFloat(rows) - h) / 2,
                                    width: w, height: h))
            return true
        }
        guard rendered else { return nil }

        // Float luminance
        var lum = buf.map { Float($0) / 255 }
        if invert { lum = lum.map { 1 - $0 } }

        // Contrast
        let c = Float(contrast)
        lum = lum.map { min(1, max(0, ($0 - 0.5) * c + 0.5)) }

        // Smooth small texture/noise before Sobel, then keep only significant,
        // connected gradients. This leaves flat regions as true spaces.
        if edgeOnly {
            var blurred = [Float](repeating: 0, count: lum.count)
            if rows > 2 && cols > 2 {
                for y in 1..<(rows - 1) {
                    for x in 1..<(cols - 1) {
                        let i = y * cols + x
                        blurred[i] = (lum[i - cols - 1] + 2 * lum[i - cols] + lum[i - cols + 1]
                            + 2 * lum[i - 1] + 4 * lum[i] + 2 * lum[i + 1]
                            + lum[i + cols - 1] + 2 * lum[i + cols] + lum[i + cols + 1]) / 16
                    }
                }
            }
            // Preserve the image boundary through a 3x3 replicated-edge blur.
            if rows > 0 && cols > 0 {
                for y in 0..<rows where y == 0 || y == rows - 1 {
                    for x in 0..<cols { blurred[y * cols + x] = lum[y * cols + x] }
                }
                for y in 1..<max(1, rows - 1) where cols > 0 {
                    blurred[y * cols] = lum[y * cols]
                    if cols > 1 { blurred[y * cols + cols - 1] = lum[y * cols + cols - 1] }
                }
            }
            var magnitude = [Float](repeating: 0, count: lum.count)
            if rows > 2 && cols > 2 {
                for y in 1..<(rows - 1) {
                    for x in 1..<(cols - 1) {
                        func p(_ dx: Int, _ dy: Int) -> Float { blurred[(y + dy) * cols + (x + dx)] }
                        let gx = -p(-1,-1) - 2*p(-1,0) - p(-1,1) + p(1,-1) + 2*p(1,0) + p(1,1)
                        let gy = -p(-1,-1) - 2*p(0,-1) - p(1,-1) + p(-1,1) + 2*p(0,1) + p(1,1)
                        magnitude[y * cols + x] = min(1, sqrt(gx * gx + gy * gy) * 0.5)
                    }
                }
            }
            let peak = magnitude.max() ?? 0
            let threshold = max(Float(outlineThreshold), peak * 0.10)
            var mask = magnitude.map { $0 >= threshold && $0 > 0 }
            if rows > 2 && cols > 2 {
                for y in 1..<(rows - 1) {
                    for x in 1..<(cols - 1) {
                        let i = y * cols + x
                        if mask[i] {
                            var neighbors = 0
                            for dy in -1...1 { for dx in -1...1 where dx != 0 || dy != 0 {
                                if mask[(y + dy) * cols + x + dx] { neighbors += 1 }
                            } }
                            if neighbors < 2 { mask[i] = false }
                        }
                    }
                }
            }
            lum = magnitude.enumerated().map { i, value in
                guard mask[i] else { return 0 }
                return min(1, max(0, (value - threshold) / max(0.001, 1 - threshold)))
            }
        }

        let ramp = style.ramp
        var chars = [Character](repeating: " ", count: lum.count)
        for i in 0..<lum.count {
            if edgeOnly && lum[i] <= 0 { continue }
            let idx = Int(lum[i] * Float(ramp.count - 1))
            chars[i] = ramp[max(0, min(ramp.count - 1, idx))]
        }
        return AsciiGrid(cols: cols, rows: rows, chars: chars, brightness: lum)
    }

    /// Built-in fallback: procedural image so the app works with no source image.
    static func placeholderImage(size: NSSize) -> NSImage {
        let img = NSImage(size: size)
        img.lockFocus()
        NSColor.black.setFill()
        NSRect(origin: .zero, size: size).fill()
        let grad = NSGradient(colors: [.white, .black])
        grad?.draw(in: NSRect(x: size.width * 0.2, y: size.height * 0.2,
                              width: size.width * 0.6, height: size.height * 0.6),
                   relativeCenterPosition: .zero)
        img.unlockFocus()
        return img
    }
}
