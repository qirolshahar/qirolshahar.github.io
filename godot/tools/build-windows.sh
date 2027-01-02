#!/usr/bin/env bash
# Builds godot/build/QirolShahar.exe on Linux: prepares the assets, imports them and exports for Windows.
# GODOT: path to the Godot 4.4.1 editor binary; export templates must be installed for it.
set -euo pipefail
cd "$(dirname "$0")/.."
(cd tools && npm ci --no-audit --no-fund >/dev/null 2>&1 || npm i --no-audit --no-fund >/dev/null)
node tools/prep.mjs
python3 -I tools/steady_uids.py .
python3 -I tools/mkupdate.py --stamp . windows "${GITHUB_RUN_NUMBER:-0}" "${GITHUB_SHA:-0000000}"
mkdir -p build
"$GODOT" --headless --import --path . >/dev/null 2>&1 || true
"$GODOT" --headless --path . -- --selftest | grep SELFTEST
"$GODOT" --headless --path . --script res://tools/test_350z_hd.gd
"$GODOT" --headless --path . --export-release "Windows Desktop" build/QirolShahar.exe
ls -la build
