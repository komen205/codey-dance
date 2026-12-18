import AppKit
import Combine
import CoreAudio

final class Conductor: ObservableObject {
    enum Phase: Equatable {
        case ready, waiting, unavailable, listening, dancing, preview, error(String)

        var title: String {
            switch self {
            case .ready: return "Ready to dance"
            case .waiting: return "Waiting for Codey"
            case .unavailable: return "Pet settings unavailable"
            case .listening: return "Waiting for a beat"
            case .dancing: return "Codey’s dancing"
            case .preview: return "Dance preview"
            case .error: return "Dance paused"
            }
        }

        var detail: String {
            switch self {
            case .ready:
                return "Choose None under Mini & Pets in ChatGPT. Start listening to bring Codey to your desktop."
            case .waiting:
                return "Show the floating controls with /pet in ChatGPT. Select None under Mini & Pets."
            case .unavailable:
                return "I couldn’t locate ChatGPT’s desktop pet settings. Open the desktop app and show your pet."
            case .listening:
                return "Codey is resting. Play music on this Mac to start the dance. Check Audio settings if Codey stays still."
            case .dancing:
                return "Codey follows your music. The controls stay in place and clicks pass through the dancer."
            case .preview:
                return "A silent 16-beat routine. Adjust the energy or use Position to move Codey."
            case .error(let message):
                return message
            }
        }
    }

    @Published private(set) var phase: Phase = .ready
    @Published private(set) var enabled = false
    @Published private(set) var found = false
    @Published private(set) var pulse = 0.0
    @Published var amount = 1.0 {
        didSet { save(amount, "amount") }
    }
    @Published var dx = 0.0 { didSet { save(dx, "dx") } }
    @Published var dy = 0.0 { didSet { save(dy, "dy") } }
    @Published var size = 120.0 { didSet { save(size, "size") } }

    private let stage = StageWindow()
    private var music: Music?
    private var clock = BeatClock()
    private var anchor: Anchor?
    private var timer: Timer?
    private var scanTime = 0.0
    private var demoStart: Double?
    private var audioOutput = AudioDeviceID(0)
    private var error: String?
    private var sleeping = false
    private var alignment = false

    init() {
        let defaults = UserDefaults.standard
        defaults.register(defaults: ["amount": 1.0, "size": 120.0])
        amount = defaults.double(forKey: "amount")
        dx = defaults.double(forKey: "dx")
        dy = defaults.double(forKey: "dy")
        size = defaults.double(forKey: "size")
    }

    private func save(_ value: Any, _ key: String) {
        UserDefaults.standard.set(value, forKey: key)
    }

    func run() {
        let workspace = NSWorkspace.shared.notificationCenter
        for event in [NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification] {
            workspace.addObserver(self, selector: #selector(sleep), name: event, object: nil)
        }
        for event in [NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification] {
            workspace.addObserver(self, selector: #selector(wake), name: event, object: nil)
        }
        tick()
    }

    @objc private func sleep() {
        sleeping = true
        releasePanel()
    }

    @objc private func wake() {
        sleeping = false
        scanTime = 0
    }

    private func schedule(fast: Bool) {
        let step = fast ? 1.0 / 40 : 0.5
        if timer?.timeInterval == step { return }
        timer?.invalidate()
        let next = Timer(timeInterval: step, repeats: true) { [weak self] _ in self?.tick() }
        next.tolerance = fast ? 0.002 : 0.06
        RunLoop.main.add(next, forMode: .common)
        timer = next
    }

    private func show(_ state: Phase) {
        if phase != state { phase = state }
    }

    static func settings(_ page: String) {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(page)") {
            NSWorkspace.shared.open(url)
        }
    }

    func toggle() {
        if enabled {
            halt()
            return
        }
        error = nil
        demoStart = nil
        enabled = true
        scanTime = 0
        tick()
    }

    func preview() {
        guard found else { return }
        demoStart = ProcessInfo.processInfo.systemUptime
        tick()
    }

    func adjust(_ value: Bool) {
        alignment = value
        demoStart = nil
        tick()
    }

    func reset() {
        dx = 0
        dy = 0
        size = 120
    }

    func halt() {
        enabled = false
        alignment = false
        error = nil
        releasePanel()
        show(.ready)
        scanTime = 0
    }

    private func releasePanel() {
        stage?.hide()
        music?.stop()
        music = nil
        anchor = nil
        demoStart = nil
        clock = BeatClock()
        if found { found = false }
        if pulse != 0 { pulse = 0 }
        schedule(fast: false)
    }

    private func outputID() -> AudioDeviceID {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var id = AudioDeviceID(0)
        var size = UInt32(MemoryLayout.size(ofValue: id))
        _ = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &id)
        return id
    }

    private func refresh() {
        if let error {
            show(.error(error))
            return
        }
        guard stage != nil else {
            show(.error("Codey’s artwork is missing. Rebuild or reopen the complete app."))
            return
        }
        let setting = PetSettings.read()
        guard case let .visible(point) = setting, PanelInfo.current(for: point) != nil else {
            releasePanel()
            if case .unavailable = setting {
                show(.unavailable)
            } else {
                show(.waiting)
            }
            return
        }
        if !found { found = true }
        anchor = point
        if !enabled {
            if demoStart == nil && !alignment { show(.ready) }
            return
        }
        let device = outputID()
        if music != nil && audioOutput != device {
            music?.stop()
            music = nil
        }
        if music == nil {
            do {
                let input = Music()
                try input.start()
                music = input
                audioOutput = device
                clock = BeatClock()
                show(.listening)
            } catch {
                self.error = error.localizedDescription
                enabled = false
                releasePanel()
                show(.error(error.localizedDescription))
            }
        }
    }

    private func tick() {
        guard !sleeping else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if now >= scanTime {
            scanTime = now + (enabled || demoStart != nil || alignment ? 0.45 : 1.5)
            refresh()
        }
        schedule(fast: found && (enabled || demoStart != nil || alignment))
        guard let anchor else { return }
        if let start = demoStart, now - start > 8 { demoStart = nil }
        let top = NSScreen.screens.first?.frame.maxY ?? 0
        let box = CGRect(
            x: anchor.x + dx + 44 - size / 2,
            y: top - (anchor.y + dy + 61) - size / 2,
            width: size, height: size
        ).integral
        var pose: Pose?
        if let start = demoStart {
            pose = Pose(beat: max(0, now - start) * 2, energy: 0.9, amount: amount)
            show(.preview)
        } else if alignment {
            pose = Pose(beat: now * 2, energy: 0.9, amount: amount)
            show(.preview)
        } else if let meter = music?.meter {
            pose = clock.pose(meter.current, now: now, amount: amount)
            show(pose == nil ? .listening : .dancing)
        } else {
            show(.ready)
        }
        let value = pose.map { exp(-5 * $0.phase) } ?? 0
        if abs(pulse - value) > 0.015 || (value == 0 && pulse != 0) { pulse = value }
        if let artwork = CodeyFrame.visible(pose: pose, listening: music != nil, time: now) {
            stage?.show(artwork, frame: box)
        } else {
            stage?.hide()
        }
    }
}
