#!/usr/bin/env bash
# v123: on an Android 14 emulator (as on a Galaxy A23): install the tiny test app and the released game the way a
# phone's installer does (from a file on the phone, in one install session), then start the game.
set -uo pipefail
HELLO="$1"
GAME="$2"
adb wait-for-device
echo "android $(adb shell getprop ro.build.version.release) sdk $(adb shell getprop ro.build.version.sdk) abis $(adb shell getprop ro.product.cpu.abilist)"
adb shell df -h /data | tail -1
ok=0
for f in "$HELLO" "$GAME"; do
  n=$(basename "$f")
  size=$(stat -c %s "$f")
  adb push "$f" /data/local/tmp/"$n" >/dev/null
  sid=$(adb shell pm install-create -S "$size" | grep -o '[0-9]\+' | head -1)
  adb shell pm install-write -S "$size" "$sid" base.apk /data/local/tmp/"$n" | tail -1
  res=$(adb shell pm install-commit "$sid" 2>&1 | tail -2)
  echo "CHECK $n ($size bytes): $res"
  echo "$res" | grep -q Success || ok=1
  adb shell rm -f /data/local/tmp/"$n"
done
adb shell dumpsys package uz.qirolshahar.game | grep -E 'versionName|primaryCpuAbi' | head -3
adb logcat -c
adb shell monkey -p uz.qirolshahar.game -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 90
adb logcat -d > "${RUNNER_TEMP:-/tmp}/logcat14.txt" 2>/dev/null
grep -E ' godot ' "${RUNNER_TEMP:-/tmp}/logcat14.txt" | grep -vE 'Program linking|shader_gles3|Method/function failed|unable to bind shader' | head -40
grep -E 'FATAL EXCEPTION|Fatal signal' "${RUNNER_TEMP:-/tmp}/logcat14.txt" | head -5
adb shell pidof uz.qirolshahar.game >/dev/null && echo "CHECK game still running after 90 s" || echo "CHECK game not running after 90 s"
exit $ok
