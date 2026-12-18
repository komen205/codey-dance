import AppKit

final class FloorView: NSView {
    let codey: Codey
    var artwork: CodeyFrame? {
        didSet {
            if oldValue != artwork { needsDisplay = true }
        }
    }

    init(_ codey: Codey) {
        self.codey = codey
        super.init(frame: CGRect(x: 0, y: 0, width: 120, height: 120))
    }

    required init?(coder: NSCoder) { nil }
    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        guard let g = NSGraphicsContext.current?.cgContext else { return }
        g.clear(bounds)
        guard let artwork else { return }
        g.saveGState()
        g.scaleBy(x: bounds.width / 240, y: bounds.height / 240)
        codey.draw(g, frame: artwork)
        g.restoreGState()
    }
}

final class StageWindow {
    private let panel: NSPanel
    private let drawing: FloorView

    init?() {
        guard let file = Bundle.main.url(forResource: "Codey", withExtension: "webp"),
              let codey = Codey(url: file) else { return nil }
        drawing = FloorView(codey)
        panel = NSPanel(contentRect: drawing.bounds, styleMask: [.borderless, .nonactivatingPanel],
                        backing: .buffered, defer: false)
        panel.contentView = drawing
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle, .stationary]
        panel.animationBehavior = .none
        panel.isReleasedWhenClosed = false
    }

    func show(_ artwork: CodeyFrame, frame: CGRect) {
        if panel.frame != frame { panel.setFrame(frame, display: false) }
        drawing.artwork = artwork
        if !panel.isVisible { panel.orderFrontRegardless() }
    }

    func hide() {
        if panel.isVisible { panel.orderOut(nil) }
    }
}
