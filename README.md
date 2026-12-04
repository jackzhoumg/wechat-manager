<p align="center">
  <img src="docs/images/icon.png" width="128" alt="WeChatManager">
</p>

<h1 align="center">WeChatManager</h1>

<p align="center">
  <b>一台 Mac，同时登录多个微信。需要的时候，一键藏起来。</b>
</p>

<p align="center">
  <a href="https://github.com/jackzhoumg/wechat-manager/actions/workflows/ci.yml"><img src="https://github.com/jackzhoumg/wechat-manager/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/jackzhoumg/wechat-manager/releases/latest"><img src="https://img.shields.io/github/v/release/jackzhoumg/wechat-manager?label=下载" alt="Release"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-black" alt="macOS 13+">
  <img src="https://img.shields.io/badge/Apple%20Silicon%20%2B%20Intel-通用-blue" alt="Universal">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-green" alt="MIT"></a>
</p>

<p align="center">
  <a href="#下载安装">下载安装</a> ·
  <a href="#功能一览">功能一览</a> ·
  <a href="#常见问题">常见问题</a> ·
  <a href="#english">English</a>
</p>

---

工作号、生活号、客服号、小号……来回切账号太麻烦？WeChatManager 是一个轻巧的菜单栏工具，**几秒钟给微信做一个分身**，每个分身独立登录、聊天记录互不干扰。原版微信一个字节都不改。

不想让别人看到某些账号？把它设成**隐私分身**：程序坞里看不到，⌘Tab 切不到，锁屏后自动藏起来，要 Touch ID 才能打开。

<p align="center">
  <img src="docs/images/onboarding.png" width="640" alt="首次启动：选择你想怎么用">
</p>

## 功能一览

### 🪄 多开，几秒钟搞定
- **一键创建分身**：填个名字，点「创建」，大约 5 秒后就能扫码登录另一个账号。
- **数量不限**：想开几个开几个，每个分身都有独立的聊天记录和登录状态。
- **好认**：普通分身在程序坞里直接显示你起的名字（比如"工作号"），图标右下角还有彩色角标。
- **省空间**：利用 APFS 克隆，没改动的文件和原版共用磁盘，一个分身大约占 600 MB，而不是再装一遍 1.4 GB 的微信。

### 🙈 隐私分身，别人看不到
- **不在程序坞、不在 ⌘Tab**：隐私分身在后台照常收消息，但界面上找不到它。
- **自动上锁**：锁屏、合上盖子、离开电脑 10 分钟（可调），隐私分身的窗口自动全部藏起来。
- **Touch ID 解锁**：想看的时候按一下指纹。没有 Touch ID 就用开机密码。
- **双击也打不开**：锁定期间就算有人在访达里双击分身，窗口也会被立刻藏回去。
- **锁可以不要**：只想"藏起来"不想"上锁"？锁定方式可选「Touch ID / 密码」「只隐藏不加锁」「关闭」。

### ⌨️ 快捷键，手不离键盘
| 快捷键 | 作用 |
|---|---|
| `⌃⌥H` | **老板键**：一键藏起所有微信窗口（原版 + 全部分身），再按一次恢复 |
| `⌃⌥1` ~ `⌃⌥9` | 直接打开第 1~9 个分身 |
| `⌃⌥L` | 立即锁定隐私分身 |
| `⌃⌥M` | 打开主窗口 |

前三个快捷键（老板键、锁定、主窗口）可以在设置里录制新组合或停用；`⌃⌥1`~`⌃⌥9` 固定。

### 🔄 省心
- **跟着微信升级**：原版微信更新后，主窗口顶部提示「全部重建」，点一下就好，**聊天记录和登录状态都保留**。
- **重建不怕失败**：某个分身重建出错，旧分身原样保留，其他分身照常更新。
- **开机自动上线**：可以让指定的分身在开机后自动打开，所有账号一起在线。
- **原版微信也能管**：原版微信也显示在列表里，可以起个备注名，一个面板管所有账号。

