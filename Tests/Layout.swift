import SwiftUI
@main struct CheckLayout {
    @MainActor static func main() {
        _ = NSApplication.shared
        let state = State()
        let panel = FloatingPanel(root: PanelView(state: state, quit: {}))
        let anchor = NSRect(x: 2000, y: 1465, width: 25, height: 24)
        let full = NSScreen.screens[0].visibleFrame
        for visible in [full, NSRect(x: 0, y: 92, width: 800, height: 478),
                        NSRect(x: 0, y: 88, width: 640, height: 360), full] {
            panel.position(visible: visible, anchor: anchor, reset: true)
            panel.display()
            let scroll = panel.contentView!.subviews.compactMap { $0 as? NSScrollView }.first!
            print("bounds", panel.frame, "content", scroll.documentView!.frame, "visible", scroll.documentVisibleRect)
            precondition(visible.contains(panel.frame))
            precondition(scroll.documentVisibleRect.minY == 0 && scroll.documentVisibleRect.minX == 0)
            precondition(scroll.documentVisibleRect.width == 356)
            precondition(scroll.documentVisibleRect.height >= min(390,visible.height - 16))
        }
        // Reproduce a proxy at (781, 571) after 800x600 -> 2560x1440.
        let stale = NSRect(x: 769, y: 571, width: 24, height: 24)
        let screen = NSRect(x: 0, y: 0, width: 2560, height: 1440)
        let area = NSRect(x: 0, y: 92, width: 2560, height: 1318)
        var menu = MenuAnchor()
        let saved = menu.resolve(screen: screen, visible: area, button: stale, click: NSPoint(x: 2003, y: 1426))
        panel.position(visible: area, anchor: saved, reset: true)
        precondition(panel.frame.midX == 2003 && panel.frame.maxY == 1402)
        let small = NSRect(x: 0, y: 0, width: 800, height: 600)
        _ = menu.resolve(screen: small, visible: small, button: nil)
        let restored = menu.resolve(screen: screen, visible: area, button: stale)
        panel.position(visible: area, anchor: restored, reset: false)
        precondition(panel.frame.midX == 2003 && panel.frame.maxY == 1402)
        var cold = MenuAnchor()
        let noClick = cold.resolve(screen: screen, visible: area, button: stale)
        panel.position(visible: area, anchor: noClick, reset: true)
        precondition(panel.frame.minX > 2000 && panel.frame.maxY == 1402)
        print("PASS stale menu proxy after 800x600, click anchor and keyboard fallback")
        let target = PanelPlacement.frame(visible: NSRect(x: -1920, y: -300, width: 1920, height: 1010),
            anchor: anchor, size: NSSize(width:356,height:402))
        precondition(target.maxX == -8 && target.maxY == 702)
        print("PASS panel, offscreen anchor, low resolution, scroll, return to full screen")
    }
}
