import CoreGraphics

// No changes to live displays. Replay a remote client issuing two mode changes,
// a persistent conflict, and a later reconnection after the desktop stabilizes.
@main struct CheckRecovery {
    static func main() {
        var policy = ResolutionRecovery()
        precondition(policy.action(correct: true, now: 0) == .none)
        precondition(policy.action(correct: false, now: 8) == .correct)
        precondition(policy.action(correct: true, now: 8.4) == .none)
        precondition(policy.action(correct: false, now: 9.5) == .correct)
        precondition(policy.action(correct: false, now: 10) == .wait(1.5))
        precondition(policy.action(correct: false, now: 11.5) == .correct)
        precondition(policy.action(correct: false, now: 15.5) == .correct)
        precondition(policy.action(correct: false, now: 23.5) == .pause)
        precondition(policy.action(correct: false, now: 60) == .pause)
        precondition(policy.action(correct: true, now: 61) == .none)
        precondition(policy.action(correct: true, now: 91) == .none)
        precondition(policy.action(correct: false, now: 92) == .correct)
        print("PASS bounded correction and rearming")
        if let id = Mirror.online()?.first(where: {
            CGDisplayVendorNumber($0) == 0x4150 && CGDisplayModelNumber($0) == 0x2601
        }), let mode = Resolution.choices[0].exactMode(on: id) {
            precondition(mode.width == 2560 && mode.pixelWidth == 5120)
            precondition(mode.height == 1440 && mode.pixelHeight == 2880)
            precondition(!Resolution(width: 2560, height: 1440, retina: false).matches(mode))
            print("PASS exact virtual 1440p HiDPI match", mode.ioDisplayModeID)
        }
    }
}