### 🎨 细节
- **浅色 / 深色主题和 6 种强调色**：跟随系统，或者手动选。
- **菜单栏图标可伪装**：可以换成不显眼的通用图标，或者干脆不显示。隐藏后按 `⌃⌥M`，或者在「应用程序」里再次打开 WeChatManager，就能回到主窗口。
- **中英双语**：跟随系统语言，也可以手动切换。
- **自动检查更新**：每天最多查一次 GitHub，有新版本会提示，可以关掉。
- **轻**：空闲时 CPU 占用 0%，内存约 17 MB。全部靠系统事件驱动，不轮询。

<p align="center">
  <img src="docs/images/create.png" width="480" alt="新建分身"><br>
  <sub>新建分身：普通分身直接显示在程序坞，隐私分身藏起来</sub>
</p>

<p align="center">
  <img src="docs/images/settings.png" width="480" alt="设置"><br>
  <sub>外观：主题、强调色和菜单栏图标</sub>
</p>

## 下载安装

**系统要求**：macOS 13 或更高版本，Apple Silicon 和 Intel 都支持。需要先安装原版微信（`/Applications/WeChat.app`），在微信 4.1 上测试过。

### 方式一：下载安装包

1. 在 [Releases](https://github.com/jackzhoumg/wechat-manager/releases/latest) 下载 `WeChatManager-vX.Y.Z.dmg`。
2. 打开 DMG，把 WeChatManager 拖进「应用程序」。
3. 安装包没有经过苹果公证，第一次打开会被系统拦住。在终端执行一次：
   ```bash
   xattr -dr com.apple.quarantine /Applications/WeChatManager.app
   ```

### 方式二：从源码编译

只需要 Xcode 或 Command Line Tools（`xcode-select --install`）：

```bash
git clone https://github.com/jackzhoumg/wechat-manager.git
cd wechat-manager
./scripts/build.sh
open build/WeChatManager.app
```

从源码编译的版本会用本机自动生成的证书签名，以后重新编译不用重新授权。

## 上手

1. 第一次打开时选「多开几个微信」或「多开，并且藏起来」。之后随时可以在设置里改，每个分身也可以单独切换。
2. 点「新建分身」，填名字、选类型，等几秒钟，用另一个微信账号扫码登录。
3. 用隐私分身的话，按提示授予**辅助功能权限**（系统设置 → 隐私与安全性 → 辅助功能），锁定时要靠它把窗口藏起来。只用普通分身不需要任何权限。

**推荐顺手做的几件事：**
- **截图只用原版微信**：在每个分身的微信「设置 → 快捷键」里关掉截图快捷键。几个微信抢同一个快捷键时，响应的不一定是你想要的那个，分身还会单独要屏幕录制权限。
- **关掉隐私分身的通知预览**：「系统设置 → 通知」里把它的预览设为「从不」，锁定时通知不会露出消息内容。在分身卡片的「…」菜单里点「通知设置」可以直接跳过去。
- **隐藏分身的菜单栏图标**（macOS 26 及以上）：微信自己会在菜单栏加图标，可以在「系统设置 → 菜单栏」里关掉。

## 常见问题

**手机上切换账号后，Mac 上的分身就掉线了？**
这是微信服务端的规则：账号从手机上退出（"切换账号"就是退出），电脑端也会被踢下线。想让多个账号同时在线，每个账号都要在某台手机上保持登录，比如用安卓手机的「应用双开」，或者用一台旧手机挂着第二个账号。

**最多能同时登录几个账号？**
WeChatManager 不限制分身数量。但据媒体报道，微信 4.1.7 起服务端限制同一台电脑最多同时登录 4 个账号（官方没有正式文档）。这个限制由微信服务器判断，任何多开工具都绕不过。

**原版微信升级后要做什么？**
打开主窗口，顶部会提示「全部重建」，点一下即可。分身里弹出的「有新版本」不要点。

**重建后要重新登录吗？**
不用。所有分身都用同一张固定的证书签名，重建后系统仍认为是同一个 App，登录状态、屏幕录制等授权都保留。

**会不会被封号？**
WeChatManager 只复制 App、改配置文件，不注入代码、不修改通信、不做任何自动化操作，和"外挂"不是一类东西。但分身毕竟不是官方客户端，理论上存在被限制登录的风险，重要账号请自己权衡。

**怎么删除分身？**
分身卡片的「…」菜单 → 删除。可以选择是否同时删除聊天记录。如果提示有目录删不掉（系统保护的 `~/Library/Containers/...`），在访达里拖进废纸篓即可。

**锁定期间来电话会怎样？**
隐私分身的来电窗口也会被藏起来，解锁后才能看到。普通分身不受影响。

## 隐私和安全

- **不收集任何数据**：不读聊天内容，不上传任何信息。唯一的联网行为是每天最多一次查询 GitHub 上的最新版本号，可以在设置里关掉。
- **不改原版微信**：只读取 `/Applications/WeChat.app` 并复制一份，原版一个字节都不动。
- **能防什么**：别人用你的电脑时，在程序坞、⌘Tab、「应用程序」文件夹里都找不到隐私分身，看分身要过 Touch ID。
- **防不了什么**：能登录你 macOS 账号、又懂技术的人，可以直接读取 `~/Library/Containers/` 下的数据，或者在活动监视器里看到分身进程。需要更强的隔离，建议单独建一个 macOS 用户并开启 FileVault。

## 工作原理

1. 复制 `/Applications/WeChat.app` 到 `~/Library/Application Support/WeChatManager/Clones/`。
2. 修改 `Info.plist`：换一个 BundleID（系统会给它一个独立的数据目录），设置显示名；隐私分身再加上 `LSUIElement`，不显示程序坞图标。
3. 画角标图标，用本机自动生成的自签名证书重新签名。
4. 锁定时通过辅助功能接口隐藏隐私分身的窗口，进程照常运行、收消息。

详见 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)。

