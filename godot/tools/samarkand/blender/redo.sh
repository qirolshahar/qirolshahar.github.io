#!/bin/bash
# redo.sh : both sheets again from the backups: photographed houses, yard walls, screens, doorways, places in the picture of light
S=/tmp/claude-0/s/512271166213/scratchpad; P="$S/bl/venv/bin/python -W ignore"; cd $S/sam4
one(){ w=$1; F=$S/$w/out/full.pkl; cp $S/old/f147/${w}_full.pkl $F; cp $S/old/f147/tmed.json $S/$w/out/tmed.json; $P py/reface.py $S/$w $F $S/f147/labels147.txt $S/f147/$2 $3 | tail -8 | cut -c1-170; $P py/yardfront.py $S/$w $F; [ $w = sam4 ] && $P py/screens.py $S/sam4 $F | cut -c1-60; $P py/doorway.py $F | tail -3 | cut -c1-200; }
(one sam4 nc.json n 2>&1 | sed 's/^/sam4 /' & one sam tc.json t 2>&1 | sed 's/^/sam /' & wait)
for w in sam4 sam; do (cd $S/$w; $P py/walluv.py out/full.pkl light | tail -1); done
