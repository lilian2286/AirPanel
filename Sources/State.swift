import AppKit
import ServiceManagement
import IOKit.ps
import IOKit.pwr_mgt

struct Resolution {
    let width: UInt32
    let height: UInt32
    let retina: Bool
    var title: String { "\(width) × \(height)" + (retina ? " HiDPI" : "") }
    func matches(_ mode: CGDisplayMode) -> Bool {
        let scale = retina ? 2 : 1
        return mode.width == Int(width) && mode.height == Int(height)
            && mode.pixelWidth == Int(width) * scale && mode.pixelHeight == Int(height) * scale
    }

    func exactMode(on id: CGDirectDisplayID) -> CGDisplayMode? {
        let options = [kCGDisplayShowDuplicateLowResolutionModes: true] as CFDictionary
        let modes = CGDisplayCopyAllDisplayModes(id, options) as? [CGDisplayMode]
        return modes?.first(where: matches)
    }

    static let choices = [
        Resolution(width: 2560, height: 1440, retina: true),
        Resolution(width: 1920, height: 1080, retina: true),
        Resolution(width: 1920, height: 1080, retina: false),
        Resolution(width: 3840, height: 2160, retina: false)
    ]
}

// A remote client can submit multiple mode changes during a single connection.
// Stop after four corrections until the mode has stayed correct or the user acts.
struct ResolutionRecovery {
    enum Action: Equatable { case none, correct, wait(TimeInterval), pause }
    private var attempts = 0
    private var nextAttempt: TimeInterval = 0
    private var stableSince: TimeInterval?

    mutating func action(correct: Bool, now: TimeInterval) -> Action {
        if correct {
            if let start = stableSince {
                if now - start >= 30 { self = ResolutionRecovery() }
            } else { stableSince = now }
            return .none
        }
        stableSince = nil
        if now < nextAttempt { return .wait(nextAttempt - now) }
        guard attempts < 4 else { return .pause }
        nextAttempt = now + Double(1 << attempts)
        attempts += 1
        return .correct
    }
}

struct PowerInfo: Equatable {
    var ac = false
    var closed: Bool?
    var sleepOnClose: Bool?
    static func read() -> PowerInfo {
        var info = PowerInfo()
        if let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue() {
            info.ac = IOPSGetProvidingPowerSourceType(snapshot)?.takeUnretainedValue() as String? == "AC Power"
        }
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        if root != 0 {
            defer { IOObjectRelease(root) }
            func flag(_ key: String) -> Bool? {
                IORegistryEntryCreateCFProperty(root, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Bool
            }
            info.closed = flag("AppleClamshellState")
            info.sleepOnClose = flag("AppleClamshellCausesSleep")
        }
        return info
    }
}

@MainActor
final class State: NSObject, ObservableObject {
    @Published private(set) var enabled = false
    @Published private(set) var status = "虚拟屏已关闭"
    @Published private(set) var detail = "开启后自动复制主屏"
    @Published private(set) var power = PowerInfo.read()
    @Published private(set) var index = 0
    @Published private(set) var guarding = false
    @Published private(set) var pending = false
    @Published private(set) var login = false
    @Published var warning = ""
    var changed: (() -> Void)?
    private let display = APDisplay()
    private var guardSession: LidGuard?
    private var assertion = IOPMAssertionID(0)
    private var retries = 0
    private var retry: DispatchWorkItem?
    private var ticks = 0
    private var reconciling = false
    private var recovery = ResolutionRecovery()
    private let conflict = "分辨率反复变化，已暂停恢复。请关闭远程软件的自动调分辨率，再切换一次分辨率。"
    private var defaults: UserDefaults { .standard }

