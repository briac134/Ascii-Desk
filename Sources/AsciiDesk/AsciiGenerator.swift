import AppKit
import CoreGraphics
import CoreImage
import CoreVideo
import Vision

struct AsciiGrid {
    let cols: Int
    let rows: Int
    let chars: [Character]
    let brightness: [Float]
    /// Quantized 5-bit-per-channel source colors, one packed RGB value per cell.
    let colors: [UInt32]
}

enum AsciiGenerator {
    private static let cacheLock = NSLock()
    private static var maskCache: [String: CGImage] = [:]
    private static let imageContext = CIContext(options: [.useSoftwareRenderer: false])

    static func generate(image: NSImage,
                         cols: Int,
                         rows: Int,
                         style: AsciiStyle,
                         contrast: Double,
                         invert: Bool,
                         subjectDetection: Bool,
                         subjectMaskThreshold: Double = 0.12,
                         cropRect: CGRect? = nil,
                         cellAspect: CGFloat = 1,
                         maskCacheKey: String? = nil) -> AsciiGrid? {
        guard cols > 0, rows > 0,
              let original = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let cg: CGImage
        let cropPixels: CGRect?
        if let cropRect {
            let nx = min(1, max(0, cropRect.minX)), ny = min(1, max(0, cropRect.minY))
            let nw = min(1 - nx, max(0.01, cropRect.width)), nh = min(1 - ny, max(0.01, cropRect.height))
            let rect = CGRect(x: nx * CGFloat(original.width), y: (1 - ny - nh) * CGFloat(original.height),
                              width: nw * CGFloat(original.width), height: nh * CGFloat(original.height)).integral
                .intersection(CGRect(x: 0, y: 0, width: CGFloat(original.width), height: CGFloat(original.height)))
            guard !rect.isEmpty, let cropped = original.cropping(to: rect) else { return nil }
            cg = cropped
            cropPixels = rect
        } else {
            cg = original
            cropPixels = nil
        }

        guard let gray = render(cg, cols: cols, rows: rows, cellAspect: cellAspect, gray: true),
              let rgb = render(cg, cols: cols, rows: rows, cellAspect: cellAspect, gray: false),
              let colorSamples = render(cg, cols: cols * 4, rows: rows * 4, cellAspect: cellAspect, gray: false) else { return nil }
        var lum = gray.map { Float($0) / 255 }
        if invert { lum = lum.map { 1 - $0 } }
        let c = Float(contrast)
        lum = lum.map { min(1, max(0, ($0 - 0.5) * c + 0.5)) }

        var subjectWeights: [Float]?
        if subjectDetection {
            var maskImage: CGImage?
            if let maskCacheKey {
                cacheLock.lock()
                maskImage = maskCache[maskCacheKey]
                cacheLock.unlock()
            }
            if maskImage == nil, let generated = visionMask(for: original) {
                maskImage = generated
                if let maskCacheKey {
                    cacheLock.lock()
                    maskCache[maskCacheKey] = generated
                    cacheLock.unlock()
                }
            }
            if let maskImage {
                let croppedMask: CGImage?
                if let cropPixels { croppedMask = maskImage.cropping(to: cropPixels) }
                else { croppedMask = maskImage }
                if let croppedMask,
                   let values = render(croppedMask, cols: cols, rows: rows, cellAspect: cellAspect, gray: true) {
                    // Vision masks are sampled to the ASCII grid, then hard-thresholded.
                    // No dilation or feathering: either can expand uncertain edges into a visible halo.
                    let weights = processMask(values, threshold: subjectMaskThreshold, cols: cols, rows: rows)
                    if (weights.max() ?? 0) > 0.2 { subjectWeights = weights }
                }
            }
            if subjectWeights == nil {
                // Flood fill already returns a binary mask; do not run it through the
                // Vision confidence threshold (which would otherwise discard every 1.0/0.0 edge).
                subjectWeights = floodFillSubjectMask(rgb, cols: cols, rows: rows, threshold: subjectMaskThreshold)
            }
        }

        let ramp = style.ramp
        var chars = [Character](repeating: " ", count: lum.count)
        var brightness = lum
        for i in lum.indices {
            if let subjectWeights {
                let weight = subjectWeights[i]
                guard weight > 0.015 else { continue }
                brightness[i] *= weight
            }
            let idx = Int(lum[i] * Float(ramp.count - 1))
            chars[i] = ramp[max(0, min(ramp.count - 1, idx))]
        }
        var colors = [UInt32](repeating: 0, count: cols * rows)
        // Average a 4×4 grid of source samples within each ASCII cell before
        // quantization. This approximates the cell's source-region mean while
        // using the same aspect-fill sampling geometry as the luminance grid.
        for row in 0..<rows {
            for col in 0..<cols {
                var r = 0, g = 0, b = 0
                for sy in 0..<4 { for sx in 0..<4 {
                    let sample = ((row * 4 + sy) * (cols * 4) + col * 4 + sx) * 3
                    r += Int(colorSamples[sample]); g += Int(colorSamples[sample + 1]); b += Int(colorSamples[sample + 2])
                } }
                let i = row * cols + col
                let qr = UInt32((r / 16) >> 3), qg = UInt32((g / 16) >> 3), qb = UInt32((b / 16) >> 3)
                colors[i] = (qr << 10) | (qg << 5) | qb
            }
        }
        return AsciiGrid(cols: cols, rows: rows, chars: chars, brightness: brightness, colors: colors)
    }

