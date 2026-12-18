import AppKit

@main
struct Tests {
    static func main() {
        for (rate, bpm, volume) in [(48000, 120, 0.63), (44100, 80, 0.025), (96000, 170, 0.9)] {
            testRhythm(rate: rate, bpm: bpm, volume: volume)
        }
        checkQuiet()
        checkMotion()
        checkPanel()
        checkContinuousDrawing()
        checkNotes()
        print("All checks passed.")
    }

    static func testRhythm(rate: Int, bpm: Int, volume: Double) {
        let meter = Meter()
        let processor = Rhythm(sampleRate: Double(rate), meter: meter)
        let step = Double(rate) * 60 / Double(bpm)
        var last: UInt64 = 0
        var hits = [Double]()
        var clock = BeatClock()
        var highest = 0.0
        let chunk = 512
        var samples = [Float](repeating: 0, count: chunk)
        for start in stride(from: 0, to: Int(12 * step), by: chunk) {
            let frames = min(chunk, Int(12 * step) - start)
            for j in 0..<frames {
                let t = Double(start + j)
                let time = t / Double(rate)
                let phase = t.truncatingRemainder(dividingBy: step) / Double(rate)
                let kick = sin(2 * .pi * (75 - 16 * phase) * phase) * exp(-26 * phase)
                let chord = (sin(2 * .pi * 262 * time) + sin(2 * .pi * 330 * time)) * 0.12
                samples[j] = Float((kick + chord) * volume)
            }
            let now = UInt64(1e9 + Double(start + frames) * 1e9 / Double(rate))
            processor.process(samples, frames: frames, channels: 1, time: now)
            let reading = meter.snapshot(at: now)
            if reading.count != last {
                hits.append(Double(start + frames) / step)
                last = reading.count
            }
            if let pose = clock.pose(reading, now: Double(now) / 1e9, amount: 1) {
                highest = max(highest, pose.lift)
            }
        }
        print("Tempo", bpm, "detected", hits.count, "of 11 expected after first beat")
        precondition((10...11).contains(hits.count))
        precondition(hits.allSatisfy { abs($0 - $0.rounded()) < 0.12 })
        precondition(highest > 0.7 && highest <= 1.25)
        let end = meter.snapshot(at: UInt64(2e9 + 12 * step * 1e9 / Double(rate)))
        precondition(clock.pose(end, now: 22, amount: 1) == nil)
    }

    static func checkQuiet() {
        for duration in [0, 8, 400] {
            let meter = Meter()
            let processor = Rhythm(sampleRate: 48000, meter: meter)
            for i in 0..<420 {
                let signal: [Float] = (0..<480).map { frame in
                    i < duration ? 0.1 * sin(Float(frame) * .pi / 24) : 0
                }
                processor.process(signal, frames: 480, channels: 1, time: UInt64(i + 1) * 10_000_000)
            }
            precondition(meter.current.count == 0)
        }
        print("Silence, isolated ping, steady tone ignored.")
    }

    static func checkMotion() {
        let a = Pose(beat: 0.5, energy: 1, amount: 1)
        let b = Pose(beat: 1.5, energy: 1, amount: 1)
        let c = Pose(beat: 7.5, energy: 1, amount: 1)
        precondition(a.leftKick > 0 && b.leftKick == 0)
        precondition(a.rightKick == 0 && b.rightKick > 0)
        precondition(a.nod * b.nod < 0 && a.leftArm > a.rightArm)
        precondition(c.rise < -15 && c.leftArm > 1.5 && c.rightArm > 1.5)
        print("Alternating steps, head movement, independent arms and jump verified.")
    }

    static func checkContinuousDrawing() {
        let artwork = URL(fileURLWithPath: "Codey.webp")
        let codey = Codey(url: artwork)!
        let canvas = CGContext(
            data: nil, width: 240, height: 240, bitsPerComponent: 8, bytesPerRow: 960,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        let bounds = CGRect(x: 0, y: 0, width: 240, height: 240)
        canvas.translateBy(x: 0, y: 240)
        canvas.scaleBy(x: 1, y: -1)
        let pixels = canvas.data!.assumingMemoryBound(to: UInt8.self)
        var blinks = 0
        var liveFrames = 0
        for i in 0..<540 {
            let time = Double(i) / 40
            let beat = 2 * time
            let pose = i < 320 ? Pose(beat: beat, energy: 1.0, amount: 1.35) : nil
            let frame = CodeyFrame.visible(pose: pose, listening: true, time: time)!
            if case .resting(blink: true) = frame { blinks += 1 }
            if case .step = frame { liveFrames += 1 }
            canvas.clear(bounds)
            codey.draw(canvas, frame: frame)
            precondition(pixels[120 * 960 + 120 * 4 + 3] > 128)
            for x in 0..<240 {
                precondition(pixels[4 * x + 3] == 0)
                precondition(pixels[239 * 960 + 4 * x + 3] == 0)
                precondition(pixels[x * 960 + 3] == 0)
                precondition(pixels[x * 960 + 239 * 4 + 3] == 0)
            }
        }
        precondition(blinks > 0 && liveFrames == 320)
        precondition(CodeyFrame.visible(pose: nil, listening: false, time: 0) == nil)
        print("540 dance and idle frames remain visible, with transparent edges. Stop hides the dancer.")
    }

    static func checkNotes() {
        let codey = Codey(url: URL(fileURLWithPath: "Codey.webp"))!
        let canvas = CGContext(
            data: nil, width: 240, height: 240, bitsPerComponent: 8, bytesPerRow: 960,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        let bounds = CGRect(x: 0, y: 0, width: 240, height: 240)
        canvas.translateBy(x: 0, y: 240)
        canvas.scaleBy(x: 1, y: -1)
        let bytes = canvas.data!.assumingMemoryBound(to: UInt8.self)
        func pixel(_ x: Int, _ y: Int) -> UnsafeMutablePointer<UInt8> {
            bytes + y * 960 + x * 4
        }
        canvas.clear(bounds)
        codey.draw(canvas, frame: .step(Pose(beat: 0.5, energy: 1, amount: 1)))
        let violet = pixel(27, 112)
        let mint = pixel(204, 67)
        precondition(violet[3] > 170 && violet[0] > violet[1] && violet[2] > violet[1])
        precondition(mint[3] > 170 && mint[1] > mint[2] && mint[2] > mint[0])
        precondition(pixel(25, 180)[3] == 0 && pixel(207, 176)[3] == 0)
        canvas.clear(bounds)
        codey.draw(canvas, frame: .resting(blink: false))
        precondition(violet[3] == 0 && mint[3] == 0)
        print("Purple and green notes appear only during the dance. Background remains transparent.")
    }

    static func checkPanel() {
        let point = Anchor(x: 1942, y: 1076)
        let huge = CGRect(x: 1263, y: -155, width: 1138, height: 2549)
        let main = PanelInfo(pid: 7, id: 1, layer: 0, frame: huge)
        let pet = PanelInfo(pid: 7, id: 2, layer: 3, frame: huge)
        let other = PanelInfo(pid: 7, id: 3, layer: 3, frame: CGRect(x: 66, y: 22, width: 400, height: 500))
        precondition(PanelInfo.candidate([main, other], for: point) == nil)
        precondition(PanelInfo.candidate([main, other, pet], for: point)?.id == 2)
        precondition(PanelInfo.candidate([pet, pet], for: point) == nil)
        print("Main, unrelated and ambiguous windows excluded.")
    }
}
