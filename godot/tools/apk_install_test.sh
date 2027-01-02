#!/usr/bin/env bash
# v122: what a phone does with the APK: install it (this is where v120 was refused as an invalid package), then
# start it (v124: it fetches the game data) and show what Godot writes. Only the install decides the build; the emulator draws in software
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
# v124: the first start fetches the game data from the release page, then builds the city
L="${RUNNER_TEMP:-/tmp}/logcat.txt"
# (v165: on to the city itself, for a while: until then nobody knew whether a phone has the memory for it)
for t in $(seq 1 90); do
  sleep 10
  adb logcat -d > "$L" 2>/dev/null
  grep -q 'MEM 15 s of play' "$L" && break
  adb shell pidof uz.qirolshahar.game >/dev/null || break
done
grep -E ' godot ' "$L" | grep -vE 'Program linking|shader_gles3|Method/function failed|unable to bind shader|^\S+ \S+ +[0-9]+ +[0-9]+ [IE] godot   : *$' | head -60
for k in 1 2 3; do adb exec-out screencap -p > "${RUNNER_TEMP:-/tmp}/telefon-$k.png"; sleep 4; done; ls -la "${RUNNER_TEMP:-/tmp}"/telefon-*.png
echo "--- what the phone's graphics say (v167: until then left out, and with it that the far trees did not compile)"
grep -E ' godot ' "$L" | grep -E 'SHADER|[Tt]oo many|Program linking|[Ee]rror|ERROR|unable to bind|supported|OpenGL API' | sed -E 's/^.*godot +: *//' | cut -c1-260 | sort | uniq -c | sort -rn | head -40
grep -qE 'SHADER ERROR|Too many .* in shader' "$L" && echo "APKTEST A SHADER DOES NOT COMPILE"
echo "--- memory"
grep -oE 'MEM .*' "$L"
adb shell dumpsys meminfo uz.qirolshahar.game 2>/dev/null | grep -E 'TOTAL|Native Heap|Graphics|GL mtrack|EGL' | head -8
grep -iE 'lowmemorykiller|lmkd|am_kill|has died' "$L" | grep -i qirol | head -5
echo "--- around a crash, if any"
grep -nE 'Fatal signal|FATAL EXCEPTION' "$L" | head -3
n=$(grep -nE 'Fatal signal|FATAL EXCEPTION' "$L" | head -1 | cut -d: -f1)
if [ -n "$n" ]; then sed -n "$((n>80 ? n-80 : 1)),$((n+40))p" "$L" | grep -E 'ActivityTaskManager|ActivityManager|WindowManager|DEBUG|libc|AndroidRuntime|godot|lowmemory|Godot' | head -80; fi
grep -q 'BOOT pack ready' "$L" && echo "APKTEST game data fetched"
grep -q 'BOOT guard' "$L" && echo "APKTEST game started"
grep -q 'MEM play' "$L" && echo "APKTEST the city stands"
adb shell pidof uz.qirolshahar.game >/dev/null && echo "APKTEST still running" || echo "APKTEST not running"
grep -q 'BOOT pack ready' "$L" || exit 1
exit 0
