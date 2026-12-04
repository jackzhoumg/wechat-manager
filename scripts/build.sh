#!/bin/zsh
# 编译并打包成 build/WeChatManager.app
#   VERSION=0.2.0 ./scripts/build.sh   指定版本号（默认读取 VERSION 文件）
#   UNIVERSAL=1 ./scripts/build.sh      同时编译 Apple Silicon 和 Intel（发布时用）
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/swiftpm.sh

VERSION="${VERSION:-$(cat VERSION)}"
VERSION="${VERSION#v}"

APP=build/WeChatManager.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"

if [[ "${UNIVERSAL:-0}" == 1 ]]; then
    # 一次传两个 --arch 需要 Xcode 的构建系统，逐个架构编译再用 lipo 合并更通用
    BINS=()
    for arch in arm64 x86_64; do
        swiftpm build -c release --arch "$arch"
        BINS+=("$(swiftpm build -c release --arch "$arch" --show-bin-path)/WeChatManager")
    done
    lipo -create "${BINS[@]}" -output "$APP/Contents/MacOS/WeChatManager"
else
    swiftpm build -c release
    cp "$(swiftpm build -c release --show-bin-path)/WeChatManager" "$APP/Contents/MacOS/WeChatManager"
fi

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>local.wechatmanager</string>
    <key>CFBundleName</key><string>WeChatManager</string>
    <key>CFBundleExecutable</key><string>WeChatManager</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>${VERSION}</string>
    <key>CFBundleVersion</key><string>${VERSION}</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
EOF

# 资源：App 图标；assets 里放了 donate-wechat.png / donate-alipay.png 就一起打包，否则界面显示占位
mkdir -p "$APP/Contents/Resources"
cp assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
for f in assets/donate-wechat.png assets/donate-alipay.png; do
    [[ -f "$f" ]] && cp "$f" "$APP/Contents/Resources/"
done

# 有固定证书就用它签名：签名身份不变，系统授予的辅助功能权限在重新编译后依然有效。
# 证书在第一次创建分身时生成；还没有的话先用 ad-hoc 签名。
SUPPORT="$HOME/Library/Application Support/WeChatManager"
KC="$SUPPORT/signing.keychain-db"
if [[ -f "$KC" && -f "$SUPPORT/.signing-pass" ]]; then
    security unlock-keychain -p "$(cat "$SUPPORT/.signing-pass")" "$KC"
    codesign --force --sign "WeChatManager Clone Signing" --keychain "$KC" "$APP"
else
    codesign --force --sign - "$APP"
    echo "提示：还没有固定证书，用的是 ad-hoc 签名。创建第一个分身后再编译一次，以后授权就不会失效。"
fi
echo "已生成 $APP（版本 $VERSION）"
