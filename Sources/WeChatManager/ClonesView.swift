import AppKit
import SwiftUI

struct ClonesPane: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: L("分身"), subtitle: subtitle) {
                Button { model.sheet = .create } label: {
                    Label(L("新建分身"), systemImage: "plus").padding(.horizontal, 4)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .focusable(false)
                .disabled(model.job != nil || !model.originalInstalled)
            }
            ScrollView {
                VStack(spacing: 10) {
                    notices
                    if model.originalInstalled { OriginalRow(model: model) }
                    ForEach(model.visibleProfiles) { p in CloneRow(model: model, profile: p) }
                    if model.profiles.isEmpty { emptyState }
                }
                .padding(.horizontal, 28).padding(.bottom, 24)
            }
        }
    }

    private var subtitle: String {
        if let job = model.job { return job.title }
        let running = model.profiles.filter(model.isRunning).count
        return L("%d 个分身，%d 个正在运行", model.profiles.count, running)
    }

    @ViewBuilder
    private var notices: some View {
        if !model.originalInstalled {
            Notice(icon: "exclamationmark.triangle.fill", color: .red,
                   text: L("没有找到 /Applications/WeChat.app。请先安装原版微信。"))
        }
        if model.showsLock && !model.axTrusted {
            Notice(icon: "hand.raised.fill", color: .orange,
                   text: L("隐私分身需要辅助功能权限，否则锁定时藏不住窗口。"),
                   action: L("去授权")) { model.requestPermission() }
        }
        if model.job == nil, !model.outdated.isEmpty {
            Notice(icon: "arrow.triangle.2.circlepath", color: .blue,
                   text: L("%@，%d 个分身需要重建。聊天记录和登录状态会保留。", model.outdatedReason, model.outdated.count),
                   action: L("全部重建")) { model.rebuildOutdated() }
        }
        if let r = model.update {
            Notice(icon: "sparkles", color: .purple, text: L("发现新版本 %@", r.version),
                   action: L("查看")) { model.offerUpdate(r) }
        }
        if model.locked {
            Notice(icon: "lock.fill", color: .accentColor,
                   text: L("已锁定，隐私分身已隐藏"),
                   action: model.lockMode == .touchID ? L("用 Touch ID 解锁") : L("显示")) { model.unlock() }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "square.on.square.dashed").font(.system(size: 40, weight: .light)).foregroundStyle(.tertiary)
            Text(L("还没有分身")).font(.headline)
            Text(L("点右上角「新建分身」，几秒钟就能再登录一个微信。")).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 48)
    }
}

/// 列表上方的提示卡片
struct Notice: View {
    let icon: String
    let color: Color
    let text: String
    var action: String? = nil
    var perform: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon).foregroundStyle(color).frame(width: 18)
            Text(text).font(.callout).fixedSize(horizontal: false, vertical: true)
            Spacer()
            if let action, let perform { Button(action, action: perform).controlSize(.small) }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(color.opacity(0.1)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(color.opacity(0.25)))
    }
}

/// 账号卡片外观：悬停时稍微亮一点
struct AccountCard<Content: View>: View {
    @ViewBuilder let content: Content
    @StateObject private var hover = HoverState()

    var body: some View {
        HStack(spacing: 14) { content }
            .padding(.horizontal, 14).padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .shadow(color: .black.opacity(hover.on ? 0.08 : 0.03), radius: hover.on ? 6 : 2, y: 1)
            )
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(hover.on ? 0.14 : 0.07)))
            .onHover { hover.on = $0 }
    }
}

struct StatusDot: View {
    let running: Bool
    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(running ? Color.green : Color.secondary.opacity(0.35)).frame(width: 7, height: 7)
            Text(running ? L("运行中") : L("未启动")).font(.caption).foregroundStyle(.secondary)
        }
    }
}

/// 小标签，比如「隐私」「⌃⌥1」
struct Tag: View {
    let text: String
    var color: Color = .secondary
    var body: some View {
        Text(text).font(.system(size: 10, weight: .semibold))
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(Capsule().fill(color.opacity(0.14)))
            .foregroundStyle(color)
    }
}

/// 原版微信备注名的本地编辑缓冲。直接绑定 model 的话，分身运行状态一变就重绘，
/// 会打断中文输入法的候选，导致输入丢失、"保存不了"。所以用本地缓冲，确定后再写回。
final class AliasDraft: ObservableObject {
    @Published var editing = false
    @Published var text = ""
}

