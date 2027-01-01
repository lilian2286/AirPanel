import SwiftUI
import Combine

@main
@MainActor
final class App: NSObject, NSApplicationDelegate {
    private var item: NSStatusItem!
    private var panel: FloatingPanel!
    private let state = State()
    private var menuAnchor = MenuAnchor()
    private var clickedDisplay: NSNumber?
    private let screenNumber = NSDeviceDescriptionKey("NSScreenNumber")
    private var changes: AnyCancellable?

    static func main() {
        let app = NSApplication.shared
        let delegate = App()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.target = self
        item.button?.action = #selector(toggle)
        panel = FloatingPanel(root: PanelView(state: state) { [weak self] in
            if self?.state.confirmRemoval() == true { NSApp.terminate(nil) }
        })
        state.changed = { [weak self] in self?.icon() }
        changes = state.objectWillChange.receive(on: RunLoop.main).sink { [weak self] _ in
            self?.reposition()
        }
        state.start()
        icon()
    }
    private func icon() {
        let image = NSImage(systemSymbolName: state.enabled ? "rectangle.on.rectangle" : "display",
                            accessibilityDescription: "AirPanel")
        image?.isTemplate = true
        item.button?.image = image
        item.button?.toolTip = "AirPanel · " + state.status
    }
    @objc private func toggle() {
        if panel.isVisible { panel.orderOut(nil) }
        else {
            let mouseClick = NSApp.currentEvent?.type == .leftMouseUp || NSApp.currentEvent?.type == .leftMouseDown
            show(click: mouseClick ? NSEvent.mouseLocation : nil)
        }
    }
    private func reposition(reset: Bool = false, click: NSPoint? = nil) {
        guard let panel, reset || panel.isVisible, let button = item?.button else { return }
        let screens = NSScreen.screens
        let clicked = click.flatMap { point in screens.first { $0.frame.contains(point) } }
        if reset { clickedDisplay = clicked?.deviceDescription[screenNumber] as? NSNumber }
        let number = clickedDisplay ?? button.window?.screen?.deviceDescription[screenNumber] as? NSNumber
        let current = screens.first { ($0.deviceDescription[screenNumber] as? NSNumber) == number }
        guard let screen = clicked ?? current ?? screens.first else { return }
        let rect = button.window?.convertToScreen(button.convert(button.bounds, to: nil))
        var visible = screen.visibleFrame
        if screen.frame.maxY - visible.maxY < 5 {
            visible.size.height -= NSStatusBar.system.thickness
        }
        let anchor = menuAnchor.resolve(screen: screen.frame, visible: visible, button: rect, click: click)
        panel.position(visible: visible, anchor: anchor, reset: reset)
    }
    private func show(click: NSPoint? = nil) {
        guard let panel else { return }
        state.tick()
        NSApp.activate(ignoringOtherApps: true)
        reposition(reset: true, click: click)
        panel.makeKeyAndOrderFront(nil)
        reposition()
    }
    func applicationDidChangeScreenParameters(_ notification: Notification) {
        reposition()
        // The menu bar can move after the display notification as mirroring settles.
        for delay in [0.2, 0.8] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in self?.reposition() }
        }
    }
    func applicationDidResignActive(_ notification: Notification) { panel?.orderOut(nil) }
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        show()
        return true
    }
    func applicationWillTerminate(_ notification: Notification) {
        state.shutdown()
    }
}
