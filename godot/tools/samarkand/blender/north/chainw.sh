#!/bin/bash
# chainw.sh: the corridor from the plan to the named shops
S=/tmp/claude-0/s/512271166213/scratchpad; cd $S/sam3; Q="$S/bl/venv/bin/python -W ignore"
$Q -I py/sitew.py | tail -1; $Q -I py/under.py; cd out; $Q ../py/city.py layout2.json full.pkl -3360,-3860,40,-980 fit.json map2.json 2>&1 | tail -1 | cut -c1-60; $Q -I ../py/fixw.py full.pkl; $Q ../py/zebfix.py layout2.json full.pkl | tail -1; $Q ../py/skirt.py full.pkl | tail -1; cd ..
$Q py/walluv.py out/full.pkl light; BOARDH=2048 $Q py/signs.py $S/sam3 out/full.pkl light $S/next/C $S/usigns $S/user_signs1/Logo 2>&1 | tail -1 | cut -c1-100
