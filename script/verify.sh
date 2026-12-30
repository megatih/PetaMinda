#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/logs
run_check() {
  local key="$1"
  shift
  local log="build/logs/$key.log"
  echo "Checking $key"
  if ! "$@" >"$log" 2>&1; then
    grep -E 'error:|failed|issue|✘' "$log" | cut -c1-300 | tail -20 || true
    tail -10 "$log" | cut -c1-240
    exit 1
  fi
  if grep -E '^.*/(PetaMinda[^/]*|MindaKit)/.*: warning:' "$log" | grep -v '/.build/' ; then
    echo 'Fix project warnings before promotion.' >&2
    exit 1
  fi
  if [[ "$key" == unit || "$key" == interface ]]; then
    grep -E 'Test run with [1-9][0-9]* test.*passed' "$log" || {
      echo "No successful Swift Testing run recorded in $log" >&2
      exit 1
    }
  fi
  tail -3 "$log"
}
python3 script/shortcuts.py
run_check package swift test --package-path Packages/MindaKit --enable-code-coverage
coverage=$(swift test --package-path Packages/MindaKit --show-codecov-path)
python3 script/coverage.py "$coverage" | tee build/logs/coverage.log
if [[ "${1:-}" == "--package" ]]; then exit 0; fi
run_check debug script/xcode.sh Debug build-for-testing
run_check unit script/xcode.sh Debug test-without-building -only-testing:PetaMindaTests
if [[ "${1:-}" == "--ui" ]]; then
  run_check interface python3 script/with-fixtures.py --all
  expected=$(grep -c '^Running PetaMindaUITests/' build/logs/interface.log)
  passed=$(grep -c 'Test run with [1-9][0-9]* test.*passed' build/logs/interface.log)
  if [[ "$expected" != "$passed" || "$expected" == 0 ]]; then
    echo "Expected $expected UI scenarios but verified $passed" >&2
    exit 1
  fi
fi
run_check release script/xcode.sh Release build
app="build/Derived/Build/Products/Release/PetaMinda.app"
codesign --verify --strict --verbose "$app"
codesign -d --entitlements - --xml "$app" 2>/dev/null | python3 -c '
import sys, plistlib
entitlements = plistlib.loads(sys.stdin.buffer.read())
for key in ("app-sandbox", "files.user-selected.read-write", "files.bookmarks.app-scope", "device.audio-input"):
    if not entitlements.get("com.apple.security." + key):
        sys.exit("Missing entitlement " + key)
if any(k.startswith("com.apple.security.network") and v for k,v in entitlements.items()):
    sys.exit("Network entitlement found")
if any("temporary-exception" in k and v for k,v in entitlements.items()):
    sys.exit("Temporary sandbox exception in Release")
print("Sandbox, scoped file and audio entitlements passed")'
/usr/libexec/PlistBuddy -c 'Print :NSMicrophoneUsageDescription' "$app/Contents/Info.plist" | grep -q 'audio'
echo "Selected checks passed."
