import AppKit
import LocalAuthentication
import ServiceManagement

/// 全部状态和行为。资源占用的原则：
/// - 运行状态靠 KVO 监听 NSWorkspace.runningApplications，不轮询进程
///   （分身没有程序坞图标，系统不会为它发 didLaunch / didTerminate 通知）；
/// - 未授权辅助功能时每 2 秒查一次授权状态，授权后立即停掉；
/// - 只有解锁期间才开一个 30 秒一次的空闲检查定时器，锁定后立即停掉；
/// - 原版微信版本只在打开菜单和 App 启动时读一次 Info.plist。
@MainActor
final class AppModel: ObservableObject {
    static let idleChoices = [5, 10, 30, 60]   // 分钟

    /// 无操作多少分钟后自动锁定，存在 UserDefaults
    @Published var idleMinutes: Int = {
        let v = UserDefaults.standard.integer(forKey: "idleMinutes")
        return idleChoices.contains(v) ? v : 10
    }() {
        didSet { UserDefaults.standard.set(idleMinutes, forKey: "idleMinutes") }
    }

    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"

    @Published private(set) var locked = true
    @Published private(set) var profiles: [Profile] = ProfileStore.load()
    @Published private(set) var running: Set<String> = []
    @Published private(set) var busy: String?          // 正在进行的耗时操作，显示在菜单里
    @Published private(set) var originalVersion: String?
    @Published private(set) var axTrusted = false     // 是否已授予辅助功能权限

    private let guardian = WindowGuard()

    private var idleTimer: Timer?
    private var authenticating = false
    private var hotKey: HotKey?
    private var observers: [NSObjectProtocol] = []
    private var runningKVO: NSKeyValueObservation?
    private var permissionTimer: Timer?

    init() {
        refreshRunning()
        refreshOriginalVersion()
        observeSystem()
        hotKey = HotKey.lockShortcut { [weak self] in
            Task { @MainActor in self?.lock() }
        }
        guardian.onShown = { [weak self] pid in self?.cloneShown(pid) }
        axTrusted = guardian.trusted
        if !axTrusted {
            guardian.requestPermission()
            startPermissionWatch()
        }
        // 启动时就是锁定状态，把可能已经在运行的分身窗口藏起来
        concealAll()
    }

    var outdated: [Profile] {
        profiles.filter { $0.needsRebuild(originalVersion: originalVersion) }
    }

    var outdatedReason: String {
        if let v = originalVersion, outdated.contains(where: { $0.builtVersion != v }) { return "微信已更新到 \(v)" }
        return "分身需要更新"
    }

    func isRunning(_ p: Profile) -> Bool { running.contains(p.bundleID) }

    // MARK: - 锁

    func lock() {
        guard !locked else { return }
        locked = true
        idleTimer?.invalidate()
        idleTimer = nil
        concealAll()
    }

    /// 解锁成功后执行 then
    func unlock(reason: String = "解锁微信分身", then: (() -> Void)? = nil) {
        if !locked { then?(); return }
        guard !authenticating else { return }
        authenticating = true
        let ctx = LAContext()
        ctx.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { ok, _ in
            Task { @MainActor in
                self.authenticating = false
                guard ok else { return }
                self.locked = false
                self.startIdleTimer()
                then?()
            }
        }
    }

