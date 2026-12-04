import SwiftUI

/// 新建分身：填名字、选模式 → 分步进度 → 完成提示
struct CreateSheet: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    enum Phase: Equatable { case form, building, done, failed(String) }

    /// 表单状态。只装 Command Line Tools 时 SwiftUI 的 @State 宏不可用，改用 ObservableObject
    final class FormState: ObservableObject {
        @Published var name = ""
        @Published var privacy = false
        @Published var autoStart = false
        @Published var phase = Phase.form
    }

    @StateObject private var state = FormState()

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(L("新建分身")).font(.title2.bold())
            switch state.phase {
            case .form: form
            case .building: building
            case .done: done
            case let .failed(msg): failed(msg)
            }
        }
        .padding(24)
        .frame(width: 460)
        .onAppear {
            state.privacy = model.preferPrivacy
            state.name = L("小号 %d", model.profiles.count + 1)
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 14) {
            TextField(L("备注名"), text: $state.name).textFieldStyle(.roundedBorder)
            ModeOption(selected: !state.privacy, icon: "dock.rectangle",
                       title: L("普通分身"),
                       detail: L("在程序坞里显示，名字就是上面的备注名。适合只想多开。")) { state.privacy = false }
            ModeOption(selected: state.privacy, icon: "eye.slash",
                       title: L("隐私分身"),
                       detail: L("不在程序坞和 ⌘Tab 里显示，锁定时自动隐藏，可用 Touch ID 保护。")) { state.privacy = true }
            Toggle(L("WeChatManager 启动时自动打开这个分身"), isOn: $state.autoStart)
            HStack {
                Spacer()
                Button(L("取消")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(L("创建")) { start() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(state.name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
    }

    private var building: some View {
        VStack(alignment: .leading, spacing: 10) {
            let step = model.job?.step ?? 0
            ForEach(Array(CloneBuilder.steps.enumerated()), id: \.offset) { i, title in
                HStack(spacing: 8) {
                    if i < step {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    } else if i == step {
                        ProgressView().controlSize(.small).frame(width: 16)
                    } else {
                        Image(systemName: "circle").foregroundStyle(.tertiary)
                    }
                    Text(L(title)).foregroundStyle(i <= step ? .primary : .secondary)
                }
            }
            Text(L("大约需要几秒钟，不会改动原版微信。")).font(.caption).foregroundStyle(.secondary)
        }
    }

    private var done: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(L("「%@」已创建，正在打开。用另一个微信账号扫码登录即可。", state.name), systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
            GroupBox {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("小建议")).font(.headline)
                    Text(L("· 截图建议只用原版微信：在分身的「设置 → 快捷键」里关掉截图快捷键，避免几个微信抢同一个快捷键。"))
                    Text(L("· 用 ⌃⌥1 ~ ⌃⌥9 直接打开对应的分身，⌃⌥H 一键藏起所有微信窗口。"))
                    if state.privacy {
                        Text(L("· 在「系统设置 → 通知」里把这个分身的预览设为「从不」，锁定时通知不会露出消息内容。"))
                    }
                }
                .font(.callout).frame(maxWidth: .infinity, alignment: .leading).padding(4)
            }
            HStack {
                Spacer()
                Button(L("完成")) { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
    }

    private func failed(_ msg: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(L("创建失败"), systemImage: "xmark.octagon.fill").foregroundStyle(.red)
            Text(msg).font(.callout).textSelection(.enabled)
            HStack {
                Spacer()
                Button(L("关闭")) { dismiss() }
                Button(L("重试")) { state.phase = .form }.keyboardShortcut(.defaultAction)
            }
        }
    }

    private func start() {
        state.phase = .building
        let s = state
        model.createClone(name: s.name.trimmingCharacters(in: .whitespaces), privacy: s.privacy, autoStart: s.autoStart) { result in
            switch result {
            case .success: s.phase = .done
            case let .failure(e): s.phase = .failed(e.localizedDescription)
            }
        }
    }
}

/// 单选卡片
struct ModeOption: View {
    let selected: Bool
    let icon: String
    let title: String
    let detail: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: icon).font(.title2).frame(width: 28).foregroundStyle(selected ? Color.accentColor : .secondary)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.headline)
                    Text(detail).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(selected ? Color.accentColor : .secondary)
            }
            .padding(12)
            .contentShape(Rectangle())
            .background(RoundedRectangle(cornerRadius: 10).strokeBorder(selected ? Color.accentColor : Color.primary.opacity(0.12),
                                                                         lineWidth: selected ? 2 : 1))
        }
        .buttonStyle(.plain)
        .focusable(false)
    }
}
