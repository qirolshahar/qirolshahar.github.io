# every free-standing wall and gate of the city (from what the game itself bumps into), and whether one can simply walk round it
import json,math,numpy as np,collections,heapq
from shapely.geometry import Polygon,box
from shapely.ops import polygonize,unary_union
from shapely.strtree import STRtree
from PIL import Image,ImageDraw
import os; S=os.environ['WORK']+'/'
idx=json.load(open(S+'sol/idx.json')); T=[]; own=[]
for d,i,k,ox,oy,oz,n in idx:
    if k!='walls': continue
    t=np.fromfile(f'{S}sol/{d}_{i}.bin',np.float32).reshape(-1,3,3)+np.array([ox,oy,oz],np.float32); T.append(t); own+= [(d,i,j) for j in range(len(t))]
T=np.concatenate(T); r=np.round(T*50)/50
# the foot line of every upright triangle
seg={}
for q,(a,b,c) in enumerate(r):
    P={(float(v[0]),float(v[2])) for v in(a,b,c)}
    if len(P)==2:
        k=tuple(sorted(P)); s=seg.setdefault(k,[1e9,-1e9,[]]); s[0]=min(s[0],a[1],b[1],c[1]); s[1]=max(s[1],a[1],b[1],c[1]); s[2].append(q)
print('triangles',len(T),'foot lines',len(seg))
par={}
def f(x):
    while par.setdefault(x,x)!=x: par[x]=par[par[x]]; x=par[x]
    return x
for a,b in seg: par[f(a)]=f(b)
comp=collections.defaultdict(list)
for k in seg: comp[f(k[0])].append(k)
walls=[];geo=[]
for c,ks in comp.items():
    pts=np.array([p for k in ks for p in k]); 
    from shapely.geometry import MultiPoint
    h=MultiPoint(pts).minimum_rotated_rectangle
    if h.geom_type!='Polygon': geo.append((ks,None)); continue
    C=list(h.exterior.coords); a,b=math.dist(C[0],C[1]),math.dist(C[1],C[2])
    geo.append((ks,(min(a,b),max(a,b),C)))
    if min(a,b)<.9: walls.append(len(geo)-1)
print('pieces',len(geo),'thin',len(walls),np.percentile([geo[w][1][1] for w in walls],[5,25,50,75,95]))
import pickle
pickle.dump((walls,geo,{k:v[:2] for k,v in seg.items()},{k:v[2] for k,v in seg.items()},own),open(S+'geo.pkl','wb'))
