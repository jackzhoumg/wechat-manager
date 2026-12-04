import SwiftUI

/// 设置页的公共骨架：大标题 + 可滚动的分组
struct Pane<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: title, subtitle: subtitle)
            ScrollView {
                VStack(alignment: .leading, spacing: 22) { content }
                    .padding(.horizontal, 28).padding(.bottom, 28).padding(.top, 4)
            }
        }
    }
}

// MARK: - 隐私与锁定

struct PrivacyPane: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Pane(title: L("隐私与锁定"), subtitle: L("隐私分身不出现在程序坞和 ⌘Tab，锁定后窗口自动隐藏")) {
            SettingsGroup(title: L("锁定方式")) {
                lockOption(.touchID, icon: "touchid", color: .pink,
                           detail: L("最安全。查看隐私分身要 Touch ID 或开机密码"))
                lockOption(.hideOnly, icon: "eye.slash.fill", color: .indigo,
                           detail: L("锁定时照样隐藏窗口，但点一下就能显示，不验证身份"))
                lockOption(.off, icon: "lock.open.fill", color: .gray,
                           detail: L("隐私分身只是不在程序坞显示，不会被自动隐藏"), divider: false)
            }

            SettingsGroup(title: L("自动锁定"), footer: L("锁屏、睡眠和切换用户时总会立即锁定。")) {
                SettingsRow(icon: "timer", color: .orange, title: L("无操作自动锁定"), divider: false) {
                    Picker("", selection: $model.idleMinutes) {
                        ForEach(AppModel.idleChoices, id: \.self) { Text(L("%d 分钟", $0)).tag($0) }
                    }
                    .labelsHidden().fixedSize().focusable(false)
                    .disabled(model.lockMode == .off)
                }
            }

            SettingsGroup(title: L("权限"), footer: L("只有隐私分身需要辅助功能权限，普通分身不需要任何权限。")) {
                SettingsRow(icon: "hand.raised.fill", color: .blue, title: L("辅助功能"),
                            detail: L("用来在锁定时隐藏隐私分身的窗口"), divider: false) {
                    if model.axTrusted {
                        Label(L("已授权"), systemImage: "checkmark.circle.fill").foregroundStyle(.green).font(.callout)
                    } else {
                        Button(L("去授权…")) { model.requestPermission() }
                    }
                }
            }
        }
    }

    private func lockOption(_ mode: AppModel.LockMode, icon: String, color: Color, detail: String, divider: Bool = true) -> some View {
        Button { model.lockMode = mode } label: {
            SettingsRow(icon: icon, color: color, title: mode.label, detail: detail, divider: divider) {
                Image(systemName: model.lockMode == mode ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(model.lockMode == mode ? Color.accentColor : Color.secondary.opacity(0.5))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
    }
}

// MARK: - 外观

struct AppearancePane: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Pane(title: L("外观"), subtitle: L("主题、强调色和菜单栏图标")) {
            SettingsGroup(title: L("主题")) {
                HStack(spacing: 14) {
                    ForEach(AppAppearance.allCases) { a in
                        ChoiceCard(selected: model.appearance == a, title: a.label, action: { model.appearance = a }) {
                            ThemePreview(appearance: a, accent: model.accent.color)
                        }
                    }
                }
                .padding(14)
            }

            SettingsGroup(title: L("强调色")) {
                HStack(spacing: 16) {
                    ForEach(AccentTheme.allCases) { t in
                        Button { model.accent = t } label: {
                            VStack(spacing: 6) {
                                ZStack {
                                    Circle().fill(t.color).frame(width: 26, height: 26)
                                    if model.accent == t {
                                        Circle().strokeBorder(t.color, lineWidth: 2).frame(width: 34, height: 34)
                                        Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(.white)
                                    }
                                }
                                .frame(width: 36, height: 36)
                                Text(t.label).font(.caption).foregroundStyle(model.accent == t ? .primary : .secondary)
                            }
                        }
                        .buttonStyle(.plain).focusable(false)
                    }
                    Spacer()
                }
                .padding(14)
            }

            SettingsGroup(title: L("菜单栏图标"), footer: hiddenHint) {
                HStack(spacing: 14) {
                    ForEach(MenuIconStyle.allCases) { s in
                        ChoiceCard(selected: model.menuIcon == s, title: s.shortLabel, detail: s.detail,
                                   action: { model.chooseMenuIcon(s) }) {
                            MenuIconPreview(style: s)
                        }
                    }
                }
                .padding(14)
            }
        }
    }

    private var hiddenHint: String {
        let key = model.shortcut(.window)?.display ?? "—"
        return L("隐藏后按 %@ 或在「应用程序」里再次打开 WeChatManager，就能回到这个窗口。", key)
    }
}

