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
