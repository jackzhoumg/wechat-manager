# 架构说明

WeChatManager 是一个 SwiftUI `MenuBarExtra` 应用，没有主窗口，`LSUIElement` 为 true（不显示程序坞图标），不使用 App 沙盒。

## 模块

| 文件 | 职责 |
|---|---|
| `App.swift` | 菜单栏图标和菜单内容 |
| `AppModel.swift` | 全部状态和行为：锁定 / 解锁、空闲检测、分身启动和退出、创建 / 重建 / 删除 |
| `WindowGuard.swift` | 辅助功能接口：隐藏 / 显示分身，监听分身重新显示 |
| `CloneBuilder.swift` | 复制原版、改 `Info.plist`、画角标图标、签名、删除 |
| `SigningIdentity.swift` | 生成并保管固定的自签名代码签名证书 |
| `Profile.swift` | 分身配置（备注名、颜色、构建版本）和读写 |
| `Paths.swift` | 所有文件路径 |
| `HotKey.swift` | 全局快捷键 ⌃⌥L（Carbon `RegisterEventHotKey`，不需要额外权限） |
| `Shell.swift` | 调用 `codesign`、`security`、`iconutil`、`openssl`，参数直接传给进程，不经过 shell |

## 分身是怎么做出来的

1. `FileManager.copyItem` 复制 `/Applications/WeChat.app` 到临时目录。
2. 删除 `Contents/PlugIns`（分享扩展、文件提供程序扩展），避免和原版重复注册。
3. 修改 `Info.plist`：
   - `CFBundleIdentifier` 改为 `com.tencent.xinWeChatWM<N>`。微信是沙盒 App，数据目录按 BundleID 区分，所以每个分身的数据互相独立。
   - 加上 `LSUIElement = true`，不显示程序坞图标，也不出现在 ⌘Tab 里。
   - 删除 `CFBundleIconName`，让系统用替换后的 `AppIcon.icns`，而不是 `Assets.car` 里的原图标。
4. 在原图标上画彩色角标，用 `iconutil` 生成新的 `AppIcon.icns`。
5. 用固定证书执行 `codesign --force --deep` 重签，再移动到 `Clones/WeChat-<N>.app`。

`CloneBuilder.layout` 是分身格式版本号。改了分身的构建方式就把它加 1，已有的分身会在菜单里提示重建。

## 为什么用固定证书而不是 ad-hoc 签名

ad-hoc 签名的"指定要求"（designated requirement）是代码哈希，每次重建都会变，系统会把重建后的分身当成新 App，可能弹"想访问其他 App 的数据"，甚至要重新登录。

固定证书的指定要求是 `identifier <BundleID> and certificate leaf = <证书哈希>`，重建前后完全一致。证书在第一次创建分身时用 `openssl` 生成，存进单独的钥匙串文件 `signing.keychain-db`，不加入系统的钥匙串搜索列表。`build.sh` 也用这张证书给 WeChatManager 自己签名，这样重新编译后辅助功能授权不会失效。

## 锁定是怎么实现的

分身去掉了程序坞图标以后，下面这些办法实测都不起作用：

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

## 早期交互原型

[`prototype/index.html`](prototype/index.html) 是开发前做的网页交互原型，和现在的界面不完全一致，留作参考。
