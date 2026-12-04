import Foundation

/// 检查 GitHub Releases 上有没有新版本。只读一个公开接口，不上传任何信息。
enum UpdateChecker {
    static let repo = "jackzhoumg/wechat-manager"
    static let releasesPage = URL(string: "https://github.com/\(repo)/releases/latest")!

    struct Release: Equatable {
        let version: String
        let url: URL
        let notes: String
    }

    /// 返回比 current 更新的版本；没有新版本或者还没有发布过返回 nil
    static func check(current: String) async throws -> Release? {
        var req = URLRequest(url: URL(string: "https://api.github.com/repos/\(repo)/releases/latest")!)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        req.timeoutInterval = 15
        let (data, resp) = try await URLSession.shared.data(for: req)
        if (resp as? HTTPURLResponse)?.statusCode == 404 { return nil }  // 还没有发布过
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = json["tag_name"] as? String else { return nil }
        let latest = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        guard isNewer(latest, than: current) else { return nil }
        let page = (json["html_url"] as? String).flatMap(URL.init(string:)) ?? releasesPage
        return Release(version: latest, url: page, notes: json["body"] as? String ?? "")
    }

    /// 按数字逐段比较版本号：0.10.0 > 0.9.9；dev 版本永远不提示
    static func isNewer(_ a: String, than b: String) -> Bool {
        func parts(_ s: String) -> [Int]? {
            let p = s.split(separator: ".").map { Int($0) }
            return p.contains(nil) ? nil : p.compactMap { $0 }
        }
        guard let x = parts(a), let y = parts(b) else { return false }
        for i in 0..<max(x.count, y.count) {
            let l = i < x.count ? x[i] : 0, r = i < y.count ? y[i] : 0
            if l != r { return l > r }
        }
        return false
    }
}
