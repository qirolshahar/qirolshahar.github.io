#!/bin/bash
# lightin.sh : the light of the town and the strip -> pictures of the game (walls only: WHAT=wall)
S=/tmp/claude-0/s/512271166213/scratchpad; M=/home/user/oyin/godot/models; G=$S/godot/Godot_v4.4.1-stable_linux.x86_64; Q="$S/bl/venv/bin/python -W ignore"; W=${WHAT:-ground,roof,wall}
(cd $S/sam; $Q py/light.py light $M/samarkand $W 2>&1 | tail -2) & (cd $S/sam4; $Q py/light.py light $S/sam4/C_full $W 2>&1 | tail -2) & wait
if [ $W != wall ]; then cd $S/sam4; $Q py/seamn.py $M/samarkand C_full 2>&1 | tail -1; $Q py/packw.py cut C_full 2>&1 | tail -1; fi
cd $S/sam4; cp C_full/{l_wall.webp,l_wallamp.webp,sun.dat} C/; for f in l_amb l_ramb l_rsun l_sun l_wall l_wallamp; do cp C/$f.webp $M/samarkand3/; done; cp C/{sun.dat,patches.json} $M/samarkand3/   # (the table goes with the pictures it was made with)
$Q $S/sam2/py/sunjoin.py $M/samarkand $M/samarkand2
cd /home/user/oyin/godot; $G --headless --path . --import 2>&1 | grep -iE "error" | head -5; echo LIGHTIN
