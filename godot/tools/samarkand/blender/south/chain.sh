#!/bin/bash
# chain.sh : from the open map to the shapes of the new district
S=/tmp/claude-0/s/512271166213/scratchpad; cd $S/sam2; P="$S/bl/venv/bin/python -W ignore"; set -e
python3 py/join.py | sed -n 1p
$P -I py/layout.py out/map.json - out/layout.json | tail -2 | cut -c1-200
$P -I py/map_bld.py | tail -1 | cut -c1-200
$S/hs/venv/bin/python -I py/map_land.py 1.5 | tail -3 | cut -c1-300
$P -I py/looks.py out/layout.json hs/land.json hs/bld.json $S/hs/nr.json $S/hs/labels.txt hs/osm_poi.json out/layout2a.json | tail -1 | cut -c1-200
$P -I py/site2.py $S/sam2 | tail -4 | cut -c1-200
cd out; $P ../py/city.py layout2.json full.pkl -1200,1120,1340,1800 fit.json map2.json | tail -4 | cut -c1-300
