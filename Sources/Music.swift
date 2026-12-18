import CoreAudio
import AudioToolbox
import Foundation

struct TapFailure: LocalizedError {
    let details: String
    var errorDescription: String? { details }
}

/// A private tap-only aggregate follows the system mix. It never becomes an
/// output device, requests microphone permission, or changes playback volume.
final class Music {
    let meter = Meter()
    private var tap = AudioObjectID(kAudioObjectUnknown)
    private var device = AudioObjectID(kAudioObjectUnknown)
    private var callback: AudioDeviceIOProcID?

    private func check(_ code: OSStatus, _ step: String) throws {
        if code != noErr {
            throw TapFailure(details: "\(step) failed (\(code)). Check System Audio access, then retry.")
        }
    }

    func start() throws {
        do {
            try attach()
        } catch {
            stop()
            throw error
        }
    }

    private func attach() throws {
        let config = CATapDescription(monoGlobalTapButExcludeProcesses: [])
        config.isPrivate = true
        config.name = "Codey Dance"
        config.muteBehavior = .unmuted
        try check(AudioHardwareCreateProcessTap(config, &tap), "Audio tap")

        var address = AudioObjectPropertyAddress(
            mSelector: kAudioTapPropertyFormat,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var format = AudioStreamBasicDescription()
        var bytes = UInt32(MemoryLayout.size(ofValue: format))
        try check(AudioObjectGetPropertyData(tap, &address, 0, nil, &bytes, &format), "Audio format")
        guard format.mSampleRate >= 8000, format.mSampleRate <= 384000,
              format.mFormatID == kAudioFormatLinearPCM,
              format.mFormatFlags & kAudioFormatFlagIsFloat != 0,
              format.mBitsPerChannel == 32 else {
            throw TapFailure(details: "Unsupported output format. Select another audio output and retry.")
        }

        let subTap: [String: Any] = [
            kAudioSubTapUIDKey: config.uuid.uuidString,
            kAudioSubTapDriftCompensationKey: true
        ]
        let aggregate: [String: Any] = [
            kAudioAggregateDeviceNameKey: "Codey Dance · Rhythm",
            kAudioAggregateDeviceUIDKey: UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceTapAutoStartKey: true,
            kAudioAggregateDeviceTapListKey: [subTap]
        ]
        try check(AudioHardwareCreateAggregateDevice(aggregate as CFDictionary, &device), "Audio input")
        let rhythm = Rhythm(sampleRate: format.mSampleRate, meter: meter)
        let result = AudioDeviceCreateIOProcIDWithBlock(&callback, device, nil) {
            _, input, _, _, _ in
            guard input.pointee.mNumberBuffers > 0 else { return }
            let buffer = input.pointee.mBuffers
            guard let data = buffer.mData, buffer.mNumberChannels > 0 else { return }
            let channels = Int(buffer.mNumberChannels)
            let count = Int(buffer.mDataByteSize) / MemoryLayout<Float>.size / channels
            rhythm.process(
                data.assumingMemoryBound(to: Float.self),
                frames: count,
                channels: channels,
                time: DispatchTime.now().uptimeNanoseconds
            )
        }
        try check(result, "Audio listener")
        try check(AudioDeviceStart(device, callback), "Audio monitoring")
    }

    func stop() {
        if let callback {
            AudioDeviceStop(device, callback)
            AudioDeviceDestroyIOProcID(device, callback)
            self.callback = nil
        }
        if device != kAudioObjectUnknown {
            AudioHardwareDestroyAggregateDevice(device)
            device = kAudioObjectUnknown
        }
        if tap != kAudioObjectUnknown {
            AudioHardwareDestroyProcessTap(tap)
            tap = kAudioObjectUnknown
        }
    }

    deinit { stop() }
}