    func start() {
        let saved = defaults.integer(forKey: "mode")
        if Resolution.choices.indices.contains(saved) { index = saved }
        refreshLogin()
        NotificationCenter.default.addObserver(self, selector: #selector(screenChanged),
            name: NSApplication.didChangeScreenParametersNotification, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(screenChanged),
            name: NSWorkspace.didWakeNotification, object: nil)
        let timer = Timer.scheduledTimer(timeInterval: 4, target: self,
            selector: #selector(tick), userInfo: nil, repeats: true)
        timer.tolerance = 0.8
        if defaults.object(forKey: "enabled") as? Bool ?? true { setEnabled(true) }
    }

    @objc func tick() {
        let latest = PowerInfo.read()
        if power != latest { power = latest }
        if !power.ac && guardSession != nil {
            endGuard()
            warning = "供电已断开，合盖保护已停止。"
        }
        ticks += 1
        if guarding && ticks % 3 == 0 && GuardCommand.disabled() == false {
            endGuard()
            warning = "合盖保护已停止，请检查系统电源设置。"
        }
        refreshLogin()
        if enabled && retry == nil { reconcile() }
        updateAssertion()
    }

    func refreshLogin() {
        let on = SMAppService.mainApp.status == .enabled
        if login != on { login = on }
    }

    func setLogin(_ value: Bool) {
        do {
            if value { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
            if SMAppService.mainApp.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            }
        } catch { warning = "无法更改登录项，请在系统设置中检查 AirPanel。" }
        refreshLogin()
    }

    func setEnabled(_ value: Bool) {
        guard value != enabled else { return }
        if value {
            warning = ""
            guard apply(index) else {
                warning = "创建失败，请检查 macOS 是否支持虚拟显示器。"
                changed?()
                return
            }
            enabled = true
            retries = 0
            reconcile()
        } else {
            shutdown()
            status = "虚拟屏已关闭"
            detail = "开启后自动复制主屏"
        }
        defaults.set(enabled, forKey: "enabled")
        updateAssertion()
        changed?()
    }

    func shutdown() {
        enabled = false
        resetRecovery()
        retry?.cancel()
        retry = nil
        endGuard()
        releaseAssertion()
        display.disconnect()
    }

    func confirmRemoval() -> Bool {
        guard enabled && (display.onlyActiveScreen || (guarding && power.closed == true)) else { return true }
        let alert = NSAlert()
        alert.messageText = "断开虚拟屏？"
        alert.informativeText = "合盖时可能进入睡眠或中断远程连接。建议先打开机盖或接回实体屏。"
        alert.addButton(withTitle: "取消")
        alert.addButton(withTitle: "断开")
        return alert.runModal() == .alertSecondButtonReturn
    }

    private func apply(_ i: Int) -> Bool {
        let r = Resolution.choices[i]
        return display.configure(width: r.width, height: r.height, retina: r.retina)
    }

    func select(_ i: Int) {
        guard i != index, Resolution.choices.indices.contains(i) else { return }
        if enabled && !apply(i) {
            warning = "分辨率切换失败，保留原设置。"
            return
        }
        resetRecovery()
        index = i
        defaults.set(i, forKey: "mode")
        if enabled { reconcile() }
    }

    @objc private func screenChanged() {
        guard enabled && retry == nil && !reconciling else { return }
        schedule(0.12)
    }

    private func schedule(_ delay: Double) {
        guard retry == nil else { return }
        let task = DispatchWorkItem { [weak self] in
            self?.retry = nil
            self?.reconcile()
        }
        retry = task
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: task)
    }

    private func describe(_ name: String, _ info: String) {
        if status != name || detail != info {
            status = name
            detail = info
            changed?()
        }
    }

    private func resetRecovery() {
        recovery = ResolutionRecovery()
        if warning == conflict { warning = "" }
    }

    private func standalone(_ id: CGDirectDisplayID) -> Bool {
        guard id != 0, display.identifier == id, display.online, display.active, display.mainDisplay,
              CGDisplayIsInMirrorSet(id) == 0, CGDisplayMirrorsDisplay(id) == 0,
              let ids = Mirror.online(), ids.contains(id) else { return false }
        return ids.allSatisfy { $0 == id || (CGDisplayIsActive($0) == 0 && CGDisplayMirrorsDisplay($0) != id) }
    }

    private func restoreResolution(_ id: CGDirectDisplayID) {
        guard standalone(id), let current = CGDisplayCopyDisplayMode(id) else { return }
        let target = Resolution.choices[index]
        switch recovery.action(correct: target.matches(current), now: ProcessInfo.processInfo.systemUptime) {
        case .none:
            if warning == conflict { warning = "" }
        case .correct:
            if let mode = target.exactMode(on: id), standalone(id) {
                let result = CGDisplaySetDisplayMode(id, mode, nil)
                NSLog("AirPanel restore %ld × %ld -> %@, result %d", current.width, current.height,
                      target.title, result.rawValue)
            }
            schedule(0.45)
        case .wait(let seconds):
            schedule(min(seconds, 0.75))
        case .pause:
            if warning.isEmpty { warning = conflict }
        }
    }

