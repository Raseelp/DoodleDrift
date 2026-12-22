# install the built APK, open the game, run the city mode row $1 (y), drive for $2 s, print the frame report
cd /c/Users/rasee/Desktop/DoodleDrift
export MSYS_NO_PATHCONV=1; A="$LOCALAPPDATA/Android/Sdk/platform-tools/adb.exe"; S=C:/Users/rasee/Desktop/DoodleDrift/tools_tmp/perf; mkdir -p $S
ROW=${1:-1965}; SECS=${2:-12}; LABEL=${3:-run}
if [ "$NOINSTALL" != "1" ]; then "$A" install -r build/DoodleDrift-release.apk 2>&1 | tail -1; fi
"$A" shell am force-stop dev.raseel.doodledrift; sleep 1
"$A" shell input keyevent KEYCODE_WAKEUP
"$A" shell monkey -p dev.raseel.doodledrift -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 14
"$A" logcat -c
"$A" shell input tap 540 2004; sleep 3; "$A" shell input tap 325 171; sleep 2.5; "$A" shell input tap 540 $ROW; sleep 1; "$A" shell input tap 540 $ROW; sleep 2; "$A" exec-out screencap -p > $S/pick_$LABEL.png
("$A" shell input swipe 540 2205 541 2205 1800 &); sleep 2.0
python tools/perf/meas.py 10 "$LABEL loading"
sleep 16
python tools/perf/meas.py 5 "$LABEL start card"
("$A" shell input swipe 540 2050 541 2050 1200 &); sleep 1.4
[ "$AUTO" = "1" ] || (for i in 1 2 3 4 5 6 7 8 9 10 11 12; do "$A" shell input swipe 900 1800 901 1800 700; "$A" shell input swipe 200 1800 201 1800 600; done &)
python tools/perf/meas.py $SECS "$LABEL driving"
"$A" logcat -d -s godot:I | grep -a "FPSREP\|FPSPARTS\|FPSENG\|FPSPEAKS" | tail -20 | cut -c33-460 > $S/rep_$LABEL.txt
"$A" exec-out screencap -p > $S/shot_$LABEL.png; python -c "from PIL import Image; Image.open('$S/shot_$LABEL.png').resize((360,803)).save('$S/shot_${LABEL}s.png')"
"$A" shell dumpsys battery | grep temperature
tail -12 $S/rep_$LABEL.txt
