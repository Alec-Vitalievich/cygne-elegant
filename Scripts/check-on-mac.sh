#!/bin/bash
set -euo pipefail
project_dir="$(cd "$(dirname "$0")/.." && pwd)"
bash "$project_dir/Scripts/run-core-tests.sh"
derived_dir="$(mktemp -d)"
trap 'rm -rf "$derived_dir"' EXIT
xcodebuild -project "$project_dir/PetalStretch.xcodeproj" \
  -scheme PetalStretch -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath "$derived_dir" CODE_SIGNING_ALLOWED=NO build
