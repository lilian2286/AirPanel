import SwiftUI

// AppKit screen coordinates start at bottom left and can be negative on other displays.
// Status item proxy windows can keep their previous screen coordinates across
// a mode switch. Trust a click in the menu bar over the proxy, and remember
// the distance from the right edge rather than a stale absolute point.
struct MenuAnchor {
    private var rightInset: CGFloat?
    private var clickedFrame: NSRect?

    mutating func resolve(screen: NSRect, visible: NSRect, button: NSRect?, click: NSPoint? = nil) -> NSRect {
        let barHeight = max(32, screen.maxY - visible.maxY)
        let bar = NSRect(x: screen.minX, y: screen.maxY - barHeight - 3,
                         width: screen.width, height: barHeight + 4)
        let icon = button.flatMap { bar.contains(NSPoint(x: $0.midX, y: $0.midY)) ? $0 : nil }
        if let click, bar.contains(click) {
            let x = icon.flatMap { abs($0.midX - click.x) <= 16 ? $0.midX : nil } ?? click.x
            rightInset = screen.maxX - x
            clickedFrame = screen
        } else if let icon, clickedFrame != screen {
            rightInset = screen.maxX - icon.midX
        }
        let offset = rightInset.flatMap { $0 < screen.width ? $0 : nil } ?? 186
        return NSRect(x: screen.maxX - offset - 1, y: visible.maxY, width: 2, height: 1)
    }
}

enum PanelPlacement {
    static func frame(visible: NSRect, anchor: NSRect, size: NSSize) -> NSRect {
        let safe = visible.insetBy(dx: 8, dy: 8)
        let width = min(ceil(size.width), safe.width)
        let height = min(ceil(size.height), safe.height)
        let x = max(safe.minX, min(round(anchor.midX - width/2), safe.maxX - width))
        let top = safe.maxY
        return NSRect(x: x, y: top - height, width: width, height: height)
    }
}

private final class TopClip: NSClipView {
    override var isFlipped: Bool { true }
}

final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    private let content: NSHostingView<PanelView>
    private let scroll = NSScrollView()

    init(root: PanelView) {
        content = NSHostingView(rootView: root)
        super.init(contentRect: .zero, styleMask: [.borderless], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        animationBehavior = .none
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .popUpMenu
        collectionBehavior = [.transient, .moveToActiveSpace, .fullScreenAuxiliary]
        let blur = NSVisualEffectView()
        blur.material = .popover
        blur.blendingMode = .behindWindow
        blur.state = .active
        blur.wantsLayer = true
        blur.layer?.cornerRadius = 19
        blur.layer?.cornerCurve = .continuous
        blur.layer?.masksToBounds = true
        blur.layer?.borderWidth = 0.5
        blur.layer?.borderColor = NSColor.white.withAlphaComponent(0.18).cgColor
        contentView = blur
        scroll.contentView = TopClip()
        scroll.drawsBackground = false
        scroll.scrollerStyle = .overlay
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.hasHorizontalScroller = false
        scroll.automaticallyAdjustsContentInsets = false
        scroll.documentView = content
        blur.addSubview(scroll)
    }

    func position(visible: NSRect, anchor: NSRect, reset: Bool) {
        let size = content.fittingSize
        let target = PanelPlacement.frame(visible: visible, anchor: anchor, size: size)
        if frame != target { setFrame(target, display: true) }
        scroll.frame = NSRect(origin: .zero, size: target.size)
        content.setFrameSize(size)
        if reset || size.height <= target.height {
            scroll.contentView.scroll(to: .zero)
            scroll.reflectScrolledClipView(scroll.contentView)
        }
        content.layoutSubtreeIfNeeded()
    }
    override func cancelOperation(_ sender: Any?) { orderOut(nil) }
}
