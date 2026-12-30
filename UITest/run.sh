#!/bin/bash
# Temporary iPhone checks for 2.11.0. Results are saved in $OUT, even after a failure.
set -uo pipefail
ROOT="$PWD"; OUT="$ROOT/out"; mkdir -p "$OUT"; B=com.personal.petalstretch
fail=0; note() { echo "$1" | tee -a "$OUT/summary.txt"; }
build() { xcodebuild -project "$1/PetalStretch.xcodeproj" -scheme PetalStretch -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath "$2" CODE_SIGNING_ALLOWED=NO build > "$OUT/build-$3.log" 2>&1 && note "BUILD $3 ok" || { note "BUILD $3 FAILED"; grep -E 'error:' "$OUT/build-$3.log" | sort -u | head -40 >> "$OUT/summary.txt"; exit 1; }; grep -E 'warning:' "$OUT/build-$3.log" | sort -u > "$OUT/warnings-$3.txt"; }
build "$ROOT/old" /tmp/dd-old old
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
xcrun simctl install "$SIM" /tmp/dd-old/Build/Products/Debug-iphonesimulator/PetalStretch.app

export SIM OUT
store() { dirname "$(data)"; }
APP=/tmp/dd-new/Build/Products/Debug-iphonesimulator/PetalStretch.app
sips -s format jpeg -Z 700 docs/preview.png --out /tmp/photo.jpg > /dev/null
run A_Previous
xcrun simctl terminate "$SIM" $B; sleep 1
# Photos on a stretch and a saved move, and enough practice for longer holds, in the file 2.9.0 saved.
python3 - "$(data)" <<'P'
import json,sys,base64,copy,uuid
p=sys.argv[1]; d=json.load(open(p)); photo=base64.b64encode(open("/tmp/photo.jpg","rb").read()).decode()
by={r["name"]:r for r in d["routines"]}
step=by["Morning softness"]["steps"][0]; step["photoData"]=photo
move=copy.deepcopy(step); move["id"]=str(uuid.uuid4()).upper(); move["name"]="Photo move"; d["savedMoves"]=[move]
for name in ("The desk reset","Lunge duet"):
    for day in range(1,5):
        h=copy.deepcopy(d["history"][0]); h.update(id=str(uuid.uuid4()).upper(),routineName=name,routineID=by[name]["id"],date=h["date"]-86400*day,practicedSeconds=200,completedHolds=4,totalHolds=4,finished=True)
        d["history"].append(h)
json.dump(d,open(p,"w"))
P
# Lets the old version put the photos in their own files.
xcrun simctl launch "$SIM" $B; sleep 25; xcrun simctl terminate "$SIM" $B; sleep 1
cp "$(data)" "$OUT/data-old.json"
xcrun simctl install "$SIM" "$APP"
xcrun simctl launch "$SIM" $B; sleep 25; note "FILES after first opening: $(cd "$(store)" && find . -type f | sort | tr '\n' ' ')"
cp "$(data)" "$OUT/data-first.json"; xcrun simctl terminate "$SIM" $B; sleep 1
compare() { python3 - "$OUT" "$(store)/Stretches" "$1" "$2" <<'P' | tee -a "$OUT/summary.txt"
import json,sys,os
a,b=[json.load(open(f"{sys.argv[1]}/data-{x}.json")) for x in sys.argv[3:5]]; want=open("/tmp/photo.jpg","rb").read()
def plain(s): return {k:v for k,v in s.items() if k not in("photoData","photoFile")}
def routines(d): return [{**r,"steps":[plain(s) for s in r["steps"]]} for r in d["routines"]]
steps=[s for r in b["routines"] for s in r["steps"]]+b["savedMoves"]; named=[s["photoFile"] for s in steps if s.get("photoFile")]; files=os.listdir(sys.argv[2])
print("DATA",*sys.argv[3:5],"routines",routines(a)==routines(b),"moves",[plain(s) for s in a["savedMoves"]]==[plain(s) for s in b["savedMoves"]],"journal",a["history"]==b["history"],len(b["history"]),"plan",a.get("weeklyPlan")==b.get("weeklyPlan"),"settings",a["preferences"]==b["preferences"],"photos",len(named),[any(x.startswith(i) and open(os.path.join(sys.argv[2],x),"rb").read()==want for x in files) for i in named],"files",len(files))
P
}
compare old first
run B_New/test1_flow
xcrun simctl terminate "$SIM" $B; sleep 1; cp "$(data)" "$OUT/data-before.json"
run B_New/test2_backup
xcrun simctl terminate "$SIM" $B; sleep 1; cp "$(data)" "$OUT/data-cleared.json"; compare before cleared
run B_New/test3_restore
xcrun simctl terminate "$SIM" $B; sleep 1; cp "$(data)" "$OUT/data-restored.json"; compare before restored
run D_Looks
run B_New/test4_reminder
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
byfile() { find "$HOME/Library/Developer/CoreSimulator/Devices/$SIM/data/Library/UserNotifications" -name '*.plist' | while read -r f; do echo "  $(basename "$f"): $(plutil -p "$f" 2>/dev/null | grep -oE 'petal\.daily[^"]*' | sort -u | tr '\n' ';')"; done | grep petal | tee -a "$OUT/summary.txt"; }
note "EVERY DAY, reminder just turned on"; byfile
plan "After ballet" late; xcrun simctl launch "$SIM" $B; sleep 25; note "PLANNED TODAY, not done"; byfile
plan "Morning softness" late; xcrun simctl launch "$SIM" $B; sleep 25; note "PLANNED TODAY, done"; byfile
note "RESULT $([ $fail = 0 ] && echo PASS || echo FAIL)"; exit $fail
