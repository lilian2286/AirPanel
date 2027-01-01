import CoreGraphics

enum Mirror {
    static func online() -> [CGDirectDisplayID]? {
        var ids = [CGDirectDisplayID](repeating: 0, count: 64)
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(UInt32(ids.count), &ids, &count) == .success else { return nil }
        return Array(ids.prefix(Int(count)))
    }

    static func source(for panel: CGDirectDisplayID) -> CGDirectDisplayID? {
        guard let ids = online() else { return nil }
        let candidates = ids.filter { id in
            id != panel && (CGDisplayIsActive(id) == 1 || CGDisplayMirrorsDisplay(id) == panel)
        }
        let main = CGMainDisplayID()
        return candidates.first(where: { $0 == main })
            ?? candidates.first(where: { CGDisplayIsBuiltin($0) == 1 })
            ?? candidates.first
    }

    static func follow(_ panel: CGDirectDisplayID, source: CGDirectDisplayID) -> CGError {
        guard panel != source && panel != 0 && source != 0 else { return .illegalArgument }
        if CGDisplayMirrorsDisplay(panel) == source { return .success }
        var config: CGDisplayConfigRef?
        let error = CGBeginDisplayConfiguration(&config)
        guard error == .success, let config else { return error }
        if CGDisplayMirrorsDisplay(source) == panel {
            let detach = CGConfigureDisplayMirrorOfDisplay(config, source, kCGNullDirectDisplay)
            guard detach == .success else {
                CGCancelDisplayConfiguration(config)
                return detach
            }
        }
        let result = CGConfigureDisplayMirrorOfDisplay(config, panel, source)
        guard result == .success else {
            CGCancelDisplayConfiguration(config)
            return result
        }
        return CGCompleteDisplayConfiguration(config, .forSession)
    }
}
