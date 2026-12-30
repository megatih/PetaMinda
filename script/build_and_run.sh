#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mode="${1:-run}"
case "$mode" in
  run|--debug|--logs|--telemetry|--verify) ;;
  *) echo "usage: $0 [run|--debug|--logs|--telemetry|--verify]" >&2; exit 2 ;;
esac
app="$PWD/build/Derived/Build/Products/Debug/PetaMinda.app"
# Ask the development copy to quit normally, respecting save sheets and cancellation.
if pgrep -fx "$app/Contents/MacOS/PetaMinda" >/dev/null; then
  /usr/bin/osascript -e "tell application \"$app\" to quit"
  if pgrep -fx "$app/Contents/MacOS/PetaMinda" >/dev/null; then
    echo "The development copy is still open. Save or cancel unsaved changes before retrying." >&2
    exit 1
  fi
fi
script/xcode.sh Debug build -quiet
if [[ "$mode" == --debug ]]; then
  exec lldb -- "$app/Contents/MacOS/PetaMinda"
fi
/usr/bin/open -n "$app"
case "$mode" in
  --logs) exec /usr/bin/log stream --info --style compact --predicate 'process == "PetaMinda"' ;;
  --telemetry) exec /usr/bin/log stream --info --style compact --predicate 'subsystem == "io.github.megatih.PetaMinda"' ;;
  --verify) sleep 2; pgrep -fx "$app/Contents/MacOS/PetaMinda" ;;
esac
