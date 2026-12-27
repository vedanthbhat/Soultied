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
go 7-chat 4 -demo -noIntro -open chat; adb shell input tap 400 2230; sleep 1; adb shell input text hello%sfrom%sAndroid; sleep 1; adb exec-out screencap -p > "$out/7-typed.png"
adb shell am force-stop $app; adb shell am start -W -n $app/.MainActivity; sleep 7; adb exec-out screencap -p > "$out/8-welcome.png"
# how smoothly it draws: the home screen, scrolling, and three games
smooth() { echo "== $1"; adb shell dumpsys gfxinfo $app | grep -E "Total frames|Janky frames:|percentile|deadline missed:|TOTAL PSS"; adb shell dumpsys meminfo $app | grep -E "TOTAL PSS|TOTAL:" | head -1; adb shell top -b -n 1 | grep soultied | head -1; }
{ go s-home 6 -demo -noIntro; adb shell dumpsys gfxinfo $app reset >/dev/null; sleep 5; smooth home
  adb shell dumpsys gfxinfo $app reset >/dev/null; for i in 1 2 3 4; do adb shell input swipe 540 1700 540 700 250; adb shell input swipe 540 700 540 1700 250; done; smooth scrolling
  for g in tied kitchen trapswap snack; do go "s-$g" 8 -demo -noIntro -game $g -invite; adb shell dumpsys gfxinfo $app reset >/dev/null; sleep 5; smooth $g; done; } > "$out/frames.txt" 2>&1
# the ones for the store's page: a tidy clock and battery, and nothing popping up
adb shell settings put global sysui_demo_allowed 1; bar() { adb shell am broadcast -a com.android.systemui.demo -e command "$@" >/dev/null; }
bar enter; bar clock -e hhmm 0941; bar battery -e level 100 -e plugged false; bar network -e wifi show -e level 4 -e fully true; bar network -e mobile hide; bar notifications -e visible false
go p-home 26 -demo -noIntro; go p-watch 14 -demo -noIntro -tab watch; go p-letters 14 -demo -noIntro -tab letters; go p-play 14 -demo -noIntro -tab play; go p-us 14 -demo -noIntro -tab us
go p-tied 10 -demo -noIntro -game tied -invite -tiedShot; go p-wall 10 -demo -noIntro -open wall; go p-escape 8 -demo -noIntro -escape attic -escapeStep 1 -escapeOpen trunk; go p-decor 8 -demo -noIntro -open decor
bar exit
adb logcat -d | grep -E "soultied|AndroidRuntime|DEBUG|libc  |Swift|FATAL" | tail -4000 > "$out/log.txt"
ls -la "$out"
