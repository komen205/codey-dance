import CoreGraphics
import Foundation
import Synchronization

/// Only these counters leave the audio thread. No audio is queued or retained.
final class Meter: Sendable {
    let count = Atomic<UInt64>(0)
    let strength = Atomic<UInt32>(0)
    let soundTime = Atomic<UInt64>(0)
    let beatTime = Atomic<UInt64>(0)
    let separation = Atomic<UInt64>(0)

    func snapshot(at now: UInt64) -> Reading {
        let n = count.load(ordering: .acquiring)
        func age(_ time: UInt64) -> Double {
            guard time > 0 else { return .infinity }
            return now > time ? Double(now - time) / 1e9 : 0
        }
        let seconds = Double(separation.load(ordering: .relaxed)) / 1e9
        return Reading(
            count: n,
            power: Double(strength.load(ordering: .relaxed)) / 1000,
            soundAge: age(soundTime.load(ordering: .relaxed)),
            beatAge: age(beatTime.load(ordering: .relaxed)),
            interval: min(0.82, max(0.24, seconds))
        )
    }

    var current: Reading {
        snapshot(at: DispatchTime.now().uptimeNanoseconds)
    }
}

struct Reading {
    let count: UInt64
    let power: Double
    let soundAge: Double
    let beatAge: Double
    let interval: Double

}

/// Single writer, owned by the Core Audio callback. Work in fixed 10 ms windows,
/// independent of device buffer size, volume, and sample rate.
final class Rhythm {
    let meter: Meter
    private let window: Int
    private let cutoff: Float
    private var low: Float = 0
    private var bassEnergy: Float = 0
    private var energy: Float = 0
    private var frames = 0
    private var slowBass = 0.0
    private var slowFull = 0.0
    private var previousBass = 0.0
    private var previousFull = 0.0
    private var sinceHit = 200
    private var quiet = 200
    private var period = 49.0
    private var primed = false
    private var armed = true

    init(sampleRate: Double, meter: Meter) {
        window = max(1, Int((sampleRate / 100).rounded()))
        cutoff = Float(1 - exp(-2 * Double.pi * 155 / sampleRate))
        self.meter = meter
    }

    func process(_ samples: UnsafePointer<Float>, frames count: Int, channels: Int, time: UInt64) {
        guard channels > 0 else { return }
        var index = 0
        for _ in 0..<count {
            let first = samples[index]
            let input = channels == 1 ? first : (first + samples[index + 1]) * 0.5
            index += channels
            let sample = input.isFinite ? min(4, max(-4, input)) : 0
            low += cutoff * (sample - low)
            bassEnergy += low * low
            energy += sample * sample
            frames += 1
            if frames == window {
                finishWindow(time)
                frames = 0
                bassEnergy = 0
                energy = 0
            }
        }
    }

    private func finishWindow(_ time: UInt64) {
        let bass = sqrt(Double(bassEnergy) / Double(window))
        let full = sqrt(Double(energy) / Double(window))
        sinceHit = min(sinceHit + 1, 200)
        quiet = full > 0.0007 ? 0 : min(200, quiet + 1)
        if quiet == 0 {
            meter.soundTime.store(time, ordering: .relaxed)
        }
        if quiet > 95 || sinceHit > 130 {
            primed = false
        }

        // A kick need not dominate the whole mix. Separately catch strong
        // broadband attacks, for example on songs with very little bass.
        let bassRatio = bass / max(0.0009, slowBass)
        let fullRatio = full / max(0.0012, slowFull)
        let kick = bassRatio > 1.34 && bass > previousBass * 1.10 && bass > full * 0.24
        let attack = fullRatio > 1.58 && full > previousFull * 1.19
        let threshold = min(31.0, max(22.0, period * 0.60))
        if armed && (kick || attack) && Double(sinceHit) >= threshold {
            let duration = Double(sinceHit)
            if primed {
                if abs(period - duration) > 14 {
                    period = duration
                } else {
                    period += (duration - period) * 0.45
                }
                let intensity = min(1, max(0, (max(bassRatio, fullRatio) - 1) * 0.8))
                meter.strength.store(UInt32(intensity * 1000), ordering: .relaxed)
                meter.separation.store(UInt64(period * 1e7), ordering: .relaxed)
                meter.beatTime.store(time, ordering: .relaxed)
                meter.count.wrappingAdd(1, ordering: .releasing)
            } else {
                // A lone notification should not start a dance.
                primed = true
            }
            sinceHit = 0
            armed = false
        }
        if bassRatio < 1.07 && fullRatio < 1.20 {
            armed = true
        }
        previousBass = bass
        previousFull = full
        slowBass += (bass - slowBass) * 0.043
        slowFull += (full - slowFull) * 0.045
    }
}
