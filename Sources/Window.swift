import SwiftUI

struct PanelView: View {
    @ObservedObject var state: State
    var quit: () -> Void
    private var subtitle: String {
        if state.pending { return "等待系统授权…" }
        if !state.power.ac { return "请接入独立电源" }
        if state.guarding { return "已禁用睡眠，离开前请锁屏" }
        if !state.enabled { return "请先开启虚拟屏" }
        if state.power.sleepOnClose == true { return "系统当前会在合盖时睡眠" }
        return "拔掉实体屏前开启，需管理员授权"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 30, height: 30)
                Text("AirPanel").font(.system(size: 17, weight: .semibold, design: .rounded))
                Spacer()
                Toggle("虚拟屏", isOn: Binding(get: { state.enabled }, set: { value in
                    if value || state.confirmRemoval() { state.setEnabled(value) }
                })).toggleStyle(.switch)
            }
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 16).fill(LinearGradient(
                    colors: state.enabled ? [Color(red: 0.07,green: 0.14,blue: 0.30), Color(red: 0.03,green: 0.40,blue: 0.51)] : [.gray, .black.opacity(0.8)],
                    startPoint: .bottomLeading, endPoint: .topTrailing))
                HStack {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 6) {
                            Circle().fill(state.enabled ? Color.mint : Color.gray).frame(width: 7,height: 7)
                            Text(state.status).font(.system(size: 17, weight: .semibold))
                        }
                        Text(state.detail).font(.callout).opacity(0.85).lineLimit(1).minimumScaleFactor(0.75)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: state.enabled ? "rectangle.on.rectangle" : "display")
                        .font(.system(size: 42,weight: .light)).foregroundStyle(.white, .mint)
                        .padding(.trailing, 5)
                }.foregroundStyle(.white).padding(.horizontal, 16)
            }.frame(height: 88)
            HStack {
                Label(state.power.ac ? "已接电源" : "电池供电", systemImage: state.power.ac ? "powerplug" : "battery.50")
                Spacer()
                Label(state.power.closed.map { $0 ? "已合盖" : "已开盖" } ?? "机盖未知", systemImage: state.power.closed == true ? "macbook" : "laptopcomputer")
            }.foregroundStyle(.secondary).font(.callout)
            Divider()
            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text("独立运行分辨率")
                    Spacer()
                    Picker("独立运行分辨率", selection: Binding(get: { state.index }, set: state.select)) {
                        ForEach(Resolution.choices.indices, id: \.self) {
                            Text(Resolution.choices[$0].title).tag($0)
                        }
                    }.labelsHidden().fixedSize()
                }
                Text("复制时跟随主屏，独立运行时自动恢复所选分辨率。")
                    .font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("合盖保持唤醒")
                    Text(subtitle).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Toggle("合盖保持唤醒", isOn: Binding(get: { state.guarding },set: state.toggleGuard)).labelsHidden().toggleStyle(.switch)
                    .disabled(!state.enabled || !state.power.ac || state.pending)
            }
            HStack {
                Text("登录时启动")
                Spacer()
                Toggle("登录时启动", isOn: Binding(get: { state.login }, set: state.setLogin)).labelsHidden().toggleStyle(.switch)
            }
            if !state.warning.isEmpty {
                HStack(alignment: .top) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text(state.warning).font(.callout).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                    Spacer()
                    Button { state.warning = "" } label: { Image(systemName: "xmark") }.buttonStyle(.plain)
                }
            }
            Divider()
            HStack {
                Button("显示器设置…") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.Displays-Settings.extension") {
                        NSWorkspace.shared.open(url)
                    }
                }
                Spacer()
                Button("退出 AirPanel", action: quit)
            }.controlSize(.small)
        }.padding(18).frame(width: 356).fixedSize(horizontal: false, vertical: true)
    }
}
