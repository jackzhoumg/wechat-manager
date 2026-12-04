import AppKit

/// 菜单栏图标样式
enum MenuIconStyle: String, CaseIterable, Identifiable {
    case logo       // Logo「隐身」：虚线气泡 + 实心气泡，锁定时前面实心、解锁时空心
    case neutral    // 不显眼的通用图标，不暗示"这里藏着东西"
    case hidden     // 不显示，用 ⌃⌥M 打开主窗口
    var id: String { rawValue }

    var label: String {
        switch self {
        case .logo: return L("Logo（显示锁定状态）")
        case .neutral: return L("不显眼的图标")
        case .hidden: return L("不显示（用 ⌃⌥M 打开）")
        }
    }
}

/// 菜单栏单色模板图标，画法与 docs/design/logo-drafts/b-ghost.svg 一致（18pt 网格，y 轴向下）
enum MenuBarIcon {
    private static var cache: [String: NSImage] = [:]

    /// filled：前面的气泡是否实心（锁定 / 无锁时实心，解锁时空心）
    static func logo(filled: Bool) -> NSImage {
        let key = "logo-\(filled)"
        if let img = cache[key] { return img }
        let img = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { _ in
            NSColor.black.set()

            // 后面的分身：虚线圆角气泡
            let back = NSBezierPath(roundedRect: NSRect(x: 1, y: 1.6, width: 9.6, height: 7.6), xRadius: 2.3, yRadius: 2.3)
            back.move(to: NSPoint(x: 2.6, y: 9.0))
            back.line(to: NSPoint(x: 2.0, y: 11.0))
            back.line(to: NSPoint(x: 4.3, y: 9.2))
            back.lineWidth = 1.3
            back.setLineDash([1.9, 1.5], count: 2, phase: 0)
            back.lineCapStyle = .round
            back.stroke()

            // 挖掉前面气泡周围的区域，让两层不重叠
            NSGraphicsContext.current?.compositingOperation = .clear
            NSBezierPath(roundedRect: NSRect(x: 4.6, y: 4.8, width: 13.4, height: 12.2), xRadius: 3.3, yRadius: 3.3).fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver

            // 前面的本体：圆角气泡 + 左下角小尾巴
            let front = NSBezierPath(roundedRect: NSRect(x: 6.2, y: 6.2, width: 10.8, height: 7.6), xRadius: 2.3, yRadius: 2.3)
            let tail = NSBezierPath()
            tail.move(to: NSPoint(x: 8.6, y: 13.2))
            tail.line(to: NSPoint(x: 7.8, y: 16.2))
            tail.line(to: NSPoint(x: 11.4, y: 13.6))
            tail.close()
            if filled {
                front.fill()
                tail.fill()
            } else {
                front.lineWidth = 1.4
                front.stroke()
                tail.fill()
            }
            return true
        }
        img.isTemplate = true
        cache[key] = img
        return img
    }
}
