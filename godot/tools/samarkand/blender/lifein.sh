#!/bin/bash
# lifein.sh : what stands on and before the houses (life.py) -> life.res of the three sheets
S=/tmp/claude-0/s/512271166213/scratchpad; R=/home/user/oyin/godot; G=$S/godot/Godot_v4.4.1-stable_linux.x86_64; cd $S
for p in "ta A_full samarkand" "tb sam2/out/full samarkand2" "tc sam4 samarkand3"; do set -- $p; (ONLY=$2 bl/venv/bin/python -W ignore sam4/py/life.py sam4/life/$1 | tail -1 | cut -c1-200; cd $R; $G --headless --path . -s tools/samarkand/build.gd -- $S/sam4/life/$1 models/$3/ life 2>&1 | grep -a "LIFE\|ERROR" | cut -c1-160) & done; wait
