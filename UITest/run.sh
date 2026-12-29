#!/bin/bash
# Temporary iPhone checks for 2.10.1. Results are saved in $OUT, even after a failure.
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
run() { xcodebuild test-without-building -project UITest/Flow.xcodeproj -scheme FlowTests -destination "id=$SIM" -derivedDataPath /tmp/dd-ui -resultBundlePath "/tmp/$1.xcresult" -only-testing:"FlowTests/$1" > "$OUT/$1.log" 2>&1 || fail=1
  grep -E "Test Case.*(passed|failed)|error:|^TAPS" "$OUT/$1.log" | sort -u | tee -a "$OUT/summary.txt"
  xcrun xcresulttool export attachments --path "/tmp/$1.xcresult" --output-path "$OUT/$1" > /dev/null; find "$OUT/$1" -type f ! -name "*.png" ! -name manifest.json -delete; }
data() { echo "$(xcrun simctl get_app_container "$SIM" $B data)/Library/Application Support/PetalStretch/petal-data.json"; }
xcrun simctl install "$SIM" /tmp/dd-old/Build/Products/Debug-iphonesimulator/PetalStretch.app
run E_Taps; mv /tmp/E_Taps.xcresult /tmp/old-taps.xcresult; mv "$OUT/E_Taps.log" "$OUT/E_Taps-old.log"
xcrun simctl uninstall "$SIM" $B; xcrun simctl install "$SIM" /tmp/dd-old/Build/Products/Debug-iphonesimulator/PetalStretch.app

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
cp "$(data)" "$OUT/data-old.json"
xcrun simctl install "$SIM" "$APP"
xcrun simctl launch "$SIM" $B; sleep 25; note "FILES after first opening: $(cd "$(store)" && find . -type f | sort | tr '\n' ' ')"
cp "$(data)" "$OUT/data-first.json"; xcrun simctl terminate "$SIM" $B; sleep 1
run B_New
cp "$(data)" "$OUT/data-new.json"; note "FILES after more openings: $(cd "$(store)" && find . -type f | sort | tr '\n' ' ')"
python3 - "$OUT" "$(store)/Stretches" <<'P' | tee -a "$OUT/summary.txt"
import json,sys,os,base64
o,f,n=[json.load(open(f"{sys.argv[1]}/data-{x}.json")) for x in("old","first","new")]
want=open("/tmp/photo.jpg","rb").read()
def plain(s): return {k:v for k,v in s.items() if k not in("photoData","photoFile")}
def routines(d): return [{**r,"steps":[plain(s) for s in r["steps"]]} for r in d["routines"]]
print("DATA routines kept:",routines(o)==routines(f),len(f["routines"]))
print("DATA moves kept:",[plain(s) for s in o["savedMoves"]]==[plain(s) for s in f["savedMoves"]])
print("DATA journal, plan, settings kept:",o["history"]==f["history"],o.get("weeklyPlan")==f.get("weeklyPlan"),o["preferences"]==f["preferences"],"version",f["version"])
for name,d in(("first",f),("later",n)):
    steps=[s for r in d["routines"] for s in r["steps"]]+d["savedMoves"]
    named=[s["photoFile"] for s in steps if s.get("photoFile")]
    same=[any(x.startswith(i) and open(os.path.join(sys.argv[2],x),"rb").read()==want for x in os.listdir(sys.argv[2])) for i in named]
    print("DATA photos",name+":",len(named),"named, bytes identical:",same,"still inside main file:",sum("photoData" in s for s in steps))
print("DATA desk reset holds:",[[s["seconds"] for s in r["steps"]] for d in(f,n) for r in d["routines"] if r["name"]=="The desk reset"])
print("DATA areas:",[h.get("areaSeconds") for h in n["history"] if h.get("areaSeconds")])
P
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
plan "After ballet" soon; run C_Reminder; note "WAITING, still to do: $(waiting)"
plan "Morning softness" late; xcrun simctl launch "$SIM" $B; sleep 20; W="$(waiting)"; note "WAITING, already done today: $W"
[ "$(echo "$W" | tr ';' '\n' | grep -c '^petal\.daily\.on\.[0-9-]*$')" = 4 ] || { note "Expected four single reminders"; fail=1; }
xcrun simctl terminate "$SIM" $B
run D_Looks
note "RESULT $([ $fail = 0 ] && echo PASS || echo FAIL)"; exit $fail
