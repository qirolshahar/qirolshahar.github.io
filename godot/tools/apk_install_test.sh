#!/usr/bin/env bash
# v122: what a phone does with the APK: install it (this is where v120 was refused as an invalid package), then
# start it and show what Godot writes. Only the install decides the build; the emulator draws in software
# and runs ARM code translated, so how the game runs there says little about a phone.
set -uo pipefail
APK="$1"
adb wait-for-device
echo "emulator ABIs: $(adb shell getprop ro.product.cpu.abilist)"
out=$(timeout 1200 adb install -r -g "$APK" 2>&1)
echo "$out" | tail -5
if ! echo "$out" | grep -q '^Success'; then
  if echo "$out" | grep -q 'NO_MATCHING_ABIS'; then
    echo "APKTEST this emulator cannot take ARM apps: install not judged here"
    exit 0
  fi
  echo "APKTEST install FAILED"
  exit 1
fi
echo "APKTEST installed"
adb shell dumpsys package uz.qirolshahar.game | grep -E 'versionName|primaryCpuAbi|codePath' | head -5
adb logcat -c
adb shell monkey -p uz.qirolshahar.game -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 120
adb logcat -d > "${RUNNER_TEMP:-/tmp}/logcat.txt" 2>/dev/null
grep -iE ' godot|qirol' "${RUNNER_TEMP:-/tmp}/logcat.txt" | grep -vE 'ActivityManager: +Start proc' | head -80
if grep -q 'Godot Engine v4.4' "${RUNNER_TEMP:-/tmp}/logcat.txt"; then echo "APKTEST engine started"; fi
grep -E 'FATAL EXCEPTION|Fatal signal' "${RUNNER_TEMP:-/tmp}/logcat.txt" | head -5
adb shell pidof uz.qirolshahar.game >/dev/null && echo "APKTEST still running after 2 minutes" || echo "APKTEST not running after 2 minutes"
exit 0
