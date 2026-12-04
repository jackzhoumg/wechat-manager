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
        ("小号 A", "A"),      // 以字母结尾取最后一个
        ("小号 b", "B"),      // 转大写
        ("账号2", "2"),       // 以数字结尾取最后一个
        ("客服号", "客"),      // 中文取第一个
        ("工作号", "工"),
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
    @Test func patchSetsBundleIDHidesDockIconAndKeepsOtherKeys() throws {
        let fm = FileManager.default
        let app = fm.temporaryDirectory.appendingPathComponent("wm-test-\(UUID().uuidString).app")
        let contents = app.appendingPathComponent("Contents")
        try fm.createDirectory(at: contents, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: app) }

        let original: [String: Any] = [
            "CFBundleIdentifier": "com.tencent.xinWeChat",
            "CFBundleIconName": "AppIcon",
            "CFBundleShortVersionString": "4.1.15",
            "CFBundleExecutable": "WeChat",
        ]
        let plist = contents.appendingPathComponent("Info.plist")
        try PropertyListSerialization.data(fromPropertyList: original, format: .binary, options: 0).write(to: plist)

        try CloneBuilder.patchInfoPlist(in: app, bundleID: "com.tencent.xinWeChatWM5")

        var format = PropertyListSerialization.PropertyListFormat.xml
        let out = try #require(
            PropertyListSerialization.propertyList(from: Data(contentsOf: plist), format: &format) as? [String: Any])
        #expect(format == .binary)                                   // 保持原格式
        #expect(out["CFBundleIdentifier"] as? String == "com.tencent.xinWeChatWM5")
        #expect(out["LSUIElement"] as? Bool == true)
        #expect(out["CFBundleIconName"] == nil)                      // 让替换后的 icns 生效
        #expect(out["CFBundleIconFile"] as? String == "AppIcon")
        #expect(out["CFBundleShortVersionString"] as? String == "4.1.15")
        #expect(out["CFBundleExecutable"] as? String == "WeChat")
        #expect(Paths.appVersion(at: app) == "4.1.15")
    }
}
