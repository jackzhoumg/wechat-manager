import Foundation

/// 固定的自签名代码签名证书。
///
/// 所有分身都用同一张证书签名，签名的"指定要求"是
/// `identifier <BundleID> and certificate leaf = <证书哈希>`，重建分身后保持不变，
/// 系统会把重建后的分身当成同一个 App，数据目录和登录状态不受影响。
///
/// 证书放在单独的钥匙串文件里（不加入系统钥匙串搜索列表），不影响登录钥匙串。
enum SigningIdentity {
    static let commonName = "WeChatManager Clone Signing"

    static func ensure() throws {
        try Paths.ensureDirs()
        let fm = FileManager.default
        if fm.fileExists(atPath: Paths.signingKeychain.path),
           fm.fileExists(atPath: Paths.signingPassword.path) {
            return
        }
        try? fm.removeItem(at: Paths.signingKeychain)

        let password = randomPassword()
        let tmp = fm.temporaryDirectory.appendingPathComponent("wm-cert-\(UUID().uuidString)")
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        defer { try? fm.removeItem(at: tmp) }

        let cnf = tmp.appendingPathComponent("c.cnf")
        let key = tmp.appendingPathComponent("k.pem")
        let cert = tmp.appendingPathComponent("c.pem")
        let p12 = tmp.appendingPathComponent("i.p12")
        try """
        [req]
        distinguished_name=dn
        prompt=no
        x509_extensions=ext
        [dn]
        CN=\(commonName)
        [ext]
        basicConstraints=critical,CA:false
        keyUsage=critical,digitalSignature
        extendedKeyUsage=critical,codeSigning
        """.write(to: cnf, atomically: true, encoding: .utf8)

        // 系统自带 LibreSSL 导出的 p12 能被 security 直接导入
        let openssl = "/usr/bin/openssl"
        try run(openssl, ["req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "36500",
                          "-keyout", key.path, "-out", cert.path, "-config", cnf.path])
        try run(openssl, ["pkcs12", "-export", "-inkey", key.path, "-in", cert.path,
                          "-out", p12.path, "-name", commonName, "-passout", "pass:\(password)"])

        let kc = Paths.signingKeychain.path
        let security = "/usr/bin/security"
        try run(security, ["create-keychain", "-p", password, kc])
        try run(security, ["set-keychain-settings", kc])  // 不自动锁定
        try run(security, ["unlock-keychain", "-p", password, kc])
        try run(security, ["import", p12.path, "-k", kc, "-P", password, "-T", "/usr/bin/codesign"])
        try run(security, ["set-key-partition-list", "-S", "apple-tool:,apple:", "-s", "-k", password, kc])

        try password.write(to: Paths.signingPassword, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: Paths.signingPassword.path)
    }

    static func sign(_ app: URL) throws {
        try ensure()
        let password = try String(contentsOf: Paths.signingPassword, encoding: .utf8)
        let kc = Paths.signingKeychain.path
        try run("/usr/bin/security", ["unlock-keychain", "-p", password, kc])
        // 与手动验证时相同：--deep 重签所有内嵌组件，不保留原有 entitlements
        try run("/usr/bin/codesign", ["--force", "--deep", "--sign", commonName, "--keychain", kc, app.path])
    }

    private static func randomPassword() -> String {
        var bytes = [UInt8](repeating: 0, count: 24)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64EncodedString()
    }
}
