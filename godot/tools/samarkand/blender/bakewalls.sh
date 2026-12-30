#!/bin/bash
# the walls' light of the town, then the whole of the south (goes on where bakeall.sh was stopped)
S=/tmp/claude-0/s/512271166213/scratchpad; P="nice -n 6 $S/bl/venv/bin/python -W ignore"
for w in ${1:-sam sam2}; do
  W=$S/$w; O=$W/light; F=$W/out/full.pkl; cd $W; export SAMW=$W; step(){ echo "$(date +%H:%M:%S) $w $*" >> $S/bakeall.log; }
  [ $w = sam2 ] && { $P py/bake.py -- $W $F $O sun,sky,roof 4 > $O/ground.log 2>&1; step ground $?; }
  $P py/bake.py -- $W $F $O wall 4 > $O/wall.log 2>&1; step wall $?
  NP=3 $P py/wallsun.py $O > $O/wallsun.log 2>&1; step wallsun $?
  NP=3 $P py/lamps.py $O ground,wall > $O/lamps.log 2>&1; step lamps $?
done
step ALLBAKED
