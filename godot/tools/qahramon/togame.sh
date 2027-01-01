#!/bin/bash
# the finished man into the game: file, pictures, import
S=/tmp/claude-0/s/512271166213/scratchpad; R=/home/user/oyin/godot; cd $S/hum
$S/bl/venv/bin/python py/glb.py $R/assets/people/qahramon.glb | tail -2 && $S/bl/venv/bin/python py/texout.py
timeout 580 $S/godot/Godot_v4.4.1-stable_linux.x86_64 --headless --path $R --import > imp.log 2>&1; grep -i "SCRIPT ERROR\|parse error" imp.log | head -5; echo imported
