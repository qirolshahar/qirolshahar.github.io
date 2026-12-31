# backing.py: a front whose picture has a place without a shape before it (a shop's pane left out, a far copy made simpler) let the yard behind show through:
# it gets a sheet with its own picture just behind everything it has.   usage: backing.py FRONTS.NPZ…   (the first is read, all are written)
import sys,numpy as np,shapely
from shapely.strtree import STRtree
A=dict(np.load(sys.argv[1])); g0=np.stack(np.meshgrid((np.arange(90)+.5)/90,(np.arange(60)+.5)/60),-1).reshape(-1,2); done=[]
def holes(k,l):
    W,H=[float(x) for x in A[k+'_size']]; t=A[f'{k}_{l}_p'][A[f'{k}_{l}_f']]; n=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]); T=STRtree(shapely.polygons(t[n[:,2]>1e-7][:,:,:2])); i,_=T.query(shapely.points(g0*[W,H]),predicate='intersects'); m=np.zeros(len(g0),bool); m[i]=1; return 1-m.mean()
for k in sorted({q[:-4] for q in A if q.endswith('_0_p')}):
    if k.startswith('par') or k.startswith('gat') or k.startswith('scr'): continue      # (railings and pierced screens are meant to be seen through)
    W,H=[float(x) for x in A[k+'_size']]
    for l in(0,1):
        h=holes(k,l)
        if h<.0005: continue
        q=f'{k}_{l}_'; P=A[q+'p']; n=len(P); z=min(float(P[:,2].min())-.02,-.14); c=np.array([(0,0),(1,0),(1,1),(0,1)],np.float32); e=np.clip(c,.002,.998)
        A[q+'p']=np.concatenate([P,np.column_stack([c*[W,H],np.full(4,z)]).astype(np.float32)]); A[q+'n']=np.concatenate([A[q+'n'],np.tile([0,0,1],(4,1)).astype(np.float32)])
        A[q+'u']=np.concatenate([A[q+'u'],e.astype(np.float32)]); s=A[q+'s']; A[q+'s']=np.concatenate([s,np.zeros((4,)+s.shape[1:],s.dtype)]); A[q+'f']=np.concatenate([A[q+'f'],np.array([(n,n+1,n+2),(n,n+2,n+3)],np.int32)])
        done.append((k,l,round(float(h),3),round(float(holes(k,l)),3)))
print('backed',done)
for p in sys.argv[1:]: np.savez_compressed(p,**A)
