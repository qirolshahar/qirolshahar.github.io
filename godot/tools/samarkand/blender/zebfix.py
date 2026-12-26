# crossings mapped on footways away from any street had been painted at the end of the nearest street, some twice: these strips go
# usage: zebfix.py layout2.json full.pkl
import sys,json,math,pickle,numpy as np
from shapely.geometry import LineString,Point
from shapely.strtree import STRtree
L=json.load(open(sys.argv[1])); F=sys.argv[2]; D=pickle.load(open(F,'rb')); RT=[(LineString(r['p']),r) for r in L['roads'] if r['kind']!='service']; RS=STRtree([a for a,_ in RT]); bad=[]; good=[]
for x,z in L['crossings']:
    l,r=RT[int(RS.nearest(Point(x,z)))]; q=l.project(Point(x,z)); a=l.interpolate(max(0,q-.5)); b=l.interpolate(min(l.length,q+.5)); n=math.hypot(b.x-a.x,b.y-a.y) or 1; c=l.interpolate(q); o=(c.x,c.y,(b.x-a.x)/n,(b.y-a.y)/n,r['w']/2)
    away=math.hypot(c.x-x,c.y-z)>2.5; twice=any(math.hypot(g[0]-c.x,g[1]-c.y)<4.5 for g in good)
    (bad if away or twice else good).append(o)
print('crossings',len(good),'wrong',len(bad))
v=list(D['flat']['paint']); P=np.asarray(v[0],float); print([getattr(q,'shape',type(q)) for q in v])
def inside(o,m=0.): dx,dz=P[:,0]-o[0],P[:,2]-o[1]; return (abs(dx*o[2]+dz*o[3])<2.15+m)&(abs(dx*o[3]-dz*o[2])<o[4]+.3)
kill=np.zeros(len(P),bool)
for o in bad: kill|=inside(o)
for o in good: kill&=~inside(o)
fi=next(i for i,q in enumerate(v) if getattr(q,'ndim',0)==2 and q.dtype.kind in 'iu' and q.shape[1]==3) if any(getattr(q,'ndim',0)==2 and q.dtype.kind in 'iu' for q in v) else None; f=v[fi]; keep=~kill[f].all(1); print('strips gone',(~keep).sum(),'of',len(f)); v[fi]=f[keep]; D['flat']['paint']=tuple(v) if isinstance(D['flat']['paint'],tuple) else v; pickle.dump(D,open(F,'wb'))
