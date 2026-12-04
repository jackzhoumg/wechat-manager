import AppKit
import ApplicationServices

/// 用辅助功能（Accessibility）接口隐藏分身。
///
/// 分身去掉了程序坞图标（LSUIElement），NSRunningApplication.hide() 对这类 App 不起作用；
/// 微信 4.x 也不通过辅助功能接口暴露窗口列表，没法逐个关窗口。
/// 实测可行的是直接设置 App 元素的 AXHidden 属性：窗口全部隐藏，进程照常运行、收消息。
///
/// 锁定期间微信自己重新显示（点通知、点菜单栏图标、来电）时会发 AXApplicationShown，
/// 收到后立刻再藏起来。全程事件驱动，不轮询。
@MainActor
final class WindowGuard {
    /// 分身重新显示时回调，参数是进程号
    var onShown: ((pid_t) -> Void)?

    private var observers: [pid_t: AXObserver] = [:]

    var trusted: Bool { AXIsProcessTrusted() }

    /// 未授权时弹出系统的授权提示
    func requestPermission() {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    func openSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    @discardableResult
    func setHidden(_ hidden: Bool, pid: pid_t) -> Bool {
        guard trusted else { return false }
        let app = AXUIElementCreateApplication(pid)
        if hidden {
            // 微信被"重新打开"后窗口会显示出来，但 AXHidden 仍读到 true，再设一次 true 不生效。
            // 这种情况先设回 false，稍等再设 true（两次连着设会被合并，等于没设）
            var current: CFTypeRef?
            AXUIElementCopyAttributeValue(app, kAXHiddenAttribute as CFString, &current)
            if (current as? Bool) == true {
                AXUIElementSetAttributeValue(app, kAXHiddenAttribute as CFString, kCFBooleanFalse)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                    AXUIElementSetAttributeValue(app, kAXHiddenAttribute as CFString, kCFBooleanTrue)
                }
                return true
            }
        }
        let value: CFBoolean = hidden ? kCFBooleanTrue : kCFBooleanFalse
        return AXUIElementSetAttributeValue(app, kAXHiddenAttribute as CFString, value) == .success
    }

    func watch(_ pid: pid_t) {
        guard trusted, observers[pid] == nil else { return }
        var obs: AXObserver?
        // 回调在主线程的 RunLoop 上触发
        let callback: AXObserverCallback = { _, element, _, refcon in
            guard let refcon else { return }
            var owner: pid_t = 0
            AXUIElementGetPid(element, &owner)
            let me = Unmanaged<WindowGuard>.fromOpaque(refcon).takeUnretainedValue()
            MainActor.assumeIsolated { me.onShown?(owner) }
        }
        guard AXObserverCreate(pid, callback, &obs) == .success, let obs else { return }
        let me = Unmanaged.passUnretained(self).toOpaque()
        let app = AXUIElementCreateApplication(pid)
        for n in [kAXApplicationShownNotification, kAXApplicationActivatedNotification, kAXWindowCreatedNotification] {
            AXObserverAddNotification(obs, app, n as CFString, me)
        }
        CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(obs), .defaultMode)
        observers[pid] = obs
    }

    func unwatch(_ pid: pid_t) {
        guard let obs = observers.removeValue(forKey: pid) else { return }
        CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(obs), .defaultMode)
    }

    func unwatchAll(except alive: Set<pid_t>) {
        for pid in observers.keys where !alive.contains(pid) { unwatch(pid) }
    }
}
