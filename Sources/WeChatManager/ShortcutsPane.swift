import SwiftUI

struct ShortcutsPane: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Pane(title: L("快捷键"), subtitle: L("全局有效，在任何 App 里都能用")) {
            SettingsGroup(footer: L("点击右边的按键框录制新组合。按 esc 取消，按 delete 停用。组合必须包含 ⌘ ⌥ ⌃ ⇧ 中的至少一个。")) {
                ForEach(Array(ShortcutAction.allCases.enumerated()), id: \.element) { i, action in
                    SettingsRow(icon: action.symbol, color: action.color, title: action.label,
                                detail: action.detail, divider: i < ShortcutAction.allCases.count - 1) {
                        ShortcutRecorder(shortcut: model.shortcut(action),
                                         isDefault: model.shortcut(action) == action.default,
                                         onChange: { model.setShortcut(action, $0) },
                                         onReset: { model.resetShortcut(action) })
                    }
                }
            }

            SettingsGroup(title: L("打开分身"), footer: L("按分身列表的顺序对应，固定不能修改。")) {
                SettingsRow(icon: "number", color: .gray, title: L("打开第 1 ~ 9 个分身"), divider: false) {
                    HStack(spacing: 4) {
                        KeyCaps(keys: ["⌃", "⌥"])
                        KeyCap(text: "1 – 9")
                    }
                    .frame(width: 132)
                    .padding(.trailing, 22)   // 和上面的录制框对齐（录制框右边有恢复按钮）
                }
            }
        }
    }
}

extension ShortcutAction {
    var symbol: String {
        switch self {
        case .lock: return "lock.fill"
        case .boss: return "eye.slash.fill"
        case .window: return "macwindow"
        }
    }

    var color: Color {
        switch self {
        case .lock: return .purple
        case .boss: return .red
        case .window: return .blue
        }
    }

    var detail: String {
        switch self {
        case .lock: return L("马上隐藏所有隐私分身")
        case .boss: return L("一键藏起原版和全部分身，再按一次恢复")
        case .window: return L("隐藏了菜单栏图标时，靠它回到这里")
        }
    }
}

// MARK: - 关于

struct AboutPane: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96)
                    .shadow(color: .black.opacity(0.15), radius: 8, y: 4)
                    .padding(.top, 36)
                VStack(spacing: 4) {
                    Text("WeChatManager").font(.system(size: 26, weight: .bold))
                    Text(L("版本 %@", model.version)).foregroundStyle(.secondary)
                }
                Text(L("在 Mac 上同时登录多个微信，需要时一键藏起来。")).foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    Button(L("检查更新")) { model.checkForUpdates(manual: true) }
                    Button { NSWorkspace.shared.open(URL(string: "https://github.com/\(UpdateChecker.repo)")!) } label: {
                        Label("GitHub", systemImage: "arrow.up.right.square")
                    }
                }

                SettingsGroup {
                    VStack(spacing: 12) {
                        Text(L("支持作者")).font(.headline)
                        Text(L("免费开源，不收集任何数据。觉得好用的话，欢迎请作者喝杯咖啡 ☕️"))
                            .font(.callout).multilineTextAlignment(.center).foregroundStyle(.secondary)
                        DonationCodes()
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity)
                }
                .frame(maxWidth: 460)

                Text(L("本工具与腾讯公司无关。使用分身可能违反微信服务协议，请只在自己的账号上使用，风险自负。"))
                    .font(.caption).foregroundStyle(.tertiary).multilineTextAlignment(.center)
                    .frame(maxWidth: 420).padding(.bottom, 28)
            }
            .frame(maxWidth: .infinity)
        }
    }
}
