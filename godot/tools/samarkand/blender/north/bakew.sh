#!/bin/bash
# the light of the corridor: ground and roofs from above, the walls, the street lamps
S=/tmp/claude-0/s/512271166213/scratchpad; W=$S/sam4; O=$W/light; P=$S/bl/venv/bin/python; F=$W/out/full.pkl; cd $W; export SAMW=$W
step(){ echo "$(date +%H:%M:%S) $*" >> $O/all.log; }
while pgrep -f "light own 4" >/dev/null; do sleep 3; done
step start; $P -W ignore py/bake.py -- $W $F $O sun,sky,roof 4 > $O/ground.log 2>&1; step ground $?
$P -W ignore py/bake.py -- $W $F $O wall 4 > $O/wall.log 2>&1; step wall $?
NP=3 $P -W ignore py/wallsun.py $O > $O/wallsun.log 2>&1; step wallsun $?
NP=3 $P -W ignore py/lamps.py $O ground,wall > $O/lamps.log 2>&1; step lamps $?
step ALLBAKED
