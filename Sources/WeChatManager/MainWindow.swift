import AppKit
import SwiftUI

/// 主窗口。只在打开时创建，关掉就释放，平时不占资源。
@MainActor
final class MainWindow: NSObject, NSWindowDelegate {
    static let shared = MainWindow()

    /// 侧边栏的页面
    enum Tab: String, CaseIterable {
        case clones, privacy, appearance, shortcuts, general, about

        /// 兼容 --show-tab settings
        init?(arg: String) {
            if arg == "settings" { self = .privacy } else { self.init(rawValue: arg) }
        }

        var title: String {
            switch self {
            case .clones: return L("分身")
            case .privacy: return L("隐私与锁定")
            case .appearance: return L("外观")
            case .shortcuts: return L("快捷键")
            case .general: return L("通用")
            case .about: return L("关于")
            }
        }

        var symbol: String {
            switch self {
            case .clones: return "square.on.square.fill"
            case .privacy: return "lock.fill"
            case .appearance: return "paintpalette.fill"
            case .shortcuts: return "keyboard.fill"
            case .general: return "gearshape.fill"
            case .about: return "heart.fill"
            }
        }

        var color: Color {
            switch self {
            case .clones: return .blue
            case .privacy: return .purple
            case .appearance: return .pink
            case .shortcuts: return .gray
            case .general: return .gray
            case .about: return .red
            }
        }
    }

    private var window: NSWindow?
    private let selection = TabSelection()

    func show(tab: Tab? = nil) {
        let model = AppModel.shared
        if let tab { selection.tab = tab }
        if window == nil {
            let root = MainView(model: model, selection: selection)
                .frame(minWidth: 720, idealWidth: 820, minHeight: 500, idealHeight: 600)
            let host = NSHostingController(rootView: root)
            // 不让 SwiftUI 按内容的理想尺寸去改窗口大小，窗口大小由下面的 setContentSize 和用户拖拽决定
            host.sizingOptions = []
            let w = NSWindow(contentViewController: host)
            w.title = "WeChatManager"
            w.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            // 侧边栏一直延伸到标题栏，像系统设置那样
            w.titlebarAppearsTransparent = true
            w.titleVisibility = .hidden
            w.isMovableByWindowBackground = true
            w.setContentSize(NSSize(width: 820, height: 600))
            w.contentMinSize = NSSize(width: 720, height: 500)
            w.isReleasedWhenClosed = false
            w.delegate = self
            w.center()
            window = w
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(nil)   // 打开时不默认聚焦任何控件，避免一打开就有蓝色焦点框

        model.refreshAll()
        if !model.onboarded {
            if model.profiles.isEmpty { model.sheet = .onboarding } else { model.onboarded = true }
        }
        model.showPendingDonation()
    }

    func windowWillClose(_ notification: Notification) {
        // 释放 SwiftUI 视图，关掉窗口后不再刷新界面
        DispatchQueue.main.async { self.window = nil }
    }
}

/// 选中的页面，窗口打开时可以指定
@MainActor
final class TabSelection: ObservableObject {
    @Published var tab: MainWindow.Tab = .clones
}
