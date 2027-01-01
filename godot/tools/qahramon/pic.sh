#!/bin/bash
# pic.sh TAG NAMES OUT : the hero from near
S=/tmp/claude-0/s/512271166213/scratchpad; mkdir -p $S/hum/p/$1; cd /home/user/oyin/godot
TIME=${TIME:-} HERO_DIR=$S/hum/p/$1 HERO=$2 timeout ${TMO:-400} xvfb-run -a $S/godot/Godot_v4.4.1-stable_linux.x86_64 --path . --rendering-method gl_compatibility --audio-driver Dummy --windowed --resolution ${RES:-800x800} -- --herotest > $S/hum/p/$1.log 2>&1
grep -a "SCRIPT ERROR" -A2 $S/hum/p/$1.log | sort | uniq -c | head -4
cd $S/hum/p/$1; $S/bl/venv/bin/python - $S/$3 $(echo $2 | tr ',' ' ') <<'P'
import sys,os; from PIL import Image
n=[k for k in sys.argv[2:] if os.path.exists(k+'.jpg')]; c=min(4,len(n)); r=(len(n)+c-1)//c; W=Image.new('RGB',(480*c,480*r))
for i,k in enumerate(n): W.paste(Image.open(k+'.jpg').convert('RGB').resize((480,480),3),((i%c)*480,(i//c)*480))
W.save(sys.argv[1],quality=88)
P
