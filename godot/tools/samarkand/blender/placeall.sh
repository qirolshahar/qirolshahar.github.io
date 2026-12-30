#!/bin/bash
# placeall.sh: trees, lamps, street furniture, park fences and roof things of all three sheets, joined
S=/tmp/claude-0/s/512271166213/scratchpad; cd $S; Q="$S/bl/venv/bin/python -W ignore"
one(){ cd $S/$1; for t in "$S/sam4/py/gplace.py out/layout2.json out/full.pkl game/bin" "$S/$1/py/gpine.py out/layout2.json game" "$S/$1/py/props.py -- $S/$1 out/full.pkl game/bin" "$S/$1/py/rails.py out/layout2.json out/full.pkl game out/_rails.png" "$S/sam4/py/small.py out/full.pkl game/bin $2"; do $Q $t 2>&1 | tail -1 | cut -c1-260; done; }
one sam $S/sam/out/bazaar.json > placeA.log 2>&1 & one sam2 > placeB.log 2>&1 & (cd $S/sam2; $Q -I py/cuta.py $S/sam $S/sam2 1120 | tail -14; $Q - <<'P'
import pickle; S='/tmp/claude-0/s/512271166213/scratchpad/'
a=pickle.load(open(S+'sam/out/full.pkl','rb')); b=pickle.load(open(S+'sam2/out/full.pkl','rb')); pickle.dump(dict(tops=[(a['walls'],a['wid']),(b['walls'],b['wid'])]),open(S+'sam2/out/tops.pkl','wb'))
P
) > cuta.log 2>&1 &
wait; cat placeA.log; echo; cat placeB.log; echo; cat cuta.log; cd $S/sam2; $Q py/merge2.py $S/sam/game game gameA out/all_layout.json out/tops.pkl 1120 2>&1 | cut -c1-300
cd $S/sam4; bash placew.sh; echo PLACED
