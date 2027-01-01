#!/bin/bash
# lab.sh TAG OUT.jpg "views": pictures of the hero alone on a bare floor
S=/tmp/claude-0/s/512271166213/scratchpad; D=$S/hum/p/lab_$1; mkdir -p $D; rm -f $D/*.jpg; cd /home/user/oyin/godot
LAB="$3" LAB_DIR=$D timeout ${TMO:-110} xvfb-run -a $S/godot/Godot_v4.4.1-stable_linux.x86_64 --path . --rendering-method gl_compatibility --audio-driver Dummy --windowed --resolution ${RES:-640x640} --fixed-fps 60 -s res://tools/herolab.gd > $D/log.txt 2>&1; echo rc=$?
grep -a "SCRIPT ERROR\|Parse Error" -A3 $D/log.txt | sort | uniq -c | sort -rn | head -8
$S/bl/venv/bin/python - $S/$2 "$3" $D ${COLS:-4} <<'P'
import sys,os; from PIL import Image
n=[v.split(':')[0].strip() for v in sys.argv[2].split(';') if v.strip()]; D=sys.argv[3]; n=[k for k in n if os.path.exists(f'{D}/{k}.jpg')]; print(len(n),'pictures')
c=min(int(sys.argv[4]),len(n)); r=(len(n)+c-1)//c; W=Image.new('RGB',(480*c,480*r))
for i,k in enumerate(n): W.paste(Image.open(f'{D}/{k}.jpg').convert('RGB').resize((480,480),3),((i%c)*480,(i//c)*480))
W.save(sys.argv[1],quality=88)
P
