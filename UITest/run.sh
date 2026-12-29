#!/bin/bash
# Temporary iPhone checks for 2.10.1. Results are saved in $OUT, even after a failure.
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
run() { xcodebuild test-without-building -project UITest/Flow.xcodeproj -scheme FlowTests -destination "id=$SIM" -derivedDataPath /tmp/dd-ui -resultBundlePath "/tmp/$1.xcresult" -only-testing:"FlowTests/$1" > "$OUT/$1.log" 2>&1 || fail=1
  grep -E "Test Case.*(passed|failed)|error:|^TAPS" "$OUT/$1.log" | sort -u | tee -a "$OUT/summary.txt"
  xcrun xcresulttool export attachments --path "/tmp/$1.xcresult" --output-path "$OUT/$1" > /dev/null; find "$OUT/$1" -type f ! -name "*.png" ! -name manifest.json -delete; }
data() { echo "$(xcrun simctl get_app_container "$SIM" $B data)/Library/Application Support/PetalStretch/petal-data.json"; }
xcrun simctl install "$SIM" /tmp/dd-new/Build/Products/Debug-iphonesimulator/PetalStretch.app
run E_Taps; mv /tmp/E_Taps.xcresult /tmp/old-taps.xcresult; mv "$OUT/E_Taps.log" "$OUT/E_Taps-old.log"
xcrun simctl uninstall "$SIM" $B; xcrun simctl install "$SIM" /tmp/dd-new/Build/Products/Debug-iphonesimulator/PetalStretch.app

export SIM OUT
store() { dirname "$(data)"; }
APP=/tmp/dd-new/Build/Products/Debug-iphonesimulator/PetalStretch.app
sips -s format jpeg -Z 700 docs/preview.png --out /tmp/photo.jpg > /dev/null
xcrun simctl install "$SIM" "$APP"
run B_New/test5_settings
plan() { xcrun simctl terminate "$SIM" $B; sleep 1; python3 - "$(data)" "$@" <<'P'
import json,sys,datetime
p,name,when=sys.argv[1:4]; d=json.load(open(p)); now=datetime.datetime.now()
t=now+datetime.timedelta(minutes=4) if when=="soon" else now.replace(hour=23,minute=59)
d["preferences"].update(reminderEnabled=True,remindOnPlannedDays=True,reminderHour=t.hour,reminderMinute=t.minute)
r=next(r for r in d["routines"] if r["name"]==name)
d["weeklyPlan"]=[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","weekday":t.isoweekday()%7+1,"routineID":r["id"]}]
json.dump(d,open(p,"w"))
P
}
waiting() { find "$HOME/Library/Developer/CoreSimulator/Devices/$SIM/data/Library/UserNotifications" -name '*.plist' -exec plutil -p {} \; 2>/dev/null | grep -oE 'petal\.daily[^"]*' | sort -u | tr '\n' ';'; }
byfile() { find "$HOME/Library/Developer/CoreSimulator/Devices/$SIM/data/Library/UserNotifications" -name '*.plist' | while read -r f; do echo "  $(basename "$f"): $(plutil -p "$f" 2>/dev/null | grep -oE 'petal\.daily[^"]*' | sort -u | tr '\n' ';')"; done | tee -a "$OUT/summary.txt"; }
note "EVERY DAY, reminder just turned on"; byfile
plan "Morning softness" late; xcrun simctl launch "$SIM" $B; sleep 20; note "PLANNED TODAY, not done"; byfile
xcrun simctl terminate "$SIM" $B; sleep 1
python3 - "$(data)" <<'P'
import json,sys,time,uuid
p=sys.argv[1]; d=json.load(open(p)); r=next(r for r in d["routines"] if r["name"]=="Morning softness")
d["history"].insert(0,{"id":str(uuid.uuid4()).upper(),"routineName":r["name"],"routineID":r["id"],"date":time.time()-978307200-60,"practicedSeconds":120,"completedHolds":4,"totalHolds":4,"finished":True,"feeling":"","note":""})
json.dump(d,open(p,"w"))
P
xcrun simctl launch "$SIM" $B; sleep 20; note "PLANNED TODAY, done"; byfile
note "RESULT $([ $fail = 0 ] && echo PASS || echo FAIL)"; exit $fail
