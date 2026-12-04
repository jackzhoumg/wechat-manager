# 架构说明

WeChatManager 是一个 SwiftUI 菜单栏应用（`MenuBarExtra`），另有一个按需创建的主窗口。`LSUIElement` 为 true（不显示程序坞图标），不使用 App 沙盒。

## 模块

| 文件 | 职责 |
|---|---|
| `App.swift` | 入口、菜单栏图标和菜单内容、`AppDelegate`（首次启动和"再次打开"时显示主窗口） |
| `AppModel.swift` | 全部状态和行为：设置、锁定 / 解锁、老板键、快捷键、分身启动和退出、创建 / 重建 / 删除、更新检查、捐赠提醒 |
| `MainWindow.swift` | 主窗口：打开时才创建，关掉就释放 |
| `Views.swift` | 主窗口骨架：侧边栏 + 内容区 |
| `ClonesView.swift` | 分身页：原版微信 + 分身卡片、提示卡片 |
| `CreateSheet.swift` | 新建分身表单和分步进度 |
| `SettingsView.swift` | 隐私与锁定、外观、通用三个设置页 |
| `ShortcutsPane.swift` | 快捷键页、关于页 |
| `ShortcutRecorder.swift`、`Shortcut.swift` | 键帽样式的快捷键录制框，快捷键的存储和显示 |
| `Theme.swift` | 主题、强调色，以及卡片、键帽、设置行等通用组件 |
| `OnboardingSheet.swift` | 首次引导、捐赠提醒、收款码 |
| `WindowGuard.swift` | 辅助功能接口：隐藏 / 显示隐私分身，监听分身重新显示 |
| `CloneBuilder.swift` | 复制原版、改 `Info.plist` 和本地化显示名、画角标图标、签名、删除 |
| `SigningIdentity.swift` | 生成并保管固定的自签名代码签名证书 |
| `Profile.swift` | 分身配置（备注名、颜色、普通 / 隐私、自动启动、构建版本）和读写 |
| `HotKey.swift` | 全局快捷键（Carbon `RegisterEventHotKey`，不需要额外权限），一个事件处理器按 ID 分发 |
| `MenuBarIcon.swift` | 菜单栏图标样式，用代码画的 Logo 模板图标 |
| `UpdateChecker.swift` | 查询 GitHub Releases 的最新版本 |
| `L10n.swift`、`English.swift` | 中英双语。中文原文就是键，`English.swift` 由 `scripts/gen_l10n.py` 生成 |
| `Paths.swift` | 所有文件路径 |
| `Shell.swift` | 调用 `codesign`、`security`、`iconutil`、`openssl`，参数直接传给进程，不经过 shell |

## 分身是怎么做出来的

1. `FileManager.copyItem` 复制 `/Applications/WeChat.app` 到临时目录。APFS 上这一步是克隆，几乎不占空间；但后面重新签名会改写每个二进制文件，这些文件不再和原版共用磁盘，所以一个分身实际占约 600 MB（原版 1.4 GB）。
2. 删除 `Contents/PlugIns`（分享扩展、文件提供程序扩展），避免和原版重复注册。
   删除 `Contents/_MASReceipt`（App Store 购买收据）。带着它，App Store 会把分身当成一份可以更新的旧版微信，以 root 身份把整个 App 替换成官方新版：BundleID 变回 `com.tencent.xinWeChat`、签名变回腾讯、文件归 root。0.2.0 及以前的版本有这个问题。
3. 修改 `Info.plist`：
   - `CFBundleIdentifier` 改为 `com.tencent.xinWeChatWM<N>`。微信是沙盒 App，数据目录按 BundleID 区分，所以每个分身的数据互相独立。
   - `CFBundleDisplayName`、`CFBundleName` 改成备注名。微信各语言的 `InfoPlist.strings` 会覆盖它，所以每个 `.lproj` 里的也要改。这些文件是 UTF-16 的 OpenStep 文本格式，`PropertyListSerialization` 能读不能写，统一写回二进制 plist。
   - 隐私分身加上 `LSUIElement = true`，不显示程序坞图标，也不出现在 ⌘Tab 里。普通分身不加。
   - 删除 `CFBundleIconName`，让系统用替换后的 `AppIcon.icns`，而不是 `Assets.car` 里的原图标。
4. 在原图标上画彩色角标，用 `iconutil` 生成新的 `AppIcon.icns`。
5. 用固定证书执行 `codesign --force --deep` 重签，再移动到 `Clones/WeChat-<N>.app`。

`CloneBuilder.layout` 是分身格式版本号。改了分身的构建方式就把它加 1，已有的分身会在菜单里提示重建。

### 分身健康检查

`CloneBuilder.health` 读分身的 `Info.plist`：文件不在是 `missing`，BundleID 和配置里的不一致是 `replaced`（比如被 App Store 替换了）。打开菜单 / 窗口、打开分身前、重建后都会检查。坏掉的分身不能打开、不会自动启动，界面上显示"需要修复"。被替换的分身用的是原版的 BundleID，如果放行，打开的是主号的数据目录。

### 删除

