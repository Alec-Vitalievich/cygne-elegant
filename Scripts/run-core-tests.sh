#!/bin/bash
set -euo pipefail
project_dir="$(cd "$(dirname "$0")/.." && pwd)"
test_build_dir="$(mktemp -d)"
trap 'rm -rf "$test_build_dir"' EXIT
if command -v xcrun >/dev/null 2>&1; then
  compiler=(xcrun swiftc -target "$(uname -m)-apple-macosx13.0")
elif [[ "$(uname -s)" == Linux ]] && command -v swiftc >/dev/null 2>&1; then
  compiler=(swiftc)
else
  echo 'Install Xcode command line tools on macOS or Swift on Linux.'
  exit 1
fi
"${compiler[@]}" -swift-version 5 \
  "$project_dir/PetalStretch/Core/AppLook.swift" \
  "$project_dir/PetalStretch/Core/VisualCue.swift" \
  "$project_dir/PetalStretch/Core/Models.swift" \
  "$project_dir/PetalStretch/Core/Catalog.swift" \
  "$project_dir/PetalStretch/Core/SessionClock.swift" \
  "$project_dir/PetalStretch/Core/SpokenCue.swift" \
  "$project_dir/PetalStretch/Core/TimeFit.swift" \
  "$project_dir/PetalStretch/Core/PracticeCalendar.swift" \
  "$project_dir/PetalStretch/Core/AudioTrackRenderer.swift" \
  "$project_dir/PetalStretch/Core/PetalTransfer.swift" \
  "$project_dir/PetalStretch/Core/BackupLog.swift" \
  "$project_dir/PetalStretch/Core/Flexibility.swift" \
  "$project_dir/PetalStretch/Core/WeekPlan.swift" \
  "$project_dir/PetalStretch/Core/Reminders.swift" \
  "$project_dir/PetalStretch/Core/StretchPhotos.swift" \
  "$project_dir/PetalStretch/Core/Practice.swift" \
  "$project_dir/PetalStretch/Core/QuickFlow.swift" \
  "$project_dir/Tests/BackupTests.swift" \
  "$project_dir/Tests/FlexibilityTests.swift" \
  "$project_dir/Tests/SessionExtrasTests.swift" \
  "$project_dir/Tests/StretchPhotoTests.swift" \
  "$project_dir/Tests/main.swift" \
  -o "$test_build_dir/PetalCoreTests"
"$test_build_dir/PetalCoreTests" "$project_dir/Examples/Timer-Check.json"
