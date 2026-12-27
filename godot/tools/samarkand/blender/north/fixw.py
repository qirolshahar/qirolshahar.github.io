# nothing of the street above is left hanging over the open cuttings. fixw.py full.pkl
import sys,json,pickle,numpy as np,shapely
from shapely.geometry import Polygon
from shapely.ops import unary_union
F=sys.argv[1]; W=(F.rsplit('/',1)[0] if '/' in F else '.')+'/'; D=pickle.load(open(F,'rb')); O=unary_union([Polygon(f['cut']) for k,f in json.load(open(W+'fit.json')).items() if k!='station']); I=O.buffer(-.08); B=O.buffer(.55); shapely.prepare(I); shapely.prepare(B); n=0
for k in list(D['flat']):
    v,uv,f=D['flat'][k]
    if len(f)==0: continue
    c=v[f].mean(1); h=shapely.contains_xy(I,c[:,0],c[:,2])
    if h.any(): n+=int(h.sum()); D['flat'][k]=(v,uv,f[~h])
out={}
for k in('sign','board','stops','sig','lamps','bench','cars','wires'):
    e=[a for a in D[k] if not B.contains(shapely.Point(*( (a[0][0],a[0][2]) if k=='wires' else (a[0],a[2]))))]; out[k]=len(D[k])-len(e); D[k]=e
keep=[i for i,t in enumerate(D['trees']) if not B.contains(shapely.Point(t[0],t[2]))]; out['trees']=len(D['trees'])-len(keep); D['trees']=[D['trees'][i] for i in keep]; D['tyaw']=[D['tyaw'][i] for i in keep]
print('over the cuttings taken away: triangles',n,out); pickle.dump(D,open(F,'wb'))
