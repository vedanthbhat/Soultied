#!/bin/bash
# Installs the app on whatever phone adb can see, opens it at one screen after another in the demo room, and keeps a picture of each.
out="${RUNNER_TEMP:-/tmp}/walk"; mkdir -p "$out"; app=app.soultied.android
adb install -r "$(ls android/app/build/outputs/apk/*/*x86_64*.apk | head -1)" || exit 1
adb shell settings put system accelerometer_rotation 0
adb logcat -c
go() {     # name, seconds, launch options…
    n=$1; s=$2; shift 2
    adb shell am force-stop $app; adb shell am start -W -n $app/.MainActivity --es args "'$*'" | grep -E "TotalTime|Error"
    sleep "$s"; adb exec-out screencap -p > "$out/$n.png"; echo "$n $(adb shell pidof $app)" | tee -a "$out/alive.txt"
}
go 00-opening 2 -demo
go 01-home 6 -demo -noIntro
adb shell input tap 540 2290; sleep 2; adb exec-out screencap -p > "$out/02-tapped-watch.png"
adb shell input swipe 540 1700 540 500 300; sleep 1; adb exec-out screencap -p > "$out/03-swiped.png"
for t in letters watch play us; do go "1-$t" 4 -demo -noIntro -tab $t; done
for g in tied kitchen trapswap trustfall halfway snack movein tug coasters; do go "2-$g" 9 -demo -noIntro -game $g -invite; done
for g in chess ludo carrom doodle fireflies; do go "3-$g" 5 -demo -noIntro -game $g; done
for s in chat wall music decor pet; do go "4-$s" 4 -demo -noIntro -open $s; done
go 5-video 12 -demo -noIntro -tab watch -watch https://youtu.be/aqz-KE-bpKQ
go 6-song 10 -demo -noIntro -song https://youtu.be/aqz-KE-bpKQ -open music
# a text box: tap it, type, and see it's there
go 7-chat 4 -demo -noIntro -open chat; adb shell input tap 400 2080; sleep 1; adb shell input text hello%sfrom%sAndroid; sleep 1; adb exec-out screencap -p > "$out/7-typed.png"
adb shell am force-stop $app; adb shell am start -W -n $app/.MainActivity; sleep 7; adb exec-out screencap -p > "$out/8-welcome.png"
adb shell dumpsys gfxinfo $app | sed -n '1,60p' > "$out/frames.txt"
adb logcat -d | grep -E "soultied|AndroidRuntime|DEBUG|libc  |Swift|FATAL" | tail -4000 > "$out/log.txt"
ls -la "$out"
