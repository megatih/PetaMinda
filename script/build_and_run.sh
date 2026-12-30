#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
usage="usage: $0 [run|--debug|--logs|--telemetry|--verify]"
if [[ $# -gt 1 ]]; then echo "$usage" >&2; exit 2; fi
mode="${1-run}"
case "$mode" in
  run|--debug|--logs|--telemetry|--verify) ;;
  --help) echo "$usage"; exit 0 ;;
  *) echo "$usage" >&2; exit 2 ;;
esac
app="$PWD/build/Derived/Build/Products/Debug/PetaMinda.app"
# Scope any request to quit to this checkout's Debug build.
if [[ "$mode" == --verify ]]; then
  xcrun swift script/BuildProcess.swift check Debug
else
  xcrun swift script/BuildProcess.swift quit Debug
fi
script/xcode.sh Debug build -quiet
if [[ "$mode" == --debug ]]; then
  exec lldb -- "$app/Contents/MacOS/PetaMinda"
fi
if [[ "$mode" == --verify ]]; then
  /usr/bin/open -n -g -j "$app" --args -ApplePersistenceIgnoreState YES -PetaMindaTemporaryLibrary "$(uuidgen)"
  pid=$(xcrun swift script/BuildProcess.swift launched Debug)
  pgrep -x PetaMinda | grep -Fx "$pid"
  xcrun swift script/BuildProcess.swift quit Debug "$pid"
  exit 0
fi
/usr/bin/open -n "$app"
case "$mode" in
  --logs) exec /usr/bin/log stream --info --style compact --predicate 'process == "PetaMinda"' ;;
  --telemetry) exec /usr/bin/log stream --info --style compact --predicate 'subsystem == "io.github.megatih.PetaMinda"' ;;
esac
