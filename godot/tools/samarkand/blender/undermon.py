# undermon.py full.pkl : the city's ground keeps below the floors of the rebuilt monuments, and the plain cube that once stood for Ruhobod goes
import sys,pickle,numpy as np
from embreex import rtcore_scene as rs
from embreex.mesh_construction import TriangleMesh
W='/tmp/claude-0/s/512271166213/scratchpad/sam'; P=sys.argv[1]; D=pickle.load(open(P,'rb')); F=D['flat']; F.pop('rbrick',None)
V=[];T=[];k=0
for n in('regA','regB','goramir','bibixonim','eski'):
    q=np.load(f'{W}/out/new_{n}.npz'); t=q['T']; up=q['N'][t].mean(1)[:,1]>.9; V.append(q['V']); T.append(t[up]+k); k+=len(q['V'])
sc=rs.EmbreeScene(); TriangleMesh(sc,np.concatenate(V).astype(np.float32),np.concatenate(T).astype(np.int32)); low=0; cut=0
def floor(p):      # the monument's floor near this height, or nan
    o=np.array(p,np.float32); o[:,1]+=1.3; d=np.zeros_like(o); d[:,1]=-1; r=sc.run(o,d,output=1); return np.where((r['primID']>=0)&(r['tfar']<1.9),o[:,1]-r['tfar'],np.nan)
for m in('ped','walk','lane','yard','green','asphalt','asphalt2','service','parking','stone','kerb'):
    if m not in F or not len(F[m][2]): continue
    v,uv,f=np.array(F[m][0],np.float64),np.asarray(F[m][1],np.float64),np.asarray(F[m][2]); b=((v[f].min(1)[:,None]<np.array([[975,99,-80],[345,99,530],[1280,99,-780],[380,99,600]])[None])&(v[f].max(1)[:,None]>np.array([[690,-99,-350],[130,-99,190],[1120,-99,-920],[310,-99,520]])[None])).all(2).any(1); keep=f[~b]; g=f[b]
    if m in('ped','walk','lane','yard','green'):      # fine enough to dip under a floor's edge
        for _ in range(7):
            e=np.stack([np.linalg.norm(v[g[:,i]]-v[g[:,(i+1)%3]],axis=1) for i in range(3)],1); L=e.max(1)>1.5
            if not L.any(): break
            t=v[g[L]]; near=np.isfinite(floor(t.mean(1)))
            for i in range(3): near|=np.isfinite(floor(t[:,i]))|np.isfinite(floor((t[:,i]+t[:,(i+1)%3])/2))
            ix=np.flatnonzero(L)[near]
            if not len(ix): break
            h=g[ix]; j=e[ix].argmax(1); r=np.arange(len(h)); a,c,o=h[r,j],h[r,(j+1)%3],h[r,(j+2)%3]; mid=np.arange(len(h))+len(v); v=np.concatenate([v,(v[a]+v[c])/2]); uv=np.concatenate([uv,(uv[a]+uv[c])/2]); g=np.concatenate([np.delete(g,ix,0),np.stack([a,mid,o],1),np.stack([mid,c,o],1)]); cut+=len(h)
    u=np.unique(g); fl=floor(v[u]); hit=np.isfinite(fl)&(v[u,1]>fl-.14); v[u[hit],1]=fl[hit]-.14; low+=int(hit.sum()); F[m]=(v.astype(np.float32),uv.astype(np.float32),np.concatenate([keep,g]).astype(f.dtype))+tuple(F[m][3:])
pickle.dump(D,open(P,'wb')); print('UNDERMON corners lowered',low,'cuts',cut)
