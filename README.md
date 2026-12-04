# WeChatManager

[![CI](https://github.com/jackzhoumg/wechat-manager/actions/workflows/ci.yml/badge.svg)](https://github.com/jackzhoumg/wechat-manager/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

在 Mac 上同时登录多个微信，并用 Touch ID 把分身锁起来。

一个菜单栏小工具：给原版微信做几个"分身"，每个分身登录一个账号、数据互相独立。分身不出现在程序坞和 ⌘Tab 里，锁定后窗口全部隐藏，只能用 Touch ID 解锁后从菜单打开。原版微信不受影响，照常使用。

> **免责声明**：本项目与腾讯公司无关。分身是对微信客户端的复制和重新签名，可能违反《微信软件许可及服务协议》，账号存在被限制登录的风险。请只在你自己的账号上使用，风险自负，并遵守当地法律法规和微信的使用规范。

[English](#english)

## 功能

- **多开**：一键创建分身，每个分身独立登录、独立存储聊天记录。
- **藏起来**：分身不显示在程序坞和 ⌘Tab 里，只能从 WeChatManager 的菜单打开。
- **锁**：锁屏、睡眠、无操作一段时间（默认 10 分钟，可改）或按 ⌃⌥L 时自动锁定。锁定后分身继续在后台收消息，窗口全部隐藏；就算有人在访达里双击分身，窗口也会被立刻藏回去。
- **好分辨**：分身图标右下角有彩色角标，标着备注名的首字。
- **跟着升级**：原版微信升级后，菜单里会提示重建分身，点一下即可，聊天记录和登录状态保留。
- **省资源**：空闲时 CPU 占用为 0，内存约 16 MB。全部靠系统事件驱动，不轮询。

## 系统要求

- macOS 13 或更高版本
- 已安装原版微信（`/Applications/WeChat.app`），在微信 4.1 上测试过
- 有 Touch ID 更方便，没有的话用开机密码解锁

## 安装

### 下载

在 [Releases](https://github.com/jackzhoumg/wechat-manager/releases) 下载 `WeChatManager-vX.Y.Z.zip`，解压后把 `WeChatManager.app` 拖进"应用程序"。

发布包没有经过苹果公证，第一次打开会被系统拦住。在终端执行一次：

```bash
xattr -dr com.apple.quarantine /Applications/WeChatManager.app
```

发布包用的是 ad-hoc 签名，每次更新版本后系统可能要求重新授予辅助功能权限。从源码编译的版本会用本机证书签名，没有这个问题。

### 从源码编译

只需要 Xcode 或 Command Line Tools（`xcode-select --install`）：

```bash
git clone https://github.com/jackzhoumg/wechat-manager.git
cd wechat-manager
./scripts/build.sh          # 生成 build/WeChatManager.app
open build/WeChatManager.app
```

## 使用

1. 打开 WeChatManager，菜单栏会出现一个锁图标。
2. 按提示授予**辅助功能权限**（系统设置 → 隐私与安全性 → 辅助功能）。分身没有程序坞图标，锁定时要靠这个权限把分身窗口藏起来。
3. 点锁图标 → 使用 Touch ID 解锁 → 新建分身，输入备注名。几秒后分身会自动打开，用另一个微信账号扫码登录。
4. 以后点锁图标解锁，再点账号名就能打开对应的分身。

菜单结构：

```
⚠️ 授予辅助功能权限…        （只在未授权时显示）
客服号  ·  运行中           点击：显示窗口 / 启动
小号 B
──────────
新建分身…                ⌘N
管理分身                  ▸ 每个分身：退出 / 重命名 / 删除
──────────
立即锁定                 ⌃⌥L
设置                      ▸ 无操作自动锁定（5/10/30/60 分钟）、开机启动、版本
──────────
退出 WeChatManager        ⌘Q
```

建议同时做两个设置：

- **系统设置 → 通知**：把分身的"显示预览"设为"从不"。否则锁定时通知里仍会显示消息内容。
- **系统设置 → 菜单栏**（macOS 26 及以上）：关掉分身在菜单栏的微信图标。这个图标是微信自己加的，WeChatManager 去不掉。

## 常见问题

**手机上切换账号后，Mac 上的分身就掉线了？**
这是微信服务端的规则：账号从手机上退出（"切换账号"就是退出），电脑端也会被踢下线。想让多个账号同时在线，每个账号都要在某台手机上保持登录，例如安卓手机的"应用双开"，或者用一台旧手机挂着第二个账号。

**原版微信升级后要做什么？**
解锁后菜单顶部会出现"微信已更新到 x.x.x，重建 N 个分身"，点一下即可。分身里弹出的"有新版本"提示不要点。

**重建后要重新登录吗？**
一般不用。所有分身都用同一张固定的自签名证书签名，重建后系统仍把它当成同一个 App。

**怎么删除分身？**
菜单 → 管理分身 → 选择分身 → 删除。可以选择是否同时删除聊天记录。如果提示有目录删不掉（系统保护的 `~/Library/Containers/...`），在访达里把它拖进废纸篓即可。

**锁定期间来电话会怎样？**
来电窗口也会被藏起来，解锁后才能看到。

**我之前手动做过分身（比如 `/Applications/WeChat2.app`），怎么删？**

```bash
sudo rm -rf /Applications/WeChat2.app
# 聊天记录和配置，删了无法恢复。Containers 目录如果提示 Operation not permitted，就在访达里删
rm -rf ~/Library/Containers/com.tencent.xinWeChat2
rm -f ~/Library/Preferences/com.tencent.xinWeChat2.plist
```

## 隐私和安全边界

WeChatManager 的目标是**防止别人随手打开你的分身**，不是防懂技术的人：

- 能防：别人用你的电脑时，在程序坞和 ⌘Tab 里看不到分身，"应用程序"文件夹里也没有，点开的窗口会被立刻藏回去，看分身要过 Touch ID。
- 防不了：能登录你 macOS 账号、又懂技术的人，可以直接读取 `~/Library/Containers/` 下的数据，或者在活动监视器里看到分身进程。备注名以明文存放在 `~/Library/Application Support/WeChatManager/profiles.json`。

需要更强的隔离，可以单独建一个 macOS 用户专门运行分身，并开启 FileVault。

WeChatManager 不联网，不收集任何数据，不读取聊天内容。它只对微信做两件事：复制 App 并改 `Info.plist`，以及通过辅助功能接口隐藏或显示分身。

## 工作原理

详见 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)。简单来说：

1. 复制 `/Applications/WeChat.app` 到 `~/Library/Application Support/WeChatManager/Clones/WeChat-N.app`。
2. 修改 `Info.plist`：`CFBundleIdentifier` 改为 `com.tencent.xinWeChatWMN`，系统会给它一个独立的沙盒数据目录；加上 `LSUIElement`，不显示程序坞图标。
3. 在图标上画角标，再用本机自动生成的自签名证书重新签名。
4. 锁定时通过辅助功能接口设置分身的 `AXHidden`，进程继续运行。

## 文件位置

| 内容 | 路径 |
|---|---|
| 分身 App | `~/Library/Application Support/WeChatManager/Clones/WeChat-N.app` |
| 分身数据（聊天记录） | `~/Library/Containers/com.tencent.xinWeChatWMN` |
| 账号配置 | `~/Library/Application Support/WeChatManager/profiles.json` |
| 签名证书 | `~/Library/Application Support/WeChatManager/signing.keychain-db`（独立钥匙串，不影响登录钥匙串） |

## 开发

```bash
./scripts/test.sh     # 单元测试
./scripts/build.sh    # 编译打包
```

贡献方式见 [CONTRIBUTING.md](CONTRIBUTING.md)，更新记录见 [CHANGELOG.md](CHANGELOG.md)。

## 许可证

[MIT](LICENSE)

---

## English

WeChatManager is a macOS menu bar app for running multiple WeChat accounts at the same time, with the extra copies locked behind Touch ID.

It copies `/Applications/WeChat.app`, gives each copy its own bundle identifier (so macOS gives it a separate sandbox container), hides it from the Dock and ⌘Tab, adds a colored badge to its icon and re-signs it with a locally generated self-signed certificate. When locked (screen lock, sleep, idle timeout or ⌃⌥L), the copies keep running and receiving messages but their windows are hidden through the Accessibility API. The original WeChat is never modified.

Build with `./scripts/build.sh` (Xcode or Command Line Tools, macOS 13+). The app needs Accessibility permission.

**Disclaimer:** not affiliated with Tencent. Running modified copies of the WeChat client may violate its terms of service and may get accounts restricted. Use at your own risk, only with your own accounts.
