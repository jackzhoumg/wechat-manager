<p align="right"><a href="README.md">简体中文</a> | <b>English</b></p>

<p align="center">
  <img src="docs/images/icon.png" width="128" alt="WeChatManager">
</p>

<h1 align="center">WeChatManager</h1>

<p align="center">
  <b>Run several WeChat accounts on one Mac. Hide them in one keystroke.</b>
</p>

<p align="center">
  <a href="https://github.com/jackzhoumg/wechat-manager/actions/workflows/ci.yml"><img src="https://github.com/jackzhoumg/wechat-manager/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/jackzhoumg/wechat-manager/releases/latest"><img src="https://img.shields.io/github/v/release/jackzhoumg/wechat-manager" alt="Release"></a>
  <a href="https://github.com/jackzhoumg/wechat-manager/releases"><img src="https://img.shields.io/github/downloads/jackzhoumg/wechat-manager/total" alt="Downloads"></a>
  <img src="https://img.shields.io/badge/macOS-13%2B-black?logo=apple" alt="macOS 13+">
  <img src="https://img.shields.io/badge/arch-Universal-blue" alt="Universal">
  <a href="LICENSE"><img src="https://img.shields.io/github/license/jackzhoumg/wechat-manager" alt="License"></a>
</p>

<p align="center">
  <a href="#installation">Installation</a> ·
  <a href="#features">Features</a> ·
  <a href="#faq">FAQ</a> ·
  <a href="#support-the-author">Support</a>
</p>

---

Work account, personal account, customer-service account… tired of signing out and back in? WeChatManager is a lightweight menu bar app that **makes a copy of WeChat in seconds**. Each copy signs in to its own account, and chat histories never mix. The original WeChat is never modified.

Some accounts you'd rather nobody saw? Make them **private clones**: they don't appear in the Dock or ⌘Tab, they hide automatically when you lock the screen, and Touch ID is required to open them.

<p align="center">
  <img src="docs/images/en/onboarding.png" width="640" alt="First launch: choose how you want to use it">
</p>

## Features

### 🪄 Multiple accounts in seconds
- **One-click clones**: type a name, click Create, and about 5 seconds later you can scan in with another account.
- **No limit**: create as many as you need. Each clone has its own chat history and login.
- **Easy to tell apart**: regular clones show in the Dock under the name you chose (for example "Work"), with a colored badge on the icon.
- **Saves disk space**: thanks to APFS cloning, unchanged files are shared with the original. A clone takes about 600 MB instead of another full 1.4 GB copy of WeChat.

### 🙈 Private clones nobody else can see
- **Not in the Dock, not in ⌘Tab**: private clones keep receiving messages in the background, but there's nothing on screen to find.
- **Auto-lock**: when you lock the screen, close the lid or step away for 10 minutes (adjustable), every private clone window hides.
- **Touch ID unlock**: one touch when you want to look. No Touch ID? Use your login password.
- **Double-clicking doesn't help**: while locked, even double-clicking a clone in Finder just hides its window again.
- **Locking is optional**: want to hide without locking? Choose Touch ID / Password, Hide only, or Off.

### ⌨️ Keyboard shortcuts
| Shortcut | Action |
|---|---|
| `⌃⌥H` | **Boss key**: hide every WeChat window (original + all clones) at once; press again to restore |
| `⌃⌥1` – `⌃⌥9` | Open clone 1–9 directly |
| `⌃⌥L` | Lock private clones now |
| `⌃⌥M` | Open the main window |

The first three (boss key, lock, main window) can be re-recorded or disabled in Settings. `⌃⌥1`–`⌃⌥9` are fixed.

### 🔄 Low maintenance
- **Keeps up with WeChat updates**: after the original WeChat updates, a "Rebuild All" prompt appears at the top of the main window. One click, and **chat history and login are kept**.
- **Safe rebuilds**: if one clone fails to rebuild, the old copy stays as it was and the others still update.
- **Online at login**: selected clones can open automatically after you log in, so every account comes online together.
- **Manages the original too**: the original WeChat appears in the list with an optional nickname, so one panel covers every account.

