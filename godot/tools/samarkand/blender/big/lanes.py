# lanes.py : the lanes round every place where the tests (bumptest LANES, CROSS) found something solid -> lanes.pkl
import json,pickle,numpy as np,collections,shapely; from shapely.geometry import LineString,MultiPoint,Point
S='/tmp/claude-0/s/512271166213/scratchpad/'; E=json.load(open(S+'sam4/gameD/bin/net.json'))['edges']; O=json.load(open(S+'outer/m/net.json'))['edges']; E=E+O; R=collections.defaultdict(list); out=[]
for e,n,k,x,z,*_ in json.load(open(S+'big/inway.json')):
    if 'wall' in n: R[int(e[1:])].append((x,z))
for e,p in R.items():
    near=MultiPoint(p).buffer(14); l=LineString(np.array(E[e]['p'],float).reshape(-1,2)); bad=min(l.distance(Point(q)) for q in p); print(e,len(p),E[e].get('n'),'lanes',E[e].get('lo'),'off the line',round(bad,1))
    for o in E[e].get('lo',[0.]): 
        for s_ in((1,-1) if abs(o)>.05 else (1,)): out.append((l if abs(o)<.05 else l.offset_curve(o*s_)).buffer(1.25,cap_style=2).intersection(near))
pickle.dump([g for g in out if not g.is_empty],open(S+'big/lanes.pkl','wb')); print(len(out))
