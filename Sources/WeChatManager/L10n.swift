import Foundation

/// 界面语言
enum AppLanguage: String, CaseIterable, Identifiable {
    case system, zh, en
    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: return L("跟随系统")
        case .zh: return "简体中文"
        case .en: return "English"
        }
    }
}

/// 中英双语。中文原文就是键，英文从 `English.table` 查；查不到就显示中文。
/// 单元测试会扫描源码里所有 L("…")，保证每一条都有英文翻译。
enum L10n {
    nonisolated(unsafe) static var language: AppLanguage = .system

    static var isEnglish: Bool {
        switch language {
        case .zh: return false
        case .en: return true
        case .system: return !(Locale.preferredLanguages.first ?? "zh").hasPrefix("zh")
        }
    }
}

func L(_ zh: String) -> String {
    L10n.isEnglish ? (English.table[zh] ?? zh) : zh
}

/// 带参数：L("重建 %d 个分身", n)
func L(_ zh: String, _ args: CVarArg...) -> String {
    String(format: L(zh), arguments: args)
}