`CloneBuilder.removeTree` 先用普通权限删；删不掉（文件归 root）时，通过 `osascript` 的 `with administrator privileges` 弹出系统密码框再删。删除前检查目标必须在 `Clones/` 目录里面，路径先转义再用 AppleScript 的 `quoted form` 交给 shell。

## 为什么用固定证书而不是 ad-hoc 签名

ad-hoc 签名的"指定要求"（designated requirement）是代码哈希，每次重建都会变，系统会把重建后的分身当成新 App，可能弹"想访问其他 App 的数据"，甚至要重新登录。

固定证书的指定要求是 `identifier <BundleID> and certificate leaf = <证书哈希>`，重建前后完全一致。证书在第一次创建分身时用 `openssl` 生成，存进单独的钥匙串文件 `signing.keychain-db`，不加入系统的钥匙串搜索列表。`build.sh` 也用这张证书给 WeChatManager 自己签名，这样重新编译后辅助功能授权不会失效。

## 普通分身和隐私分身

每个分身单独选择。普通分身就是一个改了名字的微信，WeChatManager 不碰它的窗口，也不需要任何权限。隐私分身去掉程序坞图标，锁定时被隐藏。只有存在隐私分身、并且锁定方式不是"关闭"时，才会申请辅助功能权限。

锁定方式有三种：

- **Touch ID / 密码**：解锁要过 `LAContext` 的 `.deviceOwnerAuthentication`。
- **只隐藏，不加锁**：锁定时照样隐藏，解锁不验证。
- **关闭**：隐私分身只是不显示在程序坞里，不会被自动隐藏。

切换普通 / 隐私要改 `Info.plist`，等于重建一次分身。

## 老板键

`⌃⌥H` 藏起所有正在运行的微信窗口，包括原版和普通分身（用 `NSRunningApplication.hide()`）以及隐私分身（用 `AXHidden`）。再按一次恢复；如果这时处于锁定状态，隐私分身要先解锁。

## 锁定是怎么实现的

隐私分身去掉了程序坞图标以后，下面这些办法实测都不起作用：

- `NSRunningApplication.hide()`：对 `LSUIElement` 的 App 无效。
- AppleScript `set visible of process … to false`：同样无效。
- 通过辅助功能接口逐个关窗口：微信 4.x 的 `AXWindows` 返回空数组，拿不到窗口。

可行的办法是对 App 元素设置 `AXHidden = true`。窗口全部隐藏，进程照常运行。

微信被"重新打开"（比如在访达里双击）后窗口会显示出来，但 `AXHidden` 仍读到 `true`，再设一次 `true` 不生效。所以 `WindowGuard.setHidden` 会先设回 `false`，0.3 秒后再设 `true`。

锁定期间分身重新显示时，WeChatManager 会立刻把它藏回去，**不会**弹出 Touch ID。显示和激活事件不一定是用户触发的（切换 `AXHidden` 本身也会产生这类事件），早期版本在这里弹指纹框，结果用户什么都没做就会看到它。WeChatManager 自己隐藏分身后 1 秒内的事件也会被忽略，避免来回触发。

## 资源占用

- 分身的运行状态：KVO 监听 `NSWorkspace.runningApplications`。分身没有程序坞图标，系统不会为它发 `didLaunchApplication` / `didTerminateApplication` 通知。
- 分身重新显示：`AXObserver` 监听 `AXApplicationShown`、`AXApplicationActivated`、`AXWindowCreated`。
- 自动锁定：锁屏、睡眠、切换用户都靠系统通知。无操作检测只在解锁期间运行，30 秒一次，允许 10 秒误差让系统合并唤醒。
- 辅助功能授权：系统没有授权变化的通知。只在未授权时每 2 秒查一次，授权后停止。
- 菜单用 `.menu` 样式，就是系统原生菜单，关闭时不占渲染资源。
- 所有 `@Published` 只在值真的变化时才赋值。SwiftUI 的场景（菜单栏、主菜单）会对每次赋值重新计算，赋同样的值也会触发重绘；在回调里重复赋值会形成死循环。
- 主窗口只在打开时创建，关掉后释放 SwiftUI 视图。
- 检查更新每天最多一次，可以在设置里关掉。

实测空闲时 CPU 0%，内存约 17 MB。

## 多语言

界面文字写成 `L("中文原文")`。`L10n.isEnglish` 为真时到 `English.table` 里查英文，查不到就显示中文。改了界面文字后运行：

```bash
python3 scripts/gen_l10n.py
```

它会扫描源码里所有 `L("…")`，用 `scripts/l10n_en.py` 里的翻译生成 `English.swift`，缺翻译时报错。单元测试也会检查每一条都有英文、中英文的 `%@` / `%d` 个数一致。

## 调试启动参数

截图和调试界面时可以直接打开某个页面或弹窗：

```bash
open build/WeChatManager.app --args --show-tab shortcuts     # clones / privacy / appearance / shortcuts / general / about
open build/WeChatManager.app --args --show-sheet create      # onboarding / create / donation
```

## 早期交互原型

[`prototype/index.html`](prototype/index.html) 是开发前做的网页交互原型，和现在的界面不完全一致，留作参考。
