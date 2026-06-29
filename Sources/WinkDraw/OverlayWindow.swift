import Cocoa

/// Borderless, transparent, click-through window that floats above everything
/// (including full-screen apps) and hosts the drawing canvas.
final class OverlayWindow: NSWindow {
    init(screen: NSScreen) {
        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .screenSaver                 // above normal windows
        ignoresMouseEvents = true            // clicks pass through to apps below
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        isReleasedWhenClosed = false
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Owns the overlay window + drawing view and turns vision results into strokes.
final class OverlayWindowController {
    private var window: OverlayWindow?
    private var canvas: DrawingView?

    // Exponential smoothing state for the pen tip (screen coords).
    private var smoothed: CGPoint?
    private let smoothing: CGFloat = 0.35

    private var wasDrawing = false

    func show() {
        guard let screen = NSScreen.main else { return }

        let win = OverlayWindow(screen: screen)
        let view = DrawingView(frame: NSRect(origin: .zero, size: screen.frame.size))
        win.contentView = view
        win.orderFrontRegardless()

        self.window = win
        self.canvas = view
    }

    func hide() {
        window?.orderOut(nil)
        window = nil
        canvas = nil
        smoothed = nil
        wasDrawing = false
    }

    func clear() {
        canvas?.clearStrokes()
    }

    func handle(_ result: VisionResult) {
        guard let canvas, let window else { return }
        let size = window.frame.size

        // Discrete gesture events.
        if result.clearCanvas {
            canvas.clearStrokes()
        } else if result.cycleColor {
            canvas.cycleColor()
        }

        guard let tip = result.fingertip else {
            // Hand left the frame: finish any active stroke, hide the cursor.
            canvas.endStroke()
            canvas.setCursor(nil, drawing: false)
            smoothed = nil
            wasDrawing = false
            return
        }

        // Vision: normalized, bottom-left origin. Mirror X for a natural
        // "selfie" feel; keep Y (NSView is also bottom-left origin).
        let target = CGPoint(x: (1 - tip.x) * size.width,
                             y: tip.y * size.height)

        let point: CGPoint
        if let s = smoothed {
            point = CGPoint(x: s.x + (target.x - s.x) * smoothing,
                            y: s.y + (target.y - s.y) * smoothing)
        } else {
            point = target
        }
        smoothed = point

        let drawing = (result.pen == .drawing)

        if drawing {
            canvas.addPoint(point)
        } else if wasDrawing {
            canvas.endStroke()
        }
        wasDrawing = drawing

        canvas.setCursor(point, drawing: drawing)
    }
}