    private static func render(_ cg: CGImage, cols: Int, rows: Int, cellAspect: CGFloat, gray: Bool) -> [UInt8]? {
        let space = gray ? CGColorSpaceCreateDeviceGray() : CGColorSpaceCreateDeviceRGB()
        let channels = gray ? 1 : 4
        var bytes = [UInt8](repeating: 0, count: cols * rows * channels)
        let ok = bytes.withUnsafeMutableBytes { raw -> Bool in
            guard let base = raw.baseAddress else { return false }
            let bitmapInfo = gray ? CGImageAlphaInfo.none.rawValue : (CGImageAlphaInfo.noneSkipLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue)
            guard let context = CGContext(data: base, width: cols, height: rows,
                                          bitsPerComponent: 8, bytesPerRow: cols * channels,
                                          space: space, bitmapInfo: bitmapInfo) else { return false }
            context.interpolationQuality = .high
            context.setFillColor(gray ? CGColor(gray: 0, alpha: 1) : CGColor(red: 0, green: 0, blue: 0, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: cols, height: rows))
            let iw = CGFloat(cg.width), ih = CGFloat(cg.height)
            let aspect = max(0.1, cellAspect)
            let virtualH = CGFloat(rows) * aspect
            let scale = max(CGFloat(cols) / iw, virtualH / ih)
            let w = iw * scale, h = ih * scale
            let rect = CGRect(x: (CGFloat(cols) - w) / 2,
                              y: (virtualH - h) / 2 / aspect,
                              width: w, height: h / aspect)
            context.draw(cg, in: rect)
            return true
        }
        guard ok else { return nil }
        if gray { return bytes }
        var result = [UInt8](repeating: 0, count: cols * rows * 3)
        for i in 0..<(cols * rows) {
            result[i * 3] = bytes[i * 4]
            result[i * 3 + 1] = bytes[i * 4 + 1]
            result[i * 3 + 2] = bytes[i * 4 + 2]
        }
        return result
    }

    private static func visionMask(for image: CGImage) -> CGImage? {
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        if #available(macOS 14.0, *) {
            let request = VNGenerateForegroundInstanceMaskRequest()
            do {
                try handler.perform([request])
                if let observation = request.results?.first, !observation.allInstances.isEmpty {
                    let pixelBuffer = try observation.generateScaledMaskForImage(forInstances: observation.allInstances, from: handler)
                    if let mask = makeCGImage(pixelBuffer, width: image.width, height: image.height) { return mask }
                }
            } catch { }
        }
        let personRequest = VNGeneratePersonSegmentationRequest()
        personRequest.qualityLevel = .accurate
        personRequest.outputPixelFormat = kCVPixelFormatType_OneComponent8
        do {
            try handler.perform([personRequest])
            if let pixelBuffer = personRequest.results?.first?.pixelBuffer,
               let mask = makeCGImage(pixelBuffer, width: image.width, height: image.height) { return mask }
        } catch { }

