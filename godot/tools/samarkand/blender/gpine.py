# pines where Samarkand's streets and parks have them (seen on street pictures): some of the broad-leaved trees there become pines.
# run after gveg.py. usage: gpine.py layout2.json GAMEDIR
import sys,json,numpy as np,shapely
from shapely.geometry import LineString,Polygon
from shapely.ops import unary_union
L=json.load(open(sys.argv[1])); B=sys.argv[2]+'/bin/trees.bin'; t=np.fromfile(B,'<f4').reshape(-1,13); far=json.load(open(sys.argv[2]+'/far.json')); row={n:i for i,(n,y) in enumerate(far) if y==0}; P=shapely.points(t[:,1],t[:,3]); r=np.random.default_rng(12)
want=np.zeros(len(t))
gr=unary_union([Polygon(a[0],a[1:]).buffer(0) for a in L['green']]).buffer(2.5).buffer(-2.5); big=[g for g in getattr(gr,'geoms',[gr]) if g.area>2600]; want[shapely.contains(unary_union(big),P)]=.20
for names,q,d in((("Mahmud Qosh","Firdavsiy"),.58,9),(("Jomiy","O'zbekiston ko"),.24,9),(("Registon ko",),.22,34)):
    s=unary_union([LineString(o['p']).buffer(o['w']/2+d) for o in L['roads'] if any(n in o['name'] for n in names) and o['kind'] in('primary','secondary')]); m=shapely.contains(s,P); want[m]=np.maximum(want[m],q)
# the shade trees over the boulevard's street stay
st=unary_union([LineString(o['p']).buffer(o['w']/2+7) for o in L['roads'] if 'niversitet bulvari' in o['name']]); want[shapely.contains(st,P)]=0
k=(t[:,0]<=9)&~((t[:,0]>=3)&(t[:,0]<=5))&(r.random(len(t))<want); n=int(k.sum()); v=12+r.integers(0,2,n); t[k,0]=v; s=r.uniform(.72,1.02,n); t[k,5]=s; t[k,6]=s*r.uniform(.95,1.12,n); t[k,11]=[row[f'pine{int(q)-12}'] for q in v]; t[k,12]=0
t.tofile(B); print('pines',n,'of',len(t),'now',{int(a):int(b) for a,b in zip(*np.unique(t[:,0],return_counts=True))})
