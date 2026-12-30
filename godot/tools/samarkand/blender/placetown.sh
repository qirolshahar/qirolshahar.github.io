#!/bin/bash
# placetown.sh: furniture, houses and models of the town again (nothing about its light)
S=/tmp/claude-0/s/512271166213/scratchpad; cd $S/sam2; Q="$S/bl/venv/bin/python -W ignore"; G=$S/godot/Godot_v4.4.1-stable_linux.x86_64; R=/home/user/oyin/godot
($Q -I py/cuta.py $S/sam $S/sam2 1120 | head -1; $Q py/export.py $S/sam out/A_full.pkl $S/sam/light gameA/bin 2>&1 | tail -1 | cut -c1-200) &
($Q py/export.py $S/sam2 out/full.pkl light game/bin 2>&1 | tail -1 | cut -c1-200) &
(cd $S/sam; for t in "py/props.py -- $S/sam out/full.pkl game/bin" "py/rails.py out/layout2.json out/full.pkl game out/_rails.png" "$S/sam4/py/small.py out/full.pkl game/bin $S/sam/out/bazaar.json"; do $Q $t 2>&1 | tail -1 | cut -c1-160; done) &
wait
$Q py/merge2.py $S/sam/game game gameA out/all_layout.json out/tops.pkl 1120 2>&1 | tail -1 | cut -c1-160
cd $S/sam4; bash gamew.sh 2>&1 | tail -16 | cut -c1-160
cd $R; ($G --headless --path . -s tools/samarkand/build.gd -- $S/sam2/gameA models/samarkand/ city 2>&1 | grep -a "SAVE\|ERROR" | cut -c1-200) & ($G --headless --path . -s tools/samarkand/build.gd -- $S/sam2/game models/samarkand2/ city,signs 2>&1 | grep -a "SAVE\|SIGNS\|ERROR" | cut -c1-200) & wait; $G --headless --path . --import 2>&1 | grep -iE "error" | head -5; echo TOWNPLACED
