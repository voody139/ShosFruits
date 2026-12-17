#!/usr/bin/env bash
#
# Sanity checks that run on any machine with python3, including this one.
# It cannot compile Swift (that needs macOS), but it catches the mistakes that
# actually break a first Xcode open: missing files, unbalanced braces, plist
# syntax, duplicate type names, and a stale project file.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fail=0
note() { printf '  %s\n' "$*"; }
bad()  { printf '  FAIL  %s\n' "$*"; fail=1; }
ok()   { printf '  ok    %s\n' "$*"; }

echo "== 1. file presence"
python3 - <<'PY'
import pathlib, sys, importlib.util
spec = importlib.util.spec_from_file_location("gen", "scripts/gen_project.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
missing = [p for p in mod.APP_SOURCES + mod.WIDGET_SOURCES + mod.APP_RESOURCES
           + list(mod.APP_OTHER) + list(mod.WIDGET_OTHER) + list(mod.ROOT_OTHER)
           if not pathlib.Path(p).exists()]
if missing:
    for m in missing:
        print("  FAIL  missing", m)
    sys.exit(1)
print(f"  ok    {len(mod.APP_SOURCES)} app sources, {len(mod.WIDGET_SOURCES)} widget sources")
PY
[[ $? -ne 0 ]] && fail=1

echo "== 2. brace and paren balance per Swift file"
python3 - <<'PY'
import pathlib, sys
bad = 0
for path in sorted(pathlib.Path(".").rglob("*.swift")):
    text = path.read_text()
    for open_ch, close_ch in (("{", "}"), ("(", ")"), ("[", "]")):
        if text.count(open_ch) != text.count(close_ch):
            print(f"  FAIL  {path}: {open_ch}{close_ch} imbalance "
                  f"{text.count(open_ch)}/{text.count(close_ch)}")
            bad = 1
    if "\t" in text:
        print(f"  WARN  {path}: contains tabs")
if not bad:
    print("  ok    all swift files balanced")
sys.exit(bad)
PY
[[ $? -ne 0 ]] && fail=1

echo "== 3. plist syntax"
python3 - <<'PY'
import pathlib, plistlib, sys
bad = 0
for path in sorted(pathlib.Path(".").rglob("*.plist")) + sorted(pathlib.Path(".").rglob("*.entitlements")):
    try:
        with path.open("rb") as handle:
            plistlib.load(handle)
    except Exception as exc:  # noqa: BLE001
        print(f"  FAIL  {path}: {exc}")
        bad = 1
if not bad:
    print("  ok    every plist and entitlements file parses")
sys.exit(bad)
PY
[[ $? -ne 0 ]] && fail=1

echo "== 4. duplicate top-level type declarations"
python3 - <<'PY'
import pathlib, re, sys, collections
pattern = re.compile(r"^\s*(?:public |internal |private |fileprivate )?"
                     r"(struct|enum|final class|class|protocol|extension) (\w+)", re.M)
seen = collections.defaultdict(set)
for path in pathlib.Path(".").rglob("*.swift"):
    for kind, name in pattern.findall(path.read_text()):
        seen[(kind, name)].add(str(path))
problems = {k: v for k, v in seen.items()
            if len(v) > 1 and k[0] != "extension"}
for (kind, name), files in problems.items():
    print(f"  FAIL  {kind} {name} declared in {', '.join(sorted(files))}")
if not problems:
    print(f"  ok    {len(seen)} unique declarations, no duplicates")
sys.exit(1 if problems else 0)
PY
[[ $? -ne 0 ]] && fail=1

echo "== 5. generated project references every file"
if [[ -f ShosFruits.xcodeproj/project.pbxproj ]]; then
  python3 - <<'PY'
import pathlib, re, sys, importlib.util
spec = importlib.util.spec_from_file_location("gen", "scripts/gen_project.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
pbx = pathlib.Path("ShosFruits.xcodeproj/project.pbxproj").read_text()
missing = [p for p in mod.APP_SOURCES + mod.WIDGET_SOURCES
           if pathlib.Path(p).name not in pbx]
if missing:
    for m in missing:
        print("  FAIL  not in project:", m)
    print("  hint  run python3 scripts/gen_project.py")
    sys.exit(1)
print("  ok    project references all sources")
PY
  [[ $? -ne 0 ]] && fail=1
else
  bad "ShosFruits.xcodeproj/project.pbxproj missing — run scripts/gen_project.py"
fi

echo "== 6. capability matrix consistency"
python3 - <<'PY'
import pathlib, re, sys
caps = pathlib.Path("ShosFruits/Core/Capabilities.swift").read_text()
ids = set(re.findall(r'id: "([\w.]+)"', caps))
plugins = pathlib.Path("ShosFruits/Core/Plugin/PluginRegistry.swift").read_text()
# Only look inside featureIDs: [...] arrays; module ids and SF Symbols share the
# same dotted shape and must not be mistaken for capability keys.
referenced = set()
for block in re.findall(r"featureIDs:\s*\[([^\]]*)\]", plugins, re.S):
    referenced.update(re.findall(r'"([\w.]+)"', block))
unknown = {r for r in referenced if r not in ids}
if unknown:
    for u in sorted(unknown):
        print(f"  FAIL  plugin references unknown capability: {u}")
    sys.exit(1)
print(f"  ok    {len(ids)} capabilities, all plugin references resolve")
PY
[[ $? -ne 0 ]] && fail=1

echo
if [[ $fail -eq 0 ]]; then
  echo "All checks passed."
else
  echo "Some checks failed."
  exit 1
fi
