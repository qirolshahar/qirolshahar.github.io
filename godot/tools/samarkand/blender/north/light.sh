#!/bin/bash
# after build2: the light of the widened strip, all of it
S=/tmp/claude-0/s/512271166213/scratchpad; W=$S/sam4; O=$W/light; P="nice $S/bl/venv/bin/python -W ignore"; cd $W; export SAMW=$W
bash $S/t/dag/build2.sh > $S/t/dag/build2.log 2>&1; echo "$(date +%T) built"
mkdir -p $S/sam4_v145/light_v145; mv $O/*.npy $S/sam4_v145/light_v145/ 2>/dev/null
$P py/bake.py -- $W out/full.pkl $O sun,sky,roof 4 > $O/ground.log 2>&1; echo "$(date +%T) ground $?"
$P py/bake.py -- $W out/full.pkl $O own 4 > $O/own.log 2>&1; echo "$(date +%T) own $?"
$P py/bake.py -- $W out/full.pkl $O wall 4 > $O/wall.log 2>&1; echo "$(date +%T) wall $?"
NP=3 $P py/wallsun.py $O > $O/wallsun.log 2>&1; echo "$(date +%T) wallsun $?"
NP=3 $P py/lamps.py $O ground,wall > $O/lamps.log 2>&1; echo "$(date +%T) lamps $?"; echo ALLBAKED
