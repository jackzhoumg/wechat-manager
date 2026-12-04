import AppKit
import Carbon.HIToolbox
import SwiftUI

/// 录制状态。同一时间只允许一个录制框在录。
@MainActor
final class RecorderState: ObservableObject {
    private static weak var active: RecorderState?

    @Published var recording = false
    private var monitor: Any?
    var onCapture: ((Shortcut?) -> Void)?

    func start() {
        Self.active?.stop()
        Self.active = self
        recording = true
        // 录制期间暂停所有全局快捷键，否则按到已有的组合会直接触发它
        HotKeyCenter.shared.suspend()
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.recording else { return event }
            self.handle(event)
            return nil
        }
    }

    func stop() {
        guard recording else { return }
        recording = false
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        HotKeyCenter.shared.resume()
    }

    private func handle(_ event: NSEvent) {
        switch Int(event.keyCode) {
        case kVK_Escape:
            stop()
        case kVK_Delete, kVK_ForwardDelete:
            stop()
            onCapture?(nil)
        default:
            guard let s = Shortcut(event: event) else { NSSound.beep(); return }   // 没带修饰键
            stop()
            onCapture?(s)
        }
    }
}

/// 键帽样式的快捷键录制框：点一下开始录，按下组合键就记下来
struct ShortcutRecorder: View {
    let shortcut: Shortcut?
    let isDefault: Bool
    let onChange: (Shortcut?) -> Void
    let onReset: () -> Void

    @StateObject private var state = RecorderState()
    @StateObject private var hover = HoverState()

    var body: some View {
        HStack(spacing: 6) {
            Button { state.recording ? state.stop() : start() } label: {
                field
            }
            .buttonStyle(.plain)
            .focusable(false)
            .onHover { hover.on = $0 }
            .help(L("点击录制新的快捷键"))

            // 和默认不一样时才显示"恢复默认"，保持界面干净
            Button(action: onReset) { Image(systemName: "arrow.counterclockwise").font(.system(size: 11, weight: .semibold)) }
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .help(L("恢复默认"))
                .opacity(isDefault ? 0 : 1)
                .disabled(isDefault)
        }
        .onDisappear { state.stop() }
    }

    private var field: some View {
        HStack(spacing: 6) {
            if state.recording {
                Circle().fill(Color.accentColor).frame(width: 6, height: 6)
                Text(L("按下快捷键…")).font(.callout).foregroundStyle(Color.accentColor)
            } else if let s = shortcut {
                KeyCaps(keys: s.caps)
            } else {
                Text(L("未设置")).font(.callout).foregroundStyle(.tertiary)
            }
        }
        .frame(width: 132, height: 30)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(state.recording ? Color.accentColor.opacity(0.1) : Color.primary.opacity(hover.on ? 0.07 : 0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(state.recording ? Color.accentColor : Color.primary.opacity(0.1),
                              style: StrokeStyle(lineWidth: state.recording ? 1.5 : 1, dash: shortcut == nil && !state.recording ? [3, 3] : []))
        )
        .contentShape(Rectangle())
    }

    private func start() {
        state.onCapture = onChange
        state.start()
    }
}
