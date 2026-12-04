import AppKit
import Testing
@testable import WeChatManager

@Suite struct ProfileTests {
    private func profile(_ name: String, id: Int = 3, built: String = "4.1.15", layout: Int? = CloneBuilder.layout) -> Profile {
        Profile(id: id, name: name, colorHex: "#FF9500", builtVersion: built, layout: layout)
    }

    @Test func bundleIDAndPathUseTheID() {
        let p = profile("小号", id: 7)
        #expect(p.bundleID == "com.tencent.xinWeChatWM7")
        #expect(p.appURL.lastPathComponent == "WeChat-7.app")
        #expect(p.appURL.deletingLastPathComponent() == Paths.clones)
    }

    @Test(arguments: [
        ("小号 A", "A"),      // "… 空格 + 单个字母"取结尾
        ("小号 b", "B"),      // 转大写
        ("账号2", "2"),       // "中文 + 单个数字"取结尾
        ("客服号", "客"),      // 中文取第一个
        ("工作号", "工"),
        ("jack", "J"),        // 英文名取第一个字母，不是最后一个
        ("Work2", "W"),       // 英文 + 数字也取第一个
        ("  小号 C ", "C"),   // 首尾空格不算
    ])
    func initial(name: String, expected: String) {
        #expect(profile(name).initial == expected)
    }

    @Test func emptyNameInitial() {
        #expect(profile("").initial == "?")
    }

    @Test func rebuildWhenOriginalVersionChanges() {
        let p = profile("A", built: "4.1.15")
        #expect(!p.needsRebuild(originalVersion: "4.1.15"))
        #expect(p.needsRebuild(originalVersion: "4.1.16"))
        // 读不到原版版本（比如原版被删了）时不提示重建
        #expect(!p.needsRebuild(originalVersion: nil))
    }

    @Test func rebuildWhenLayoutIsOld() {
        #expect(profile("A", layout: nil).needsRebuild(originalVersion: "4.1.15"))
        #expect(profile("A", layout: CloneBuilder.layout - 1).needsRebuild(originalVersion: nil))
    }

    @Test func storeRoundTrip() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("wm-test-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let list = [profile("B", id: 2), profile("A", id: 1, layout: nil)]
        try ProfileStore.save(list, to: url)
        let loaded = ProfileStore.load(from: url)
        #expect(loaded.map(\.id) == [1, 2])           // 按 id 排序
        #expect(loaded[0].layout == nil)              // 旧格式字段缺省时能读
        let perms = try FileManager.default.attributesOfItem(atPath: url.path)[.posixPermissions] as? Int
        #expect(perms == 0o600)
    }

    @Test func loadMissingFileGivesEmptyList() {
        #expect(ProfileStore.load(from: URL(fileURLWithPath: "/nonexistent/profiles.json")).isEmpty)
    }
}

@Suite struct ColorTests {
    @Test func parsesHex() throws {
        let c = try #require(NSColor(hex: "#FF9500"))
        #expect(abs(c.redComponent - 1) < 0.001)
        #expect(abs(c.greenComponent - 149.0 / 255) < 0.001)
        #expect(c.blueComponent == 0)
        #expect(NSColor(hex: "34C759") != nil)
    }

    @Test(arguments: ["", "#FFF", "#GGGGGG", "#1234567"])
    func rejectsInvalid(_ s: String) {
        #expect(NSColor(hex: s) == nil)
    }
}

@Suite struct InfoPlistTests {
    private func makeBundle() throws -> URL {
        let fm = FileManager.default
        let app = fm.temporaryDirectory.appendingPathComponent("wm-test-\(UUID().uuidString).app")
        let contents = app.appendingPathComponent("Contents")
        try fm.createDirectory(at: contents, withIntermediateDirectories: true)
        // 两个本地化目录，模拟微信真实的 UTF-16 OpenStep 文本格式（.binary 读得了写不回，会触发 bug）
        for l in ["zh-Hans", "en"] {
            let lproj = contents.appendingPathComponent("Resources/\(l).lproj")
            try fm.createDirectory(at: lproj, withIntermediateDirectories: true)
            let text = "\"CFBundleDisplayName\" = \"微信\";\n\"CFBundleName\" = \"微信\";\n"
            try text.data(using: .utf16)!.write(to: lproj.appendingPathComponent("InfoPlist.strings"))
        }
        let original: [String: Any] = [
            "CFBundleIdentifier": "com.tencent.xinWeChat",
            "CFBundleIconName": "AppIcon",
            "CFBundleDisplayName": "WeChat",
            "CFBundleShortVersionString": "4.1.15",
            "CFBundleExecutable": "WeChat",
        ]
        try PropertyListSerialization.data(fromPropertyList: original, format: .binary, options: 0)
            .write(to: contents.appendingPathComponent("Info.plist"))
        return app
    }

