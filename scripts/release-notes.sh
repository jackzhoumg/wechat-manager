#!/bin/zsh
# 生成 GitHub Release 的说明：CHANGELOG 里这个版本的那一节 + 截图 + 安装步骤。
#   ./scripts/release-notes.sh v0.2.0 > notes.md
set -euo pipefail
cd "$(dirname "$0")/.."

TAG="${1:?用法：release-notes.sh <tag，比如 v0.2.0>}"
VERSION="${TAG#v}"
REPO="jackzhoumg/wechat-manager"

# 取出 "## [0.2.0]" 到下一个 "## [" 之间的内容（不含标题行）
SECTION=$(awk -v v="$VERSION" '
    $0 ~ "^## \\[" v "\\]" { found = 1; next }
    found && /^## \[/ { exit }
    found { print }
' CHANGELOG.md | sed -e '/./,$!d')    # 去掉开头的空行

if [[ -z "${SECTION// }" ]]; then
    echo "CHANGELOG.md 里没有找到 [$VERSION] 这一节" >&2
    exit 1
fi

# 截图用这个 tag 下的固定地址，以后改了图也不影响旧版本的说明
IMG="https://raw.githubusercontent.com/$REPO/$TAG/docs/images"

# 上一个 tag，用来生成"完整变更"链接
PREV=$(git tag --sort=-v:refname | grep -v "^$TAG$" | head -1 || true)

cat <<EOF
<p align="center">
  <img src="$IMG/onboarding.png" width="640" alt="WeChatManager">
</p>

## 更新内容

$SECTION

## 安装

1. 下载下面的 \`WeChatManager-$TAG.dmg\`，打开后把 WeChatManager 拖进「应用程序」。
2. 安装包没有经过苹果公证，第一次打开前在终端执行一次：
   \`\`\`bash
   xattr -dr com.apple.quarantine /Applications/WeChatManager.app
   \`\`\`
3. 需要 macOS 13 或更高版本，Apple Silicon 和 Intel 都支持；需要先安装原版微信。

可以用 \`WeChatManager-$TAG.sha256\` 校验下载的文件：\`shasum -a 256 -c WeChatManager-$TAG.sha256\`

**English:** download the DMG below, drag WeChatManager into Applications, then run the \`xattr\` command above once. See the [English README](https://github.com/$REPO/blob/main/README.en.md) for details.
EOF

if [[ -n "$PREV" ]]; then
    echo
    echo "**完整变更**：https://github.com/$REPO/compare/$PREV...$TAG"
fi
