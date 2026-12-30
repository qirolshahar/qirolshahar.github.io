#!/bin/bash
# lightsouth.sh : the south's light -> pictures of the game, joined to the town's at the seam
S=/tmp/claude-0/s/512271166213/scratchpad; M=/home/user/oyin/godot/models; G=$S/godot/Godot_v4.4.1-stable_linux.x86_64; P="$S/bl/venv/bin/python -W ignore"; cd $S/sam2
$P $S/sam4/py/wallfix.py out/full.pkl light | tail -1
$P $S/sam4/py/thingshade.py $S/sam2 | tail -1
LAMPK=1 SAMW=$S/sam2 $P py/light.py light $S/next/B ground,roof,wall 2>&1 | tail -1
$P py/seam.py $M/samarkand $S/next/B 1120 | tail -1
cp $S/next/B/l_*.webp $M/samarkand2/; $P py/sunjoin.py $M/samarkand $M/samarkand2
