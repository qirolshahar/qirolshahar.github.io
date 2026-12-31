# treecut.py GAME/bin : no tree whose crown would stand through the railing of the raised bridge (run after mergew.py)
import sys,json,numpy as np
from shapely.geometry import LineString,Point
S='/tmp/claude-0/s/512271166213/scratchpad/sam4/'; B=sys.argv[1]+'/trees.bin'; t=np.fromfile(B,'<f4').reshape(-1,13)
u=[u for u in json.load(open(S+'out/under.json')) if u['name']=='motrid'][0]; L=LineString([(p[0],p[1]) for p in u['p']])
d=np.array([L.distance(Point(x,z)) if abs(z+3820)<400 else 99. for x,z in t[:,[1,3]]]); k=d>11.5; print('trees by the bridge',int((~k).sum()),d[~k].round(1)[:12]); t[k].tofile(B)