    private func startIdleTimer() {
        idleTimer?.invalidate()
        let t = Timer(timeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkIdle() }
        }
        t.tolerance = 10  // 允许系统合并唤醒，省电
        RunLoop.main.add(t, forMode: .common)
        idleTimer = t
    }

    private func checkIdle() {
        let anyInput = CGEventType(rawValue: ~0)!
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        if idle >= TimeInterval(idleMinutes * 60) { lock() }
    }

    // MARK: - 分身窗口

    private func cloneApps() -> [NSRunningApplication] {
        let ids = Set(profiles.map(\.bundleID))
        return NSWorkspace.shared.runningApplications.filter { ids.contains($0.bundleIdentifier ?? "") }
    }

    /// 锁定时藏起所有分身。有辅助功能权限就设置 AXHidden（进程继续运行），没有就退回系统的隐藏
    private func concealAll() {
        cloneApps().forEach(conceal)
    }

    /// 刚隐藏过的分身，1 秒内的显示 / 激活事件是我们自己切换 AXHidden 引起的，忽略掉，避免来回触发
    private var recentlyConcealed: [pid_t: Date] = [:]

    private func conceal(_ app: NSRunningApplication) {
        let pid = app.processIdentifier
        if let t = recentlyConcealed[pid], Date().timeIntervalSince(t) < 1 { return }
        recentlyConcealed[pid] = Date()
        if !guardian.setHidden(true, pid: pid) {
            app.hide()  // 有程序坞图标的旧格式分身靠这个
        }
    }

    /// 锁定期间分身自己显示出来了（新消息、点通知、点菜单栏图标）：只悄悄藏回去，不弹指纹。
    /// 想看分身，从菜单栏的锁图标解锁。
    private func cloneShown(_ pid: pid_t) {
        guard locked, let app = NSRunningApplication(processIdentifier: pid),
              profiles.contains(where: { $0.bundleID == app.bundleIdentifier }) else { return }
        conceal(app)
    }

    /// 启动分身；已经在运行就发"重新打开"事件，让微信显示主窗口
    func open(_ p: Profile) {
        unlock { [weak self] in
            guard let self else { return }
            if let app = NSRunningApplication.runningApplications(withBundleIdentifier: p.bundleID).first {
                self.guardian.setHidden(false, pid: app.processIdentifier)
                app.unhide()
            }
            let cfg = NSWorkspace.OpenConfiguration()
            cfg.activates = true
            NSWorkspace.shared.openApplication(at: p.appURL, configuration: cfg) { _, err in
                if let err { Task { @MainActor in self.alert("启动失败", err.localizedDescription) } }
            }
        }
    }

    func quit(_ p: Profile) {
        NSRunningApplication.runningApplications(withBundleIdentifier: p.bundleID).forEach { $0.terminate() }
    }

    // MARK: - 系统事件

    private func observeSystem() {
        let ws = NSWorkspace.shared.notificationCenter
        let dc = DistributedNotificationCenter.default()

        let lockNow: @Sendable (Notification) -> Void = { [weak self] _ in
            Task { @MainActor in self?.lock() }
        }
        observers.append(dc.addObserver(forName: .init("com.apple.screenIsLocked"), object: nil, queue: .main, using: lockNow))
        observers.append(ws.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main, using: lockNow))
        observers.append(ws.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main, using: lockNow))
        observers.append(ws.addObserver(forName: NSWorkspace.sessionDidResignActiveNotification, object: nil, queue: .main, using: lockNow))

        // 分身没有程序坞图标，收不到 didLaunch / didTerminate 通知，改用 KVO
        runningKVO = NSWorkspace.shared.observe(\.runningApplications) { [weak self] _, _ in
            Task { @MainActor in self?.refreshRunning() }
        }

        // 每次打开菜单栏菜单时刷新一次状态（SwiftUI 的 onAppear 对菜单只触发一次）
        observers.append(NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in
                self?.refreshPermission()
                self?.refreshOriginalVersion()
                self?.refreshRunning()
            }
        })

        // 锁定时有人从程序坞 / ⌘Tab / 通知点开分身：立刻隐藏，要求解锁
        observers.append(ws.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            Task { @MainActor in self?.intercept(app) }
        })
    }

    private func intercept(_ app: NSRunningApplication?) {
        guard locked, let app, let bid = app.bundleIdentifier,
              profiles.contains(where: { $0.bundleID == bid }) else { return }
        conceal(app)
    }

    func refreshRunning() {
        let apps = cloneApps()
        running = Set(apps.compactMap(\.bundleIdentifier))
        let pids = Set(apps.map(\.processIdentifier))
        guardian.unwatchAll(except: pids)
        pids.forEach(guardian.watch)
        // 锁定期间新启动的分身（比如在访达里双击）也要藏起来
        if locked { apps.forEach(conceal) }
    }

    /// 授权状态没有系统通知，打开菜单时检查一次
    func refreshPermission() {
        let now = guardian.trusted
        if now != axTrusted {
            axTrusted = now
            refreshRunning()
            if locked { concealAll() }
        }
        if now { permissionTimer?.invalidate(); permissionTimer = nil }
    }

    private func startPermissionWatch() {
        guard permissionTimer == nil else { return }
        let t = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshPermission() }
        }
        t.tolerance = 1
        RunLoop.main.add(t, forMode: .common)
        permissionTimer = t
    }

    func requestPermission() {
        guardian.requestPermission()
        guardian.openSettings()
        startPermissionWatch()
    }

    func refreshOriginalVersion() {
        originalVersion = Paths.appVersion(at: Paths.originalApp)
    }

    // MARK: - 创建 / 重建 / 删除

    func createClone() {
        unlock { [weak self] in
            guard let self, let name = self.prompt(title: "新建分身", message: "给这个分身起个备注名", placeholder: "小号 \(self.profiles.count + 1)") else { return }
            let id = (self.profiles.map(\.id).max() ?? 0) + 1
            let color = Profile.palette[(id - 1) % Profile.palette.count]
            let p = Profile(id: id, name: name, colorHex: color, builtVersion: "")
            self.background("正在创建「\(name)」…") {
                try CloneBuilder.build(p)
            } done: { version in
                var p = p
                p.builtVersion = version
                p.layout = CloneBuilder.layout
                self.profiles.append(p)
                self.persist()
                self.open(p)
            }
        }
    }

    func rebuildOutdated() {
        let list = outdated
        guard !list.isEmpty else { return }
        unlock { [weak self] in
            guard let self else { return }
            let wasRunning = list.filter(self.isRunning)
            wasRunning.forEach(self.quit)
            self.background("正在重建 \(list.count) 个分身…") {
                try Self.waitForExit(wasRunning.map(\.bundleID))
                var versions: [Int: String] = [:]
                for p in list { versions[p.id] = try CloneBuilder.build(p) }
                return versions
            } done: { versions in
                for i in self.profiles.indices {
                    if let v = versions[self.profiles[i].id] {
                        self.profiles[i].builtVersion = v
                        self.profiles[i].layout = CloneBuilder.layout
                    }
                }
                self.persist()
                wasRunning.forEach(self.open)
            }
        }
    }

    func rename(_ p: Profile) {
        unlock { [weak self] in
            guard let self, let name = self.prompt(title: "重命名", message: "新的备注名", placeholder: p.name, initial: p.name),
                  let i = self.profiles.firstIndex(where: { $0.id == p.id }) else { return }
            self.profiles[i].name = name
            self.persist()
            // 角标上的字没变就不用重建，分身也不用退出
            let updated = self.profiles[i]
            guard updated.initial != p.initial else { return }
            let wasRunning = self.isRunning(updated)
            if wasRunning { self.quit(updated) }
            self.background("正在更新图标…") {
                try Self.waitForExit(wasRunning ? [updated.bundleID] : [])
                return try CloneBuilder.build(updated)
            } done: { version in
                if let j = self.profiles.firstIndex(where: { $0.id == p.id }) {
                    self.profiles[j].builtVersion = version
                    self.profiles[j].layout = CloneBuilder.layout
                }
                self.persist()
                if wasRunning { self.open(updated) }
            }
        }
    }

    func delete(_ p: Profile) {
        unlock { [weak self] in
            guard let self else { return }
            let a = NSAlert()
            a.messageText = "删除分身「\(p.name)」？"
            a.informativeText = "分身 App 会被删除。勾选下面的选项会同时删除这个账号在电脑上的聊天记录，无法恢复。"
            a.alertStyle = .warning
            let box = NSButton(checkboxWithTitle: "同时删除聊天记录和配置", target: nil, action: nil)
            a.accessoryView = box
            a.addButton(withTitle: "删除")
            a.addButton(withTitle: "取消")
            NSApp.activate(ignoringOtherApps: true)
            guard a.runModal() == .alertFirstButtonReturn else { return }
            let removeData = box.state == .on
            let wasRunning = self.isRunning(p)
            if wasRunning { self.quit(p) }
            self.background("正在删除「\(p.name)」…") {
                try Self.waitForExit(wasRunning ? [p.bundleID] : [])
                try CloneBuilder.removeApp(p)
                return removeData ? CloneBuilder.removeData(p) : []
            } done: { failed in
                self.profiles.removeAll { $0.id == p.id }
                self.persist()
                if !failed.isEmpty {
                    self.alert("部分数据没删掉", "系统不允许删除下面的目录，可以在访达里手动删除：\n\n" + failed.joined(separator: "\n"))
                }
            }
        }
    }

    // MARK: - 开机启动

    var launchAtLogin: Bool { SMAppService.mainApp.status == .enabled }

    func toggleLaunchAtLogin() {
        do {
            if launchAtLogin { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
            objectWillChange.send()
        } catch {
            alert("设置开机启动失败", error.localizedDescription)
        }
    }

    // MARK: - 工具

    private func persist() {
        do { try ProfileStore.save(profiles) } catch { alert("保存配置失败", error.localizedDescription) }
    }

    private func background<T>(_ label: String, _ work: @escaping () throws -> T, done: @escaping (T) -> Void) {
        guard busy == nil else { alert("请稍等", "\(busy!) 还没完成"); return }
        busy = label
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result { try work() }
            DispatchQueue.main.async {
                self.busy = nil
                switch result {
                case let .success(v): done(v)
                case let .failure(e): self.alert("操作失败", e.localizedDescription)
                }
            }
        }
    }

    /// 等分身进程退出，最多 15 秒
    nonisolated private static func waitForExit(_ bundleIDs: [String]) throws {
        let deadline = Date().addingTimeInterval(15)
        while bundleIDs.contains(where: { !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty }) {
            if Date() > deadline { throw CloneError.message("分身没有正常退出，请手动退出后重试") }
            Thread.sleep(forTimeInterval: 0.3)
        }
    }

    private func prompt(title: String, message: String, placeholder: String, initial: String = "") -> String? {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = message
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 240, height: 24))
        field.placeholderString = placeholder
        field.stringValue = initial
        a.accessoryView = field
        a.addButton(withTitle: "确定")
        a.addButton(withTitle: "取消")
        a.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        guard a.runModal() == .alertFirstButtonReturn else { return nil }
        let v = field.stringValue.trimmingCharacters(in: .whitespaces)
        return v.isEmpty ? placeholder : v
    }

    func alert(_ title: String, _ text: String) {
        let a = NSAlert()
        a.messageText = title
        a.informativeText = text
        NSApp.activate(ignoringOtherApps: true)
        a.runModal()
    }
}
