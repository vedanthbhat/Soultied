#!/bin/bash
# Installs the app on whatever phone adb can see, opens it at one screen after another in the demo room, and keeps a picture of each.
out="${RUNNER_TEMP:-/tmp}/walk"; mkdir -p "$out"; app=app.soultied.android
# (nothing waits for ever: on 28 Dec one stuck command held the whole run for two and a half hours, and lost its pictures)
adb() { timeout "${ADB_WAIT:-90}" adb "$@"; r=$?; [ $r = 124 ] && echo "STUCK after ${ADB_WAIT:-90}s: adb $*" | tee -a "$out/alive.txt" >&2; return $r; }
export ADB_WAIT=90
# (the phone itself died on 28 Dec as the Play tab opened, twice: say what was going on, start it again, and carry on, so one
# bad screen doesn't hide the rest)
deaths=0; said() { (while true; do command adb logcat -v time 2>/dev/null; sleep 2; done) | grep --line-buffered -E "soultied|AndroidRuntime|DEBUG|libc  |Swift|FATAL|lowmemory|OpenGLRenderer|HWUI|RenderThread|gralloc|goldfish|ranchu|Watchdog|am_|Zygote" >> "$out/logcat.txt" & }
revive() {
    [ "$(timeout 20 adb get-state 2>/dev/null)" = device ] && return 0
    deaths=$((deaths + 1)); echo "THE PHONE DIED at $1 (death $deaths)" | tee -a "$out/alive.txt"
    { echo "== death $deaths, at $1, $(date -u +%T)"; free -m; pgrep -a qemu | cut -c1-200; sudo dmesg | tail -25; ls -la /tmp/android-*/emu-crash* "$HOME"/.android/breakpad 2>/dev/null; tail -40 "$out/logcat.txt"; } >> "$out/deaths.txt" 2>&1
    [ $deaths -gt 7 ] && { echo "too many deaths: stopping" >> "$out/alive.txt"; exit 1; }
    command adb kill-server; pkill -9 qemu; sleep 3; avd=$("$ANDROID_HOME/emulator/emulator" -list-avds | grep -v INFO | head -1)
    nohup "$ANDROID_HOME/emulator/emulator" -avd "$avd" -no-window -no-snapshot -noaudio -no-boot-anim -camera-back none -gpu swiftshader_indirect -verbose > "$out/emulator-$deaths.txt" 2>&1 &
    timeout 60 adb start-server; timeout 200 adb wait-for-device
    for i in $(seq 60); do [ "$(timeout 10 adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && break; sleep 3; done
    sleep 8; adb shell settings put system accelerometer_rotation 0; adb install -r "$(ls android/app/build/outputs/apk/*/*x86_64*.apk | head -1)"
}
said; trap 'kill $(jobs -p) 2>/dev/null; pkill -f "logcat -v time"' EXIT
adb install -r "$(ls android/app/build/outputs/apk/*/*x86_64*.apk | head -1)" || exit 1
adb shell settings put system accelerometer_rotation 0
adb logcat -c
go() {     # name, seconds, launch options…
    n=$1; s=$2; shift 2
    adb shell am force-stop $app; adb shell am start -W -n $app/.MainActivity --es args "'$*'" | grep -E "TotalTime|Error"
    sleep "$s"; adb exec-out screencap -p > "$out/$n.png"; echo "$n $(adb shell pidof $app) $(adb shell dumpsys meminfo $app | grep -m1 -E "TOTAL PSS|TOTAL:" | tr -s " " | cut -c1-60)" | tee -a "$out/alive.txt"; revive "$n"
}
go 00-opening 2 -demo
go 01-home 6 -demo -noIntro
adb shell input tap 540 2290; sleep 2; adb exec-out screencap -p > "$out/02-tapped-watch.png"
adb shell input swipe 540 1700 540 500 300; sleep 1; adb exec-out screencap -p > "$out/03-swiped.png"
for t in letters watch us; do go "1-$t" 4 -demo -noIntro -tab $t; done
for g in tied kitchen trapswap trustfall halfway snack movein tug coasters quickdraw rps copyme guesswho; do go "2-$g" 9 -demo -noIntro -game $g -invite; done
for g in chess ludo carrom doodle fireflies noughts lanterns; do go "3-$g" 5 -demo -noIntro -game $g; done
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
# what a phone does to an app: Back, leaving and coming back, turning it, big text, and somebody mashing the screen
shot() { adb exec-out screencap -p > "$out/$1.png"; echo "$1 $(adb shell pidof $app) $(adb shell dumpsys activity activities | grep -m1 -E 'topResumedActivity|mResumedActivity' | grep -oE '[a-z.]+/[A-Za-z.]+' | head -1)" | tee -a "$out/alive.txt"; }
go b-chat 5 -demo -noIntro -open chat; adb shell input keyevent BACK; sleep 2; shot b-back1; adb shell input keyevent BACK; sleep 2; shot b-back2
adb shell am start -n $app/.MainActivity >/dev/null; sleep 3; shot b-again
adb shell input keyevent HOME; sleep 4; adb shell am start -n $app/.MainActivity >/dev/null; sleep 3; shot b-return
go b-watch 10 -demo -noIntro -tab watch -watch https://youtu.be/aqz-KE-bpKQ; adb shell settings put system user_rotation 1; sleep 4; shot b-turned; adb shell settings put system user_rotation 0; sleep 3; shot b-turnedback
adb shell settings put system font_scale 1.3; go b-bigtext 5 -demo -noIntro -open chat; adb shell settings put system font_scale 1.0
for seed in 3 11 29 47; do go "m-$seed-from" 5 -demo -noIntro; adb shell cmd statusbar collapse; ADB_WAIT=240 adb shell monkey -p $app -s $seed --pct-syskeys 0 --pct-appswitch 0 --pct-majornav 0 --pct-nav 0 --throttle 60 1000 > "$out/monkey-$seed.txt" 2>&1; sleep 1; adb shell cmd statusbar collapse; sleep 1; shot "m-$seed-to"; tail -3 "$out/monkey-$seed.txt" >> "$out/alive.txt"; done
# the ones for the store's page: a tidy clock and battery, and nothing popping up
adb shell input keyevent HOME; adb shell cmd statusbar collapse; sleep 1
adb shell settings put global sysui_demo_allowed 1; bar() { adb shell am broadcast -a com.android.systemui.demo -e command "$@" >/dev/null; }
bar enter; bar clock -e hhmm 0941; bar battery -e level 100 -e plugged false; bar network -e wifi show -e level 4 -e fully true; bar network -e mobile hide; bar notifications -e visible false
go p-home 26 -demo -noIntro; go p-watch 14 -demo -noIntro -tab watch; go p-letters 14 -demo -noIntro -tab letters; go p-us 14 -demo -noIntro -tab us
go p-tied 10 -demo -noIntro -game tied -invite -tiedShot; go p-wall 10 -demo -noIntro -open wall; go p-escape 8 -demo -noIntro -escape attic -escapeStep 1 -escapeOpen trunk; go p-decor 8 -demo -noIntro -open decor
# the Play tab kills the pretend phone (its graphics driver crashes, four times out of four on 28 Dec): last, so the rest is
# safe, first with everything and then with one kind of drawing left out at a time (Look.skip), to see which one it is
go p-play 14 -demo -noIntro -tab play
for k in 12 90 16 15 14 "12,90,16,15,14"; do go "q-play-$k" 8 -demo -noIntro -tab play -skip$k; done
bar exit
adb logcat -d | grep -E "soultied|AndroidRuntime|DEBUG|libc  |Swift|FATAL" | tail -4000 > "$out/log.txt"
ls -la "$out"
