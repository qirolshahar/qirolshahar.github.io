#!/bin/bash
# groundin.sh : after bakeground.sh: the shade of stalls and fences, the light into the game, the heights for the moving sun
S=/tmp/claude-0/s/512271166213/scratchpad; R=/home/user/oyin/godot; G=$S/godot/Godot_v4.4.1-stable_linux.x86_64; P="$S/bl/venv/bin/python -W ignore"; L=$S/groundin.log; : > $L
say(){ echo "$(date +%H:%M:%S) $*" >> $L; }
$P $S/sam4/py/thingshade.py $S/sam $S/sam/out/bazaar.json >> $L 2>&1; $P $S/sam4/py/thingshade.py $S/sam4 >> $L 2>&1; say shade
WHAT=ground,roof bash $S/lightin.sh >> $L 2>&1; say lightin
M=$R/models; cd $S/sam2; $P $S/sam4/py/thingshade.py $S/sam2 >> $L 2>&1; LAMPK=1 SAMW=$S/sam2 $P py/light.py light $S/next/B ground,roof 2>&1 | tail -1 >> $L; $P py/seam.py $M/samarkand $S/next/B 1120 | tail -1 >> $L
cp $S/next/B/l_*.webp $M/samarkand2/; $P py/sunjoin.py $M/samarkand $M/samarkand2 >> $L 2>&1; say lightsouth
tp(){ for w in $*; do (cd $S/$w; SAMW=$S/$w $P $S/sun/tops.py -- $S/$w $S/$w/out/full.pkl $S/sun/$w.npz > $S/sun/$w.log 2>&1; say tops $w $?); done; }
tp sam2 sam sam4   # one after another: each needs the whole machine
grep -qE 'tops .* [1-9][0-9]*$' $L && { say 'FAILED tops'; exit 1; }
$G --headless --path $R -s $R/tools/samarkand/ground.gd -- $S/sun > $S/sun/ground.log 2>&1; say ground $?
cd $S/sun; $P heights.py $S/sun $S/shr $S/sun/heights.dat $S/outer >> $L 2>&1 && cp $S/sun/heights.dat $R/models/samarkand/heights.dat; say heights
$G --headless --path $R --import 2>&1 | grep -iE "script error|parse error" | head -5 >> $L; bash $S/chk.sh >> $L 2>&1; say GROUNDIN
