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
                         silhouetteOnly: Bool,
                         silhouetteThreshold: Double = 0.12,
                         cropRect: CGRect? = nil,
                         cellAspect: CGFloat = 1) -> AsciiGrid? {

        guard cols > 0, rows > 0,
              let original = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let cg: CGImage
        if let cropRect {
            let nx = min(1, max(0, cropRect.minX)), ny = min(1, max(0, cropRect.minY))
            let nw = min(1 - nx, max(0.01, cropRect.width)), nh = min(1 - ny, max(0.01, cropRect.height))
            let pixelRect = CGRect(x: nx * CGFloat(original.width), y: (1 - ny - nh) * CGFloat(original.height),
                                   width: nw * CGFloat(original.width), height: nh * CGFloat(original.height)).integral
                .intersection(CGRect(x: 0, y: 0, width: CGFloat(original.width), height: CGFloat(original.height)))
            guard !pixelRect.isEmpty, let cropped = original.cropping(to: pixelRect) else { return nil }
            cg = cropped
        } else { cg = original }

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
            let virtualH = CGFloat(rows) * max(0.1, cellAspect)
            let scale = max(CGFloat(cols) / iw, virtualH / ih)
            let w = iw * scale, h = ih * scale
            let drawRect = CGRect(x: (CGFloat(cols) - w) / 2,
                                  y: (virtualH - h) / 2 / max(0.1, cellAspect),
                                  width: w, height: h / max(0.1, cellAspect))
            ctx.draw(cg, in: drawRect)
            return true
        }
        guard rendered else { return nil }

        // Float luminance
        var lum = buf.map { Float($0) / 255 }
        if invert { lum = lum.map { 1 - $0 } }

        // Contrast
        let c = Float(contrast)
        lum = lum.map { min(1, max(0, ($0 - 0.5) * c + 0.5)) }

        // Silhouette mask: estimate a simple background from the image border, threshold
        // color/luminance distance, then keep only the largest 4-connected subject region.
        if silhouetteOnly {
            let border = (0..<lum.count).filter { i in
                let x = i % cols, y = i / cols
                return x == 0 || y == 0 || x == cols - 1 || y == rows - 1
            }
            let bg = border.isEmpty ? 0 : border.map { lum[$0] }.sorted()[border.count / 2]
            let threshold = max(Float(silhouetteThreshold), 0.06)
            let maskSeed = lum.map { abs($0 - bg) >= threshold }
            var mask = maskSeed
            // Remove isolated specks before connected-component selection.
            if cols > 2 && rows > 2 {
                var cleaned = mask
                for y in 1..<(rows - 1) { for x in 1..<(cols - 1) {
                    let i = y * cols + x
                    var neighbors = 0
                    for dy in -1...1 { for dx in -1...1 where dx != 0 || dy != 0 {
                        if mask[(y + dy) * cols + x + dx] { neighbors += 1 }
                    } }
                    if neighbors < 2 { cleaned[i] = false }
                } }
                mask = cleaned
            }
            var visited = [Bool](repeating: false, count: mask.count)
            var largest: [Int] = []
            for seed in mask.indices where mask[seed] && !visited[seed] {
                var queue = [seed], component: [Int] = [], cursor = 0
                visited[seed] = true
                while cursor < queue.count {
                    let i = queue[cursor]; cursor += 1; component.append(i)
                    let x = i % cols, y = i / cols
                    for (nx, ny) in [(x-1,y),(x+1,y),(x,y-1),(x,y+1)] where nx >= 0 && nx < cols && ny >= 0 && ny < rows {
                        let j = ny * cols + nx
                        if mask[j] && !visited[j] { visited[j] = true; queue.append(j) }
                    }
                }
                if component.count > largest.count { largest = component }
            }
            var subject = [Bool](repeating: false, count: mask.count)
            for i in largest { subject[i] = true }
            // Render only the outer boundary of the retained subject; eliminate interior texture.
            lum = subject.enumerated().map { i, inside in
                guard inside else { return 0 }
                let x = i % cols, y = i / cols
                let boundary = x == 0 || y == 0 || x == cols - 1 || y == rows - 1
                    || !subject[y * cols + max(0, x - 1)] || !subject[y * cols + min(cols - 1, x + 1)]
                    || !subject[max(0, y - 1) * cols + x] || !subject[min(rows - 1, y + 1) * cols + x]
                return boundary ? 1 : 0
            }
        }

        let ramp = style.ramp
        var chars = [Character](repeating: " ", count: lum.count)
        for i in 0..<lum.count {
            if silhouetteOnly && lum[i] <= 0 { continue }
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
