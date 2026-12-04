import Carbon.HIToolbox

/// 全局快捷键。用 Carbon 的 RegisterEventHotKey，不需要辅助功能权限，也不监听键盘事件。
///
/// 只安装一个事件处理器，按快捷键 ID 分发，避免多个快捷键互相触发。
@MainActor
final class HotKeyCenter {
    static let shared = HotKeyCenter()

    /// 固定的快捷键 ID
    enum ID: UInt32 {
        case lock = 1       // 立即锁定
        case boss = 2       // 老板键：一键藏起 / 恢复所有微信窗口
        case window = 3     // 打开主窗口
        // 10...18：⌃⌥1 ~ ⌃⌥9 打开第 N 个分身
    }

    static let cloneBase: UInt32 = 10
    /// ⌃⌥1~9 对应的键码（ANSI 数字键不连续）
    static let digitKeys = [kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5,
                            kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9]
    static let modifiers = UInt32(controlKey | optionKey)

    private struct Spec { let keyCode: UInt32; let modifiers: UInt32; let action: () -> Void }

    private var specs: [UInt32: Spec] = [:]
    private var refs: [UInt32: EventHotKeyRef] = [:]
    private var handler: EventHandlerRef?
    private var suspended = false

    private init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var hk = EventHotKeyID()
            let st = GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                                       nil, MemoryLayout<EventHotKeyID>.size, nil, &hk)
            guard st == noErr else { return st }
            let id = hk.id
            Task { @MainActor in HotKeyCenter.shared.specs[id]?.action() }
            return noErr
        }, 1, &spec, nil, &handler)
    }

    /// ⌃⌥ + keyCode
    func register(_ id: UInt32, keyCode: Int, action: @escaping () -> Void) {
        set(id, Spec(keyCode: UInt32(keyCode), modifiers: Self.modifiers, action: action))
    }

    /// 用自定义的 Shortcut 注册；shortcut 为 nil 表示停用
    func register(_ id: ID, shortcut: Shortcut?, action: @escaping () -> Void) {
        guard let s = shortcut else { unregister(id.rawValue); return }
        set(id.rawValue, Spec(keyCode: s.keyCode, modifiers: s.modifiers, action: action))
    }

    func unregister(_ id: UInt32) {
        specs.removeValue(forKey: id)
        detach(id)
    }

    /// 录制快捷键时暂停：真正注销所有快捷键，否则系统会先吞掉按键，录制框收不到。
    /// 结束录制后按原样重新注册。
    func suspend() {
        guard !suspended else { return }
        suspended = true
        for id in Array(refs.keys) { detach(id) }
    }

    func resume() {
        guard suspended else { return }
        suspended = false
        for id in specs.keys { attach(id) }
    }

    private func set(_ id: UInt32, _ spec: Spec) {
        detach(id)
        specs[id] = spec
        if !suspended { attach(id) }
    }

    private func attach(_ id: UInt32) {
        guard let s = specs[id], refs[id] == nil else { return }
        var ref: EventHotKeyRef?
        let hkID = EventHotKeyID(signature: OSType(0x574D_4C4B), id: id)  // 'WMLK'
        if RegisterEventHotKey(s.keyCode, s.modifiers, hkID, GetApplicationEventTarget(), 0, &ref) == noErr, let ref {
            refs[id] = ref
        }
    }

    private func detach(_ id: UInt32) {
        if let ref = refs.removeValue(forKey: id) { UnregisterEventHotKey(ref) }
    }
}
