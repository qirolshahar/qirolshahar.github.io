# slabs.py : the pavings that are grey concrete slabs from above (and not the warm tiles of the Registan) become a kind of their own
import json,pickle,math,os,numpy as np,shapely
from shapely.geometry import Polygon
from PIL import Image
S='/tmp/claude-0/s/512271166213/scratchpad/'; src=open(S+'sun/empty.py').read(); exec(src[src.index('C={}; n_'):src.index('P=[tuple')])
for w in('sam','sam2','sam4'):
    L=json.load(open(f'{S}{w}/out/layout2.json')); D=pickle.load(open(f'{S}{w}/out/full.pkl','rb'))
    if 'slab' in D['flat']: continue
    P=[]
    for r in L['ped']:
        g=Polygon(r[0],r[1:]).buffer(0)
        if g.area<350: continue
        x0,z0,x1,z1=g.bounds; im=win(x0,z0,x1,z1).astype(float); H,W=im.shape[:2]; X,Z=np.meshgrid(x0+(np.arange(W)+.5)/W*(x1-x0),z0+(np.arange(H)+.5)/H*(z1-z0)); m=shapely.contains_xy(g.buffer(-.6),X,Z)&(im.mean(2)>112); a=im[m]
        if len(a)>60 and len(a)/shapely.contains_xy(g,X,Z).sum()>.12:
            q=np.median(a,0)
            if q[0]-q[2]<=24: P.append(g)
    v,uv,f=D['flat']['ped'][:3]; c=np.asarray(v)[np.asarray(f).reshape(-1,3)].mean(1); m=np.zeros(len(c),bool)
    for g in P: g=g.buffer(.03); shapely.prepare(g); m|=shapely.contains_xy(g,c[:,0],c[:,2])
    f=np.asarray(f).reshape(-1,3); rest=tuple(D['flat']['ped'][3:]); D['flat']['ped']=(v,uv,f[~m])+rest; D['flat']['slab']=(v,uv,f[m])+rest; pickle.dump(D,open(f'{S}{w}/out/full.pkl','wb'),4); print(w,len(P),'pavings of slabs',int(m.sum()),'of',len(m),'triangles')
