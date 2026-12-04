# 被 build.sh / test.sh source。
# 部分新版 Command Line Tools 自带的默认构建系统（swiftbuild）在某些环境下会报
# "Unknown error parsing property list"，这时自动改用 native 构建系统。
SWIFTPM_FLAGS=()

swiftpm() {
    if (( ${#SWIFTPM_FLAGS} == 0 )) && ! swift build --help 2>/dev/null | grep -q -- "--build-system"; then
        swift "$@"
        return
    fi
    if (( ${#SWIFTPM_FLAGS} == 0 )); then
        local out
        if out=$(swift "$@" 2>&1); then
            print -r -- "$out"
            return 0
        fi
        if ! print -r -- "$out" | grep -q "Could not initialize build system"; then
            print -r -- "$out" >&2
            return 1
        fi
        SWIFTPM_FLAGS=(--build-system native)
    fi
    swift "$@" "${SWIFTPM_FLAGS[@]}"
}
