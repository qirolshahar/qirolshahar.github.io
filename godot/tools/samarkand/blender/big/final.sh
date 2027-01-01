#!/bin/bash
# final.sh : after bakeall.sh (ALLBAKED): the walls' light mended, all light into the game, everything built, the heights for the moving sun
S=/tmp/claude-0/s/512271166213/scratchpad; M=/home/user/oyin/godot/models; Q="$S/bl/venv/bin/python -W ignore"; L=$S/big/final.log; : > $L; say(){ echo "$(date +%H:%M:%S) $*" >> $L; }; cd $S
for w in sam4 sam sam2; do $Q sam4/py/wallfix.py $w/out/full.pkl $w/light >> $L 2>&1 || { say "FAILED wallfix $w"; exit 1; }; done; say wallfix
WHAT=wall bash lightin.sh >> $L 2>&1; (cd sam2; LAMPK=1 SAMW=$S/sam2 $Q py/light.py light $S/next/B wall 2>&1 | tail -1; cp $S/next/B/l_wall*.webp $M/samarkand2/; $Q py/sunjoin.py $M/samarkand $M/samarkand2) >> $L 2>&1; say walls
bash big/step.sh >> $L 2>&1; say "step $(tail -n 1 $S/big/step.log)"
bash groundin.sh >> $L 2>&1; say "ground $(tail -n 1 $S/groundin.log)"; say FINAL
