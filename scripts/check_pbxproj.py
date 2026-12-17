#!/usr/bin/env python3
"""
Validates ShosFruits.xcodeproj/project.pbxproj the way Xcode does.

Two jobs:

1. Parse the file as an OpenStep property list. This is a real parser, not a
   brace counter, because the failure mode that actually breaks Xcode is a
   *semantic* quoting mistake. `sourceTree = <group>;` is a perfectly balanced
   file that Xcode rejects with "The project is damaged and cannot be opened due
   to a parse error", because unquoted `<...>` means NSData, not the string
   "<group>".

2. Resolve every PBXFileReference through the group tree and check that the
   resulting path exists on disk. A group without a usable sourceTree shifts the
   whole tree by one level, which surfaces later as a misleading actool error
   about a missing app icon.

Usage:  python3 scripts/check_pbxproj.py [path]
Exit:   0 clean, 1 problems (printed), 2 cannot parse.
"""
from __future__ import annotations

import pathlib
import re
import sys

# --- OpenStep plist parser -------------------------------------------------

class ParseError(Exception):
    pass


class Parser:
    """Minimal but honest OpenStep plist parser.

    Supports the subset Xcode emits: dictionaries, arrays, quoted and unquoted
    strings, comments, and rejects bare `<...>` (binary data) with a clear
    message, because a bare `<group>` is precisely the bug we are hunting.
    """

    def __init__(self, text: str) -> None:
        self.text = text
        self.pos = 0

    def error(self, message: str) -> ParseError:
        line = self.text.count("\n", 0, self.pos) + 1
        column = self.pos - (self.text.rfind("\n", 0, self.pos) + 1) + 1
        return ParseError(f"{message} at line {line}:{column}")

    def skip(self) -> None:
        while self.pos < len(self.text):
            char = self.text[self.pos]
            if char in " \t\r\n":
                self.pos += 1
            elif self.text.startswith("/*", self.pos):
                end = self.text.find("*/", self.pos + 2)
                if end == -1:
                    raise self.error("unterminated /* comment")
                self.pos = end + 2
            elif self.text.startswith("//", self.pos):
                end = self.text.find("\n", self.pos)
                self.pos = len(self.text) if end == -1 else end + 1
            else:
                return

    def expect(self, char: str) -> None:
        self.skip()
        if self.pos >= len(self.text) or self.text[self.pos] != char:
            found = self.text[self.pos:self.pos + 20] if self.pos < len(self.text) else "EOF"
            raise self.error(f"expected {char!r}, found {found!r}")
        self.pos += 1

    def parse(self):
        value = self.parse_value()
        self.skip()
        if self.pos != len(self.text):
            raise self.error("trailing content after root object")
        return value

    def parse_value(self):
        self.skip()
        if self.pos >= len(self.text):
            raise self.error("unexpected end of file")
        char = self.text[self.pos]
        if char == "{":
            return self.parse_dict()
        if char == "(":
            return self.parse_array()
        if char == '"':
            return self.parse_quoted()
        if char == "<":
            snippet = self.text[self.pos:self.pos + 20].split("\n")[0]
            raise self.error(
                f"bare {snippet!r}: in an OpenStep plist <...> means binary data. "
                f"Strings made of punctuation must be quoted, e.g. "
                f'sourceTree = "<group>";'
            )
        return self.parse_unquoted()

    def parse_dict(self) -> dict:
        self.expect("{")
        result: dict[str, object] = {}
        while True:
            self.skip()
            if self.pos < len(self.text) and self.text[self.pos] == "}":
                self.pos += 1
                return result
            key = self.parse_value()
            if not isinstance(key, str):
                raise self.error(f"dictionary key must be a string, got {type(key).__name__}")
            self.expect("=")
            result[key] = self.parse_value()
            self.expect(";")

    def parse_array(self) -> list:
        self.expect("(")
        result: list[object] = []
        while True:
            self.skip()
            if self.pos < len(self.text) and self.text[self.pos] == ")":
                self.pos += 1
                return result
            result.append(self.parse_value())
            self.skip()
            if self.pos < len(self.text) and self.text[self.pos] == ",":
                self.pos += 1
            else:
                self.expect(")")

    def parse_quoted(self) -> str:
        self.expect('"')
        out: list[str] = []
        while self.pos < len(self.text):
            char = self.text[self.pos]
            if char == "\\":
                self.pos += 1
                if self.pos < len(self.text):
                    out.append(self.text[self.pos])
                    self.pos += 1
                continue
            if char == '"':
                self.pos += 1
                return "".join(out)
            out.append(char)
            self.pos += 1
        raise self.error("unterminated quoted string")

    def parse_unquoted(self) -> str:
        start = self.pos
        allowed = set("abcdefghijklmnopqrstuvwxyz"
                      "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
                      "0123456789_$/:.-")
        while self.pos < len(self.text) and self.text[self.pos] in allowed:
            self.pos += 1
        if self.pos == start:
            raise self.error(f"unexpected character {self.text[self.pos]!r}")
        return self.text[start:self.pos]


