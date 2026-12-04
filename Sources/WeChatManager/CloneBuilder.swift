import AppKit

enum CloneError: LocalizedError {
    case originalMissing
    case message(String)

    var errorDescription: String? {
        switch self {
        case .originalMissing: return L("没有找到 /Applications/WeChat.app")
        case let .message(m): return m
        }
    }
}

/// 创建 / 重建 / 删除分身。都是耗时操作，调用方放到后台线程执行。
enum CloneBuilder {
    static let fm = FileManager.default

    /// 分身格式版本。改了分身的构建方式就加 1，已有分身会提示重建
    /// 4：去掉 App Store 收据 _MASReceipt。带着它，App Store 会把分身当成一份旧版微信，
    ///    以 root 身份"更新"成官方原版，分身就被替换掉了（BundleID 变回原版，文件归 root）。
    static let layout = 4

    /// 分身文件的状态
    enum Health: Equatable {
        case ok
        case missing    // 分身 App 不见了（被手动删了）
        case replaced   // 被替换成了别的 App（比如被 App Store 更新成了原版微信）
    }

    /// 只读 Info.plist，很便宜，可以在打开菜单 / 窗口时调用
    static func health(appURL: URL, bundleID: String) -> Health {
        let plist = appURL.appendingPathComponent("Contents/Info.plist")
        guard let dict = NSDictionary(contentsOf: plist) else { return .missing }
        return (dict["CFBundleIdentifier"] as? String) == bundleID ? .ok : .replaced
    }

    /// 去掉 App Store 收据，App Store 就不会再把分身当成可以更新的微信
    static func stripAppStoreReceipt(in app: URL) {
        try? fm.removeItem(at: app.appendingPathComponent("Contents/_MASReceipt"))
    }

    /// 创建分身的步骤，界面上逐个打勾
    static let steps = ["复制微信", "修改配置", "生成图标", "签名"]

    /// 复制原版 → 改 BundleID → 换图标 → 签名。已存在的分身 App 会被替换，数据目录不动。
    /// 在临时目录里做完全部步骤，最后才替换旧分身：任何一步失败，旧分身都原样保留。
    /// progress 在后台线程回调，参数是正在进行的步骤序号。
    static func build(_ profile: Profile, progress: ((Int) -> Void)? = nil) throws -> String {
        guard fm.fileExists(atPath: Paths.originalApp.path),
              let version = Paths.appVersion(at: Paths.originalApp) else { throw CloneError.originalMissing }
        try Paths.ensureDirs()

        let dst = profile.appURL
        let staging = Paths.clones.appendingPathComponent(".staging-\(profile.id).app")
        try? fm.removeItem(at: staging)
        defer { try? fm.removeItem(at: staging) }

        // APFS 上 copyItem 走 clonefile，几乎不占额外空间
        progress?(0)
        try fm.copyItem(at: Paths.originalApp, to: staging)
        // 去掉分享扩展和文件提供程序扩展，避免和原版微信的扩展重复注册
        try? fm.removeItem(at: staging.appendingPathComponent("Contents/PlugIns"))
        stripAppStoreReceipt(in: staging)

        progress?(1)
        try patchInfoPlist(in: staging, bundleID: profile.bundleID,
                           displayName: profile.name, hidden: profile.isPrivacy)
        progress?(2)
        try writeBadgedIcon(in: staging, profile: profile)
        progress?(3)
        try SigningIdentity.sign(staging)

        if fm.fileExists(atPath: dst.path) { try removeTree(dst) }
        try fm.moveItem(at: staging, to: dst)
        LSRegisterURL(dst as CFURL, true)
        progress?(steps.count)
        return version
    }

    static func removeApp(_ profile: Profile) throws {
        if fm.fileExists(atPath: profile.appURL.path) {
            try removeTree(profile.appURL)
        }
    }

    /// 删除 Clones 目录下的一个分身。普通权限删不掉时（比如被 App Store 改成了 root 所有），
    /// 弹出系统的管理员密码框再删。只允许删 Clones 目录里面的东西，防止误删。
    static func removeTree(_ url: URL) throws {
        let target = url.standardizedFileURL.path
        let base = Paths.clones.standardizedFileURL.path + "/"
        guard target.hasPrefix(base), target.count > base.count, !target.contains("/../") else {
            throw CloneError.message(L("拒绝删除分身目录以外的文件：%@", target))
        }
        do {
            try fm.removeItem(at: url)
        } catch {
            guard fm.fileExists(atPath: target) else { return }
            // 路径放进 AppleScript 字符串前转义 \ 和 "，再用 quoted form 交给 shell
            let escaped = target.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
            let script = "do shell script \"/bin/rm -rf \" & quoted form of \"\(escaped)\" with prompt \"\(L("WeChatManager 需要管理员权限来删除旧的分身文件。"))\" with administrator privileges"
            do {
                try run("/usr/bin/osascript", ["-e", script])
            } catch {
                throw CloneError.message(L("没有权限删除 %@。可以在终端执行下面的命令后重试：", target) + "\n\nsudo rm -rf '" + target + "'")
            }
            if fm.fileExists(atPath: target) {
                throw CloneError.message(L("没有权限删除 %@。可以在终端执行下面的命令后重试：", target) + "\n\nsudo rm -rf '" + target + "'")
            }
        }
    }

