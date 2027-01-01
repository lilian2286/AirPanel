import Cocoa

@main struct CheckMirror {
    static func main() {
        let original = CGMainDisplayID()
        let desktopCount = NSScreen.screens.count
        func log(_ label: String) {
            print(label, "main", CGMainDisplayID(), "desktops", NSScreen.screens.count)
            for id in Mirror.online() ?? [] {
                let mode = CGDisplayCopyDisplayMode(id)
                print(id, "mirror", CGDisplayMirrorsDisplay(id), "active", CGDisplayIsActive(id),
                      "points",mode?.width ?? 0, "pixels",mode?.pixelWidth ?? 0,"Hz",mode?.refreshRate ?? 0)
            }
        }
        log("before")
        var panel: APDisplay? = APDisplay()
        guard panel!.configure(width: 2560, height: 1440, retina: true) else { exit(1) }
        let id = panel!.identifier
        for i in 0..<10 {
            if let source = Mirror.source(for: id), CGDisplayMirrorsDisplay(id) != source {
                print("attempt", i, Mirror.follow(id,source: source).rawValue)
            }
            RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            if CGDisplayMirrorsDisplay(id) == original { break }
        }
        RunLoop.main.run(until: Date().addingTimeInterval(1))
        log("mirrored")
        let ok = CGDisplayMirrorsDisplay(id) == original && desktopCount == NSScreen.screens.count
            && CGMainDisplayID() == original
        panel?.disconnect()
        panel = nil
        RunLoop.main.run(until: Date().addingTimeInterval(1))
        log("released")
        exit(ok && CGDisplayIsOnline(id) != 1 && CGMainDisplayID() == original ? 0 : 1)
    }
}
