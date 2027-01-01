# treeway.py SHEET [fix] : trees of a sheet that stand in a lane of a street that goes on into the rest of the city -> away
import sys,json,pickle,os,numpy as np,shapely; from shapely.geometry import LineString; from shapely import STRtree
S='/tmp/claude-0/s/512271166213/scratchpad/'; p=S+sys.argv[1]+'/out/full.pkl'; D=pickle.load(open(p,'rb')); L=[]
for e in json.load(open(S+'sam4/gameD/bin/net.json'))['edges']+json.load(open(S+'outer/m/net.json'))['edges']:
    l=LineString(np.array(e['p'],float).reshape(-1,2))
    for o in e.get('lo',[0.]): L.append(l if abs(o)<.05 else l.offset_curve(o))
L=[l for l in L if not l.is_empty]; T=STRtree(L); t=D['trees']; P=shapely.points([(q[0],q[2]) for q in t]); i=np.unique(T.query(P,'dwithin',distance=1.05)[0]); print(sys.argv[1],'trees',len(t),'in a lane',len(i),[(round(t[k][0]),round(t[k][2])) for k in i[:8]],{k:len(v) for k,v in D.items() if hasattr(v,'__len__') and len(v)==len(t)})
if 'fix' in sys.argv and len(i):
    keep=np.ones(len(t),bool); keep[i]=False
    for k,v in list(D.items()):
        if hasattr(v,'__len__') and not isinstance(v,dict) and len(v)==len(t) and k in('trees','tyaw'): D[k]=v[keep] if isinstance(v,np.ndarray) else [q for q,a in zip(v,keep) if a]
    pickle.dump(D,open(p+'.new','wb'),4); os.replace(p+'.new',p)
