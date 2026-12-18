import Foundation

/// Coordinates use the 192 × 208 artwork grid. Feet touch y = 200.
struct Pose: Equatable {
    let count: Int
    let phase: Double
    let weight: Double
    let lift: Double
    let hips: Double
    let rise: Double
    let tilt: Double
    let nod: Double
    let leftArm: Double
    let rightArm: Double
    let leftKick: Double
    let rightKick: Double
    let smile: Bool
    let blink: Bool

    init(beat: Double, energy: Double, amount: Double) {
        let n = Int(beat) % 16
        count = n
        phase = beat - floor(beat)
        let side = n.isMultiple(of: 2) ? 1.0 : -1.0
        let strength = max(0.35, min(1.25, amount * (0.8 + energy * 0.3)))
        let push = pow(sin(Double.pi * phase), 1.25)
        let swing = sin(Double.pi * (phase + 0.08)) * side
        let up = sin(Double.pi * min(1, phase * 1.35))
        let flick = sin(2 * Double.pi * phase)
        let jump = n == 7 || n == 15
        lift = push * strength
        weight = swing * strength
        hips = (jump ? 0 : weight * 10) + flick * 1.6
        rise = (jump ? -25 : -8) * lift + 5.5 - 2 * up
        tilt = weight * (n < 8 ? -0.15 : 0.21)
        nod = strength * (0.19 * side * push - 0.052 * flick)
        let left = n.isMultiple(of: 2)
        let kick = lift * (n >= 8 && n <= 11 ? 1.36 : 0.94)
        leftKick = jump ? 0.58 * lift : (left ? kick : 0)
        rightKick = jump ? 0.58 * lift : (left ? 0 : kick)
        // Each phrase starts from the same loose stance. Accents travel
        // from the planted foot through the hips to the shoulders and head.
        let reach: Double
        let follow: Double
        switch n {
        case 0...3:
            reach = 1.02 * lift
            follow = 0.33 * lift
        case 4...6:
            reach = 2.13 * lift
            follow = -0.5 * lift
        case 8...11:
            reach = -0.66 * lift
            follow = 1.63 * lift
        case 12...14:
            reach = 1.8 * lift + 0.32 * flick
            follow = 1.8 * lift - 0.32 * flick
        default:
            reach = 2.05 * lift
            follow = reach
        }
        leftArm = (left ? reach : follow) + 0.08
        rightArm = (left ? follow : reach) + 0.08
        smile = (n == 3 || n == 7 || n >= 12) && phase < 0.83
        blink = (n == 2 || n == 9) && phase < 0.23
    }
}

/// Smooth phase adjustments avoid snapping to a different foot on syncopation.
struct BeatClock {
    private var lastTime: Double = 0
    private var lastCount: UInt64 = 0
    private var lastOnset = -10.0
    private var step = 0.0
    private var duration = 0.5
    private var base = 0.0
    private var previous = 0.0
    private var power = 0.5

    mutating func pose(_ reading: Reading, now: Double, amount: Double) -> Pose? {
        let delta = max(0, min(0.15, now - lastTime))
        lastTime = now
        if reading.count != lastCount && reading.beatAge < 0.22 {
            let first = now - lastOnset > 1.2
            lastCount = reading.count
            lastOnset = now - reading.beatAge
            step = first ? 0 : step + 1
            base = first ? 0 : min(0.22, max(-0.26, previous - step))
            power = reading.power
            duration = max(0.30, min(0.78, reading.interval))
        }
        guard reading.count > 0, now - lastOnset < max(0.88, 1.6 * duration) else { return nil }
        let elapsed = now - lastOnset
        let fraction = min(1, elapsed / duration)
        let desired = max(0, step + fraction + base * pow(1 - fraction, 3))
        previous = step == 0 ? desired : min(desired, previous + delta * 6.0)
        return Pose(beat: previous, energy: power, amount: amount)
    }
}

/// The same click-through window stays present across beats and quiet gaps.
enum CodeyFrame: Equatable {
    case step(Pose)
    case resting(blink: Bool)

    static func visible(pose: Pose?, listening: Bool, time: TimeInterval) -> Self? {
        if let pose { return .step(pose) }
        guard listening else { return nil }
        let cycle = time.truncatingRemainder(dividingBy: 4.3)
        return .resting(blink: cycle > 4.14)
    }
}
