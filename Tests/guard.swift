import Foundation

@main struct CheckGuard {
    static func main() throws {
        guard CommandLine.arguments.count == 2, let pid = Int32(CommandLine.arguments[1]) else { exit(1) }
        let script = GuardCommand.script(pid: pid)
        // Compile AppleScript without executing it. Print the plain shell for tests with fake pmset.
        var error: NSDictionary?
        guard NSAppleScript(source: GuardCommand.appleScript(script))?.compileAndReturnError(&error) == true else {
            print(error as Any); exit(1)
        }
        print(script)
    }
}