    private func read(_ url: URL) throws -> [String: Any] {
        var format = PropertyListSerialization.PropertyListFormat.xml
        return try #require(
            PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: &format) as? [String: Any])
    }

    @Test func privacyCloneHidesDockIconAndSetsDisplayName() throws {
        let app = try makeBundle()
        defer { try? FileManager.default.removeItem(at: app) }
        try CloneBuilder.patchInfoPlist(in: app, bundleID: "com.tencent.xinWeChatWM5", displayName: "小号A", hidden: true)

        let out = try read(app.appendingPathComponent("Contents/Info.plist"))
        #expect(out["CFBundleIdentifier"] as? String == "com.tencent.xinWeChatWM5")
        #expect(out["LSUIElement"] as? Bool == true)
        #expect(out["CFBundleDisplayName"] as? String == "小号A")
        #expect(out["CFBundleIconName"] == nil)              // 让替换后的 icns 生效
        #expect(out["CFBundleShortVersionString"] as? String == "4.1.15")
        // 本地化显示名也被覆盖
        for l in ["zh-Hans", "en"] {
            let s = try read(app.appendingPathComponent("Contents/Resources/\(l).lproj/InfoPlist.strings"))
            #expect(s["CFBundleDisplayName"] as? String == "小号A")
        }
    }

    @Test func normalCloneShowsInDock() throws {
        let app = try makeBundle()
        defer { try? FileManager.default.removeItem(at: app) }
        try CloneBuilder.patchInfoPlist(in: app, bundleID: "com.tencent.xinWeChatWM6", displayName: "工作号", hidden: false)

        let out = try read(app.appendingPathComponent("Contents/Info.plist"))
        #expect(out["LSUIElement"] == nil)                   // 普通分身显示在程序坞
        #expect(out["CFBundleDisplayName"] as? String == "工作号")
        #expect(Paths.appVersion(at: app) == "4.1.15")
    }
}

@Suite struct PrivacyFlagTests {
    @Test func defaultProfileIsNotPrivacy() {
        let p = Profile(id: 3, name: "C", colorHex: "#FF9500", builtVersion: "", layout: 3, privacy: nil)
        #expect(!p.isPrivacy)                    // 缺省是普通分身
        #expect(!p.startsAutomatically)
    }
}

