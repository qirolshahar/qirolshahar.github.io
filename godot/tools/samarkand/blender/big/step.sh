# step.sh : after the plans changed: an even light for a first look, everything built again, import, compile check
S=/tmp/claude-0/s/512271166213/scratchpad; cd $S; G=$S/godot/Godot_v4.4.1-stable_linux.x86_64; L=$S/big/step.log; : > $L; say(){ echo "$(date +%H:%M:%S) $*" >> $L; }
if [ "$1" = trial ]; then for w in sam4 sam2 sam; do $S/bl/venv/bin/python -W ignore big/trial.py $S/$w >> $L 2>&1; (cd $w; SAMW=$S/$w NP=3 $S/bl/venv/bin/python -W ignore py/wallsun.py $S/$w/light 2>&1 | tail -1 | cut -c1-120 >> $L); done; say trial; fi
bash placetown.sh >> $L 2>&1; say town; bash placeall.sh >> $L 2>&1; say all; (bash edgein.sh & bash lifein.sh & wait) >> $L 2>&1; say life
$S/bl/venv/bin/python big/mapbig.py /home/user/oyin/godot/models >> $L 2>&1; $G --headless --path /home/user/oyin/godot --import 2>&1 | grep -iE "error" | head -5 >> $L; bash $S/chk.sh >> $L 2>&1; grep -n "Error" $L | cut -c1-200 | head; say STEPDONE
