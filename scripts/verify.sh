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

echo "== 7. scheme points at the real target"
python3 - <<'PY'
import pathlib, re, sys
pbx_path = pathlib.Path("ShosFruits.xcodeproj/project.pbxproj")
scheme_path = pathlib.Path("ShosFruits.xcodeproj/xcshareddata/xcschemes/ShosFruits.xcscheme")
if not scheme_path.exists():
    print("  FAIL  shared scheme missing — xcodebuild -scheme will not find it")
    sys.exit(1)
pbx = pbx_path.read_text()
scheme = scheme_path.read_text()
targets = dict((name, uuid) for uuid, name in
    re.findall(r"([0-9A-F]{24}) /\* (ShosFruits\w*) \*/ = \{\s*\n\s*isa = PBXNativeTarget;", pbx))
if "ShosFruits" not in targets:
    print("  FAIL  app target not declared in pbxproj")
    sys.exit(1)
blueprints = set(re.findall(r'BlueprintIdentifier = "([0-9A-F]{24})"', scheme))
if blueprints != {targets["ShosFruits"]}:
    print(f"  FAIL  scheme blueprints {blueprints} != app target {{{targets['ShosFruits']}}}")
    sys.exit(1)
if 'ReferencedContainer = "container:ShosFruits.xcodeproj"' not in scheme:
    print("  FAIL  scheme points at a different container")
    sys.exit(1)
print(f"  ok    scheme -> {targets['ShosFruits']} (app), widget {targets.get('ShosFruitsWidget', 'n/a')}")
PY
[[ $? -ne 0 ]] && fail=1

echo "== 8. asset catalogue is buildable"
python3 - <<'PY'
import json, pathlib, sys
base = pathlib.Path("ShosFruits/Resources/Assets.xcassets")
problems = []

manifest = base / "AppIcon.appiconset/Contents.json"
if not manifest.exists():
    problems.append("AppIcon.appiconset/Contents.json missing")
else:
    data = json.loads(manifest.read_text())
    images = data.get("images", [])
    if not images:
        problems.append("app icon set has no images")
    for image in images:
        name = image.get("filename")
        if not name:
            # actool fails with "None of the input catalogs contained a matching
            # app icon set named AppIcon" when the entry has no filename.
            problems.append("app icon entry without 'filename' — run scripts/gen_icon.py")
            continue
        if not (base / "AppIcon.appiconset" / name).exists():
            problems.append(f"app icon references missing file: {name}")

for colorset in base.glob("*.colorset/Contents.json"):
    try:
        json.loads(colorset.read_text())
    except json.JSONDecodeError as exc:
        problems.append(f"{colorset}: {exc}")

catalogue = base / "Contents.json"
if not catalogue.exists():
    problems.append("catalogue Contents.json missing")

if problems:
    for p in problems:
        print(f"  FAIL  {p}")
    sys.exit(1)
print("  ok    icon references an existing PNG, coloursets parse")
PY
[[ $? -ne 0 ]] && fail=1

echo "== 9. project references resolve to real files"
python3 - <<'PY'
import re, pathlib, sys

pbx_path = pathlib.Path("ShosFruits.xcodeproj/project.pbxproj")
if not pbx_path.exists():
    print("  FAIL  project.pbxproj missing")
    sys.exit(1)
pbx = pbx_path.read_text()

def objects():
    out = {}
    for m in re.finditer(r"([0-9A-F]{24}) /\* .*? \*/ = \{(.*?)\n\t\t\t\};", pbx, re.S):
        out[m.group(1)] = m.group(2)
    for m in re.finditer(r"([0-9A-F]{24}) /\* .*? \*/ = \{(isa = [^\n]*?)\};", pbx):
        out.setdefault(m.group(1), m.group(2))
    return out

objs = objects()
groups = {u: b for u, b in objs.items() if "isa = PBXGroup" in b}
filerefs = {u: b for u, b in objs.items() if "isa = PBXFileReference" in b}

root_m = re.search(r"mainGroup = ([0-9A-F]{24})", pbx)
if not root_m:
    print("  FAIL  no mainGroup in pbxproj")
    sys.exit(1)
products = set()
prod = re.search(r"productRefGroup = ([0-9A-F]{24})", pbx)
if prod:
    products = set(re.findall(r"([0-9A-F]{24})", groups.get(prod.group(1), "")))

def field(body, key):
    m = re.search(rf"{key} = ([^;]+);", body)
    return m.group(1).strip().strip('"') if m else None

def children(body):
    m = re.search(r"children = \((.*?)\);", body, re.S)
    return re.findall(r"([0-9A-F]{24})", m.group(1)) if m else []

# A group without sourceTree makes Xcode resolve its path relative to nothing,
# which silently shifts every nested path by one level. That is what made actool
# look for Assets.xcassets one directory too high on CI.
no_tree = [n for u, b in groups.items()
           if "sourceTree" not in b
           and (n := re.search(r"ISA_PLACEHOLDER", b) or True)]
missing = []
resolved = 0

def walk(uuid, prefix, depth=0):
    global resolved
    if depth > 20:
        return
    body = groups.get(uuid)
    if body is None:
        return
    p = field(body, "path")
    base = prefix / p if p else prefix
    for child in children(body):
        if child in products:
            continue
        if child in groups:
            walk(child, base, depth + 1)
        elif child in filerefs:
            cp = field(filerefs[child], "path")
            if not cp:
                continue
            resolved += 1
            target = base / cp
            if not target.exists():
                missing.append(str(target))

walk(root_m.group(1), pathlib.Path("."))

problems = []
if resolved == 0:
    problems.append("no file references resolved — group tree broken")
for m in missing:
    problems.append(f"missing on disk: {m}")
for uuid, body in groups.items():
    if "sourceTree" not in body:
        problems.append("a PBXGroup has no sourceTree (paths shift by one level)")

if problems:
    for p in problems:
        print(f"  FAIL  {p}")
    sys.exit(1)
print(f"  ok    {resolved} file references resolve, every group has sourceTree")
PY
[[ $? -ne 0 ]] && fail=1

echo
if [[ $fail -eq 0 ]]; then
  echo "All checks passed."
else
  echo "Some checks failed."
  exit 1
fi
