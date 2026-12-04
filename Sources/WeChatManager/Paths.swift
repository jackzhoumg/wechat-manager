import Foundation

enum Paths {
    static let fm = FileManager.default

    /// 原版微信，只读，不做任何修改
    static let originalApp = URL(fileURLWithPath: "/Applications/WeChat.app")

    /// ~/Library/Application Support/WeChatManager
    static let support: URL = {
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("WeChatManager", isDirectory: true)
    }()

    static let clones = support.appendingPathComponent("Clones", isDirectory: true)
    static let profiles = support.appendingPathComponent("profiles.json")
    static let signingKeychain = support.appendingPathComponent("signing.keychain-db")
    static let signingPassword = support.appendingPathComponent(".signing-pass")

    static func ensureDirs() throws {
        for dir in [support, clones] {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true,
                                   attributes: [.posixPermissions: 0o700])
        }
        // 不让 Spotlight 索引分身
        let marker = clones.appendingPathComponent(".metadata_never_index")
        if !fm.fileExists(atPath: marker.path) {
            fm.createFile(atPath: marker.path, contents: nil)
        }
    }

    static func container(for bundleID: String) -> URL {
        fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Containers/\(bundleID)")
    }

    static func preferences(for bundleID: String) -> URL {
        fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Preferences/\(bundleID).plist")
    }

    static func appVersion(at app: URL) -> String? {
        let plist = app.appendingPathComponent("Contents/Info.plist")
        guard let dict = NSDictionary(contentsOf: plist) else { return nil }
        return dict["CFBundleShortVersionString"] as? String
    }
}
