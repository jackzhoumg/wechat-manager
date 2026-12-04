#!/usr/bin/env python3
"""扫描源码里所有 L("…")，用 scripts/l10n_en.py 生成 English.swift。缺翻译时报错退出。"""
import glob, os, re, sys
sys.path.insert(0, os.path.dirname(__file__))
from l10n_en import EN

ROOT = os.path.join(os.path.dirname(__file__), "..", "Sources", "WeChatManager")

def source_keys():
    keys = []
    for f in sorted(glob.glob(os.path.join(ROOT, "*.swift"))):
        if f.endswith("English.swift"):
            continue
        for line in open(f, encoding="utf-8"):
            if line.lstrip().startswith("//"):
                continue
            for m in re.finditer(r'\bL\(\s*"((?:[^"\\]|\\.)*)"', line):
                keys.append(m.group(1))
    s = open(os.path.join(ROOT, "CloneBuilder.swift"), encoding="utf-8").read()
    keys += re.findall(r'"([^"]*)"', re.search(r"static let steps = \[(.*?)\]", s).group(1))
    return list(dict.fromkeys(keys))

def swift_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'

keys = source_keys()
missing = [k for k in keys if k not in EN]
if missing:
    print("缺少英文翻译：", *missing, sep="\n  ")
    sys.exit(1)
unused = [k for k in EN if k not in keys]
lines = ["// 由 scripts/gen_l10n.py 生成，不要手改。改翻译请编辑 scripts/l10n_en.py", "",
         "enum English {", "    static let table: [String: String] = ["]
lines += [f"        {swift_str(k)}: {swift_str(EN[k])}," for k in keys]
lines += ["    ]", "}", ""]
open(os.path.join(ROOT, "English.swift"), "w", encoding="utf-8").write("\n".join(lines))
print(f"生成 {len(keys)} 条翻译" + (f"，{len(unused)} 条未使用：{unused}" if unused else ""))
