#!/usr/bin/env bash
# v169: what happens to a game on a phone besides being played: settings change under it, the player goes Home and comes
# back, presses Back, the screen goes dark. After each the game has to be the same running one. (Run it after
# apk_install_test.sh: the city stands.)  usage: bash phone_life_test.sh
set -u
P=uz.qirolshahar.game
T="${RUNNER_TEMP:-/tmp}"
bad=0
start() { adb shell monkey -p $P -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; }
pid() { adb shell pidof $P | tr -d '\r'; }
top() { adb shell dumpsys activity activities | grep -m1 -E 'topResumedActivity|mResumedActivity' | grep -q $P && echo front || echo behind; }
check() {       # NAME [seconds]
  sleep "${2:-8}"
  local now; now=$(pid)
  if [ -n "$now" ] && [ "$now" = "$ID" ] && [ "$(top)" = front ]; then echo "LIFE ok    $1"; else echo "LIFE GONE  $1 (was $ID, now '${now}', $(top))"; bad=1; start; sleep 30; ID=$(pid); fi
}
ID=$(pid)
echo "LIFE begins with $ID $(top)"
[ -n "$ID" ] || exit 1
adb logcat -b events -c; adb logcat -c
adb shell settings put system font_scale 1.3; check "larger letters"
adb shell settings put system font_scale 1.0; check "letters as before"
adb shell cmd uimode night yes; check "dark theme"
adb shell cmd uimode night no; check "light theme"
adb shell "settings put secure theme_customization_overlay_packages '{\"android.theme.customization.system_palette\":\"FFB4463C\",\"android.theme.customization.accent_color\":\"FFB4463C\",\"android.theme.customization.color_source\":\"preset\"}'"; check "other theme colours" 15
adb shell input keyevent KEYCODE_HOME; sleep 6; start; check "Home and back" 15
adb shell input keyevent KEYCODE_POWER; sleep 5; adb shell input keyevent KEYCODE_WAKEUP; sleep 2; adb shell wm dismiss-keyguard; check "screen off and on" 12
adb shell input keyevent KEYCODE_BACK; check "Back"
adb exec-out screencap -p > "$T/telefon-back.png"
adb shell input keyevent KEYCODE_BACK; check "Back again"
adb shell settings put global always_finish_activities 1
adb shell input keyevent KEYCODE_HOME; sleep 8; start; sleep 25
echo "LIFE note  Android closed the window while away: $([ -n "$(pid)" ] && echo "runs ($(pid), was $ID) $(top)" || echo "does not run")"
adb shell settings put global always_finish_activities 0
adb logcat -b events -d | grep -E 'wm_(relaunch|destroy|finish)|am_(crash|proc_died|kill)' | grep $P | cut -c1-220 | head -20
adb logcat -d | grep -E 'Fatal signal|FATAL EXCEPTION|BACK (as|not)' | cut -c1-200 | head
# the setting changes while the game is still starting: what threw v168 out on the emulator
adb shell am force-stop $P; sleep 2; start; sleep 3; ID=$(pid); adb shell settings put system font_scale 1.15; check "larger letters during the start" 20
adb shell settings put system font_scale 1.0
[ $bad = 0 ] && echo "LIFE all ok" || echo "LIFE FAILED"
exit $bad