# --- validation ------------------------------------------------------------

def validate(path: pathlib.Path) -> int:
    text = path.read_text()

    if not text.startswith("// !$*UTF8*$!"):
        print("  FAIL  missing '// !$*UTF8*$!' header (Xcode requires it)")
        return 1

    try:
        root = Parser(text).parse()
    except ParseError as exc:
        print(f"  FAIL  {exc}")
        return 2

    if not isinstance(root, dict):
        print("  FAIL  root object is not a dictionary")
        return 1

    objects = root.get("objects")
    if not isinstance(objects, dict):
        print("  FAIL  no 'objects' dictionary")
        return 1

    groups = {k: v for k, v in objects.items()
              if isinstance(v, dict) and v.get("isa") == "PBXGroup"}
    filerefs = {k: v for k, v in objects.items()
                if isinstance(v, dict) and v.get("isa") == "PBXFileReference"}

    problems: list[str] = []

    # mainGroup / productRefGroup live on the PBXProject object that rootObject
    # points at, not at the root of the file.
    project_uuid = root.get("rootObject")
    project = objects.get(project_uuid) if isinstance(project_uuid, str) else None
    if not isinstance(project, dict) or project.get("isa") != "PBXProject":
        problems.append(f"rootObject {project_uuid!r} is not a PBXProject")

    project = project if isinstance(project, dict) else {}
    main_group = project.get("mainGroup")
    if main_group not in groups:
        problems.append(f"mainGroup {main_group!r} is not a PBXGroup")

    products: set[str] = set()
    product_group = project.get("productRefGroup")
    if product_group in groups:
        products = {c for c in groups[product_group].get("children", [])
                    if isinstance(c, str)}

    for gid, body in groups.items():
        if "sourceTree" not in body:
            problems.append(f"group {gid} has no sourceTree (paths shift by one level)")
        elif not isinstance(body["sourceTree"], str):
            problems.append(f"group {gid} sourceTree is not a string")

    resolved = 0
    missing: list[str] = []

    def walk(uuid: str, prefix: pathlib.Path, depth: int = 0) -> None:
        nonlocal resolved
        if depth > 30:
            return
        body = groups.get(uuid)
        if body is None:
            return
        component = body.get("path")
        base = prefix / component if isinstance(component, str) else prefix
        for child in body.get("children", []):
            if not isinstance(child, str) or child in products:
                continue
            if child in groups:
                walk(child, base, depth + 1)
            elif child in filerefs:
                ref_path = filerefs[child].get("path")
                if not isinstance(ref_path, str):
                    continue
                resolved += 1
                target = base / ref_path
                if not target.exists():
                    missing.append(str(target))

    walk(main_group, pathlib.Path("."))

    if resolved == 0:
        problems.append("no file references resolved — group tree is broken")
    problems.extend(f"missing on disk: {m}" for m in missing)

    if problems:
        for problem in problems:
            print(f"  FAIL  {problem}")
        return 1

    print(f"  ok    parses as OpenStep plist, {resolved} file references resolve, "
          f"{len(groups)} groups all carry sourceTree")
    return 0


def main() -> int:
    target = pathlib.Path(sys.argv[1] if len(sys.argv) > 1
                          else "ShosFruits.xcodeproj/project.pbxproj")
    if not target.exists():
        print(f"  FAIL  {target} does not exist")
        return 1
    return validate(target)


if __name__ == "__main__":
    sys.exit(main())
