# 参与贡献

欢迎提 issue 和 pull request。

## 开发环境

- macOS 13 或更高版本
- Xcode 15 以上，或者只装 Command Line Tools（`xcode-select --install`）

```bash
./scripts/test.sh       # 单元测试
./scripts/build.sh      # 编译打包到 build/WeChatManager.app
./scripts/package.sh    # 打包 DMG 和 zip
```

`scripts/swiftpm.sh` 会在默认构建系统初始化失败时自动改用 `--build-system native`，`scripts/test.sh` 会在只装了 Command Line Tools 时自动补上 Swift Testing 的框架路径。

## 提交前

- `./scripts/test.sh` 和 `./scripts/build.sh` 都要通过，CI 会跑同样的命令。
- 改了纯逻辑（`Profile`、`CloneBuilder.patchInfoPlist` 等）就补单元测试。
- 改了界面文字，在 `scripts/l10n_en.py` 里补英文翻译，再运行 `python3 scripts/gen_l10n.py` 重新生成 `English.swift`。单元测试会检查每条界面文字都有英文。
- 涉及窗口隐藏、签名、真实微信的改动没法在 CI 里测，请在 PR 里写清楚你在什么 macOS 和微信版本上手动验证过哪些步骤。
- 改了分身的构建方式（`CloneBuilder`），记得把 `CloneBuilder.layout` 加 1，已有用户会收到重建提示。
- 在 `CHANGELOG.md` 的"未发布"下面加一行。

## 代码风格

- 注释用中文。界面文字写成 `L("中文原文")`，不要直接写字符串字面量。
- 不要用 SwiftUI 的 `@State`：只装 Command Line Tools 时它的宏插件不可用，编译会失败。用 `@StateObject` 加一个小的 `ObservableObject` 代替（参考 `Views.swift` 里的 `Flag`）。
- 不轮询。能用系统通知、KVO 或 `AXObserver` 的地方不要用定时器。
- 调用命令行工具一律用 `Shell.swift` 里的 `run(_:_:)`，参数直接传给进程，不拼 shell 字符串。

## 不接受的改动

- 往微信里注入代码（dylib 注入、hook 等）。
- 修改微信的通信协议或做第三方客户端。
- 群发、自动加好友、自动回复之类的自动化功能。

这些做法封号风险高，也超出了本项目"多开 + 锁"的范围。

## 发布

1. 更新 `VERSION` 和 `CHANGELOG.md`。
2. 打 tag 并推送：`git tag v0.2.0 && git push origin v0.2.0`。
3. `release.yml` 会自动编译、打包并创建 GitHub Release。
