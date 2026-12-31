#!/bin/bash
# gamew.sh [noplace]: the game's files of the station strip from the built shapes
S=/tmp/claude-0/s/512271166213/scratchpad; cd $S/sam4; Q="$S/bl/venv/bin/python -W ignore"; M=/home/user/oyin/godot/models; G=$S/godot/Godot_v4.4.1-stable_linux.x86_64
[ "$1" = noplace ] || bash placew.sh 2>&1 | tail -4 | cut -c1-200
for t in "netcut.py" "export.py $S/sam4 out/full.pkl light game/bin" "cutover.py $S/sam4/game/bin" "packw.py plan" "stfloor.py" "ownbin.py" "mapstrip.py $M/samarkand3/map.webp" "bridgenet.py gameD/bin/net.json" "lanefix.py gameD/bin/net.json LANE.log" "bridgeside.py gameD/bin/net.json" "laneclear.py gameD/bin/net.json TOUCH.log" "turnclear.py gameD/bin/net.json TURN.log" "postcut.py gameD/bin TURN.log --cut" "postcut.py game/bin TURN.log --cut" "treecut.py gameD/bin" "passage.py gameD/bin/net.json $S/sam/out/full.pkl@-980,1120 $S/sam2/out/full.pkl@1120,1800 out/full.pkl@-4340,-980"; do echo "== $t" | cut -c1-40; $Q py/$t 2>&1 | tail -1 | cut -c1-200; done
cd /home/user/oyin/godot
($G --headless --path . -s tools/samarkand/build.gd -- $S/sam4/game models/samarkand3/ city,signs,own 2>&1 | grep -v "^$\|Godot" | tail -3 | cut -c1-200) & ($G --headless --path . -s tools/samarkand/build.gd -- $S/sam4/gameD models/samarkand/ props,net 2>&1 | grep -v "^$\|Godot" | tail -3 | cut -c1-200) & wait
$G --headless --path . --import 2>&1 | grep -iE "error" | head -5; echo built
