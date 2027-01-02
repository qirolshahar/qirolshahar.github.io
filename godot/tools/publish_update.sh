#!/usr/bin/env bash
# v165: puts what installed games need to renew themselves on the release (see mkupdate.py), after the download itself is there.
# usage: tools/publish_update.sh GAME PLATFORM N [--data FILE]      (GH_TOKEN set; runs on the build machine)
set -euo pipefail
cd "$(dirname "$0")/.."
GAME=$1; P=$2; N=$3; shift 3
W=$(mktemp -d); J="QirolShahar-Yangi-$P.json"; LAST=()
if gh release download godot-latest -p "$J" -D "$W/last" 2>/dev/null; then
  IDX=$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["index"])' "$W/last/$J")
  OLD=$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["n"])' "$W/last/$J")
  if [ "$OLD" -ge "$N" ]; then echo "build $OLD is out already: nothing to do for $N"; exit 0; fi
  gh release download godot-latest -p "$IDX" -D "$W/last"
  LAST=("$W/last/$J" "$W/last/$IDX")
fi
python3 -I tools/mkupdate.py "$GAME" "$P" "$N" "$W/out" YANGILIK.txt "${LAST[@]}" "$@" | tee "$W/log"
up() { for i in 1 2 3; do gh release upload godot-latest "$1" --clobber && return 0; sleep 20; done; return 1; }
for f in "$W"/out/*.bin "$W"/out/*.idx; do [ -e "$f" ] && up "$f"; done
up "$W/out/$J"                                       # last: from here on the games see it
# lists older than the newest three, and packs nothing lies in any more
USED=" $(sed -n 's/^PACKS //p' "$W/log") "
KEEP=" $(gh release view godot-latest --json assets --jq '.assets[].name' | grep "^QirolShahar-Yangi-$P-.*\.idx$" | sort -V | tail -3 | tr '\n' ' ') "
gh release view godot-latest --json assets --jq '.assets[].name' | grep "^QirolShahar-Yangi-$P-" | while read -r a; do
  case "$a" in
    *.idx) [[ "$KEEP" == *" $a "* ]] || gh release delete-asset godot-latest "$a" --yes ;;
    *.bin) [[ "$USED" == *" $a "* ]] || gh release delete-asset godot-latest "$a" --yes ;;
  esac
done
