#!/bin/bash
# placew.sh: where trees, lamps and furniture stand, the street net, and both parts joined
S=/tmp/claude-0/s/512271166213/scratchpad; cd $S/sam4; Q="$S/bl/venv/bin/python -W ignore"
$Q -I py/gamedata.py out/layout2.json out/full.pkl gameC/bin out/_net.png 2>&1 | grep edges; STRIP=1 $Q py/gpark.py out/layout2.json out/full.pkl gameC/bin/net.json gameC/bin/net.json | cut -c1-300; cp gameC/bin/net.* game/bin/
for t in "gplace.py out/layout2.json out/full.pkl game/bin" "gpine.py out/layout2.json game" "props.py -- $S/sam4 out/full.pkl game/bin" "rails.py out/layout2.json out/full.pkl game out/_rails.png" "small.py out/full.pkl game/bin"; do $Q py/$t 2>&1 | tail -1 | cut -c1-160; done
$Q py/mergew.py $S/sam2/gameA game gameD out 2>&1 | tail -9
