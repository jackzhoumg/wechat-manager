#!/bin/zsh
# 运行单元测试
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/swiftpm.sh

EXTRA=()
# 只装了 Command Line Tools（没有 Xcode）时，SwiftPM 找不到 Swift Testing，手动指定框架路径
DEV="$(xcode-select -p)"
FW="$DEV/Library/Developer/Frameworks"
if [[ "$DEV" == *CommandLineTools* && -d "$FW/Testing.framework" ]]; then
    EXTRA=(-Xswiftc -F -Xswiftc "$FW" -Xlinker -rpath -Xlinker "$FW")
fi

swiftpm test "${EXTRA[@]}" "$@"
