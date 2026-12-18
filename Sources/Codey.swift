import CoreGraphics
import Foundation
import ImageIO

/// Articulated sprite. Joint pivots and cut lines refer to the unmodified
/// first frame of the ChatGPT Codey sprite sheet.
final class Codey {
    private let idle: CGImage
    private let idleBlink: CGImage
    private let eyesOpen: CGImage
    private let eyesShut: CGImage
    private let happy: CGImage
    private let body: CGImage
    private let arm: CGImage
    private let boot: CGImage

    init?(url: URL) {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let sheet = CGImageSourceCreateImageAtIndex(source, 0, nil),
              sheet.width == 1536, sheet.height == 1872 else { return nil }
        func slice(_ x: Int, _ y: Int, _ w: Int, _ h: Int) -> CGImage {
            sheet.cropping(to: CGRect(x: x, y: y, width: w, height: h))!
        }
        idle = slice(0, 0, 192, 208)
        idleBlink = slice(192, 0, 192, 208)
        eyesOpen = slice(18, 19, 156, 128)
        eyesShut = slice(210, 19, 156, 128)
        happy = slice(192 + 18, 8 * 208 + 19, 156, 128)
        body = slice(65, 145, 66, 39)
        arm = slice(41, 146, 28, 39)
        boot = slice(68, 176, 27, 24)
    }

    private func image(_ sprite: CGImage, at x: CGFloat, _ y: CGFloat, in g: CGContext) {
        let w = CGFloat(sprite.width)
        let h = CGFloat(sprite.height)
        g.saveGState()
        g.translateBy(x: x, y: y + h)
        g.scaleBy(x: 1, y: -1)
        g.draw(sprite, in: CGRect(x: 0, y: 0, width: w, height: h))
        g.restoreGState()
    }

    private func leg(_ g: CGContext, pose: Pose, left: Bool) {
        let sign = left ? -1.0 : 1.0
        let kick = left ? pose.leftKick : pose.rightKick
        let stretch = max(-0.2, min(0.22, -pose.rise / 35))
        g.saveGState()
        g.translateBy(x: pose.hips * 0.84 + sign * 15, y: 176 + pose.rise + sign * 13 * pose.tilt)
        g.rotate(by: -sign * (0.11 + 0.98 * kick) + 0.15 * pose.weight)
        g.scaleBy(x: -sign, y: 1 + stretch)
        g.setFillColor(red: 0.23, green: 0.36, blue: 0.88, alpha: 1)
        g.fillEllipse(in: CGRect(x: -10, y: -9, width: 20, height: 19))
        image(boot, at: -13.5, -3, in: g)
        g.restoreGState()
    }

    private func sleeve(_ g: CGContext, pose: Pose, left: Bool) {
        let sign = left ? -1.0 : 1.0
        g.saveGState()
        g.translateBy(x: sign * 30, y: -11)
        g.rotate(by: -sign * (left ? pose.leftArm : pose.rightArm))
        g.scaleBy(x: -sign, y: 1)
        // The elbow stays attached when a hand points above the shoulder.
        g.setFillColor(red: 0.19, green: 0.34, blue: 0.85, alpha: 1)
        g.fillEllipse(in: CGRect(x: -11, y: -8, width: 21, height: 21))
        let clip = CGMutablePath()
        clip.move(to: CGPoint(x: -14, y: -3))
        clip.addLine(to: CGPoint(x: 8, y: -3))
        clip.addLine(to: CGPoint(x: 2, y: 33))
        clip.addLine(to: CGPoint(x: -22, y: 33))
        clip.addLine(to: CGPoint(x: -22, y: 14))
        clip.closeSubpath()
        g.addPath(clip)
        g.clip()
        image(arm, at: -21, -6, in: g)
        g.restoreGState()
    }

    func draw(_ g: CGContext, frame: CodeyFrame) {
        switch frame {
        case .step(let pose):
            draw(g, pose: pose)
        case .resting(let blink):
            g.saveGState()
            g.interpolationQuality = .none
            image(blink ? idleBlink : idle, at: 24, 16, in: g)
            g.restoreGState()
        }
    }

    /// Two alternating notes drift upward over two beats. Their alpha
    /// fades at both ends of the loop, leaving the desktop visible.
    private func note(_ g: CGContext, right: Bool, pose: Pose) {
        let beat = Double(pose.count) + pose.phase + (right ? 1 : 0)
        let t = beat.truncatingRemainder(dividingBy: 2) / 2
        let x = right ? 211.0 : 24.0
        let y = right ? 117.0 : 127.0
        g.saveGState()
        g.translateBy(x: x + sin(2 * .pi * t) * 5, y: y - 70 * t)
        g.rotate(by: right ? 0.21 : -0.18)
        g.setAlpha(pow(sin(.pi * t), 0.7))
        if right {
            g.setFillColor(red: 170 / 255, green: 1, blue: 218 / 255, alpha: 1)
        } else {
            g.setFillColor(red: 246 / 255, green: 167 / 255, blue: 1, alpha: 1)
        }
        g.fillEllipse(in: CGRect(x: -9, y: -3, width: 14, height: 11))
        g.fill(CGRect(x: 1, y: -18, width: 4, height: 20))
        g.fill(CGRect(x: 1, y: -18, width: 12, height: 5))
        g.restoreGState()
    }

    func draw(_ g: CGContext, pose: Pose) {
        g.saveGState()
        g.interpolationQuality = .none
        g.translateBy(x: 120, y: 14)
        leg(g, pose: pose, left: true)
        leg(g, pose: pose, left: false)
        g.translateBy(x: pose.hips, y: 163 + pose.rise)
        g.rotate(by: pose.tilt)
        g.saveGState()
        let torso = CGRect(x: -33, y: -21, width: 66, height: 39)
        g.addPath(CGPath(roundedRect: torso, cornerWidth: 13, cornerHeight: 12, transform: nil))
        g.clip()
        image(body, at: -33, -21, in: g)
        g.restoreGState()
        g.saveGState()
        g.translateBy(x: 0, y: -20)
        g.rotate(by: pose.nod - pose.tilt * 0.66)
        let expression = pose.smile ? happy : (pose.blink ? eyesShut : eyesOpen)
        let face = CGRect(x: -78, y: -129, width: 156, height: 132)
        g.addPath(CGPath(roundedRect: face, cornerWidth: 53, cornerHeight: 40, transform: nil))
        g.clip()
        image(expression, at: -78, pose.smile ? -121 : -125, in: g)
        g.restoreGState()
        sleeve(g, pose: pose, left: true)
        sleeve(g, pose: pose, left: false)
        g.restoreGState()
        note(g, right: false, pose: pose)
        note(g, right: true, pose: pose)
    }
}
