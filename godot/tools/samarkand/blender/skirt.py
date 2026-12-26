# kerbs and paved edges that hang above the ground beside them reach down to it
# usage: skirt.py full.pkl      (after signs.py, adclear.py, zebfix.py; before export.py)
import sys,pickle,numpy as np
from embreex import rtcore_scene as rs
from embreex.mesh_construction import TriangleMesh
P=sys.argv[1]; D=pickle.load(open(P,'rb')); F=D['flat']
G=[k for k in F if k not in('paint','yellow','patch','patch2','hole','track','water') and len(F[k][2])]
sc=rs.EmbreeScene(); T=np.concatenate([np.asarray(F[k][0],np.float32)[np.asarray(F[k][2])] for k in G]); TriangleMesh(sc,T)
tot=0
for k in('kerb','stone','walk','ped','granite','green'):
    if k not in F: continue
    v=np.array(F[k][0],float); f=np.asarray(F[k][2]); a=v[f]; n=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]); l=np.linalg.norm(n,axis=1); n/=np.maximum(l,1e-9)[:,None]; up=(np.abs(n[:,1])<.3)&(l>1e-5)
    # lowest and highest corner of each upright edge
    q=np.round(v[:,[0,2]]*100).astype(np.int64); key=q[:,0]*10000019+q[:,1]; u,inv=np.unique(key,return_inverse=True); used=np.zeros(len(v),bool); used[f[up].ravel()]=True
    lo=np.full(len(u),1e9); hi=np.full(len(u),-1e9); np.minimum.at(lo,inv[used],v[used,1]); np.maximum.at(hi,inv[used],v[used,1])
    nv=np.zeros((len(v),3)); 
    for c in range(3): np.add.at(nv,f[up,c],n[up])
    nv[:,1]=0; nv/=np.maximum(np.linalg.norm(nv,axis=1),1e-9)[:,None]
    b=np.where(used&(v[:,1]-lo[inv]<.03)&(hi[inv]-lo[inv]>.05)&(np.abs(nv).sum(1)>.5))[0]
    if not len(b): continue
    o=v[b]+nv[b]*.06; o[:,1]+=.02; d=np.zeros_like(o); d[:,1]=-1; r=sc.run(o.astype(np.float32),d.astype(np.float32),query='DISTANCE'); gap=r-.02; m=(gap>.025)&(gap<4)
    print(k,'edge corners',len(b),'hanging',int(m.sum()),'deepest',round(float(gap[m].max()),2) if m.any() else 0,'mean',round(float(gap[m].mean()),2) if m.any() else 0); tot+=int(m.sum())
    nvv=v.astype(F[k][0].dtype); nvv[b[m],1]-=(gap[m]+.12).astype(nvv.dtype); F[k]=(nvv,)+tuple(F[k][1:])
pickle.dump(D,open(P,'wb')); print('SKIRTS',tot)
