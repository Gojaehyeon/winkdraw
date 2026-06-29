import Cocoa
import QuartzCore

/// Transparent canvas that renders glowing highlighter strokes, a sparkle
/// particle trail, and a soft cursor dot.
final class DrawingView: NSView {
    private struct Stroke {
        var points: [CGPoint]
        let color: NSColor
    }

    private var strokes: [Stroke] = []
    private var current: Stroke?

    // Neon highlighter palette. Color stays fixed until the user cycles it
    // (left-hand ✌️); every stroke uses the current color.
    private let palette: [NSColor] = [
        NSColor(calibratedRed: 1.00, green: 0.30, blue: 0.65, alpha: 1), // pink
        NSColor(calibratedRed: 0.30, green: 1.00, blue: 0.85, alpha: 1), // aqua
        NSColor(calibratedRed: 1.00, green: 0.92, blue: 0.30, alpha: 1), // yellow
        NSColor(calibratedRed: 0.65, green: 0.45, blue: 1.00, alpha: 1), // violet
        NSColor(calibratedRed: 0.45, green: 1.00, blue: 0.40, alpha: 1)  // green
    ]
    private var colorIndex = 0
    private var currentColor: NSColor { palette[colorIndex % palette.count] }

    private let sparkles = CAEmitterLayer()
    private let cursor = CALayer()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.clear.cgColor
        setupSparkles()
        setupCursor()
    }

    required init?(coder: NSCoder) { fatalError() }

    override var isFlipped: Bool { false } // bottom-left origin, matches Vision Y

    // MARK: - Stroke API

    func addPoint(_ p: CGPoint) {
        if current == nil {
            current = Stroke(points: [], color: currentColor)
        }
        current?.points.append(p)
        needsDisplay = true
    }

    /// Advance to the next palette color (left-hand ✌️).
    func cycleColor() {
        colorIndex += 1
        // Reflect the change immediately on the cursor.
        refreshCursorColor()
    }

    func endStroke() {
        if let c = current, c.points.count > 1 {
            strokes.append(c)
        }
        current = nil
        needsDisplay = true
    }

    func clearStrokes() {
        strokes.removeAll()
        current = nil
        needsDisplay = true
    }

    private var lastDrawing = false

    /// Update the cursor dot + sparkle emitter position and intensity.
    func setCursor(_ point: CGPoint?, drawing: Bool) {
        lastDrawing = drawing
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if let point {
            cursor.isHidden = false
            cursor.position = point
            sparkles.emitterPosition = point
            sparkles.birthRate = drawing ? 1 : 0
        } else {
            cursor.isHidden = true
            sparkles.birthRate = 0
        }
        refreshCursorColor()
        CATransaction.commit()
    }

    /// Paint the cursor (and sparkles) in the current pen color so the user
    /// can see which color they'll draw with.
    private func refreshCursorColor() {
        let color = currentColor
        // Solid when drawing, a touch translucent when just hovering.
        cursor.backgroundColor = color.withAlphaComponent(lastDrawing ? 1.0 : 0.6).cgColor
        cursor.shadowColor = color.cgColor
        // Live update of the (copied) emitter cell via key path.
        sparkles.setValue(color.cgColor, forKeyPath: "emitterCells.spark.color")
    }

    // MARK: - Rendering

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.clear(dirtyRect)
        ctx.setLineCap(.round)
        ctx.setLineJoin(.round)

        for stroke in strokes { drawStroke(stroke, in: ctx) }
        if let current { drawStroke(current, in: ctx) }
    }

    private func drawStroke(_ stroke: Stroke, in ctx: CGContext) {
        guard stroke.points.count > 1 else { return }

        let path = smoothPath(stroke.points)

        ctx.saveGState()
        ctx.setBlendMode(.plusLighter) // glowing accumulation

        // Outer glow.
        ctx.setStrokeColor(stroke.color.withAlphaComponent(0.18).cgColor)
        ctx.setLineWidth(26)
        ctx.addPath(path)
        ctx.strokePath()

        // Mid highlighter body.
        ctx.setStrokeColor(stroke.color.withAlphaComponent(0.35).cgColor)
        ctx.setLineWidth(14)
        ctx.addPath(path)
        ctx.strokePath()

        // Bright core.
        ctx.setStrokeColor(stroke.color.withAlphaComponent(0.95).cgColor)
        ctx.setLineWidth(5)
        ctx.addPath(path)
        ctx.strokePath()

        ctx.restoreGState()
    }

    /// Catmull-Rom-ish smoothing via quad curves through midpoints.
    private func smoothPath(_ pts: [CGPoint]) -> CGPath {
        let path = CGMutablePath()
        guard pts.count > 1 else { return path }
        path.move(to: pts[0])
        if pts.count == 2 {
            path.addLine(to: pts[1])
            return path
        }
        for i in 1..<pts.count - 1 {
            let mid = CGPoint(x: (pts[i].x + pts[i + 1].x) / 2,
                              y: (pts[i].y + pts[i + 1].y) / 2)
            path.addQuadCurve(to: mid, control: pts[i])
        }
        path.addLine(to: pts[pts.count - 1])
        return path
    }

    // MARK: - Effects setup

    private func setupCursor() {
        cursor.bounds = CGRect(x: 0, y: 0, width: 18, height: 18)
        cursor.cornerRadius = 9
        cursor.backgroundColor = NSColor(white: 1, alpha: 0.55).cgColor
        cursor.shadowColor = NSColor.white.cgColor
        cursor.shadowRadius = 8
        cursor.shadowOpacity = 0.9
        cursor.shadowOffset = .zero
        cursor.isHidden = true
        layer?.addSublayer(cursor)
    }

    private func setupSparkles() {
        sparkles.emitterShape = .point
        sparkles.renderMode = .additive
        sparkles.birthRate = 0

        let cell = CAEmitterCell()
        cell.name = "spark"
        cell.contents = Self.sparkleImage()
        cell.birthRate = 28
        cell.lifetime = 0.8
        cell.lifetimeRange = 0.3
        cell.velocity = 40
        cell.velocityRange = 30
        cell.emissionRange = .pi * 2
        cell.scale = 0.5
        cell.scaleRange = 0.4
        cell.scaleSpeed = -0.5
        cell.alphaSpeed = -1.2
        cell.spin = 2
        cell.spinRange = 3
        // Tint each particle with a random warm/cool sparkle.
        cell.color = NSColor.white.cgColor
        cell.redRange = 0.4
        cell.greenRange = 0.4
        cell.blueRange = 0.4

        sparkles.emitterCells = [cell]
        layer?.addSublayer(sparkles)
    }

    /// A soft radial-gradient dot used as the sparkle particle texture.
    private static func sparkleImage() -> CGImage? {
        let size = 32
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil, width: size, height: size, bitsPerComponent: 8,
            bytesPerRow: 0, space: cs,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        let center = CGPoint(x: size / 2, y: size / 2)
        let colors = [
            NSColor.white.cgColor,
            NSColor(white: 1, alpha: 0).cgColor
        ] as CFArray
        guard let gradient = CGGradient(
            colorsSpace: cs, colors: colors, locations: [0, 1]
        ) else { return nil }

        ctx.drawRadialGradient(
            gradient,
            startCenter: center, startRadius: 0,
            endCenter: center, endRadius: CGFloat(size) / 2,
            options: []
        )
        return ctx.makeImage()
    }
}
