#!/bin/zsh
# 把 build/WeChatManager.app 打成 DMG（拖进"应用程序"安装）和 zip
#   ./scripts/package.sh            输出 build/WeChatManager-<版本>.dmg / .zip
set -euo pipefail
cd "$(dirname "$0")/.."

APP=build/WeChatManager.app
[[ -d "$APP" ]] || { echo "先运行 ./scripts/build.sh"; exit 1; }
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")
NAME="WeChatManager-v${VERSION}"

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"

rm -f "build/$NAME.dmg" "build/$NAME.zip"
hdiutil create -volname "WeChatManager $VERSION" -srcfolder "$STAGE" -ov -format UDZO -fs HFS+ "build/$NAME.dmg" >/dev/null
ditto -c -k --keepParent "$APP" "build/$NAME.zip"
( cd build && shasum -a 256 "$NAME.dmg" "$NAME.zip" > "$NAME.sha256" )
ls -lh "build/$NAME".*
