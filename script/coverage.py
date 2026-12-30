"""Check LLVM executable-line coverage without counting dependency or test code."""
import json
import sys
from collections import defaultdict

report = json.load(open(sys.argv[1], encoding="utf-8"))
modules = defaultdict(lambda: [0, 0])
for datum in report["data"]:
    for source in datum["files"]:
        if "/MindaKit/Sources/" not in source["filename"]:
            continue
        name = source["filename"].split("/MindaKit/Sources/")[-1].split("/")[0]
        lines = source["summary"]["lines"]
        modules[name][0] += lines["covered"]
        modules[name][1] += lines["count"]
passed = True
covered = total = 0
for name, (a, b) in sorted(modules.items()):
    if b:
        print(f"{name}: {a}/{b} ({a / b:.2%})")
    if name in {"MindaCore", "MindaFiles", "MindaGeometry"}:
        covered += a
        total += b
        passed &= b > 0 and 10 * a >= 9 * b
if not total or not {"MindaCore", "MindaFiles", "MindaGeometry"}.issubset(modules):
    sys.exit("Missing coverage for required modules")
print(f"Core total: {covered}/{total} ({covered / total:.2%})")
if not passed:
    sys.exit("Core module coverage below 90%")
