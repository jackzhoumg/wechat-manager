import AppKit

struct Profile: Codable, Identifiable, Equatable {
    var id: Int                 // 序号，决定 BundleID 和目录名，创建后不变
    var name: String            // 备注名
    var colorHex: String        // 图标角标颜色
    var builtVersion: String    // 构建时原版微信的版本
    var layout: Int?            // 构建时的分身格式版本，低于 CloneBuilder.layout 就需要重建
    var privacy: Bool?          // 隐私分身：不显示程序坞图标，锁定时隐藏。缺省为普通分身
    var autoStart: Bool?        // WeChatManager 启动时自动打开这个分身

    /// 隐私分身。普通分身在程序坞和访达里正常显示备注名，不受锁定影响
    var isPrivacy: Bool { privacy ?? false }
    var startsAutomatically: Bool { autoStart ?? false }

    var bundleID: String { "com.tencent.xinWeChatWM\(id)" }
    var appURL: URL { Paths.clones.appendingPathComponent("WeChat-\(id).app") }

    /// 头像上显示的字：名字以字母或数字结尾取最后一个，否则取第一个
    /// 角标上的字：一般取第一个字（"jack" → J，"工作号" → 工）。
    /// 名字是"中文 + 单个字母 / 数字"或"… + 空格 + 单个字母 / 数字"时取结尾那个（"小号 A" → A，"账号2" → 2），
    /// 因为这类名字的区别就在结尾。
    var initial: String {
        let chars = Array(name.trimmingCharacters(in: .whitespaces))
        guard let first = chars.first, let last = chars.last else { return "?" }
        let isTag = { (c: Character) in c.isASCII && (c.isLetter || c.isNumber) }
        if chars.count >= 2, isTag(last) {
            let prev = chars[chars.count - 2]
            if prev == " " || !prev.isASCII { return String(last).uppercased() }
        }
        return String(first).uppercased()
    }

    var color: NSColor { NSColor(hex: colorHex) ?? .systemBlue }

    /// 原版微信升级了，或者分身格式变了，都需要重建
    func needsRebuild(originalVersion: String?) -> Bool {
        (layout ?? 1) < CloneBuilder.layout || (originalVersion != nil && builtVersion != originalVersion)
    }

    static let palette = ["#FF9500", "#AF52DE", "#007AFF", "#FF3B30", "#5AC8FA", "#34C759", "#FF2D55"]
}

enum ProfileStore {
    static func load(from url: URL = Paths.profiles) -> [Profile] {
        guard let data = try? Data(contentsOf: url),
              let list = try? JSONDecoder().decode([Profile].self, from: data) else { return [] }
        return list.sorted { $0.id < $1.id }
    }

    static func save(_ list: [Profile], to url: URL = Paths.profiles) throws {
        if url == Paths.profiles { try Paths.ensureDirs() }
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try enc.encode(list).write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}

extension NSColor {
    convenience init?(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("#") { s.removeFirst() }
        guard s.count == 6, let v = UInt32(s, radix: 16) else { return nil }
        self.init(srgbRed: CGFloat((v >> 16) & 0xFF) / 255,
                  green: CGFloat((v >> 8) & 0xFF) / 255,
                  blue: CGFloat(v & 0xFF) / 255, alpha: 1)
    }
}
