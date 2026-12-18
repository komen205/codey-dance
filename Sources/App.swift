import AppKit
import SwiftUI

final class Delegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    private let model = Conductor()
    private var window: NSWindow!
    private var status: NSStatusItem!
    private var line: NSMenuItem!
    private var toggle: NSMenuItem!
    private var preview: NSMenuItem!

    func applicationDidFinishLaunching(_ notification: Notification) {
        let view = NSHostingController(rootView: Dashboard(model: model))
        window = NSWindow(contentViewController: view)
        window.title = "Codey Dance"
        window.titleVisibility = .hidden
        window.styleMask = [.closable, .titled, .fullSizeContentView]
        window.titlebarAppearsTransparent = true
        window.backgroundColor = NSColor(Ink.base)
        window.appearance = NSAppearance(named: .darkAqua)
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.setContentSize(view.view.fittingSize)
        window.center()
        installMenu()
        model.run()
        show()
    }

    private func installMenu() {
        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let icon = NSImage(systemSymbolName: "pawprint.fill", accessibilityDescription: "Codey Dance")
        icon?.isTemplate = true
        status.button?.image = icon
        status.button?.toolTip = "Codey Dance"
        let menu = NSMenu()
        menu.delegate = self
        line = NSMenuItem(title: "", action: nil, keyEquivalent: "")
        menu.addItem(line)
        menu.addItem(.separator())
        func add(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.target = self
            menu.addItem(item)
            return item
        }
        _ = add("Open Codey Dance…", #selector(show))
        toggle = add("Start listening", #selector(toggleListening))
        preview = add("Preview dance", #selector(test))
        menu.addItem(.separator())
        _ = add("Quit Codey Dance", #selector(quit), key: "q")
        status.menu = menu
    }

    func menuWillOpen(_ menu: NSMenu) {
        line.title = model.phase.title
        toggle.title = model.enabled ? "Stop listening" : "Start listening"
        toggle.isHidden = false
        preview.isHidden = !model.found
    }

    @objc private func toggleListening() {
        model.toggle()
        if model.enabled && model.phase != .dancing { show() }
    }

    @objc private func test() { model.preview() }

    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func show() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        show()
        return true
    }

    func windowWillClose(_ notification: Notification) {
        model.adjust(false)
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.halt()
    }
}

@main
struct CodeyDance {
    static func main() {
        let app = NSApplication.shared
        let delegate = Delegate()
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
