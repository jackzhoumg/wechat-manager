# 安全策略

## 报告漏洞

请不要公开提 issue。在仓库的 **Security → Report a vulnerability** 里私下报告，或者用 [这个链接](https://github.com/jackzhoumg/wechat-manager/security/advisories/new)。

请写清楚影响范围、复现步骤，以及你测试时的 macOS 和微信版本。

## 范围

以下属于安全问题：

- 锁定状态下不经过 Touch ID 或密码就能看到分身窗口。
- WeChatManager 泄露或上传任何数据。
- 签名证书、钥匙串密码等文件的权限问题。
- 命令注入等可以借助 WeChatManager 执行任意代码的问题。

以下不属于安全问题，README 的"隐私和安全边界"里已经说明：

- 能登录你 macOS 账号的人可以直接读取 `~/Library/Containers/` 下的分身数据。
- 分身进程在活动监视器里可见。
- 锁定时系统通知仍然显示消息预览（可在系统设置里关掉）。