/// 主题缩略图：浅色 / 深色 / 一半一半
struct ThemePreview: View {
    let appearance: AppAppearance
    let accent: Color

    var body: some View {
        GeometryReader { geo in
            ZStack {
                switch appearance {
                case .light: mock(dark: false)
                case .dark: mock(dark: true)
                case .system:
                    mock(dark: false)
                    mock(dark: true).mask(HStack(spacing: 0) { Color.clear; Color.black })
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .frame(height: 64)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func mock(dark: Bool) -> some View {
        let bg = dark ? Color(white: 0.16) : Color(white: 0.97)
        let fg = dark ? Color(white: 0.32) : Color(white: 0.85)
        return ZStack(alignment: .topLeading) {
            bg
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 3) {
                    Circle().fill(Color.red.opacity(0.8)).frame(width: 5, height: 5)
                    Circle().fill(Color.yellow.opacity(0.8)).frame(width: 5, height: 5)
                    Circle().fill(Color.green.opacity(0.8)).frame(width: 5, height: 5)
                }
                RoundedRectangle(cornerRadius: 2).fill(accent).frame(width: 34, height: 6)
                RoundedRectangle(cornerRadius: 2).fill(fg).frame(width: 60, height: 5)
                RoundedRectangle(cornerRadius: 2).fill(fg).frame(width: 46, height: 5)
            }
            .padding(9)
        }
    }
}

/// 菜单栏图标缩略图：画一小段菜单栏
struct MenuIconPreview: View {
    let style: MenuIconStyle

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "wifi").foregroundStyle(.secondary)
            Group {
                switch style {
                case .logo: Image(nsImage: MenuBarIcon.logo(filled: true))
                case .neutral: Image(systemName: "square.grid.2x2")
                case .hidden: Image(systemName: "eye.slash").foregroundStyle(.tertiary)
                }
            }
            .frame(width: 20)
            Image(systemName: "battery.75percent").foregroundStyle(.secondary)
        }
        .font(.system(size: 14))
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(Capsule().fill(Color.primary.opacity(0.06)))
    }
}

extension MenuIconStyle {
    var shortLabel: String {
        switch self {
        case .logo: return L("Logo")
        case .neutral: return L("不显眼")
        case .hidden: return L("不显示")
        }
    }

    var detail: String {
        switch self {
        case .logo: return L("实心表示已锁定")
        case .neutral: return L("看不出是什么")
        case .hidden: return L("用快捷键打开")
        }
    }
}

// MARK: - 通用

struct GeneralPane: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Pane(title: L("通用"), subtitle: L("启动、语言和更新")) {
            SettingsGroup {
                SettingsRow(icon: "power", color: .green, title: L("开机时启动 WeChatManager"),
                            detail: L("配合分身的「自动启动」，开机后所有账号一起上线")) {
                    Toggle("", isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
                        .toggleStyle(.switch).labelsHidden().focusable(false)
                }
                SettingsRow(icon: "globe", color: .blue, title: L("语言"), divider: false) {
                    Picker("", selection: $model.language) {
                        ForEach(AppLanguage.allCases) { Text($0.label).tag($0) }
                    }
                    .labelsHidden().fixedSize().focusable(false)
                }
            }

            SettingsGroup(title: L("更新")) {
                SettingsRow(icon: "arrow.down.circle.fill", color: .purple, title: L("每天自动检查更新"),
                            detail: L("只查询 GitHub 上的最新版本号，不上传任何信息")) {
                    Toggle("", isOn: $model.autoCheckUpdates).toggleStyle(.switch).labelsHidden().focusable(false)
                }
                SettingsRow(icon: "sparkles", color: .orange, title: L("当前版本 %@", model.version), divider: false) {
                    Button(L("检查更新")) { model.checkForUpdates(manual: true) }
                }
            }

            SettingsGroup(title: L("截图"), footer: L("截图建议只用原版微信：在分身的「设置 → 快捷键」里关掉截图快捷键，避免几个微信抢同一个快捷键。")) {
                SettingsRow(icon: "camera.viewfinder", color: .teal, title: L("屏幕录制权限"),
                            detail: L("分身要截图时需要单独授权"), divider: false) {
                    Button(L("打开设置…")) { model.openScreenRecordingSettings() }
                }
            }
        }
    }
}