### 🎨 Details
- **Light / dark themes and 6 accent colors**: follow the system, or pick your own.
- **Disguisable menu bar icon**: switch to a generic-looking icon, or hide it entirely. When hidden, press `⌃⌥M` or open WeChatManager again from Applications to get back to the main window.
- **Chinese and English UI**: follows the system language, or switch manually.
- **Update checks**: at most once a day against GitHub, and you can turn it off.
- **Lightweight**: 0% CPU when idle and about 17 MB of memory. Everything is event-driven, nothing polls.

<table>
  <tr>
    <td><img src="docs/images/en/create.png" alt="New clone"></td>
    <td><img src="docs/images/en/shortcuts.png" alt="Shortcuts"></td>
  </tr>
  <tr>
    <td align="center"><sub>New clone: regular clones show in the Dock, private clones stay hidden</sub></td>
    <td align="center"><sub>Shortcuts: key-cap style, click to record a new combo</sub></td>
  </tr>
  <tr>
    <td colspan="2"><img src="docs/images/en/appearance.png" alt="Appearance"></td>
  </tr>
  <tr>
    <td colspan="2" align="center"><sub>Appearance: light / dark theme, 6 accent colors, disguisable menu bar icon</sub></td>
  </tr>
</table>

## Installation

**Requirements**: macOS 13 or later, Apple Silicon or Intel. The original WeChat must be installed at `/Applications/WeChat.app`. Tested with WeChat 4.1.

### Option 1: Download

