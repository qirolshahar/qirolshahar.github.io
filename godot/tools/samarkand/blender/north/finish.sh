#!/bin/bash
# after bake3: the light -> pictures, the shapes -> the game
S=/tmp/claude-0/s/512271166213/scratchpad; M=/home/user/oyin/godot/models; G=$S/godot/Godot_v4.4.1-stable_linux.x86_64; Q="$S/bl/venv/bin/python -W ignore"; cd $S/sam4; export SAMW=$S/sam4; t(){ echo "$(date +%T) $*"; }
if [ "$1" != shapes ]; then
t fix; $Q py/wallfix.py out/full.pkl light 2>&1 | tail -1 | cut -c1-200; $Q py/thingshade.py $S/sam4 2>&1 | tail -1 | cut -c1-200
t light; $Q py/light.py light $S/sam4/C_full ground,roof,wall 2>&1 | tail -2 | cut -c1-200
t seam; $Q py/seamn.py $M/samarkand C_full 2>&1 | tail -4 | cut -c1-200
fi
t shapes; bash gamew.sh 2>&1 | cut -c1-200
t cut; $Q py/packw.py cut C_full 2>&1 | tail -1 | cut -c1-200; cp C_full/{l_wall.webp,l_wallamp.webp,sun.dat} C/
$Q - <<'P'
import numpy as np,glob,os
from PIL import Image
S='/tmp/claude-0/s/512271166213/scratchpad/sam4/'
for p in sorted(glob.glob(S+'light/own_*_sun.npy')):
    n=os.path.basename(p)[4:-8]; a=[np.load(S+f'light/own_{n}_{k}.npy').astype(np.float32) for k in('sun','sky')]; q=S+f'light/own_{n}_lamp.npy'; a.append(np.load(q).astype(np.float32) if os.path.exists(q) else a[0]*0)
    b=np.stack([np.clip(a[0]*.6,0,1),np.sqrt(np.clip(a[1]/2,0,1)),np.sqrt(np.clip(a[2]/2,0,1))],-1); Image.fromarray((b*255+.5).astype(np.uint8)).save(S+f'C/own_{n}.webp',quality=95); print(n,b.max((0,1)).round(2),b.mean((0,1)).round(2))
P
cp C/* $M/samarkand3/; for f in C/own_*.webp; do n=$(basename $f .webp); [ -f $M/samarkand3/$n.webp.import ] || sed "s#own_station#$n#g; /^uid=/d" $M/samarkand3/own_station.webp.import | grep -v "^path\|^dest_files\|\.ctex" > $M/samarkand3/$n.webp.import; done
t road; cp $S/t/dag/land/{road.json,land.dat,north.dat} $M/shirin/
t grass; $Q /home/user/oyin/godot/tools/samarkand/blender/north/grass.py $M/samarkand3/grass.dat gameD/bin/net.json $S/sam2/gameA/bin game/bin $S/t/dag/lawn.raw | tail -1
cd /home/user/oyin/godot; $G --headless --path . --import 2>&1 | grep -iE "error" | head -5
t outskirts; timeout 500 $G --headless --path . -s tools/samarkand/outskirts.gd 2>&1 | grep -v "^$\|Godot" | tail -3 | cut -c1-200
$G --headless --path . --import 2>&1 | grep -iE "error" | head -5; t FINISHED
