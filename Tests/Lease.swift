import Foundation
@main struct CheckLease {
    static func main() throws {
        let session = LidGuard()
        var done = false
        try session.start { message in
            if let message { print(message); exit(1) }
            done = true
        }
        let timeout = Date().addingTimeInterval(10)
        while !done && Date() < timeout { RunLoop.main.run(until: Date().addingTimeInterval(0.2)) }
        guard done && GuardCommand.disabled() == true else { exit(2) }
        session.stop()
        RunLoop.main.run(until: Date().addingTimeInterval(1.2))
        guard GuardCommand.disabled() == false else { exit(3) }
        print("PASS simulated AppleScript launch and recovery through process lease")
    }
}
