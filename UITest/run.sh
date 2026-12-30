#!/bin/bash
# Temporary iPhone checks for 2.11.0. Results are saved in $OUT, even after a failure.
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
run() { mkdir -p "$OUT/$(dirname "$1")" "/tmp/$(dirname "$1")"; perl -e 'alarm shift; exec @ARGV' 700 xcodebuild test-without-building -project UITest/Flow.xcodeproj -scheme FlowTests -destination "id=$SIM" -derivedDataPath /tmp/dd-ui -resultBundlePath "/tmp/$1.xcresult" -only-testing:"FlowTests/$1" > "$OUT/$1.log" 2>&1 || fail=1
  grep -E "Test Case.*(passed|failed)|error:|^TAPS" "$OUT/$1.log" | sort -u | tee -a "$OUT/summary.txt"
  xcrun xcresulttool export attachments --path "/tmp/$1.xcresult" --output-path "$OUT/$1" > /dev/null; find "$OUT/$1" -type f ! -name "*.png" ! -name manifest.json -delete; }
data() { echo "$(xcrun simctl get_app_container "$SIM" $B data)/Library/Application Support/PetalStretch/petal-data.json"; }
export SIM OUT
limit() { perl -e 'alarm shift; exec @ARGV' "$@"; }
store() { dirname "$(data)"; }
stop() { limit 40 xcrun simctl terminate "$SIM" $B; sleep 1; }
start() { limit 60 xcrun simctl launch "$SIM" $B; sleep 25; }
APP=/tmp/dd-new/Build/Products/Debug-iphonesimulator/PetalStretch.app
# Notes what the app is doing whenever it keeps the processor busy.
(n=0; while sleep 12; do p=$(pgrep -x PetalStretch | head -1); [ -n "$p" ] || continue; c=$(ps -o %cpu= -p "$p" | cut -d. -f1 | tr -d ' '); echo "$(date +%T) cpu $c load $(sysctl -n vm.loadavg)" >> "$OUT/cpu.txt"
  if [ "${c:-0}" -gt 70 ] && [ $n -lt 12 ]; then n=$((n+1)); sample "$p" 3 -file "$OUT/sample-$n-$(date +%H%M%S).txt" > /dev/null 2>&1; fi; done) &
WATCH=$!
xcrun simctl install "$SIM" "$APP"; start; stop
python3 -c 'import json,base64;d=json.load(open("UITest/saved-by-2.10.1.json"));open("/tmp/photo.jpg","wb").write(base64.b64decode(d["savedMoves"][0]["photoData"]))'
cp UITest/saved-by-2.10.1.json "$(data)"; cp "$(data)" "$OUT/data-old.json"
start; note "FILES after opening a 2.10.1 save: $(cd "$(store)" && find . -type f | sort | tr '\n' ' ')"
stop; cp "$(data)" "$OUT/data-first.json"
compare() { python3 - "$OUT" "$(store)/Stretches" "$1" "$2" <<'P' | tee -a "$OUT/summary.txt"
import json,sys,os
a,b=[json.load(open(f"{sys.argv[1]}/data-{x}.json")) for x in sys.argv[3:5]]; want=open("/tmp/photo.jpg","rb").read()
def plain(s): return {k:v for k,v in s.items() if k not in("photoData","photoFile")}
def routines(d): return [{**r,"steps":[plain(s) for s in r["steps"]]} for r in d["routines"]]
steps=[s for r in b["routines"] for s in r["steps"]]+b["savedMoves"]; named=[s["photoFile"] for s in steps if s.get("photoFile")]; files=os.listdir(sys.argv[2]) if os.path.isdir(sys.argv[2]) else []
print("DATA",*sys.argv[3:5],"routines",routines(a)==routines(b),"moves",[plain(s) for s in a["savedMoves"]]==[plain(s) for s in b["savedMoves"]],"journal",a["history"]==b["history"],len(b["history"]),"plan",a.get("weeklyPlan")==b.get("weeklyPlan"),"settings",a["preferences"]==b["preferences"],"photos",len(named),[any(x.startswith(i) and open(os.path.join(sys.argv[2],x),"rb").read()==want for x in files) for i in named],"files",len(files))
P
}
compare old first
run B_New/test0_scroll
run B_New/test1_flow
stop; cp "$(data)" "$OUT/data-before.json"
run B_New/test2_backup
stop; cp "$(data)" "$OUT/data-cleared.json"; compare before cleared
run B_New/test3_restore
stop; cp "$(data)" "$OUT/data-restored.json"; compare before restored
run D_Looks
run B_New/test4_reminder
plan() { stop; python3 - "$(data)" "$@" <<'P'
import json,sys,datetime
p,name,when=sys.argv[1:4]; d=json.load(open(p)); now=datetime.datetime.now()
t=now+datetime.timedelta(minutes=4) if when=="soon" else now.replace(hour=23,minute=59)
d["preferences"].update(reminderEnabled=True,remindOnPlannedDays=True,reminderHour=t.hour,reminderMinute=t.minute)
r=next(r for r in d["routines"] if r["name"]==name)
d["weeklyPlan"]=[{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","weekday":t.isoweekday()%7+1,"routineID":r["id"]}]
json.dump(d,open(p,"w"))
P
}
byfile() { find "$HOME/Library/Developer/CoreSimulator/Devices/$SIM/data/Library/UserNotifications" -name '*.plist' | while read -r f; do echo "  $(basename "$f"): $(plutil -p "$f" 2>/dev/null | grep -oE 'petal\.daily[^"]*' | sort -u | tr '\n' ';')"; done | grep petal | tee -a "$OUT/summary.txt"; }
note "EVERY DAY, reminder just turned on"; byfile
plan "After ballet" late; start; note "PLANNED TODAY, not done"; byfile
plan "Morning softness" late; start; note "PLANNED TODAY, done"; byfile
kill $WATCH; note "RESULT $([ $fail = 0 ] && echo PASS || echo FAIL)"; exit $fail
