#!/bin/bash
# Inspect the actual Release bundle, including Xcode-generated entitlements.
set -euo pipefail
exec python3 "$(dirname "$0")/release_check.py" "$@"
