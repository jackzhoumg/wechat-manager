import SwiftUI

@main
struct WeChatManagerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @ObservedObject private var model = AppModel.shared

    var body: some Scene {
        // .menu 样式就是系统原生菜单，菜单关闭时不占用任何渲染资源
        MenuBarExtra(isInserted: Binding(
            get: { model.menuIcon != .hidden },
            set: { if !$0 { model.menuIconRemovedBySystem() } })
        ) {
            MenuContent(model: model)
        } label: {
            MenuBarLabel(model: model)
        }
        .menuBarExtraStyle(.menu)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        Task { @MainActor in
            let model = AppModel.shared
            // 调试用：open WeChatManager.app --args --show-tab settings
            let args = CommandLine.arguments
            if let i = args.firstIndex(of: "--show-tab"), i + 1 < args.count, let tab = MainWindow.Tab(arg: args[i + 1]) {
                MainWindow.shared.show(tab: tab)
                return
            }
            // 调试用：open WeChatManager.app --args --show-sheet create
            if let i = args.firstIndex(of: "--show-sheet"), i + 1 < args.count, let sheet = AppModel.Sheet(rawValue: args[i + 1]) {
                MainWindow.shared.show(tab: .clones)
                model.sheet = sheet
                return
            }
            // 只有第一次使用才自动打开主窗口。
            // 隐藏了菜单栏图标的用户就是不想被看到，开机启动时不弹窗；入口是快捷键或再次打开 App
            if !model.onboarded { MainWindow.shared.show() }
        }
    }

    /// 在访达里再次打开 WeChatManager：显示主窗口
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        Task { @MainActor in MainWindow.shared.show() }
        return false
    }
}

struct MenuBarLabel: View {
    @ObservedObject var model: AppModel

    var body: some View {
        switch model.menuIcon {
        case .neutral:
            // 不显眼的通用图标，不随锁定状态变化，不暗示"这里藏着东西"
            Image(systemName: "square.grid.2x2")
        case .logo, .hidden:
            if model.job != nil {
                Image(systemName: "arrow.triangle.2.circlepath")
            } else {
                // 锁定 / 没有锁：前面的气泡实心；解锁：空心
                Image(nsImage: MenuBarIcon.logo(filled: !model.showsLock || model.locked))
            }
        }
    }
}

struct MenuContent: View {
    @ObservedObject var model: AppModel

    var body: some View {
        if model.showsLock && !model.axTrusted {
            Button(L("⚠️ 授予辅助功能权限…（否则锁定时藏不住隐私分身）")) { model.requestPermission() }
            Divider()
        }
        if let busy = model.busy {
            Text(busy)
            Divider()
        } else if !model.outdated.isEmpty {
            Button(L("⚠️ %@，重建 %d 个分身", model.outdatedReason, model.outdated.count)) { model.rebuildOutdated() }
            Divider()
        }
        if let r = model.update {
            Button(L("✨ 发现新版本 %@…", r.version)) { model.offerUpdate(r) }
            Divider()
        }

        // 账号：点一下就启动或显示窗口
        if model.originalInstalled {
            Button {
                model.openOriginal()
            } label: {
                let name = model.originalAlias.isEmpty ? L("原版微信") : model.originalAlias
                Text(model.originalRunning ? L("%@  ·  运行中", name) : name)
            }
        }
        ForEach(model.visibleProfiles) { p in
            let running = model.isRunning(p)
            Button { model.open(p) } label: {
                Label {
                    Text(running ? L("%@  ·  运行中", p.name) : p.name)
                } icon: {
                    Image(nsImage: Self.avatar(p, running: running))
                }
            }
            .modifier(CloneShortcut(index: model.profiles.firstIndex(of: p)))
        }
        if model.locked {
            Button(model.lockMode == .touchID ? L("🔒 用 Touch ID 解锁隐私分身…") : L("🔒 显示隐私分身")) { model.unlock() }
        }

        Divider()
        Button(L("新建分身…")) { MainWindow.shared.show(tab: .clones); model.sheet = .create }
            .keyboardShortcut("n")
            .disabled(model.busy != nil || !model.originalInstalled)
        Button(L("打开主窗口…") + hint(.window)) { MainWindow.shared.show() }

        Divider()
        Button((model.bossHidden ? L("恢复微信窗口") : L("藏起所有微信窗口")) + hint(.boss)) { model.toggleBoss() }
        if model.showsLock {
            Button(L("立即锁定") + hint(.lock)) { model.lock() }
                .disabled(model.locked)
        }
        Button(L("设置…")) { MainWindow.shared.show(tab: .privacy) }
            .keyboardShortcut(",")

        Divider()
        Button(L("退出 WeChatManager")) { model.quitManager() }
            .keyboardShortcut("q")
    }

    /// 菜单项标题后面的快捷键提示，比如 "  ⌃⌥L"
    private func hint(_ action: ShortcutAction) -> String {
        model.shortcut(action).map { "  " + $0.display } ?? ""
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

/// 在菜单里显示第 1~9 个分身的 ⌃⌥数字 快捷键（全局快捷键由 HotKeyCenter 注册）
struct CloneShortcut: ViewModifier {
    let index: Int?
    func body(content: Content) -> some View {
        if let index, index < 9 {
            content.keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: [.control, .option])
        } else {
            content
        }
    }
}
