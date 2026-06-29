import Vision
import CoreVideo
import CoreGraphics

/// Whether the pen should be down.
enum PenState {
    case up        // signal hand open / absent -> just move the cursor
    case drawing   // signal hand is a fist -> draw
}

/// Coarse hand gesture used for control.
private enum Gesture {
    case fist       // all fingers curled
    case victory    // index + middle extended, ring + little curled
    case other      // anything else (open hand, pointing, …)
}

struct VisionResult {
    /// Index-fingertip of the drawing hand, in Vision-normalized coords
    /// (origin bottom-left, 0...1). nil when the drawing hand isn't visible.
    var fingertip: CGPoint?
    var pen: PenState
    /// Edge-triggered: left hand made a ✌️ -> advance to next color.
    var cycleColor: Bool = false
    /// Edge-triggered: both hands made a ✌️ -> clear the canvas.
    var clearCanvas: Bool = false
}

/// Tracks two hands: the *drawing* hand provides the pen position, the
/// *signal* hand toggles drawing (fist) and controls color (✌️).
final class VisionProcessor {
    var onResult: ((VisionResult) -> Void)?

    // Which detected chirality is the pen vs. the trigger.
    // Front-camera raw buffers aren't mirrored, so Vision reports the user's
    // real right/left hand. Flip these two if it ever feels swapped.
    private let drawingChirality: VNChirality = .right
    private let signalChirality: VNChirality = .left

    private let handRequest: VNDetectHumanHandPoseRequest = {
        let r = VNDetectHumanHandPoseRequest()
        r.maximumHandCount = 2
        return r
    }()

    // Edge-detection state (camera queue is single-threaded).
    private var prevBothVictory = false
    private var prevLeftVictoryOnly = false

    func process(pixelBuffer: CVPixelBuffer) {
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .up, options: [:])
        do {
            try handler.perform([handRequest])
        } catch {
            return
        }

        let observations = handRequest.results ?? []
        let drawingHand = observations.first { $0.chirality == drawingChirality }
        let signalHand = observations.first { $0.chirality == signalChirality }

        let fingertip = fingertip(of: drawingHand)
        let leftGesture = signalHand.map(classify) ?? .other     // signal (left) hand
        let rightGesture = drawingHand.map(classify) ?? .other   // drawing (right) hand

        let pen: PenState = (leftGesture == .fist) ? .drawing : .up

        let leftV = (leftGesture == .victory)
        let rightV = (rightGesture == .victory)
        let bothV = leftV && rightV
        let leftVOnly = leftV && !rightV

        let clearEvent = bothV && !prevBothVictory
        let cycleEvent = leftVOnly && !prevLeftVictoryOnly && !bothV

        prevBothVictory = bothV
        prevLeftVictoryOnly = leftVOnly

        onResult?(VisionResult(
            fingertip: fingertip,
            pen: pen,
            cycleColor: cycleEvent,
            clearCanvas: clearEvent
        ))
    }

    // MARK: - Pen position

    private func fingertip(of hand: VNHumanHandPoseObservation?) -> CGPoint? {
        guard let hand,
              let tip = try? hand.recognizedPoint(.indexTip),
              tip.confidence > 0.3
        else { return nil }
        return tip.location
    }

    // MARK: - Gesture classification

    private func classify(_ hand: VNHumanHandPoseObservation) -> Gesture {
        guard let ext = extendedFingers(hand) else { return .other }
        let extendedCount = [ext.index, ext.middle, ext.ring, ext.little].filter { $0 }.count

        if extendedCount == 0 {
            return .fist
        }
        if ext.index && ext.middle && !ext.ring && !ext.little {
            return .victory
        }
        return .other
    }

    /// For each of the four fingers, whether it is extended (tip reaches
    /// farther from the wrist than its PIP joint). Curled fingers fold the
    /// tip back toward the palm, so the tip ends up closer than the PIP.
    private func extendedFingers(_ hand: VNHumanHandPoseObservation)
        -> (index: Bool, middle: Bool, ring: Bool, little: Bool)? {
        guard let wrist = point(hand, .wrist) else { return nil }

        func extended(_ tip: VNHumanHandPoseObservation.JointName,
                      _ pip: VNHumanHandPoseObservation.JointName) -> Bool {
            guard let t = point(hand, tip), let p = point(hand, pip) else { return false }
            return dist(t, wrist) > dist(p, wrist)
        }

        return (
            index:  extended(.indexTip, .indexPIP),
            middle: extended(.middleTip, .middlePIP),
            ring:   extended(.ringTip, .ringPIP),
            little: extended(.littleTip, .littlePIP)
        )
    }

    private func dist(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
        hypot(a.x - b.x, a.y - b.y)
    }

    private func point(_ hand: VNHumanHandPoseObservation,
                       _ joint: VNHumanHandPoseObservation.JointName) -> CGPoint? {
        guard let p = try? hand.recognizedPoint(joint), p.confidence > 0.3 else { return nil }
        return p.location
    }
}