    // Never leave the virtual panel as an extra desktop if mirroring fails.
    private func reconcile() {
        guard enabled && !reconciling else { return }
        reconciling = true
        defer { reconciling = false }
        let id = display.identifier
        if display.online, let source = Mirror.source(for: id) {
            if CGDisplayMirrorsDisplay(id) != source && (retries == 0 || retries == 3 || retries == 6) {
                _ = Mirror.follow(id, source: source)
            }
            if CGDisplayMirrorsDisplay(id) == source {
                resetRecovery()
                let name = NSScreen.screens.first {
                    ($0.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value == source
                }?.localizedName ?? "当前主屏"
                describe("正在复制主屏", name)
                retries = 0
                return
            }
        } else if display.online && display.active && display.onlyActiveScreen && display.mainDisplay {
            restoreResolution(id)
            describe("虚拟屏已接管", display.modeSummary)
            retries = 0
            return
        }
        retries += 1
        if retries > 9 {
            if display.onlyActiveScreen && display.online {
                describe("等待主屏就绪", "保留当前虚拟连接")
                retries = 0
                return
            }
            setEnabled(false)
            warning = "无法建立镜像，已关闭虚拟屏以免出现第二个桌面。"
            changed?()
        } else {
            describe("正在同步", "等待系统确认显示布局")
            schedule(0.3)
        }
    }

    private func releaseAssertion() {
        if assertion != 0 { IOPMAssertionRelease(assertion); assertion = 0 }
    }
    private func updateAssertion() {
        guard enabled && power.ac else { releaseAssertion(); return }
        if assertion == 0 {
            let result = IOPMAssertionCreateWithName(kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn), "AirPanel desktop on AC" as CFString, &assertion)
            if result != kIOReturnSuccess { warning = "无法阻止空闲睡眠。" }
        }
    }

    func toggleGuard(_ value: Bool) {
        if !value {
            if power.closed == true {
                let alert = NSAlert()
                alert.messageText = "停止合盖保持唤醒？"
                alert.informativeText = "机盖已关闭，停止后可能立即睡眠并断开远程连接。"
                alert.addButton(withTitle: "取消")
                alert.addButton(withTitle: "停止")
                guard alert.runModal() == .alertSecondButtonReturn else { return }
            }
            endGuard()
            return
        }
        guard enabled && power.ac && !pending && !guarding else { return }
        guard GuardCommand.disabled() == false else {
            warning = "系统已禁用睡眠或无法读取设置，AirPanel 未作更改。"
            return
        }
        let alert = NSAlert()
        alert.messageText = "接电时保持合盖运行？"
        alert.informativeText = "需要管理员授权。此功能暂时禁止整台 Mac 睡眠，合盖可能不会自动锁屏。请手动锁屏，保持通风，勿放入包内。\n\n断电、关停虚拟屏或退出后，会尝试恢复睡眠。异常断电或强制重启后请检查系统设置。"
        alert.addButton(withTitle: "继续授权")
        alert.addButton(withTitle: "取消")
        guard alert.runModal() == .alertFirstButtonReturn else { return }
        warning = ""
        pending = true
        let session = LidGuard()
        guardSession = session
        do {
            try session.start { [weak self, weak session] message in
                guard let self, let session, self.guardSession === session else { return }
                self.pending = false
                if let message {
                    self.endGuard()
                    self.warning = message
                } else { self.guarding = true }
            }
        } catch {
            endGuard()
            warning = "未能发起系统授权。"
        }
    }
    private func endGuard() {
        let verify = guarding
        guardSession?.stop()
        guardSession = nil
        pending = false
        guarding = false
        if verify {
            DispatchQueue.main.asyncAfter(deadline: .now() + 6) { [weak self] in
                guard let self, self.guardSession == nil, GuardCommand.disabled() == true else { return }
                self.warning = "系统睡眠仍被禁用。若无其他防睡程序，请在终端运行 sudo pmset -a disablesleep 0"
            }
        }
    }
}
