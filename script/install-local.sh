#!/bin/bash
# Build and verify a personal copy. Keep any working documents and library intact.
set -euo pipefail
usage="usage: $0 [destination-folder]"
if [[ $# -gt 1 ]]; then echo "$usage" >&2; exit 2; fi
if [[ $# == 1 ]]; then
  case "$1" in
    --help) echo "$usage"; exit 0 ;;
    -*|"") echo "$usage" >&2; exit 2 ;;
    /*) folder="$1" ;;
    *) folder="$PWD/$1" ;;
  esac
fi
cd "$(dirname "$0")/.."
if [[ $# == 0 ]]; then folder="$PWD/build/Local"; fi
xcrun swift script/BuildProcess.swift check Release
script/xcode.sh Release build -quiet
script/check-signature.sh
app="$PWD/build/Derived/Build/Products/Release/PetaMinda.app"
xcrun swift -swift-version 6 script/CopyRelease.swift "$app" "$folder"
script/check-signature.sh "$folder/PetaMinda.app"
