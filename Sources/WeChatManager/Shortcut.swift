import AppKit
import Carbon.HIToolbox

/// 一个全局快捷键：键码 + 修饰键（Carbon 的掩码）+ 显示用的按键字符。
/// 存成 "keyCode:modifiers:label" 的字符串，放进 UserDefaults。
struct Shortcut: Equatable {
    var keyCode: UInt32
    var modifiers: UInt32   // Carbon: cmdKey / optionKey / controlKey / shiftKey
    var keyLabel: String    // 录制时 charactersIgnoringModifiers，大写

    var raw: String { "\(keyCode):\(modifiers):\(keyLabel)" }

    init(keyCode: UInt32, modifiers: UInt32, keyLabel: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.keyLabel = keyLabel
    }

    init?(raw: String?) {
        guard let parts = raw?.split(separator: ":", maxSplits: 2, omittingEmptySubsequences: false),
              parts.count == 3, let k = UInt32(parts[0]), let m = UInt32(parts[1]) else { return nil }
        self.init(keyCode: k, modifiers: m, keyLabel: String(parts[2]))
    }

    /// 从一次按键事件创建；必须带至少一个修饰键，否则返回 nil（避免占用普通按键）
    init?(event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        var carbon: UInt32 = 0
        if flags.contains(.command) { carbon |= UInt32(cmdKey) }
        if flags.contains(.option) { carbon |= UInt32(optionKey) }
        if flags.contains(.control) { carbon |= UInt32(controlKey) }
        if flags.contains(.shift) { carbon |= UInt32(shiftKey) }
        guard carbon != 0 else { return nil }
        let label = (event.charactersIgnoringModifiers ?? "").uppercased()
        self.init(keyCode: UInt32(event.keyCode), modifiers: carbon,
                  keyLabel: label.isEmpty ? Shortcut.specialKeyLabel(event.keyCode) : label)
    }

    /// 显示成 ⌃⌥⇧⌘X
    var display: String {
        var s = ""
        if modifiers & UInt32(controlKey) != 0 { s += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { s += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { s += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { s += "⌘" }
        return s + keyLabel
    }

    /// 没有可打印字符的键（空格、箭头等）给个符号
    private static func specialKeyLabel(_ code: UInt16) -> String {
        switch Int(code) {
        case kVK_Space: return "␣"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Escape: return "⎋"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        default: return "?"
        }
    }
}

/// 可自定义的全局动作
enum ShortcutAction: String, CaseIterable, Identifiable {
    case lock, boss, window
    var id: String { rawValue }

    var hotKeyID: HotKeyCenter.ID {
        switch self {
        case .lock: return .lock
        case .boss: return .boss
        case .window: return .window
        }
    }

    var label: String {
        switch self {
        case .lock: return L("立即锁定隐私分身")
        case .boss: return L("老板键：藏起 / 恢复所有微信窗口")
        case .window: return L("打开主窗口")
        }
    }

    var `default`: Shortcut {
        switch self {
        case .lock: return Shortcut(keyCode: UInt32(kVK_ANSI_L), modifiers: UInt32(controlKey | optionKey), keyLabel: "L")
        case .boss: return Shortcut(keyCode: UInt32(kVK_ANSI_H), modifiers: UInt32(controlKey | optionKey), keyLabel: "H")
        case .window: return Shortcut(keyCode: UInt32(kVK_ANSI_M), modifiers: UInt32(controlKey | optionKey), keyLabel: "M")
        }
    }

    var defaultsKey: String { "shortcut.\(rawValue)" }
}
