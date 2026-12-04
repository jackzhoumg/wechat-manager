import AppKit
import SwiftUI

/// 主窗口：左边侧边栏，右边内容，像系统设置
struct MainView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var selection: TabSelection

    var body: some View {
        HStack(spacing: 0) {
            Sidebar(model: model, selection: selection)
            Divider()
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(nsColor: .windowBackgroundColor))
        }
        .ignoresSafeArea()
        .tint(model.accent.color)
        .accentColor(model.accent.color)
        .sheet(item: $model.sheet) { sheet in
            Group {
                switch sheet {
                case .onboarding: OnboardingSheet(model: model)
                case .create: CreateSheet(model: model)
                case .donation: DonationSheet(model: model)
                }
            }
            .tint(model.accent.color)
            .accentColor(model.accent.color)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch selection.tab {
        case .clones: ClonesPane(model: model)
        case .privacy: PrivacyPane(model: model)
        case .appearance: AppearancePane(model: model)
        case .shortcuts: ShortcutsPane(model: model)
        case .general: GeneralPane(model: model)
        case .about: AboutPane(model: model)
        }
    }
}

struct Sidebar: View {
    @ObservedObject var model: AppModel
    @ObservedObject var selection: TabSelection

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 给左上角的红绿灯留位置
            Color.clear.frame(height: 40)

            HStack(spacing: 10) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 34, height: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text("WeChatManager").font(.system(size: 13, weight: .semibold))
                    Text("v\(model.version)").font(.caption2).foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14).padding(.bottom, 16)

            VStack(spacing: 2) {
                ForEach(MainWindow.Tab.allCases, id: \.self) { tab in
                    if tab == .privacy || tab == .about { Divider().padding(.vertical, 6).padding(.horizontal, 8) }
                    SidebarItem(tab: tab, selected: selection.tab == tab,
                                badge: badge(for: tab)) { selection.tab = tab }
                }
            }
            .padding(.horizontal, 8)

            Spacer()
            lockStatus.padding(12)
        }
        .frame(width: 210)
        .background(.regularMaterial)
    }

    /// 侧边栏条目右边的小提示：比如分身页有几个需要重建
    private func badge(for tab: MainWindow.Tab) -> String? {
        switch tab {
        case .clones: return model.outdated.isEmpty ? nil : "\(model.outdated.count)"
        case .privacy: return model.showsLock && !model.axTrusted ? "!" : nil
        default: return nil
        }
    }

    /// 底部的锁定状态：一眼看到现在锁没锁，点一下切换
    @ViewBuilder
    private var lockStatus: some View {
        if model.showsLock {
            Button {
                model.locked ? model.unlock() : model.lock()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: model.locked ? "lock.fill" : "lock.open.fill")
                        .foregroundStyle(model.locked ? Color.accentColor : .secondary)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(model.locked ? L("已锁定") : L("已解锁")).font(.callout.weight(.medium))
                        Text(model.locked ? L("点击解锁") : L("点击立即锁定")).font(.caption2).foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.primary.opacity(0.05)))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .focusable(false)
        }
    }
}

struct SidebarItem: View {
    let tab: MainWindow.Tab
    let selected: Bool
    var badge: String? = nil
    let action: () -> Void
    @StateObject private var hover = HoverState()

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                IconTile(symbol: tab.symbol, color: tab.color, size: 22)
                Text(tab.title).font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Color.primary : Color.primary.opacity(0.85))
                Spacer()
                if let badge {
                    Text(badge).font(.caption2.weight(.bold)).foregroundStyle(.white)
                        .padding(.horizontal, 6).padding(.vertical, 1)
                        .background(Capsule().fill(badge == "!" ? Color.orange : Color.accentColor))
                }
            }
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(selected ? Color.accentColor.opacity(0.18) : Color.primary.opacity(hover.on ? 0.05 : 0))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .onHover { hover.on = $0 }
    }
}
