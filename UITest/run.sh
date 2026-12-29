#!/bin/bash
# Temporary iPhone checks for 2.9.0. Results are saved in $OUT, even after a failure.
set -uo pipefail
ROOT="$PWD"; OUT="$ROOT/out"; mkdir -p "$OUT"; B=com.personal.petalstretch
fail=0; note() { echo "$1" | tee -a "$OUT/summary.txt"; }
build() { xcodebuild -project "$1/PetalStretch.xcodeproj" -scheme PetalStretch -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath "$2" CODE_SIGNING_ALLOWED=NO build > "$OUT/build-$3.log" 2>&1 && note "BUILD $3 ok" || { note "BUILD $3 FAILED"; grep -E 'error:' "$OUT/build-$3.log" | sort -u | head -40 >> "$OUT/summary.txt"; exit 1; }; grep -E 'warning:' "$OUT/build-$3.log" | sort -u > "$OUT/warnings-$3.txt"; }
build "$ROOT" /tmp/dd-new new
(cd UITest && xcodegen generate -q && xcodebuild -project Flow.xcodeproj -scheme FlowTests -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath /tmp/dd-ui build-for-testing) > "$OUT/build-ui.log" 2>&1 || { note "UI TEST BUILD FAILED"; grep error: "$OUT/build-ui.log" | sort -u >> "$OUT/summary.txt"; exit 1; }
SIM=$(xcrun simctl list devices available -j | python3 -c '
import json,sys
d=json.load(sys.stdin)["devices"]
r=sorted((k for k in d if "iOS" in k and any("iPhone" in x["name"] for x in d[k])),key=lambda k:[int(n) for n in k.split("iOS-")[1].split("-")])[-1]
p=[x for x in d[r] if "iPhone" in x["name"]]
x=next((x for x in p if x["name"].endswith(("17","16"))),p[0]);print(r,x["name"],file=sys.stderr);print(x["udid"])' 2>> "$OUT/summary.txt")
xcrun simctl boot "$SIM"; xcrun simctl bootstatus "$SIM" -b > /dev/null
run() { mkdir -p "$OUT/$(dirname "$1")" "/tmp/$(dirname "$1")"; xcodebuild test-without-building -project UITest/Flow.xcodeproj -scheme FlowTests -destination "id=$SIM" -derivedDataPath /tmp/dd-ui -resultBundlePath "/tmp/$1.xcresult" -only-testing:"FlowTests/$1" > "$OUT/$1.log" 2>&1 || fail=1
  grep -E "Test Case.*(passed|failed)|error:|^TAPS" "$OUT/$1.log" | sort -u | tee -a "$OUT/summary.txt"
  xcrun xcresulttool export attachments --path "/tmp/$1.xcresult" --output-path "$OUT/$1" > /dev/null; find "$OUT/$1" -type f ! -name "*.png" ! -name manifest.json -delete; }
data() { echo "$(xcrun simctl get_app_container "$SIM" $B data)/Library/Application Support/PetalStretch/petal-data.json"; }
xcrun simctl install "$SIM" /tmp/dd-new/Build/Products/Debug-iphonesimulator/PetalStretch.app
run B_New/test3_player
note "RESULT $([ $fail = 0 ] && echo PASS || echo FAIL)"; exit $fail
