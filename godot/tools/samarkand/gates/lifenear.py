import json,math,numpy as np,pickle,collections
import os; S=os.environ['WORK']+'/'
from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
walls,geo,seg,_,own=pickle.load(open(S+'geo.pkl','rb')); good,fl,ends,H=pickle.load(open(S+'close.pkl','rb')); bad=sorted(set(walls)-good)
B=[]
for w in bad:
    (a0,a1),(b0,b1)=ends[w]; l=math.dist(a0,b0); B.append([(a0[0]+b1[0])/2,(a0[1]+b1[1])/2,(b0[0]-a0[0])/l,(b0[1]-a0[1])/l,l/2,math.dist(a0,a1)/2,H[w][0],H[w][1]])
B=np.array(B); out=[]
for d,i,ox,oy,oz,n,m in json.load(open(S+'idx.json')):
    r=np.fromfile(fS+'{d}_{i}.bin',np.uint8); v=np.frombuffer(r[:n*12].tobytes(),np.float32).reshape(-1,3)+np.array([ox,oy,oz],np.float32); x=np.frombuffer(r[n*12:].tobytes(),np.int32).reshape(-1,3)
    lo,hi=v.min(0),v.max(0); k=np.where((B[:,0]>lo[0]-7)&(B[:,0]<hi[0]+7)&(B[:,1]>lo[2]-7)&(B[:,1]<hi[2]+7))[0]
    if not len(k): continue
    _,inv=np.unique(np.round(v,3),axis=0,return_inverse=True); inv=inv.ravel(); X=inv[x]; N=inv.max()+1
    nc,lab=connected_components(coo_matrix((np.ones(len(X)*2),(np.r_[X[:,0],X[:,1]],np.r_[X[:,1],X[:,2]])),shape=(N,N)),directed=False); lv=lab[inv]
    for b in k:
        b_=B[b]; dx,dz=v[:,0]-b_[0],v[:,2]-b_[1]; al=dx*b_[2]+dz*b_[3]; ac=-dx*b_[3]+dz*b_[2]; ins=(abs(al)<b_[4]+.1)&(abs(ac)<b_[5]+.7)&(v[:,1]>b_[6]-1)&(v[:,1]<b_[7]+.8)
        for c in np.unique(lv[ins]):
            q=lv==c; frac=ins[q].mean(); p=v[q]; out.append((d,i,int(c),bad[b],float(frac),[float(t) for t in (p.max(0)-p.min(0))],float(p[:,1].min()-b_[6]),float(np.median(abs(ac[q]))-b_[5])))
pickle.dump(out,open(S+'lifenear.pkl','wb'))
c=collections.Counter()
for o in out:
    s=o[5]; c[('in' if o[4]==1 else 'part',tuple(sorted(round(t*2)/2 for t in s)),round(o[6]*2)/2)]+=1
print(len(out)); [print(x) for x in c.most_common(30)]