## 支持作者

WeChatManager 免费开源。如果它帮你省了事，欢迎请作者喝杯咖啡 ☕️，支持继续更新。

<p align="center">
  <sub>微信支付 / 支付宝收款码即将上线，也可以在 App 的「关于」页找到。</sub>
</p>

觉得好用也欢迎点个 ⭐️ Star，让更多人看到。

## 开发

```bash
./scripts/test.sh       # 单元测试
./scripts/build.sh      # 编译到 build/WeChatManager.app
./scripts/package.sh    # 打包 DMG 和 zip
```

贡献方式见 [CONTRIBUTING.md](CONTRIBUTING.md)，更新记录见 [CHANGELOG.md](CHANGELOG.md)。

## 免责声明

本项目与腾讯公司无关。分身是对微信客户端的复制和重新签名，可能违反《微信软件许可及服务协议》，账号存在被限制登录的风险。本工具只做多开和窗口管理，**不做**自动化操作、群控、批量营销、防撤回、消息修改。请只在你自己的账号上使用，风险自负，并遵守当地法律法规和微信的使用规范。

## 许可证

[MIT](LICENSE)

---

## English

**Run several WeChat accounts on one Mac, and hide them in one keystroke.**

WeChatManager is a lightweight menu bar app. It makes a copy of WeChat in about 5 seconds; each copy signs in to its own account with separate chat history. The original WeChat is never modified.

- **Regular clones** show in the Dock under the name you choose.
- **Private clones** stay out of the Dock and ⌘Tab, hide automatically on screen lock, sleep or idle, and need Touch ID to open. Locking is optional.
- **Shortcuts**: `⌃⌥H` boss key hides every WeChat window, `⌃⌥1`–`⌃⌥9` open a clone, `⌃⌥L` locks, `⌃⌥M` opens the main window.
- **Follows WeChat updates**: rebuild all clones in one click, keeping chat history and login.
- Auto-start clones at login, inconspicuous or hidden menu bar icon, Chinese and English UI, 0% idle CPU, about 17 MB of memory.

Download the DMG from [Releases](https://github.com/jackzhoumg/wechat-manager/releases/latest) (macOS 13+, Apple Silicon and Intel), or build with `./scripts/build.sh`. The release is not notarized; run `xattr -dr com.apple.quarantine /Applications/WeChatManager.app` once after installing.

**Disclaimer:** not affiliated with Tencent. Running copies of the WeChat client may violate its terms of service and may get accounts restricted. Use only with your own accounts, at your own risk.
