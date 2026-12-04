import SwiftUI

@main
struct WeChatManagerApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        // .menu 样式就是系统原生菜单，菜单关闭时不占用任何渲染资源
        MenuBarExtra {
            MenuContent(model: model)
        } label: {
            Image(systemName: statusIcon)
        }
        .menuBarExtraStyle(.menu)
    }

    /// 菜单栏图标：锁定 / 解锁 / 正在创建或重建
    private var statusIcon: String {
        if model.busy != nil { return "arrow.triangle.2.circlepath" }
        return model.locked ? "lock.fill" : "lock.open.fill"
    }
}

struct MenuContent: View {
    @ObservedObject var model: AppModel

    var body: some View {
        if !model.axTrusted {
            Button("⚠️ 授予辅助功能权限…（否则锁定时藏不住分身）") { model.requestPermission() }
            Divider()
        }

        if model.locked {
            Text("已锁定")
            Button("使用 Touch ID 解锁…") { model.unlock() }
        } else {
            unlocked
        }

        Divider()
        Button("退出 WeChatManager") { quitManager() }
            .keyboardShortcut("q")
    }

    @ViewBuilder
    private var unlocked: some View {
        if let busy = model.busy {
            Text(busy)
            Divider()
        } else if !model.outdated.isEmpty {
            Button("⚠️ \(model.outdatedReason)，重建 \(model.outdated.count) 个分身") { model.rebuildOutdated() }
            Divider()
        }

        // 账号：点一下就启动或显示窗口
        if model.profiles.isEmpty {
            Text("还没有分身")
        }
        ForEach(model.profiles) { p in
            let running = model.isRunning(p)
            Button { model.open(p) } label: {
                Label {
                    Text(running ? "\(p.name)  ·  运行中" : p.name)
                } icon: {
                    Image(nsImage: Self.avatar(p, running: running))
                }
            }
        }

        Divider()
        Button("新建分身…") { model.createClone() }
            .keyboardShortcut("n")
            .disabled(model.busy != nil)
        if !model.profiles.isEmpty {
            Menu("管理分身") {
                ForEach(model.profiles) { p in
                    Menu(p.name) {
                        if model.isRunning(p) {
                            Button("退出") { model.quit(p) }
                            Divider()
                        }
                        Button("重命名…") { model.rename(p) }
                        Button("删除…") { model.delete(p) }
                    }
                }
            }
            .disabled(model.busy != nil)
        }

        Divider()
        // 全局快捷键由 HotKey 注册，这里只是在菜单里显示出来
        Button("立即锁定") { model.lock() }
            .keyboardShortcut("l", modifiers: [.control, .option])
        Menu("设置") {
            Picker("无操作自动锁定", selection: $model.idleMinutes) {
                ForEach(AppModel.idleChoices, id: \.self) { Text("\($0) 分钟").tag($0) }
            }
            Toggle("开机启动", isOn: Binding(get: { model.launchAtLogin }, set: { _ in model.toggleLaunchAtLogin() }))
            Divider()
            Text("锁屏或睡眠时也会自动锁定")
            Text("版本 \(model.version)")
        }
    }

    private func quitManager() {
        let running = model.profiles.filter(model.isRunning)
        if !running.isEmpty {
            let a = NSAlert()
            a.messageText = "退出 WeChatManager？"
            a.informativeText = "退出后分身不再受保护，正在运行的 \(running.count) 个分身会一起退出。"
            a.addButton(withTitle: "退出")
            a.addButton(withTitle: "取消")
            NSApp.activate(ignoringOtherApps: true)
            guard a.runModal() == .alertFirstButtonReturn else { return }
            running.forEach(model.quit)
        }
        NSApp.terminate(nil)
    }

    /// 菜单里的小头像：彩色圆角方块 + 首字，运行中的右下角加绿点
    static func avatar(_ p: Profile, running: Bool) -> NSImage {
        NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            let box = rect.insetBy(dx: 1, dy: 1)
            p.color.setFill()
            NSBezierPath(roundedRect: box, xRadius: 4, yRadius: 4).fill()
            let attrs: [NSAttributedString.Key: Any] = [
                .font: NSFont.systemFont(ofSize: 10, weight: .bold),
                .foregroundColor: NSColor.white,
            ]
            let s = NSAttributedString(string: p.initial, attributes: attrs)
            let ts = s.size()
            s.draw(at: NSPoint(x: box.midX - ts.width / 2, y: box.midY - ts.height / 2))
            if running {
                let dot = NSBezierPath(ovalIn: NSRect(x: rect.maxX - 7, y: rect.minY, width: 7, height: 7))
                NSColor.systemGreen.setFill()
                dot.fill()
                NSColor.white.setStroke()
                dot.lineWidth = 1.2
                dot.stroke()
            }
            return true
        }
    }
}