1. Download `WeChatManager-vX.Y.Z.dmg` from [Releases](https://github.com/jackzhoumg/wechat-manager/releases/latest).
2. Open the DMG and drag WeChatManager into Applications.
3. The app is not notarized by Apple, so macOS blocks it the first time. Run this once in Terminal:
   ```bash
   xattr -dr com.apple.quarantine /Applications/WeChatManager.app
   ```

### Option 2: Build from source

All you need is Xcode or the Command Line Tools (`xcode-select --install`):

```bash
git clone https://github.com/jackzhoumg/wechat-manager.git
cd wechat-manager
./scripts/build.sh
open build/WeChatManager.app
```

A source build is signed with a certificate generated on your Mac, so rebuilding later doesn't require granting permissions again.

## Getting started

1. On first launch, choose "Run several WeChats" or "Run several, and keep them hidden". You can change this anytime in Settings, and switch each clone individually.
2. Click New Clone, enter a name, pick a type, wait a few seconds, then scan in with another WeChat account.
3. For private clones, grant **Accessibility** access when prompted (System Settings → Privacy & Security → Accessibility). It's what lets WeChatManager hide their windows when locked. Regular clones need no permissions.

**Recommended:**
- **Take screenshots with the original WeChat only**: turn off the screenshot shortcut in each clone's WeChat Settings → Shortcuts. When several WeChats register the same shortcut, the wrong one may respond, and each clone would ask for Screen Recording permission separately.
- **Turn off notification previews for private clones**: in System Settings → Notifications, set their previews to Never so notifications don't reveal messages while locked. The "Notification Settings…" item in each clone's "…" menu takes you straight there.
- **Hide the clones' menu bar icons** (macOS 26 and later): WeChat adds its own menu bar icon, which you can turn off in System Settings → Menu Bar.

## FAQ

**A clone on my Mac signed out after I switched accounts on my phone. Why?**
That's a WeChat server rule: when an account signs out on the phone (switching accounts counts as signing out), its desktop sessions are signed out too. To keep several accounts online, each one has to stay signed in on some phone, for example using an Android phone's "dual apps" feature or keeping a spare phone signed in to the second account.

**How many accounts can be online at once?**
WeChatManager doesn't limit the number of clones. However, media reports say that since WeChat 4.1.7 the server allows at most 4 accounts on one computer at the same time (there is no official documentation). The server enforces this, so no multi-account tool can get around it.

**What do I do after the original WeChat updates?**
Open the main window and click "Rebuild All" in the prompt at the top. Don't click the "new version available" prompt inside a clone.

**Do I have to sign in again after a rebuild?**
No. All clones are signed with the same fixed certificate, so macOS still treats a rebuilt clone as the same app. Your login and permissions such as Screen Recording are kept.

**Can my account get banned?**
WeChatManager only copies the app and edits its configuration files. It doesn't inject code, modify network traffic or automate anything, so it's a different kind of tool from cheat plugins. Still, a clone isn't an official client, so there's a theoretical risk of login restrictions. Weigh that for important accounts.

**A clone opens the original WeChat and can't be deleted?**
This affected 0.2.0 and earlier: the App Store treated the clone as an old copy of WeChat and "updated" it into the original. After upgrading to 0.2.1, the clone card shows "needs repair". Click Repair and chat history is kept. If old files need deleting, WeChatManager asks for your login password once.

**How do I delete a clone?**
Clone card "…" menu → Delete. You can choose whether to delete its chat history too. If some folders can't be deleted (the system-protected `~/Library/Containers/...`), drag them to the Trash in Finder.

**What happens to calls while locked?**
Incoming call windows of private clones are hidden too, and appear after you unlock. Regular clones aren't affected.

## Privacy and security

- **No data collection**: WeChatManager doesn't read chats or upload anything. Its only network access is checking the latest version on GitHub at most once a day, which you can turn off.
- **The original WeChat is untouched**: it only reads `/Applications/WeChat.app` and makes a copy.
- **What it protects against**: someone using your Mac won't find private clones in the Dock, ⌘Tab or the Applications folder, and needs Touch ID to view them.
- **What it can't protect against**: a technical person who can log in to your macOS account can read the data under `~/Library/Containers/` directly or see clone processes in Activity Monitor. For stronger isolation, use a separate macOS user account with FileVault turned on.

## How it works

1. Copies `/Applications/WeChat.app` to `~/Library/Application Support/WeChatManager/Clones/`.
2. Edits `Info.plist`: a new bundle identifier (so macOS gives the copy its own data container) and display name. Private clones also get `LSUIElement`, which removes the Dock icon.
3. Draws a badge on the icon and re-signs the copy with a self-signed certificate generated on your Mac.
4. When locked, hides private clone windows through the Accessibility API. The processes keep running and receiving messages.

See [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) for details (in Chinese).

## Support the author

WeChatManager is free and open source. If it saves you time, consider buying the author a coffee ☕️ to support future updates.

<table align="center">
  <tr>
    <td align="center"><img src="assets/donate-wechat.png" width="200" alt="WeChat Pay"><br><b>WeChat Pay</b></td>
    <td align="center"><img src="assets/donate-alipay.png" width="200" alt="Alipay"><br><b>Alipay</b></td>
  </tr>
</table>

A ⭐️ star also helps more people find it.

## Development

```bash
./scripts/test.sh       # unit tests
./scripts/build.sh      # build to build/WeChatManager.app
./scripts/package.sh    # package DMG and zip
```

See [CONTRIBUTING.md](CONTRIBUTING.md) for how to contribute, [CHANGELOG.md](CHANGELOG.md) for release history and [SECURITY.md](SECURITY.md) for reporting security issues. These documents are in Chinese.

## Disclaimer

This project is not affiliated with Tencent. Clones are copies of the WeChat client that have been re-signed, which may violate the WeChat Software License and Service Agreement, and accounts may be restricted. This tool only runs multiple instances and manages windows. It does **not** automate actions, control accounts in bulk, send marketing messages, block message recall or modify messages. Use it only with your own accounts, at your own risk, and follow local laws and WeChat's usage rules.

## License

[MIT](LICENSE)
