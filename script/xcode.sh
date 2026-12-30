#!/bin/bash
# Consistent local signing and derived data for development and CI.
set -euo pipefail
cd "$(dirname "$0")/.."
configuration="${1:-Debug}"
shift
exec xcodebuild -project PetaMinda.xcodeproj -scheme PetaMinda -configuration "$configuration" \
  -derivedDataPath "$PWD/build/Derived" -destination "platform=macOS,arch=$(uname -m)" \
  -onlyUsePackageVersionsFromResolvedFile DEVELOPMENT_TEAM= CODE_SIGN_IDENTITY=- "$@"
