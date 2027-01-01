import Foundation

// This script is compiled into the binary. The only substitution is a numeric
// process ID. No writable file is ever sourced by the administrator shell.
enum GuardCommand {
    static func script(pid: Int32) -> String {
        precondition(pid > 1)
        return #"""
        export PATH=/usr/bin:/bin:/usr/sbin:/sbin LC_ALL=C
        live() { /bin/kill -0 \#(pid) 2>/dev/null; }
        powered() { /usr/bin/pmset -g batt | /usr/bin/grep -q "Now drawing from 'AC Power'"; }
        state() { /usr/bin/pmset -g | /usr/bin/awk '$1 == "SleepDisabled" {print $2; exit}'; }
        live && powered || exit 21
        [ "$(state)" = 0 ] || exit 22
        (
          trap '' HUP
          trap 'exit 0' TERM INT
          restore() {
            for t in 1 2 3; do
              /usr/bin/pmset -a disablesleep 0 && return
              /bin/sleep 1
            done
          }
          live && powered || exit 21
          trap restore EXIT
          /usr/bin/pmset -a disablesleep 1 || exit 23
          while live && powered; do /bin/sleep 3; done
        ) </dev/null >/dev/null 2>&1 &
        guardpid=$!
        for t in 1 2 3; do
          /bin/sleep 1
          /bin/kill -0 "$guardpid" 2>/dev/null && [ "$(state)" = 1 ] && exit 0
        done
        exit 24
        """#
    }

    static func appleScript(_ script: String) -> String {
        let literal = script.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "do shell script \"/bin/sh -c \" & quoted form of \"\(literal)\" with administrator privileges"
    }

    static func disabled() -> Bool? {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pmset")
        p.arguments = ["-g"]
        let pipe = Pipe()
        p.standardOutput = pipe
        do { try p.run() } catch { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        let words = String(decoding: data, as: UTF8.self).split(whereSeparator: { $0.isWhitespace })
        guard let i = words.firstIndex(of: "SleepDisabled"), i+1 < words.count else { return nil }
        switch words[i+1] {
        case "1": return true
        case "0": return false
        default: return nil
        }
    }
}

// The watchdog checks a process whose stdin is kept open only by this app.
// EOF on app termination (including a crash) lets the watchdog restore sleep.
final class LidGuard {
    private let pipe = Pipe()
    private let lease = Process()
    private let authorization = Process()

    func start(completion: @escaping (String?) -> Void) throws {
        lease.executableURL = URL(fileURLWithPath: "/bin/cat")
        lease.standardInput = pipe
        lease.standardOutput = FileHandle.nullDevice
        try lease.run()
        let script = GuardCommand.script(pid: lease.processIdentifier)
        authorization.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        authorization.arguments = ["-e", GuardCommand.appleScript(script)]
        let errors = Pipe()
        authorization.standardError = errors
        authorization.terminationHandler = { process in
            let text = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
            let message: String?
            if process.terminationStatus == 0 { message = nil }
            else if text.contains("-128") { message = "已取消合盖授权。" }
            else if text.contains("(22)") { message = "系统睡眠已被其他程序禁用，未接管此设置。" }
            else { message = "合盖保护启动失败，请确认接电和管理员授权。" }
            DispatchQueue.main.async { completion(message) }
        }
        try authorization.run()
    }

    func stop() {
        try? pipe.fileHandleForWriting.close()
    }
    deinit { stop() }
}
