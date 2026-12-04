import AppKit
import SwiftUI

/// 浅色 / 深色 / 跟随系统
enum AppAppearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return L("跟随系统")
        case .light: return L("浅色")
        case .dark: return L("深色")
        }
    }

    func apply() {
        switch self {
        case .system: NSApplication.shared.appearance = nil
        case .light: NSApplication.shared.appearance = NSAppearance(named: .aqua)
        case .dark: NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
        }
    }
}

/// 强调色。默认的紫罗兰取自 Logo 的渐变
enum AccentTheme: String, CaseIterable, Identifiable {
    case violet, pink, blue, mint, amber, graphite
    var id: String { rawValue }

    var color: Color { Color(nsColor: nsColor) }

    var nsColor: NSColor {
        switch self {
        case .violet: return NSColor(hex: "#8B5CF6")!
        case .pink: return NSColor(hex: "#EC4899")!
        case .blue: return NSColor(hex: "#3B82F6")!
        case .mint: return NSColor(hex: "#10B981")!
        case .amber: return NSColor(hex: "#F59E0B")!
        case .graphite: return NSColor(hex: "#6B7280")!
        }
    }

    var label: String {
        switch self {
        case .violet: return L("紫罗兰")
        case .pink: return L("樱粉")
        case .blue: return L("海蓝")
        case .mint: return L("薄荷")
        case .amber: return L("琥珀")
        case .graphite: return L("石墨")
        }
    }
}

// MARK: - 通用组件

/// 只装 Command Line Tools 时 SwiftUI 的 @State 宏不可用，用这个记录鼠标悬停
final class HoverState: ObservableObject {
    @Published var on = false
}

/// 系统设置风格的彩色圆角图标
struct IconTile: View {
    let symbol: String
    let color: Color
    var size: CGFloat = 22

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
            .fill(LinearGradient(colors: [color.opacity(0.85), color], startPoint: .top, endPoint: .bottom))
            .frame(width: size, height: size)
            .overlay(Image(systemName: symbol).font(.system(size: size * 0.55, weight: .semibold)).foregroundStyle(.white))
    }
}

/// 每个页面顶部的大标题
struct PageHeader<Trailing: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 22, weight: .bold))
                Text(subtitle).font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            trailing
        }
        .padding(.horizontal, 28).padding(.top, 22).padding(.bottom, 12)
    }
}

extension PageHeader where Trailing == EmptyView {
    init(title: String, subtitle: String) {
        self.init(title: title, subtitle: subtitle) { EmptyView() }
    }
}

/// 一个键帽，比如 ⌃ ⌥ L
struct KeyCap: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .frame(minWidth: 22, minHeight: 22)
            .padding(.horizontal, text.count > 1 ? 6 : 0)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
                    .shadow(color: .black.opacity(0.18), radius: 0, x: 0, y: 1)
            )
            .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).strokeBorder(Color.primary.opacity(0.12)))
    }
}

/// 把 "⌃⌥L" 拆成一个个键帽
struct KeyCaps: View {
    let keys: [String]
    var body: some View {
        HStack(spacing: 4) { ForEach(Array(keys.enumerated()), id: \.offset) { KeyCap(text: $0.element) } }
    }
}

extension Shortcut {
    /// 键帽显示用：修饰键各占一个，最后是主键
    var caps: [String] {
        var c: [String] = []
        if modifiers & 0x1000 != 0 { c.append("⌃") }   // controlKey
        if modifiers & 0x0800 != 0 { c.append("⌥") }   // optionKey
        if modifiers & 0x0200 != 0 { c.append("⇧") }   // shiftKey
        if modifiers & 0x0100 != 0 { c.append("⌘") }   // cmdKey
        return c + [keyLabel]
    }
}

/// 可选卡片（单选），用在锁定方式、外观、菜单栏图标等
struct ChoiceCard<Preview: View>: View {
    let selected: Bool
    let title: String
    var detail: String? = nil
    let action: () -> Void
    @ViewBuilder var preview: Preview
    @StateObject private var hover = HoverState()

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                preview
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.primary.opacity(0.04)))
                    .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(selected ? Color.accentColor : Color.primary.opacity(hover.on ? 0.25 : 0.1),
                                      lineWidth: selected ? 2.5 : 1))
                VStack(spacing: 2) {
                    Text(title).font(.callout.weight(selected ? .semibold : .regular))
                    if let detail {
                        Text(detail).font(.caption).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .onHover { hover.on = $0 }
    }
}

/// 设置页的分组卡片，比 Form 更可控
struct SettingsGroup<Content: View>: View {
    var title: String? = nil
    var footer: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let title {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.secondary).padding(.leading, 4)
            }
            VStack(spacing: 0) { content }
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(nsColor: .controlBackgroundColor)))
                .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.primary.opacity(0.07)))
            if let footer {
                Text(footer).font(.caption).foregroundStyle(.secondary).padding(.horizontal, 4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

/// 分组里的一行：左边图标 + 标题 + 说明，右边控件
struct SettingsRow<Trailing: View>: View {
    var icon: String? = nil
    var color: Color = .accentColor
    let title: String
    var detail: String? = nil
    var divider = true
    @ViewBuilder var trailing: Trailing

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                if let icon { IconTile(symbol: icon, color: color, size: 26) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                    if let detail {
                        Text(detail).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 16)
                trailing
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            if divider { Divider().padding(.leading, icon == nil ? 14 : 52) }
        }
    }
}
