import AppKit
@main struct Inspect {
    static func main() {
        guard let ids = Mirror.online() else { exit(2) }
        print("desktops", NSScreen.screens.map(\.localizedName))
        let panel = ids.first { CGDisplayVendorNumber($0) == 0x4150 && CGDisplayModelNumber($0) == 0x2601 }
        for id in ids {
            print("display", id, "vendor", CGDisplayVendorNumber(id), "model", CGDisplayModelNumber(id), "mirrors", CGDisplayMirrorsDisplay(id))
        }
        guard let id = panel, Mirror.source(for: id) == CGMainDisplayID(),
            CGDisplayMirrorsDisplay(id) == CGMainDisplayID(), !NSScreen.screens.contains(where: { $0.localizedName == "AirPanel" }) else { exit(1) }
        print("PASS AirPanel mirrors the current main display with no additional desktop")
    }
}
