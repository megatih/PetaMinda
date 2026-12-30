"""Catch collisions between literal shortcuts in the main menus before UI testing."""
import re
from pathlib import Path


def key_bindings(source):
    expression = r'[kK]eyboardShortcut\(\s*("(?:[^"\\]|\\.)"|\.\w+)\s*(?:,\s*modifiers:\s*(\[[^\]]*]|\.\w+))?\s*\)'
    for match in re.finditer(expression, source):
        key, flags = match.groups()
        if key in {".cancelAction", ".defaultAction"}:
            continue
        modifiers = sorted(re.findall(r'\.(\w+)', flags or ".command"))
        yield ("+".join(modifiers + [key]), 1 + source.count("\n", 0, match.start()))


def check():
    bindings = {}
    paths = {p for p in Path("PetaMinda").rglob("*.swift")
             if "Menu" in p.stem or "Commands" in p.stem or p.stem in ("IdeaContentView", "PictureInspector")}
    for path in sorted(paths):
        for key, line in key_bindings(path.read_text(encoding="utf-8")):
            location = f"{path}:{line}"
            if key in bindings:
                raise SystemExit(f"Shortcut {key} is assigned at {bindings[key]} and {location}")
            bindings[key] = location
    if not bindings:
        raise SystemExit("No menu shortcuts found")
    print(f"Checked {len(bindings)} distinct literal menu shortcuts.")


if __name__ == "__main__":
    check()
