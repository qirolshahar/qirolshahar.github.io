# kerbside.py DIR SHEET... : which upright faces of kerbs, slabs and ditches look the wrong way, into the ground instead of out over the
# lower side (one saw through them from the street, onto the grass that lies below the pavement). DIR/<sheet>_t.bin: a byte a face, 1: turn it
import sys,numpy as np
from shapely import STRtree,polygons,points
D=sys.argv[1]; NM={9:'stone',10:'kerb',11:'ariq',13:'granite',14:'gdark',15:'gred'}
for sh in sys.argv[2:]:
    K=np.fromfile(f'{D}/{sh}_k.bin','f4').reshape(-1,12).astype(float); P=K[:,:9].reshape(-1,3,3); w=np.cross(P[:,1]-P[:,0],P[:,2]-P[:,0]); vis=-w[:,[0,2]]; vis/=np.maximum(np.hypot(*vis.T),1e-6)[:,None]
    G=np.fromfile(f'{D}/{sh}_g.bin','f4').reshape(-1,10).astype(float); T=G[:,:9].reshape(-1,3,3); tree=STRtree(polygons(T[:,:,[0,2]])); N=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); N/=np.where(abs(N[:,1:2])<1e-9,1e-9,N[:,1:2])
    def top(p):
        i,t=tree.query(points(p),predicate='intersects'); h=T[t,0,1]-(N[t,0]*(p[i,0]-T[t,0,0])+N[t,2]*(p[i,1]-T[t,0,2])); y=np.full(len(p),-1e9); np.maximum.at(y,i,h); return y
    c=P.mean(1)[:,[0,2]]; turn=np.zeros(len(K),np.uint8); near=np.where(np.isin(K[:,11],(10,)),.3,.09)[:,None]
    a,b=top(c+vis*near),top(c-vis*near); known=(a>-1e8)&(b>-1e8); turn[known&(a>b+.04)]=1
    for l in np.unique(K[:,11]):
        m=K[:,11]==l; print(sh,NM[int(l)],'faces',m.sum(),'to turn',int(turn[m].sum()),'right',int((m&known&(a<b-.04)).sum()),'level',int((m&known&(abs(a-b)<=.04)).sum()),'unknown',int((m&~known).sum()))
    turn.tofile(f'{D}/{sh}_t.bin')