@Suite struct LocalizationTests {
    /// 源码目录：Tests/WeChatManagerTests/ → ../../Sources/WeChatManager
    private var sourceDir: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../../Sources/WeChatManager").standardized
    }

    @Test func everyStringHasEnglish() throws {
        let files = try FileManager.default.contentsOfDirectory(at: sourceDir, includingPropertiesForKeys: nil)
            .filter { $0.pathExtension == "swift" && $0.lastPathComponent != "English.swift" }
        #expect(!files.isEmpty)
        let pattern = try NSRegularExpression(pattern: #"\bL\(\s*"((?:[^"\\]|\\.)*)""#)
        var missing: [String] = []
        for f in files {
            for line in try String(contentsOf: f, encoding: .utf8).components(separatedBy: "\n")
            where !line.trimmingCharacters(in: .whitespaces).hasPrefix("//") {
                let ns = line as NSString
                for m in pattern.matches(in: line, range: NSRange(location: 0, length: ns.length)) {
                    let key = ns.substring(with: m.range(at: 1)).replacingOccurrences(of: #"\""#, with: "\"")
                    if English.table[key] == nil { missing.append("\(f.lastPathComponent): \(key)") }
                }
            }
        }
        for step in CloneBuilder.steps where English.table[step] == nil { missing.append("steps: \(step)") }
        #expect(missing.isEmpty, "缺少英文翻译，运行 python3 scripts/gen_l10n.py：\(missing)")
    }

    @Test func placeholdersMatch() {
        // 中英文的 %@ / %d 个数必须一致，否则 String(format:) 会崩溃
        func count(_ s: String, _ token: String) -> Int { s.components(separatedBy: token).count - 1 }
        for (zh, en) in English.table {
            #expect(count(zh, "%@") == count(en, "%@"), "\(zh)")
            #expect(count(zh, "%d") == count(en, "%d"), "\(zh)")
        }
    }

    @Test func switchesLanguage() {
        let saved = L10n.language
        defer { L10n.language = saved }
        L10n.language = .en
        #expect(L("新建分身") == "New Clone")
        #expect(L("小号 %d", 3) == "Account 3")
        L10n.language = .zh
        #expect(L("新建分身") == "新建分身")
        #expect(L("小号 %d", 3) == "小号 3")
    }
}

@Suite struct UpdateCheckerTests {
    @Test(arguments: [
        ("0.2.0", "0.1.0", true),
        ("0.10.0", "0.9.9", true),     // 按数字比较，不按字符串
        ("1.0", "0.9.9", true),
        ("0.2.0", "0.2.0", false),
        ("0.2", "0.2.0", false),       // 位数不同但相等
        ("0.1.9", "0.2.0", false),
        ("0.3.0", "dev", false),       // 开发版不提示
        ("abc", "0.1.0", false),
    ])
    func compare(a: String, b: String, newer: Bool) {
        #expect(UpdateChecker.isNewer(a, than: b) == newer)
    }
}


@Suite struct AppStoreReplacementTests {
    private func makeApp(bundleID: String, receipt: Bool) throws -> URL {
        let fm = FileManager.default
        let app = fm.temporaryDirectory.appendingPathComponent("wm-test-\(UUID().uuidString).app")
        let contents = app.appendingPathComponent("Contents")
        try fm.createDirectory(at: contents, withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": bundleID], format: .binary, options: 0)
            .write(to: contents.appendingPathComponent("Info.plist"))
        if receipt {
            let r = contents.appendingPathComponent("_MASReceipt")
            try fm.createDirectory(at: r, withIntermediateDirectories: true)
            try Data("x".utf8).write(to: r.appendingPathComponent("receipt"))
        }
        return app
    }

    @Test func stripsAppStoreReceipt() throws {
        // 带着收据的分身会被 App Store 当成旧版微信"更新"掉
        let app = try makeApp(bundleID: "com.tencent.xinWeChatWM1", receipt: true)
        defer { try? FileManager.default.removeItem(at: app) }
        CloneBuilder.stripAppStoreReceipt(in: app)
        #expect(!FileManager.default.fileExists(atPath: app.appendingPathComponent("Contents/_MASReceipt").path))
        #expect(FileManager.default.fileExists(atPath: app.appendingPathComponent("Contents/Info.plist").path))
    }

    @Test func detectsReplacedAndMissingClones() throws {
        let ok = try makeApp(bundleID: "com.tencent.xinWeChatWM1", receipt: false)
        let replaced = try makeApp(bundleID: "com.tencent.xinWeChat", receipt: true)   // 被更新成了原版
        defer { [ok, replaced].forEach { try? FileManager.default.removeItem(at: $0) } }
        #expect(CloneBuilder.health(appURL: ok, bundleID: "com.tencent.xinWeChatWM1") == .ok)
        #expect(CloneBuilder.health(appURL: replaced, bundleID: "com.tencent.xinWeChatWM1") == .replaced)
        #expect(CloneBuilder.health(appURL: URL(fileURLWithPath: "/nonexistent/WeChat-9.app"),
                                    bundleID: "com.tencent.xinWeChatWM9") == .missing)
    }

    @Test(arguments: ["/Applications/WeChat.app", "/tmp", NSHomeDirectory(),
                      Paths.clones.path, Paths.clones.path + "/../profiles.json"])
    func refusesToDeleteOutsideClones(_ path: String) {
        // 提权删除前必须确认目标在 Clones 目录里，任何其他路径都拒绝
        #expect(throws: CloneError.self) { try CloneBuilder.removeTree(URL(fileURLWithPath: path)) }
    }

    @Test func newClonesNeedRebuildForReceiptFix() {
        // 旧格式（还带着收据）的分身会提示重建
        let old = Profile(id: 1, name: "A", colorHex: "#FF9500", builtVersion: "4.1.15", layout: 3, privacy: true)
        #expect(old.needsRebuild(originalVersion: "4.1.15"))
    }
}