    /// 删除聊天记录和配置。删不掉的路径返回给调用方提示用户。
    static func removeData(_ profile: Profile) -> [String] {
        var failed: [String] = []
        for url in [Paths.container(for: profile.bundleID), Paths.preferences(for: profile.bundleID)]
        where fm.fileExists(atPath: url.path) {
            do { try fm.removeItem(at: url) } catch { failed.append(url.path) }
        }
        return failed
    }

    // MARK: - 内部

    static func patchInfoPlist(in app: URL, bundleID: String, displayName: String, hidden: Bool) throws {
        let url = app.appendingPathComponent("Contents/Info.plist")
        let data = try Data(contentsOf: url)
        var format = PropertyListSerialization.PropertyListFormat.xml
        guard var dict = try PropertyListSerialization.propertyList(from: data, format: &format) as? [String: Any] else {
            throw CloneError.message(L("Info.plist 格式不对"))
        }
        dict["CFBundleIdentifier"] = bundleID
        // 删掉 CFBundleIconName，让系统使用我们替换后的 AppIcon.icns，而不是 Assets.car 里的原图标
        dict.removeValue(forKey: "CFBundleIconName")
        dict["CFBundleIconFile"] = "AppIcon"
        dict["CFBundleDisplayName"] = displayName
        dict["CFBundleName"] = displayName
        // 隐私分身不在程序坞和 ⌘Tab 里显示；普通分身正常显示，用自定义显示名
        if hidden { dict["LSUIElement"] = true } else { dict.removeValue(forKey: "LSUIElement") }
        let out = try PropertyListSerialization.data(fromPropertyList: dict, format: format, options: 0)
        try out.write(to: url, options: .atomic)

        // 微信各语言的本地化显示名会覆盖 Info.plist，逐个改掉
        try overrideLocalizedName(in: app, displayName: displayName)
    }

    /// 覆盖 Resources/*.lproj/InfoPlist.strings 里的显示名，否则程序坞和访达仍显示"微信"
    private static func overrideLocalizedName(in app: URL, displayName: String) throws {
        let resources = app.appendingPathComponent("Contents/Resources")
        guard let entries = try? fm.contentsOfDirectory(at: resources, includingPropertiesForKeys: nil) else { return }
        for lproj in entries where lproj.pathExtension == "lproj" {
            let strings = lproj.appendingPathComponent("InfoPlist.strings")
            guard let data = try? Data(contentsOf: strings) else { continue }
            // 微信的 .strings 是 UTF-16 的 OpenStep 文本格式，PropertyListSerialization 能读、不能写。
            // 读出来后统一写成二进制 plist，系统照样能识别本地化显示名。
            var readFormat = PropertyListSerialization.PropertyListFormat.binary
            guard var dict = try? PropertyListSerialization.propertyList(from: data, format: &readFormat) as? [String: Any]
            else { continue }
            dict["CFBundleDisplayName"] = displayName
            dict["CFBundleName"] = displayName
            let out = try PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0)
            try out.write(to: strings, options: .atomic)
        }
    }

    /// 在原图标右下角画一个彩色圆形角标，标上备注名的首字
    private static func writeBadgedIcon(in app: URL, profile: Profile) throws {
        let icns = app.appendingPathComponent("Contents/Resources/AppIcon.icns")
        guard let base = NSImage(contentsOf: icns) else { return }  // 换不了图标不影响使用

        let iconset = fm.temporaryDirectory.appendingPathComponent("wm-\(profile.id)-\(UUID().uuidString).iconset")
        try fm.createDirectory(at: iconset, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: iconset) }

        for size in [16, 32, 128, 256, 512] {
            for scale in [1, 2] {
                let px = size * scale
                let name = scale == 1 ? "icon_\(size)x\(size).png" : "icon_\(size)x\(size)@2x.png"
                guard let png = render(base: base, pixels: px, profile: profile) else { continue }
                try png.write(to: iconset.appendingPathComponent(name))
            }
        }
        // iconutil 会直接覆盖克隆出来的 AppIcon.icns（APFS 克隆文件写入时才分离，不影响原版）
        try? fm.removeItem(at: icns)
        try run("/usr/bin/iconutil", ["-c", "icns", iconset.path, "-o", icns.path])
    }

    private static func render(base: NSImage, pixels: Int, profile: Profile) -> Data? {
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                                         bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                         colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        rep.size = NSSize(width: pixels, height: pixels)
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

        let s = CGFloat(pixels)
        base.draw(in: NSRect(x: 0, y: 0, width: s, height: s))

        let d = s * 0.46
        let badge = NSRect(x: s - d - s * 0.04, y: s * 0.04, width: d, height: d)
        let path = NSBezierPath(ovalIn: badge)
        profile.color.setFill()
        path.fill()
        NSColor.white.setStroke()
        path.lineWidth = max(1, s * 0.025)
        path.stroke()

        let font = NSFont.systemFont(ofSize: d * 0.55, weight: .bold)
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.white]
        let text = NSAttributedString(string: profile.initial, attributes: attrs)
        let ts = text.size()
        text.draw(at: NSPoint(x: badge.midX - ts.width / 2, y: badge.midY - ts.height / 2))

        return rep.representation(using: .png, properties: [:])
    }
}
