#!/bin/bash
# the light of the ground alone (sun, sky, lamps), when only the ground or the trees changed: one sheet after another
S=/tmp/claude-0/s/512271166213/scratchpad; P="nice -n 8 $S/bl/venv/bin/python -W ignore"
for w in ${SHEETS:-sam2 sam sam4}; do
  W=$S/$w; O=$W/light; cd $W; export SAMW=$W; step(){ echo "$(date +%H:%M:%S) $w $*" >> $S/bakeall.log; }
  step start ground alone; $P py/bake.py -- $W $W/out/full.pkl $O sun,sky,roof 4 > $O/ground.log 2>&1; step ground $?
  NP=2 $P py/lamps.py $O ground > $O/lamps.log 2>&1; step lamps $?
done
step ALLBAKED
