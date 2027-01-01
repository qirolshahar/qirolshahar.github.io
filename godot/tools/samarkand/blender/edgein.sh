#!/bin/bash
# edgein.sh : what lies beside the walls (edges.py), for all three sheets
S=/tmp/claude-0/s/512271166213/scratchpad; M=/home/user/oyin/godot/models; cd $S; Q="$S/bl/venv/bin/python -W ignore"; mkdir -p f148/edge
($Q sam4/py/edges.py $S/sam sam/out/full.pkl $M/samarkand/l_edge.png .8) & ($Q sam4/py/edges.py $S/sam2 sam2/out/full.pkl $M/samarkand2/l_edge.png .8) & ($Q sam4/py/edges.py $S/sam4 sam4/out/full.pkl f148/edge/sam4.png .8; $Q sam4/py/packw.py edge f148/edge/sam4.png $M/samarkand3/l_edge.png) & wait

# lawn and earth grow into each other (lawn.py), written into the same pictures
L="$Q $(dirname $0)/lawn.py"; mkdir -p edge158; for d in samarkand samarkand2 samarkand3; do cp $M/$d/l_edge.png edge158/$d.png; done; (cd $M/..; OUT=$S/edge158 timeout 300 $S/godot/Godot_v4.4.1-stable_linux.x86_64 --headless --path . --script res://tools/samarkand/ground_dump.gd)
($L edge158/samarkand.bin sam/out/layout2.json edge158/samarkand.png $M/samarkand/l_edge.png .8) & ($L edge158/samarkand2.bin sam2/out/layout2.json edge158/samarkand2.png $M/samarkand2/l_edge.png .8) & ($L edge158/samarkand3.bin sam4/out/layout2.json edge158/samarkand3.png $M/samarkand3/l_edge.png .8 sam4/C/patches.json) & wait
