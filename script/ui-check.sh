#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build/logs
focus="PetaMindaUITests"
if [[ -n "${1:-}" ]]; then focus="$focus/PetaMindaUITests/$1()"; fi
log="build/logs/interaction.log"
if ! python3 script/with-fixtures.py script/xcode.sh Debug test -collect-test-diagnostics never "-only-testing:$focus" >"$log" 2>&1; then
    grep -E 'error:|failed|issue|✘' "$log" | cut -c1-280 | tail -22 || true
    exit 1
fi
grep -E 'Test run with [1-9][0-9]* test.*passed' "$log"
