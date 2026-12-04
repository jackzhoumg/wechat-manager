import AppKit
import Carbon.HIToolbox
import LocalAuthentication
import ServiceManagement

/// 全部状态和行为。资源占用的原则：
/// - 运行状态靠 KVO 监听 NSWorkspace.runningApplications，不轮询进程
///   （隐私分身没有程序坞图标，系统不会为它发 didLaunch / didTerminate 通知）；
/// - 未授权辅助功能时每 2 秒查一次授权状态，授权后立即停掉；
/// - 只有解锁期间才开一个 30 秒一次的空闲检查定时器，锁定后立即停掉；
/// - 检查更新每天最多一次，可以关掉。
@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()
    static let idleChoices = [5, 10, 30, 60]   // 分钟
    static let originalBundleID = "com.tencent.xinWeChat"

    private let defaults = UserDefaults.standard
    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"

    // MARK: - 设置（存在 UserDefaults）

    /// 锁定隐私分身的方式
    enum LockMode: String, CaseIterable, Identifiable {
        case touchID    // Touch ID 或密码才能看
        case hideOnly   // 只隐藏，不加锁（点一下就能看）
        case off        // 不锁，隐私分身也一直显示
        var id: String { rawValue }

        var label: String {
            switch self {
            case .touchID: return L("Touch ID / 密码")
            case .hideOnly: return L("只隐藏，不加锁")
            case .off: return L("关闭锁定")
            }
        }
    }

    @Published var lockMode: LockMode {
        didSet {
            defaults.set(lockMode.rawValue, forKey: "lockMode")
            switch lockMode {
            case .off:
                locked = false
                stopIdleTimer()
                showPrivacyClones()
            case .touchID, .hideOnly:
                if !locked { startIdleTimer() }
                if hasPrivacyClone && !axTrusted { requestPermission(openSettings: false) }
            }
        }
    }

    @Published var idleMinutes: Int {
        didSet { defaults.set(idleMinutes, forKey: "idleMinutes") }
    }

    @Published private(set) var menuIcon: MenuIconStyle {
        didSet { defaults.set(menuIcon.rawValue, forKey: "menuIcon") }
    }

    @Published var appearance: AppAppearance {
        didSet {
            defaults.set(appearance.rawValue, forKey: "appearance")
            appearance.apply()
        }
    }

    @Published var accent: AccentTheme {
        didSet { defaults.set(accent.rawValue, forKey: "accent") }
    }

    /// 切换菜单栏图标。选"不显示"之前先说清楚怎么找回来；
    /// 打开主窗口的快捷键被停用时不允许隐藏，否则就再也找不到入口了。
    func chooseMenuIcon(_ style: MenuIconStyle) {
        guard style != menuIcon else { return }
        guard style == .hidden else { menuIcon = style; return }
        guard let key = shortcut(.window) else {
            alert(L("不能隐藏菜单栏图标"),
                  L("「打开主窗口」的快捷键已停用。隐藏图标后就没有入口了，请先在「快捷键」里给它设置一个组合。"))
            return
        }
        let a = NSAlert()
        a.messageText = L("隐藏菜单栏图标？")
        a.informativeText = L("隐藏后 WeChatManager 在后台照常运行，屏幕上看不到任何入口。想回来时：")
            + "\n\n· " + L("按 %@ 打开主窗口", key.display)
            + "\n· " + L("或者在「应用程序」或聚焦搜索里再次打开 WeChatManager")
        a.addButton(withTitle: L("隐藏"))
        a.addButton(withTitle: L("取消"))
        NSApp.activate(ignoringOtherApps: true)
        if a.runModal() == .alertFirstButtonReturn { menuIcon = .hidden }
    }

    /// 系统把菜单栏图标拖走时（⌘ 拖出菜单栏）同步状态，不弹窗。
    /// 图标已经隐藏时 SwiftUI 也会反复回调这里；必须先判断，否则每次赋值都会触发重绘，
    /// 重绘又回调这里，形成死循环（CPU 100%，窗口也打不开）。
    func menuIconRemovedBySystem() {
        if menuIcon != .hidden { menuIcon = .hidden }
    }

    @Published var language: AppLanguage {
        didSet {
            defaults.set(language.rawValue, forKey: "language")
            L10n.language = language
        }
    }

    @Published var autoCheckUpdates: Bool {
        didSet { defaults.set(autoCheckUpdates, forKey: "autoCheckUpdates") }
    }

    /// 原版微信在列表里的备注名
    @Published var originalAlias: String {
        didSet { defaults.set(originalAlias, forKey: "originalAlias") }
    }

    /// 新建分身时默认选隐私还是普通（首次引导时决定）
    @Published var preferPrivacy: Bool {
        didSet { defaults.set(preferPrivacy, forKey: "preferPrivacy") }
    }

    /// 可自定义的全局快捷键。缺省用 action.default；存成 "" 表示停用
    @Published private(set) var shortcuts: [ShortcutAction: Shortcut?] = [:]

    var onboarded: Bool {
        get { defaults.bool(forKey: "onboarded") }
        set { defaults.set(newValue, forKey: "onboarded") }
    }

    // MARK: - 状态

    /// 正在进行的耗时操作
    struct Job: Equatable {
        var title: String
        var step: Int = 0
    }

    enum Sheet: String, Identifiable {
        case onboarding, create, donation
        var id: String { rawValue }
    }

    @Published private(set) var locked = false
    @Published private(set) var profiles: [Profile] = ProfileStore.load() {
        didSet { registerCloneHotKeys() }
    }
    @Published private(set) var running: Set<String> = []     // 正在运行的 BundleID，包括原版微信
    @Published private(set) var job: Job?
    @Published private(set) var originalVersion: String?
    @Published private(set) var axTrusted = false
    @Published private(set) var update: UpdateChecker.Release?
    /// 每个分身文件的状态；不在字典里当作正常
    @Published private(set) var health: [Int: CloneBuilder.Health] = [:]
    @Published private(set) var bossHidden = false             // 老板键藏起了窗口
    @Published var sheet: Sheet?

    var busy: String? { job?.title }

    /// 有隐私分身才需要辅助功能权限
    var hasPrivacyClone: Bool { profiles.contains(where: \.isPrivacy) }

    /// 是否显示锁相关的界面：有隐私分身且启用了锁
    var showsLock: Bool { hasPrivacyClone && lockMode != .off }

    /// 锁定时隐私分身不出现在任何列表里
    var visibleProfiles: [Profile] { locked ? profiles.filter { !$0.isPrivacy } : profiles }

    /// 需要重建的分身：分身文件丢了 / 被替换了，原版微信升级了，或者分身格式变了
    var outdated: [Profile] {
        profiles.filter { isBroken($0) || $0.needsRebuild(originalVersion: originalVersion) }
    }

    var outdatedReason: String {
        if profiles.contains(where: isBroken) { return L("有分身需要修复") }
        if let v = originalVersion, outdated.contains(where: { $0.builtVersion != v }) { return L("微信已更新到 %@", v) }
        return L("分身需要更新")
    }

    func healthOf(_ p: Profile) -> CloneBuilder.Health { health[p.id] ?? .ok }
    func isBroken(_ p: Profile) -> Bool { healthOf(p) != .ok }

    /// 检查每个分身的 Info.plist。只读文件，打开菜单 / 窗口和重建后调用
    func refreshHealth() {
        var h: [Int: CloneBuilder.Health] = [:]
        for p in profiles {
            let s = CloneBuilder.health(appURL: p.appURL, bundleID: p.bundleID)
            if s != .ok { h[p.id] = s }
        }
        if h != health { health = h }
    }

    var originalInstalled: Bool { originalVersion != nil }
    var originalRunning: Bool { running.contains(Self.originalBundleID) }
    func isRunning(_ p: Profile) -> Bool { running.contains(p.bundleID) }

    private let guardian = WindowGuard()
    private var idleTimer: Timer?
    private var authenticating = false
    private var observers: [NSObjectProtocol] = []
    private var runningKVO: NSKeyValueObservation?
    private var permissionTimer: Timer?
    private var bossHiddenIDs: Set<String> = []

    // MARK: - 启动

    private init() {
        let d = UserDefaults.standard
        lockMode = LockMode(rawValue: d.string(forKey: "lockMode") ?? "") ?? .touchID
        let idle = d.integer(forKey: "idleMinutes")
        idleMinutes = Self.idleChoices.contains(idle) ? idle : 10
        menuIcon = MenuIconStyle(rawValue: d.string(forKey: "menuIcon") ?? "") ?? .logo
        appearance = AppAppearance(rawValue: d.string(forKey: "appearance") ?? "") ?? .system
        accent = AccentTheme(rawValue: d.string(forKey: "accent") ?? "") ?? .violet
        language = AppLanguage(rawValue: d.string(forKey: "language") ?? "") ?? .system
        autoCheckUpdates = d.object(forKey: "autoCheckUpdates") as? Bool ?? true
        originalAlias = d.string(forKey: "originalAlias") ?? ""
        preferPrivacy = d.bool(forKey: "preferPrivacy")
        var sc: [ShortcutAction: Shortcut?] = [:]
        for a in ShortcutAction.allCases {
            if let raw = d.string(forKey: a.defaultsKey) {
                sc[a] = raw.isEmpty ? Optional<Shortcut>.none : Shortcut(raw: raw)
            } else {
                sc[a] = a.default
            }
        }
        shortcuts = sc
        L10n.language = language
        appearance.apply()
        if d.object(forKey: "firstLaunch") == nil { d.set(Date(), forKey: "firstLaunch") }

        refreshRunning()
        refreshOriginalVersion()
        observeSystem()
        registerHotKeys()
        guardian.onShown = { [weak self] pid in self?.cloneShown(pid) }
        axTrusted = guardian.trusted
        refreshHealth()

        if showsLock {
            locked = true
            if !axTrusted { requestPermission(openSettings: false) }
            concealAll()
        }
        startAutoStartClones()
        checkDonationReminder()
        if autoCheckUpdates { checkForUpdates(manual: false) }
    }

    // MARK: - 锁

    func lock() {
        guard !locked, showsLock else { return }
        locked = true
        stopIdleTimer()
        concealAll()
    }

    /// 解锁成功后执行 then。锁定方式为"只隐藏"时不验指纹
    func unlock(reason: String? = nil, then: (() -> Void)? = nil) {
        if !locked { then?(); return }
        guard lockMode == .touchID else {
            locked = false
            startIdleTimer()
            then?()
            return
        }
        guard !authenticating else { return }
        authenticating = true
        LAContext().evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason ?? L("查看隐私分身")) { ok, _ in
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
        guard lockMode != .off else { return }
        idleTimer?.invalidate()
        let t = Timer(timeInterval: 30, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkIdle() }
        }
        t.tolerance = 10  // 允许系统合并唤醒，省电
        RunLoop.main.add(t, forMode: .common)
        idleTimer = t
    }

    private func stopIdleTimer() {
        idleTimer?.invalidate()
        idleTimer = nil
    }

    private func checkIdle() {
        let anyInput = CGEventType(rawValue: ~0)!
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        if idle >= TimeInterval(idleMinutes * 60) { lock() }
    }

    // MARK: - 老板键

    /// ⌃⌥H：一键藏起所有微信窗口（原版 + 全部分身），再按一次恢复。
    /// 藏起不需要验证；恢复时如果处于锁定状态，隐私分身要先解锁。
    func toggleBoss() {
        if bossHidden {
            let ids = bossHiddenIDs
            bossHidden = false
            bossHiddenIDs = []
            let privacyIDs = Set(profiles.filter(\.isPrivacy).map(\.bundleID))
            // 普通分身和原版直接恢复
            for app in wechatApps() where ids.contains(app.bundleIdentifier ?? "") && !privacyIDs.contains(app.bundleIdentifier ?? "") {
                app.unhide()
            }
            let hiddenPrivacy = profiles.filter { $0.isPrivacy && ids.contains($0.bundleID) }
            guard !hiddenPrivacy.isEmpty else { return }
            unlock { [weak self] in hiddenPrivacy.forEach { self?.reveal($0) } }
        } else {
            var ids: Set<String> = []
            for app in wechatApps() {
                guard let bid = app.bundleIdentifier else { continue }
                ids.insert(bid)
                if isPrivacyApp(app) { conceal(app, force: true) } else { app.hide() }
            }
            guard !ids.isEmpty else { return }
            bossHiddenIDs = ids
            bossHidden = true
        }
    }

    // MARK: - 分身窗口

    /// 正在运行的分身
    private func cloneApps() -> [NSRunningApplication] {
        let ids = Set(profiles.map(\.bundleID))
        return NSWorkspace.shared.runningApplications.filter { ids.contains($0.bundleIdentifier ?? "") }
    }

    /// 正在运行的原版微信和分身
    private func wechatApps() -> [NSRunningApplication] {
        var ids = Set(profiles.map(\.bundleID))
        ids.insert(Self.originalBundleID)
        return NSWorkspace.shared.runningApplications.filter { ids.contains($0.bundleIdentifier ?? "") }
    }

    private func isPrivacyApp(_ app: NSRunningApplication) -> Bool {
        profiles.first { $0.bundleID == app.bundleIdentifier }?.isPrivacy ?? false
    }

    private func concealAll() {
        for app in cloneApps() where isPrivacyApp(app) { conceal(app) }
    }

    /// 把所有隐私分身重新显示出来（关闭锁定时用）
    private func showPrivacyClones() {
        for app in cloneApps() where isPrivacyApp(app) {
            guardian.setHidden(false, pid: app.processIdentifier)
            app.unhide()
        }
    }

    /// 刚隐藏过的分身，1 秒内的显示 / 激活事件是我们自己切换 AXHidden 引起的，忽略掉，避免来回触发
    private var recentlyConcealed: [pid_t: Date] = [:]

    private func conceal(_ app: NSRunningApplication, force: Bool = false) {
        let pid = app.processIdentifier
        if !force, let t = recentlyConcealed[pid], Date().timeIntervalSince(t) < 1 { return }
        recentlyConcealed[pid] = Date()
        if !guardian.setHidden(true, pid: pid) {
            app.hide()  // 没有辅助功能权限时退回系统的隐藏
        }
    }

    /// 锁定期间隐私分身自己显示出来了（新消息、点通知、点菜单栏图标）：只悄悄藏回去，不弹指纹
    private func cloneShown(_ pid: pid_t) {
        guard locked || bossHidden, let app = NSRunningApplication(processIdentifier: pid), isPrivacyApp(app) else { return }
        conceal(app)
    }

    private func intercept(_ app: NSRunningApplication?) {
        guard locked, let app, isPrivacyApp(app) else { return }
        conceal(app)
    }

    /// 打开分身；隐私分身在锁定时先解锁。已经在运行就发"重新打开"事件，让微信显示主窗口
    func open(_ p: Profile) {
        // 分身坏了就不能打开：被替换成原版的分身会用原版的 BundleID，打开它等于打开主号的数据
        refreshHealth()
        if isBroken(p) { offerRepair(p); return }
        if p.isPrivacy {
            unlock { [weak self] in self?.reveal(p) }
        } else {
            reveal(p)
        }
    }

    /// 分身坏了：说明原因，问要不要修复（重建分身，聊天记录保留）
    func offerRepair(_ p: Profile) {
        let a = NSAlert()
        a.alertStyle = .warning
        a.messageText = L("「%@」需要修复", p.name)
        switch healthOf(p) {
        case .replaced:
            a.informativeText = L("这个分身被替换成了原版微信（通常是 App Store 自动更新了它）。为了不误开主号的数据，暂时不能打开。") + "\n\n" + L("修复会重新生成分身，聊天记录和登录状态都保留。")
        case .missing, .ok:
            a.informativeText = L("分身的 App 文件不见了。") + "\n\n" + L("修复会重新生成分身，聊天记录和登录状态都保留。")
        }
        a.addButton(withTitle: L("修复"))
        a.addButton(withTitle: L("取消"))
        NSApp.activate(ignoringOtherApps: true)
        guard a.runModal() == .alertFirstButtonReturn else { return }
        unlock { [weak self] in self?.rebuild([p], title: L("正在修复「%@」…", p.name)) }
    }

    private func reveal(_ p: Profile) {
        if let app = NSRunningApplication.runningApplications(withBundleIdentifier: p.bundleID).first {
            guardian.setHidden(false, pid: app.processIdentifier)
            app.unhide()
        }
        launch(p.appURL, activate: true)
    }

    func openOriginal() {
        NSRunningApplication.runningApplications(withBundleIdentifier: Self.originalBundleID).first?.unhide()
        launch(Paths.originalApp, activate: true)
    }

    private func launch(_ url: URL, activate: Bool) {
        let cfg = NSWorkspace.OpenConfiguration()
        cfg.activates = activate
        NSWorkspace.shared.openApplication(at: url, configuration: cfg) { _, err in
            if let err { Task { @MainActor in self.alert(L("启动失败"), err.localizedDescription) } }
        }
    }

    func quit(_ p: Profile) {
        NSRunningApplication.runningApplications(withBundleIdentifier: p.bundleID).forEach { $0.terminate() }
    }

    /// WeChatManager 启动时打开设了"自动启动"的分身，不抢焦点；隐私分身启动后会被立即藏起
    private func startAutoStartClones() {
        for p in profiles where p.startsAutomatically && !isRunning(p) && !isBroken(p) {
            launch(p.appURL, activate: false)
        }
    }

    func openNotificationSettings(_ p: Profile) {
        let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(p.bundleID)")!
        NSWorkspace.shared.open(url)
    }

    func openScreenRecordingSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!)
    }

    // MARK: - 快捷键

    private func registerHotKeys() {
        let hk = HotKeyCenter.shared
        hk.register(.lock, shortcut: shortcuts[.lock] ?? nil) { [weak self] in self?.lock() }
        hk.register(.boss, shortcut: shortcuts[.boss] ?? nil) { [weak self] in self?.toggleBoss() }
        hk.register(.window, shortcut: shortcuts[.window] ?? nil) { MainWindow.shared.show() }
        registerCloneHotKeys()
    }

    /// 改某个动作的快捷键（nil 表示停用）。和别的动作冲突时，先清掉那个动作
    func setShortcut(_ action: ShortcutAction, _ shortcut: Shortcut?) {
        // 菜单栏图标隐藏时，这是唯一的入口，不能停用
        if action == .window && shortcut == nil && menuIcon == .hidden {
            alert(L("不能停用这个快捷键"), L("菜单栏图标已隐藏，这是打开 WeChatManager 的唯一入口。请先在「外观」里显示菜单栏图标。"))
            return
        }
        if let s = shortcut {
            for (a, existing) in shortcuts where a != action
            && existing?.keyCode == s.keyCode && existing?.modifiers == s.modifiers {
                shortcuts[a] = Optional<Shortcut>.none
                defaults.set("", forKey: a.defaultsKey)
            }
        }
        shortcuts[action] = Optional(shortcut)
        defaults.set(shortcut?.raw ?? "", forKey: action.defaultsKey)
        registerHotKeys()
    }

    func resetShortcut(_ action: ShortcutAction) {
        setShortcut(action, action.default)
    }

    func shortcut(_ action: ShortcutAction) -> Shortcut? { shortcuts[action] ?? nil }

    /// ⌃⌥1~9 依次对应分身列表里的第 1~9 个
    private func registerCloneHotKeys() {
        let hk = HotKeyCenter.shared
        for i in 0..<HotKeyCenter.digitKeys.count {
            let id = HotKeyCenter.cloneBase + UInt32(i)
            if i < profiles.count {
                let pid = profiles[i].id
                hk.register(id, keyCode: HotKeyCenter.digitKeys[i]) { [weak self] in
                    guard let self, let p = self.profiles.first(where: { $0.id == pid }) else { return }
                    self.open(p)
                }
            } else {
                hk.unregister(id)
            }
        }
    }

    /// 第 index 个分身的快捷键提示，比如 "⌃⌥1"；超过 9 个的没有快捷键
    func shortcutLabel(for p: Profile) -> String? {
        guard let i = profiles.firstIndex(where: { $0.id == p.id }), i < 9 else { return nil }
        return "⌃⌥\(i + 1)"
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

        // 隐私分身没有程序坞图标，收不到 didLaunch / didTerminate 通知，改用 KVO
        runningKVO = NSWorkspace.shared.observe(\.runningApplications) { [weak self] _, _ in
            Task { @MainActor in self?.refreshRunning() }
        }

        // 每次打开菜单栏菜单时刷新一次状态
        observers.append(NotificationCenter.default.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor in self?.refreshAll() }
        })

        // 锁定时有人从 ⌘Tab / 通知点开隐私分身：立刻藏回去
        observers.append(ws.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            Task { @MainActor in self?.intercept(app) }
        })
    }

    func refreshAll() {
        refreshPermission()
        refreshOriginalVersion()
        refreshHealth()
        refreshRunning()
    }

    func refreshRunning() {
        let apps = wechatApps()
        // 只在真的变化时才发布，否则每次刷新都会触发界面重绘
        let now = Set(apps.compactMap(\.bundleIdentifier))
        if now != running { running = now }
        let clonePIDs = Set(apps.filter { $0.bundleIdentifier != Self.originalBundleID }.map(\.processIdentifier))
        guardian.unwatchAll(except: clonePIDs)
        clonePIDs.forEach(guardian.watch)
        // 锁定期间新启动的隐私分身（比如开机自动启动、在访达里双击）也要藏起来
        if locked { for app in apps where isPrivacyApp(app) { conceal(app) } }
    }

    func refreshOriginalVersion() {
        let v = Paths.appVersion(at: Paths.originalApp)
        if v != originalVersion { originalVersion = v }
    }

    // MARK: - 权限

    /// 授权状态没有系统通知，打开菜单和窗口时检查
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

    func requestPermission(openSettings: Bool = true) {
        guardian.requestPermission()
        if openSettings { guardian.openSettings() }
        startPermissionWatch()
    }

    // MARK: - 首次引导

    /// privacy：用户选了"多开，并且藏起来"
    func finishOnboarding(privacy: Bool) {
        onboarded = true
        preferPrivacy = privacy
        lockMode = privacy ? .touchID : .off
        sheet = .create
    }

    // MARK: - 创建 / 重建 / 删除

    /// 主窗口的"新建分身"表单调用。完成后回调新分身，失败回调错误信息
    func createClone(name: String, privacy: Bool, autoStart: Bool, done: @escaping (Result<Profile, Error>) -> Void) {
        let id = (profiles.map(\.id).max() ?? 0) + 1
        var p = Profile(id: id, name: name, colorHex: Profile.palette[(id - 1) % Profile.palette.count], builtVersion: "")
        p.privacy = privacy
        p.autoStart = autoStart
        if privacy && !axTrusted { requestPermission(openSettings: false) }
        background(L("正在创建「%@」…", name)) { report in
            try CloneBuilder.build(p, progress: report)
        } done: { result in
            switch result {
            case let .success(version):
                p.builtVersion = version
                p.layout = CloneBuilder.layout
                self.profiles.append(p)
                self.persist()
                // 刚创建的隐私分身是用户主动打开的，不用再验证
                self.reveal(p)
                done(.success(p))
                if self.profiles.count >= 2 { self.promptDonationOnce() }
            case let .failure(e):
                done(.failure(e))
            }
        }
    }

    /// 切换普通 / 隐私，要重建一次（改 Info.plist）
    func setPrivacy(_ p: Profile, privacy: Bool) {
        guard p.isPrivacy != privacy else { return }
        unlock { [weak self] in
            guard let self, let i = self.profiles.firstIndex(where: { $0.id == p.id }) else { return }
            self.profiles[i].privacy = privacy
            self.persist()
            if privacy && !self.axTrusted { self.requestPermission(openSettings: false) }
            self.rebuild([self.profiles[i]], title: L("正在切换「%@」…", p.name))
        }
    }

    func setAutoStart(_ p: Profile, on: Bool) {
        guard let i = profiles.firstIndex(where: { $0.id == p.id }) else { return }
        profiles[i].autoStart = on
        persist()
    }

    func rebuildOutdated() {
        let list = outdated
        guard !list.isEmpty else { return }
        unlock { [weak self] in
            self?.rebuild(list, title: L("正在重建 %d 个分身…", list.count))
        }
    }

    /// 重建一组分身：先退出正在运行的，逐个重建，最后重新打开。
    /// 每个分身独立成败：一个失败不影响其他，失败的旧分身原样保留，最后汇总报告。
    private func rebuild(_ list: [Profile], title: String) {
        let wasRunning = list.filter(isRunning)
        wasRunning.forEach(quit)
        let total = list.count
        background(title) { report in
            try Self.waitForExit(wasRunning.map(\.bundleID))
            var ok: [Int: String] = [:]
            var failed: [String] = []
            for (n, p) in list.enumerated() {
                do {
                    ok[p.id] = try CloneBuilder.build(p) { step in
                        // 多个分身时按整体进度报告
                        report(total == 1 ? step : n * CloneBuilder.steps.count / total)
                    }
                } catch {
                    failed.append("\(p.name)：\(error.localizedDescription)")
                }
            }
            return (ok, failed)
        } done: { result in
            guard case let .success((ok, failed)) = result else {
                if case let .failure(e) = result { self.alert(L("操作失败"), e.localizedDescription) }
                return
            }
            for i in self.profiles.indices {
                if let v = ok[self.profiles[i].id] {
                    self.profiles[i].builtVersion = v
                    self.profiles[i].layout = CloneBuilder.layout
                }
            }
            self.persist()
            self.refreshHealth()
            for p in wasRunning where ok[p.id] != nil {
                if let latest = self.profiles.first(where: { $0.id == p.id }) { self.reveal(latest) }
            }
            if !failed.isEmpty {
                self.alert(L("有 %d 个分身重建失败", failed.count),
                           L("失败的分身保持原样，可以稍后再试：") + "\n\n" + failed.joined(separator: "\n"))
            }
        }
    }

    func rename(_ p: Profile) {
        unlock { [weak self] in
            guard let self,
                  let name = self.prompt(title: L("重命名"), message: L("新的备注名"), placeholder: p.name, initial: p.name),
                  name != p.name,
                  let i = self.profiles.firstIndex(where: { $0.id == p.id }) else { return }
            self.profiles[i].name = name
            self.persist()
            // 普通分身改名要更新程序坞显示名；隐私分身只在角标首字变化时才需要重建
            let updated = self.profiles[i]
            guard !updated.isPrivacy || updated.initial != p.initial else { return }
            self.rebuild([updated], title: L("正在更新「%@」…", name))
        }
    }

    func delete(_ p: Profile) {
        unlock { [weak self] in
            guard let self else { return }
            let a = NSAlert()
            a.messageText = L("删除分身「%@」？", p.name)
            a.informativeText = L("分身 App 会被删除。勾选下面的选项会同时删除这个账号在电脑上的聊天记录，无法恢复。")
            a.alertStyle = .warning
            let box = NSButton(checkboxWithTitle: L("同时删除聊天记录和配置"), target: nil, action: nil)
            a.accessoryView = box
            a.addButton(withTitle: L("删除"))
            a.addButton(withTitle: L("取消"))
            NSApp.activate(ignoringOtherApps: true)
            guard a.runModal() == .alertFirstButtonReturn else { return }
            let removeData = box.state == .on
            let wasRunning = self.isRunning(p)
            if wasRunning { self.quit(p) }
            self.background(L("正在删除「%@」…", p.name)) { _ in
                try Self.waitForExit(wasRunning ? [p.bundleID] : [])
                try CloneBuilder.removeApp(p)
                return removeData ? CloneBuilder.removeData(p) : []
            } done: { result in
                switch result {
                case let .success(failed):
                    self.profiles.removeAll { $0.id == p.id }
                    self.persist()
                    if !failed.isEmpty {
                        self.alert(L("部分数据没删掉"),
                                   L("系统不允许删除下面的目录，可以在访达里手动删除：") + "\n\n" + failed.joined(separator: "\n"))
                    }
                case let .failure(e):
                    self.alert(L("操作失败"), e.localizedDescription)
                }
            }
        }
    }

    // MARK: - 开机启动

    var launchAtLogin: Bool { SMAppService.mainApp.status == .enabled }

    func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            alert(L("设置开机启动失败"), error.localizedDescription)
        }
        objectWillChange.send()
    }

    // MARK: - 更新

    func checkForUpdates(manual: Bool) {
        if !manual, let last = defaults.object(forKey: "lastUpdateCheck") as? Date, Date().timeIntervalSince(last) < 86400 {
            return
        }
        defaults.set(Date(), forKey: "lastUpdateCheck")
        Task {
            do {
                let r = try await UpdateChecker.check(current: version)
                self.update = r
                guard manual else { return }
                if let r {
                    self.offerUpdate(r)
                } else {
                    self.alert(L("已经是最新版本"), L("当前版本 %@", self.version))
                }
            } catch {
                if manual { self.alert(L("检查更新失败"), error.localizedDescription) }
            }
        }
    }

    func offerUpdate(_ r: UpdateChecker.Release) {
        let a = NSAlert()
        a.messageText = L("发现新版本 %@", r.version)
        a.informativeText = r.notes.isEmpty ? L("当前版本 %@", version) : String(r.notes.prefix(600))
        a.addButton(withTitle: L("去下载"))
        a.addButton(withTitle: L("以后再说"))
        NSApp.activate(ignoringOtherApps: true)
        if a.runModal() == .alertFirstButtonReturn { NSWorkspace.shared.open(r.url) }
    }

    // MARK: - 支持作者

    /// 用满 30 天提醒一次，只提醒一次
    private func checkDonationReminder() {
        guard !defaults.bool(forKey: "donationPrompted"),
              let first = defaults.object(forKey: "firstLaunch") as? Date,
              Date().timeIntervalSince(first) > 30 * 86400 else { return }
        defaults.set(true, forKey: "donationPending")
    }

    /// 创建第 2 个分身后提醒一次，只提醒一次
    private func promptDonationOnce() {
        guard !defaults.bool(forKey: "donationPrompted") else { return }
        defaults.set(true, forKey: "donationPending")
    }

    /// 主窗口打开时调用：有待显示的提醒就弹出来
    func showPendingDonation() {
        guard sheet == nil, defaults.bool(forKey: "donationPending"), !defaults.bool(forKey: "donationPrompted") else { return }
        defaults.set(false, forKey: "donationPending")
        defaults.set(true, forKey: "donationPrompted")
        sheet = .donation
    }

    // MARK: - 退出

    func quitManager() {
        // 普通分身不受影响；隐私分身失去保护，一起退出
        let exposed = profiles.filter { $0.isPrivacy && isRunning($0) }
        if !exposed.isEmpty {
            let a = NSAlert()
            a.messageText = L("退出 WeChatManager？")
            a.informativeText = L("退出后隐私分身不再受保护，正在运行的 %d 个隐私分身会一起退出。普通分身和原版微信不受影响。", exposed.count)
            a.addButton(withTitle: L("退出"))
            a.addButton(withTitle: L("取消"))
            NSApp.activate(ignoringOtherApps: true)
            guard a.runModal() == .alertFirstButtonReturn else { return }
            exposed.forEach(quit)
        }
        NSApp.terminate(nil)
    }

    // MARK: - 工具

    private func persist() {
        do { try ProfileStore.save(profiles) } catch { alert(L("保存配置失败"), error.localizedDescription) }
    }

    /// 在后台线程执行耗时操作。work 收到一个 report 函数，用来报告当前步骤
    private func background<T>(_ title: String,
                               _ work: @escaping (_ report: @escaping (Int) -> Void) throws -> T,
                               done: @escaping (Result<T, Error>) -> Void) {
        guard job == nil else { alert(L("请稍等"), L("%@ 还没完成", job!.title)); return }
        job = Job(title: title)
        let report: (Int) -> Void = { step in
            DispatchQueue.main.async { self.job?.step = step }
        }
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result { try work(report) }
            DispatchQueue.main.async {
                self.job = nil
                done(result)
            }
        }
    }

    /// 等分身进程退出，最多 15 秒
    nonisolated private static func waitForExit(_ bundleIDs: [String]) throws {
        let deadline = Date().addingTimeInterval(15)
        while bundleIDs.contains(where: { !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty }) {
            if Date() > deadline { throw CloneError.message(L("分身没有正常退出，请手动退出后重试")) }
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
        a.addButton(withTitle: L("确定"))
        a.addButton(withTitle: L("取消"))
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
