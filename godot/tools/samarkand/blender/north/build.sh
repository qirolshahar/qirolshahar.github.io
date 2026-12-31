#!/bin/bash
# plan, houses, the road to Shirin from the new end on, the fields, the railway
S=/tmp/claude-0/s/512271166213/scratchpad; cd $S/sam4; Q="nice $S/bl/venv/bin/python -W ignore"; T=/home/user/oyin/tools/shirin
bash $S/t/dag/plan.sh 2>&1 | grep -E "overpass|motrid|rror|labels|rails|low roads|houses"; bash $S/t/dag/build1.sh
END=$($Q -I -c "
import json
M=json.load(open('out/map2.json')); w=M['ways']['1292037236'][0]; p=[M['nodes'][str(i)] for i in w if str(i) in M['nodes']]; p=min(p,key=lambda q:q[1]); print('%.2f,%.2f'%tuple(p))"); echo "end $END"
$Q $T/cut_spur.py $S/t/dag/old/road.json gameD/bin/net.json gameD/bin/net.bin $END $S/t/dag/land/road.json
$Q $T/meet_strip.py gameD/bin/net.json gameD/bin/net.bin $S/t/dag/land/road.json $S/t/nland/land.dat $S/t/nland/north.dat $S/t/dag/land
$Q py/rail.py $S/t/dag/land/land.dat $S/t/dag/land/road.json; echo "$(date +%T) DONE2"
