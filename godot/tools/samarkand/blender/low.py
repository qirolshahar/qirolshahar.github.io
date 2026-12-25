# low.py GAME : the unseen floor under the monuments goes down where it would stand above the ground one sees: floor.json gets "low"
import json,sys,numpy as np
from scipy import ndimage as nd
B=sys.argv[1]+'/bin/';d=json.load(open(B+'scan.json'));f=np.fromfile(B+'scan.bin',np.uint8);FL=json.load(open(B+'floor.json'))
g=lambda p,k,t,w:np.frombuffer(f[p[k][0]:p[k][0]+p[k][1]].tobytes(),t).reshape(-1,w)
T=np.concatenate([(g(p,'p','<f4',3)+np.array(p['o'],np.float32))[g(p,'i','<i4',3)] for p in d['parts']])
cc=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]);ln=np.linalg.norm(cc,axis=1);up=np.abs(cc[:,1])>.7*ln
for q in FL:
    W,D=q['w'],q['d'];H=np.array(q['h'],np.float32).reshape(D,W);c=T.mean(1);m=up&(c[:,0]>q['x0'])&(c[:,0]<q['x0']+W)&(c[:,2]>q['z0'])&(c[:,2]<q['z0']+D);t=T[m];ar=ln[m]/2
    n=np.maximum(3,np.ceil(ar*16)).astype(int);i=np.repeat(np.arange(len(t)),n);r=np.random.default_rng(1).random((len(i),2));o=r.sum(1)>1;r[o]=1-r[o]
    P=t[i,0]+(t[i,1]-t[i,0])*r[:,:1]+(t[i,2]-t[i,0])*r[:,1:]
    top=np.full(W*D*4+9,-1e9);cell=((P[:,2]-q['z0'])*2).astype(int)*W*2+((P[:,0]-q['x0'])*2).astype(int);np.maximum.at(top,cell,P[:,1]);P=P[P[:,1]>top[cell]-.15]
    L=np.where(H>-900,H-.22,H);u,v=P[:,0]-q['x0']-.5,P[:,2]-q['z0']-.5;ok=(u>=0)&(v>=0)&(u<W-1)&(v<D-1);P,u,v=P[ok],u[ok],v[ok];x,z=u.astype(int),v.astype(int)
    for k in range(12):
        # each corner of the cell a point lies in goes down by what the point needs
        h=nd.map_coordinates(np.where(L>-900,L,-99),[v,u],order=1);dy=h-P[:,1]+.02;b=(dy>0)&(dy<4)
        if not b.any():break
        dn=np.zeros((D,W),np.float32)
        for a_,b_ in((0,0),(1,0),(0,1),(1,1)):np.maximum.at(dn,(z[b]+b_,x[b]+a_),dy[b])
        L=np.where(L>-900,L-dn,L)
    q['low']=[round(float(a),3) for a in L.ravel()];print(q['name'],'rounds',k,'left',int(b.sum()),'lowered cells',int((H-.22-L>.03).sum()),'most',round(float((H-.22-L)[H>-900].max()),2))
json.dump(FL,open(B+'floor.json','w'))
