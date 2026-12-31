#!/bin/bash
# edgein.sh : what lies beside the walls (edges.py), for all three sheets
S=/tmp/claude-0/s/512271166213/scratchpad; M=/home/user/oyin/godot/models; cd $S; Q="$S/bl/venv/bin/python -W ignore"; mkdir -p f148/edge
($Q sam4/py/edges.py $S/sam sam/out/full.pkl $M/samarkand/l_edge.png .8) & ($Q sam4/py/edges.py $S/sam2 sam2/out/full.pkl $M/samarkand2/l_edge.png .8) & ($Q sam4/py/edges.py $S/sam4 sam4/out/full.pkl f148/edge/sam4.png .8; $Q sam4/py/packw.py edge f148/edge/sam4.png $M/samarkand3/l_edge.png) & wait
