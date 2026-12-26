# monflip.py LIGHTDIR : upright faces of the monuments whose back sees the sky while their front sees none of it are turned round
import sys
src=open('/tmp/claude-0/s/512271166213/scratchpad/sam/py/monlight.py').read(); src=src[:src.index("FK=float(")]; exec(compile(src,'monlight','exec'))
rng=np.random.default_rng(5); N_=48
def world():
    V=[];F=[];n0=0
    for k,q in D['flat'].items():
        if k in('paint','yellow','patch','patch2','hole','track','water') or not len(q[2]): continue
        V.append(np.asarray(q[0],np.float32)); F.append(np.asarray(q[2],np.int32)+n0); n0+=len(q[0])
    for n in NEW: V.append(Q[n]['V'].astype(np.float32)); F.append(Q[n]['T'].astype(np.int32)+n0); n0+=len(Q[n]['V'])
    V=np.concatenate(V); F=np.concatenate(F); sc=rs.EmbreeScene(); TriangleMesh(sc,V,F); return sc,np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]])
Q={n:dict(np.load(f'{W}/out/new_{n}.npz')) for n in NEW}
sc,TN=world()
for turn in(0,):
    for n in NEW:
        q=Q[n]; v=q['V'].astype(np.float32); f=q['T']; t=v[f]; c=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]); a=np.linalg.norm(c,axis=1)/2; nn=c/np.maximum(2*a,1e-9)[:,None]; op=[]
        for sg in(1,-1):      # how much open sky a side sees; it does not depend on which way the other faces look
            s=np.zeros(len(f))
            for i in range(N_):
                b=rng.dirichlet((1,1,1),len(f)).astype(np.float32); p=(t*b[:,:,None]).sum(1); d=rng.normal(size=(len(f),3)); d/=np.linalg.norm(d,axis=1)[:,None]; d=d+nn*sg*1.02; d/=np.linalg.norm(d,axis=1)[:,None]; r=sc.run((p+nn*sg*.004).astype(np.float32),d.astype(np.float32),output=True); s+=(r['primID']<0)&(d[:,1]>.02)
            op.append(s/N_)
        bad=(op[0]<.021)&(op[1]>.12)&(a>.02)&(np.abs(nn[:,1])<.3); j=f[bad].ravel(); m=len(v)
        if len(j):
            T=f.copy(); T[bad]=(np.arange(len(j)).reshape(-1,3)+m)[:,::-1]
            for k in q:
                if k!='T' and len(q[k])==m: q[k]=np.concatenate([q[k],-q[k][j] if k=='N' else q[k][j]])
            q['T']=T.astype(f.dtype)
        k_=np.flatnonzero(bad); k_=k_[np.argsort(-a[k_])][:7]; say('turn',turn,n,'turned round',int(bad.sum()),'m2',round(float(a[bad].sum()),1),[(np.round(t[i].mean(0),1).tolist(),round(float(a[i]),1)) for i in k_])
if not os.environ.get('DRY'):
    for n in NEW: np.savez_compressed(f'{W}/out/new_{n}.npz',**Q[n])
