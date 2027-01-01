import SwiftUI
@main struct Preview {
    @MainActor static func main() {
        _ = NSApplication.shared
        NSApp.applicationIconImage = NSImage(contentsOfFile: "build/AirPanel.iconset/icon_128x128.png")
        let state = State()
        let view = NSHostingView(rootView: PanelView(state: state, quit: {}).background(Color(nsColor: .windowBackgroundColor)))
        let win = NSWindow(contentRect: NSRect(origin: .zero, size: view.fittingSize), styleMask: .borderless, backing: .buffered, defer: false)
        win.contentView = view
        win.backgroundColor = .windowBackgroundColor
        win.display()
        let rect = view.bounds
        print(rect, state.power)
        let image = view.bitmapImageRepForCachingDisplay(in: rect)!
        view.cacheDisplay(in: rect, to: image)
        try! image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath:"build/preview.png"))
    }
}
