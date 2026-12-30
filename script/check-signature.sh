#!/bin/bash
# Inspect the built Release app, including entitlements that Xcode can add.
set -euo pipefail
cd "$(dirname "$0")/.."
app="build/Derived/Build/Products/Release/PetaMinda.app"
codesign --verify --strict --verbose "$app"
codesign -dv "$app" 2>&1 | grep -E 'flags=.*runtime' >/dev/null
codesign -d --entitlements - --xml "$app" 2>/dev/null | python3 -c '
import sys, plistlib
entitlements = plistlib.loads(sys.stdin.buffer.read())
for key in ("app-sandbox", "files.user-selected.read-write", "files.bookmarks.app-scope", "device.audio-input", "print"):
    if not entitlements.get("com.apple.security." + key):
        sys.exit("Missing entitlement " + key)
if entitlements.get("com.apple.security.get-task-allow") or entitlements.get("get-task-allow"):
    sys.exit("Debugging enabled in Release")
if any(k.startswith("com.apple.security.network") and v for k,v in entitlements.items()):
    sys.exit("Network entitlement found")
if any("temporary-exception" in k and v for k,v in entitlements.items()):
    sys.exit("Temporary sandbox exception in Release")
print("Sandbox, scoped file, audio and printing entitlements passed")'
/usr/libexec/PlistBuddy -c 'Print :NSMicrophoneUsageDescription' "$app/Contents/Info.plist" | grep -q 'audio'
# Only authored recipes and the twelve featured cutouts belong in Originals.
python3 - "$app" <<'PY'
from pathlib import Path
import sys

bundle = Path(sys.argv[1])
source = Path("Packages/MindaKit/Sources/MindaExamples/Originals")
complete = bundle / "Contents/Resources/MindaKit_MindaExamples.bundle/Contents/Resources/Originals"
if not complete.is_dir() or complete.is_symlink():
    sys.exit("Missing example resources")
allowed = {file.name for pattern in ("*.json", "*.png") for file in source.glob(pattern)}
if len(allowed) != 24 or sum(name.endswith(".json") for name in allowed) != 12:
    sys.exit("Unexpected number of example resources")
if allowed != {file.name for file in complete.iterdir()}:
    sys.exit("Unexpected files in example bundle")
for name in sorted(allowed):
    copy = complete / name
    if copy.is_symlink() or copy.read_bytes() != (source / name).read_bytes():
        sys.exit("Example differs from source " + name)
for file in bundle.rglob("*"):
    if file.suffix.lower() in {".imx", ".imtx", ".imm", ".exe", ".class", ".jar", ".dll"}:
        sys.exit("Unexpected reference format in app " + file.name)
print("Verified 12 example catalogs and 12 featured illustrations against source")
PY
