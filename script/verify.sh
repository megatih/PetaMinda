#!/bin/bash
set -euo pipefail
usage="usage: $0 [--package|--ui]"
if [[ $# -gt 1 ]]; then echo "$usage" >&2; exit 2; fi
if [[ $# == 1 ]]; then
  case "$1" in
    --package|--ui) ;;
    --help) echo "$usage"; exit 0 ;;
    *) echo "$usage" >&2; exit 2 ;;
  esac
fi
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
python3 script/test_features.py
python3 script/test_response.py
python3 script/test_release_check.py
python3 script/test_commands.py
python3 script/test_source.py
python3 script/source_check.py
run_check package swift test --package-path Packages/MindaKit --force-resolved-versions --enable-code-coverage
python3 script/release_check.py --package
python3 script/features.py --package build/logs/package.log
coverage=$(swift test --package-path Packages/MindaKit --force-resolved-versions --show-codecov-path)
python3 script/coverage.py "$coverage" | tee build/logs/coverage.log
if [[ "${1:-}" == "--package" ]]; then exit 0; fi
run_check debug script/xcode.sh Debug build-for-testing
python3 script/localization.py
run_check unit script/xcode.sh Debug test-without-building -only-testing:PetaMindaTests
python3 script/features.py --unit build/logs/unit.log
if [[ "${1:-}" == "--ui" ]]; then
  run_check galleries python3 script/with-fixtures.py script/xcode.sh Debug test-without-building \
    -collect-test-diagnostics never -parallel-testing-enabled NO -only-testing:PetaMindaTests \
    '-only-testing:PetaMindaUITests/PetaMindaUITests/exampleBrowser()' \
    '-only-testing:PetaMindaUITests/PetaMindaUITests/illustrations()'
  python3 script/features.py --galleries build/logs/galleries.log
  run_check interface python3 script/with-fixtures.py --all
  python3 script/features.py --ui build/logs/interface.log
  expected=$(grep -c '^Running PetaMindaUITests/' build/logs/interface.log)
  passed=$(grep -c 'Test run with [1-9][0-9]* test.*passed' build/logs/interface.log)
  if [[ "$expected" != "$passed" || "$expected" == 0 ]]; then
    echo "Expected $expected UI scenarios but verified $passed" >&2
    exit 1
  fi
fi
run_check release script/xcode.sh Release build
script/check-signature.sh
echo "Selected checks passed."
