# roadbuild_life.py WORK.pkl DIR : water channels and other low things of the old street that now lie on the new one (DIR: roadbuild_life.gd MODE=dump)
import sys,json,pickle,numpy as np,shapely
from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
W,D=sys.argv[1:3]; Z=shapely.union_all([q['Z'] for q in pickle.load(open(W,'rb'))]).buffer(.3); cut={}
for n,ox,oy,oz,nv,ni in json.load(open(D+'/idx.json')):
    b=open(f'{D}/{n}.bin','rb').read(); v=np.frombuffer(b[:nv*12],np.float32).reshape(-1,3)+np.array([ox,oy,oz]); ix=np.frombuffer(b[nv*12:],np.int32).reshape(-1,3)
    u,inv=np.unique(v.round(3),axis=0,return_inverse=True); t=inv.reshape(-1)[ix]; g=coo_matrix((np.ones(len(t)*2),(np.r_[t[:,0],t[:,1]],np.r_[t[:,1],t[:,2]])),shape=(len(u),len(u))); _,l=connected_components(g,directed=False)
    ins=shapely.contains_xy(Z,u[:,0],u[:,2])
    for j in np.unique(l[t[:,0]]):
        k=l==j
        if not ins[k].any(): continue
        e=np.ptp(u[k],0); long_=max(e[0],e[2])
        if e[1]>=1.2+.06*long_: continue                                  # a pole, a booth
        # a long channel goes where it lies in the street, a small thing as a whole
        q=np.nonzero(l[t[:,0]]==j)[0]; q=[x for x in q if ins[t[x]].all()] if long_>2.5 else (q if ins[k].mean()>.5 else [])
        cut.setdefault(n,[]).extend(int(x) for x in q)
cut={k:v for k,v in cut.items() if v}; json.dump(cut,open(D+'/cut.json','w')); print('pieces',len(cut),'triangles out',sum(map(len,cut.values())))
