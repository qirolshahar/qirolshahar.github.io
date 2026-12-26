# monbury.py LIGHTDIR : which spots of the monuments' light sheets lie under the ground or inside a wall; no light reaches them,
# and their black must not bleed over the edges one does see  -> new_<name>_bury.npy (light.py fills them from beside)
import sys
src=open('/tmp/claude-0/s/512271166213/scratchpad/sam/py/monlight.py').read(); src=src[:src.index("FK=float(")]; exec(compile(src,'monlight','exec'))
V=[];F=[];n0=0
for k,q in D['flat'].items():
    if k in('paint','yellow','patch','patch2','hole','track','water') or not len(q[2]): continue
    V.append(np.asarray(q[0],np.float32)); F.append(np.asarray(q[2],np.int32)+n0); n0+=len(q[0])
for n in NEW: q=np.load(f'{W}/out/new_{n}.npz'); V.append(q['V'].astype(np.float32)); F.append(q['T'].astype(np.int32)+n0); n0+=len(q['V'])
V=np.concatenate(V); F=np.concatenate(F); TN=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); sc=rs.EmbreeScene(); TriangleMesh(sc,V,F); rng=np.random.default_rng(5)
for n in NEW:
    ok,p,nn,_=sheet(n); m=len(p); back=np.zeros(m,np.float32); o=(p+nn*.03).astype(np.float32); R=14
    for i in range(R):
        d=rng.normal(size=(m,3)); d/=np.linalg.norm(d,axis=1)[:,None]; d=d+nn*1.02; d/=np.linalg.norm(d,axis=1)[:,None]; r=sc.run(o,d.astype(np.float32),output=True); h=r['primID']; k=h>=0; back[k]+=(TN[h[k]]*d[k]).sum(1)>0
    g=back/R; im=np.zeros((H,H),bool); im[ok]=g>.45; np.save(f'{OUT}/new_{n}_bury.npy',im); say(n,'texels',m,'buried',round(float((g>.45).mean()),4))
