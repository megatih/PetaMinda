#!/bin/bash
# Build the editor and its renderers with optimizations in an isolated package.
set -euo pipefail
usage="usage: $0 [--smoke|--retention|--live|--overview|--canvas input-folder new-output-folder]"
if [[ "${1:-}" == "--canvas" ]]; then
  if [[ $# != 3 || ! -d "$2" || -z "$3" ]]; then echo "$usage" >&2; exit 2; fi
  base="$PWD"
  case "$2" in
    /*) input="$2" ;;
    *) input="$base/$2" ;;
  esac
  case "$3" in
    /*) output="$3" ;;
    *) output="$base/$3" ;;
  esac
  while [[ "$output" == */ && "$output" != / ]]; do output="${output%/}"; done
  parent="${output%/*}"
  if [[ -e "$output" || -L "$output" || ! -d "${parent:-/}" ]]; then echo "$usage" >&2; exit 2; fi
  input="$(cd "$input" && pwd -P)"
  parent="$(cd "${parent:-/}" && pwd -P)"
  # Keep the source collection separate, including through directory links.
  ancestor="$parent"
  while true; do
    if [[ "$ancestor" -ef "$input" ]]; then echo "$usage" >&2; exit 2; fi
    if [[ "$ancestor" == / ]]; then break; fi
    ancestor="${ancestor%/*}"
    ancestor="${ancestor:-/}"
  done
  export PM_CANVAS_INPUT="$input"
  export PM_CANVAS_OUTPUT="${parent%/}/${output##*/}"
elif [[ $# -gt 1 ]]; then echo "$usage" >&2; exit 2
fi
cd "$(dirname "$0")/.."
case "${1:-}" in
  "") export PM_PROFILE=full ;;
  --smoke) export PM_PROFILE=smoke ;;
  --live) export PM_PROFILE=live ;;
  --overview) export PM_PROFILE=overview ;;
  --retention) export PM_PROFILE=retention ;;
  --canvas) export PM_PROFILE=canvas ;;
  *) echo "$usage" >&2; exit 2 ;;
esac
mkdir -p build/Response
cd build/Response
link_input() {
  if [[ ! -e "$2" && ! -L "$2" ]]; then ln -s "$1" "$2"; fi
  [[ -L "$2" && "$(readlink "$2")" == "$1" ]] || {
    echo "Unexpected benchmark input at $2" >&2
    exit 1
  }
}
link_input ../../script/Benchmarks/Package.swift Package.swift
link_input ../../PetaMinda PetaMinda
link_input ../../script/Benchmarks/Tests Benchmarks
if [[ -L Package.resolved ]]; then echo "Unrecognized lockfile link" >&2; exit 1; fi
cp ../../script/Benchmarks/Package.resolved Package.resolved
exec swift test --force-resolved-versions --jobs 4 -c release --enable-testable-imports --filter EditorBenchmarks