        let saliencyRequest = VNGenerateAttentionBasedSaliencyImageRequest()
        do {
            try handler.perform([saliencyRequest])
            if let pixelBuffer = saliencyRequest.results?.first?.pixelBuffer,
               let mask = makeCGImage(pixelBuffer, width: image.width, height: image.height) { return mask }
        } catch { }
        return nil
    }

    private static func makeCGImage(_ pixelBuffer: CVPixelBuffer, width: Int, height: Int) -> CGImage? {
        let source = CIImage(cvPixelBuffer: pixelBuffer)
        let extent = source.extent
        guard extent.width > 0, extent.height > 0 else { return nil }
        let scaleX = CGFloat(width) / extent.width
        let scaleY = CGFloat(height) / extent.height
        let scaled = source.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))
        return imageContext.createCGImage(scaled, from: CGRect(x: 0, y: 0, width: width, height: height))
    }

    /// Convert the downsampled Vision confidence at each ASCII cell center into a
    /// strict inside/outside mask. The raw Vision mask is cached, not this processed
    /// result, so every threshold change is applied immediately without stale settings.
    private static func processMask(_ bytes: [UInt8], threshold: Double, cols: Int, rows: Int) -> [Float] {
        let cutoff = Float(min(0.85, max(0.52, 0.52 + threshold * 0.5)))
        return bytes.map { Float($0) / 255 >= cutoff ? 1 : 0 }
    }

    private static func floodFillSubjectMask(_ rgb: [UInt8], cols: Int, rows: Int, threshold: Double) -> [Float] {
        let count = cols * rows
        guard count > 0 else { return [] }
        let tolerance = Float(min(0.75, max(0.06, threshold * 2.5)))
        var background = [Bool](repeating: false, count: count)
        var queue: [Int] = []
        func similar(_ a: Int, _ b: Int) -> Bool {
            let ar = Float(rgb[a * 3]) / 255, ag = Float(rgb[a * 3 + 1]) / 255, ab = Float(rgb[a * 3 + 2]) / 255
            let br = Float(rgb[b * 3]) / 255, bg = Float(rgb[b * 3 + 1]) / 255, bb = Float(rgb[b * 3 + 2]) / 255
            let dr = ar - br, dg = ag - bg, db = ab - bb
            return sqrt(dr * dr + dg * dg + db * db) <= tolerance
        }
        for x in 0..<cols {
            for y in [0, rows - 1] {
                let i = y * cols + x
                if !background[i] { background[i] = true; queue.append(i) }
            }
        }
        if rows > 2 { for y in 1..<(rows - 1) {
            for x in [0, cols - 1] {
                let i = y * cols + x
                if !background[i] { background[i] = true; queue.append(i) }
            }
        } }
        var cursor = 0
        while cursor < queue.count {
            let i = queue[cursor]; cursor += 1
            let x = i % cols, y = i / cols
            for (nx, ny) in [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)] where nx >= 0 && nx < cols && ny >= 0 && ny < rows {
                let j = ny * cols + nx
                if !background[j] && similar(i, j) { background[j] = true; queue.append(j) }
            }
        }
        return background.map { $0 ? 0 : 1 }
    }

    static func placeholderImage(size: NSSize) -> NSImage {
        let img = NSImage(size: size)
        img.lockFocus()
        NSColor.black.setFill()
        NSRect(origin: .zero, size: size).fill()
        let grad = NSGradient(colors: [.white, .black])
        grad?.draw(in: NSRect(x: size.width * 0.2, y: size.height * 0.2,
                              width: size.width * 0.6, height: size.height * 0.6), relativeCenterPosition: .zero)
        img.unlockFocus()
        return img
    }
}
