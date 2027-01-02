#!/usr/bin/env bash
set -uo pipefail
adb wait-for-device
adb install -r "$1" | tail -1
adb logcat -c
adb shell monkey -p uz.qirolshahar.sinov -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
for i in $(seq 1 30); do adb logcat -d | grep -q "SINOV busy from" && break; sleep 0.5; done
for i in $(seq -w 1 10); do date +%s.%N; adb exec-out screencap -p > "$RUNNER_TEMP/film-$i.png"; sleep 0.7; done
sleep 14
adb logcat -d > "$RUNNER_TEMP/logcat.txt"
grep -E ' godot ' "$RUNNER_TEMP/logcat.txt" | grep -vE 'Program linking' | head -60
ls -la "$RUNNER_TEMP"/film-*.png; md5sum "$RUNNER_TEMP"/film-*.png
