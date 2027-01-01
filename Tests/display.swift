import Cocoa

@main
struct Check {
    static func main() {
        let before = CGMainDisplayID()
        var panel: APDisplay? = APDisplay()
        var ok = true
        var id: CGDirectDisplayID = 0
        for (w, h, scale) in [(2560,1440,2), (1920,1080,2), (1920,1080,1), (3840,2160,1), (2560,1440,2)] {
            guard let p = panel, autoreleasepool(invoking: { p.configure(width: UInt32(w), height: UInt32(h), retina: scale == 2) }) else {
                print("failed to configure"); exit(1)
            }
            id = p.identifier
            RunLoop.main.run(until: Date().addingTimeInterval(0.5))
            let m = CGDisplayCopyDisplayMode(id)!
            print("id", id, "active", p.active, "main", p.mainDisplay, "only", p.onlyActiveScreen, p.modeSummary, "pixels", m.pixelWidth, m.pixelHeight)
            ok = ok && p.active && before == CGMainDisplayID() && m.width == w && m.height == h && m.pixelWidth == w * scale && m.pixelHeight == h * scale
        }
        panel = nil
        RunLoop.main.run(until: Date().addingTimeInterval(1.0))
        print("released", CGDisplayIsOnline(id) != 1, "main unchanged", before == CGMainDisplayID())
        exit(ok && CGDisplayIsOnline(id) != 1 && before == CGMainDisplayID() ? 0 : 1)
    }
}