struct OriginalRow: View {
    @ObservedObject var model: AppModel
    @StateObject private var draft = AliasDraft()

    var body: some View {
        AccountCard {
            Image(nsImage: NSWorkspace.shared.icon(forFile: Paths.originalApp.path))
                .resizable().frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    if draft.editing {
                        TextField(L("备注名"), text: $draft.text)
                            .textFieldStyle(.roundedBorder).frame(width: 170)
                            .onSubmit { commit() }
                        Button { commit() } label: { Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.accentColor) }
                            .buttonStyle(.borderless).help(L("保存"))
                    } else {
                        Text(model.originalAlias.isEmpty ? L("原版微信") : model.originalAlias).font(.headline)
                        Button { draft.text = model.originalAlias; draft.editing = true } label: {
                            Image(systemName: "pencil").font(.caption)
                        }
                        .buttonStyle(.borderless).foregroundStyle(.secondary).help(L("改备注名"))
                    }
                    Tag(text: L("原版"))
                }
                HStack(spacing: 10) {
                    StatusDot(running: model.originalRunning)
                    if let v = model.originalVersion { Text("v\(v)").font(.caption).foregroundStyle(.tertiary) }
                }
            }
            Spacer()
            Button(model.originalRunning ? L("显示") : L("启动")) { model.openOriginal() }
                .controlSize(.regular)
        }
    }

    private func commit() {
        model.originalAlias = draft.text.trimmingCharacters(in: .whitespaces)
        draft.editing = false
    }
}

struct CloneRow: View {
    @ObservedObject var model: AppModel
    let profile: Profile

    var body: some View {
        let p = profile
        let running = model.isRunning(p)
        AccountCard {
            Image(nsImage: NSWorkspace.shared.icon(forFile: p.appURL.path))
                .resizable().frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(p.name).font(.headline)
                    if p.isPrivacy { Tag(text: L("隐私"), color: .accentColor) }
                    if p.startsAutomatically { Tag(text: L("自动启动"), color: .blue) }
                }
                HStack(spacing: 10) {
                    StatusDot(running: running)
                    if let key = model.shortcutLabel(for: p) {
                        Text(key).font(.caption.monospaced()).foregroundStyle(.tertiary)
                    }
                    switch model.healthOf(p) {
                    case .replaced:
                        Label(L("已被系统替换，需要修复"), systemImage: "exclamationmark.triangle.fill")
                            .font(.caption).foregroundStyle(.red)
                    case .missing:
                        Label(L("分身文件丢失，需要修复"), systemImage: "exclamationmark.triangle.fill")
                            .font(.caption).foregroundStyle(.red)
                    case .ok:
                        if p.needsRebuild(originalVersion: model.originalVersion) {
                            Label(L("需要重建"), systemImage: "exclamationmark.circle.fill")
                                .font(.caption).foregroundStyle(.orange)
                        }
                    }
                }
            }
            Spacer()
            if running {
                Button(L("退出")) { model.quit(p) }.buttonStyle(.borderless).foregroundStyle(.secondary)
            }
            if model.isBroken(p) {
                Button(L("修复")) { model.offerRepair(p) }
                    .buttonStyle(.borderedProminent).focusable(false)
                    .disabled(model.job != nil)
            } else {
                Button(running ? L("显示") : L("启动")) { model.open(p) }
                    .disabled(model.job != nil)
            }
            Menu {
                Toggle(L("隐私分身（不在程序坞显示，可加锁）"), isOn: Binding(
                    get: { p.isPrivacy }, set: { model.setPrivacy(p, privacy: $0) }))
                Toggle(L("WeChatManager 启动时自动打开"), isOn: Binding(
                    get: { p.startsAutomatically }, set: { model.setAutoStart(p, on: $0) }))
                Divider()
                Button(L("重命名…")) { model.rename(p) }
                Button(L("通知设置…")) { model.openNotificationSettings(p) }
                Button(L("在访达中显示")) { NSWorkspace.shared.activateFileViewerSelecting([p.appURL]) }
                Divider()
                Button(L("删除…"), role: .destructive) { model.delete(p) }
            } label: {
                Image(systemName: "ellipsis").frame(width: 20, height: 20)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .disabled(model.job != nil)
        }
    }
}
