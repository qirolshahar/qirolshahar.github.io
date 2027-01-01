# seam.py : does the ground of the rest of the city meet that of the sheets at their edges?
exec(open('/tmp/claude-0/s/512271166213/scratchpad/big/under.py').read().split("P=~full&some")[0])
from scipy import ndimage as nd
ins2=ins|town; hq=np.full(X.shape,np.nan); okq=(X>qx)&(Z>qz)&(X<qx+qs*(H.shape[1]-1))&(Z<qz+qs*(H.shape[0]-1)); hq[okq]=tri(H,(X[okq]-qx)/qs,(Z[okq]-qz)/qs)
b=ins2&nd.binary_dilation(here,iterations=2); e=hq[b]-Q[b]; print('edge samples',int(b.sum()),'difference pct 1,5,50,95,99',[round(float(v),2) for v in np.nanpercentile(e,[1,5,50,95,99])],'over .2 m',int((np.abs(e)>.2).sum()))
lb,nl=nd.label(nd.binary_dilation(b&(np.abs(hq-Q)>.2),iterations=6)); xs,zs_,w_=X[b],Z[b],lb[b]
r=[]
for k in range(1,nl+1):
    m=(w_==k)&(np.abs(e)>.2)
    if m.any(): r.append((round(float(np.abs(e[m]).max()),2),int(m.sum()),int(xs[m].mean()),int(zs_[m].mean())))
print(len(r),sorted(r,reverse=True)[:30])
# ---- both nets share their lattice: every corner of a square that a sheet reaches into takes the sheet's own height
import scipy.sparse as sp; from scipy.sparse.linalg import spsolve
HN,HM=H.shape[1],H.shape[0]; fix=np.zeros((HM,HN),bool); val=np.zeros((HM,HN))
def put(m,h,x0,z0):
    a=m&okq; ii=((X[a]-qx)/qs).astype(int); jj=((Z[a]-qz)/qs).astype(int); c_=np.unique(jj*HN+ii); 
    for dj in(0,1):
        for di in(0,1):
            j_=c_//HN+dj; i_=c_%HN+di; u=np.round((qx+i_*qs-x0)/20).astype(int); v=np.round((qz+j_*qs-z0)/20).astype(int); g_=(u>=0)&(v>=0)&(u<h.shape[1])&(v<h.shape[0]); fix[j_[g_],i_[g_]]=True; val[j_[g_],i_[g_]]=h[v[g_],u[g_]]
# (the land of the hills ends at z -980: the town's own squares are taken from its net)
put(ins,NH,nx0,nz0); tx,tz=np.meshgrid(np.arange(-1199,1340,2.5),np.arange(-979,1800,2.5)); Xo,Zo,ok0=X,Z,okq; X,Z=tx,tz; okq=np.ones(X.shape,bool); put(okq,TH,-2600,-1600)
print('corners given',int(fix.sum())); np.savez(S+'outer/seamfix.npz',fix=fix,val=val)
