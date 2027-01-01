# xpbd.py: a small cloth solver (position based), collisions as the nearest body plane
import numpy as np,numba as nb
@nb.njit(cache=True,fastmath=True)
def run(X,P,w,e,rl,comp,ks,cn,cp,cthr,mu,g,dt,sub,damp):   # e edges coloured not needed: Gauss-Seidel
    n=len(X)
    for s in range(sub):
        for i in range(n):
            if w[i]>0:
                for k in range(3): v=(X[i,k]-P[i,k])*damp; P[i,k]=X[i,k]; X[i,k]+=v+(g*dt*dt if k==1 else 0.)
            else:
                for k in range(3): P[i,k]=X[i,k]
        for r in range(2):
            for c in range(len(e)):
                a=e[c,0]; b=e[c,1]; W=w[a]+w[b]
                if W==0: continue
                dx=X[a,0]-X[b,0]; dy=X[a,1]-X[b,1]; dz=X[a,2]-X[b,2]; L=(dx*dx+dy*dy+dz*dz)**.5+1e-12; d=L-rl[c]; k=ks[c] if d>0 else ks[c]*comp[c]; f=k*d/L/W; X[a,0]-=w[a]*f*dx; X[a,1]-=w[a]*f*dy; X[a,2]-=w[a]*f*dz; X[b,0]+=w[b]*f*dx; X[b,1]+=w[b]*f*dy; X[b,2]+=w[b]*f*dz
        for i in range(n):
            if w[i]==0: continue
            d=(X[i,0]-cp[i,0])*cn[i,0]+(X[i,1]-cp[i,1])*cn[i,1]+(X[i,2]-cp[i,2])*cn[i,2]
            if d<cthr:
                q=cthr-d
                for k in range(3): X[i,k]+=q*cn[i,k]
                # friction: lose part of the sliding
                vx=X[i,0]-P[i,0]; vy=X[i,1]-P[i,1]; vz=X[i,2]-P[i,2]; vn=vx*cn[i,0]+vy*cn[i,1]+vz*cn[i,2]; X[i,0]-=mu*(vx-vn*cn[i,0]); X[i,1]-=mu*(vy-vn*cn[i,1]); X[i,2]-=mu*(vz-vn*cn[i,2])
def edges(fq):   # structural, diagonals, bending (two apart along the threads)
    h=np.concatenate([fq[:,[0,1]],fq[:,[1,2]],fq[:,[2,3]],fq[:,[3,0]]]); st=np.unique(np.sort(h,1),axis=0); dg=np.concatenate([fq[:,[0,2]],fq[:,[1,3]]])
    from collections import defaultdict
    ef=defaultdict(list)
    for i,q in enumerate(fq):
        for c in range(4): ef[tuple(sorted((q[c],q[(c+1)%4])))].append((i,c))
    be=[]
    for k,l in ef.items():
        if len(l)==2:
            (i,c),(j,m)=l; a=fq[i]; b=fq[j]; p=a[(c+2)%4],a[(c+3)%4]; q=b[(m+2)%4],b[(m+3)%4]   # a's far edge, b's far edge
            be+=[(p[0],q[1]),(p[1],q[0])] if a[(c+1)%4]==b[m] or True else []
    return st,dg,np.array(be)
def drape(X,fq,rest,w,bvh,steps=60,sub=12,g=-9.81,thr=.003,ks=(.9,.35,.12),mu=.25,comp=.35,noise=None,damp=.985,seed=1,every=1):
    st,dg,be=edges(fq); rng=np.random.default_rng(seed); E=np.concatenate([st,dg,be]); K=np.concatenate([np.full(len(st),ks[0]),np.full(len(dg),ks[1]),np.full(len(be),ks[2])]); C=np.concatenate([np.full(len(st),comp),np.full(len(dg),comp),np.full(len(be),1.)]); p=rng.permutation(len(E)); E=E[p]; K=K[p]; C=C[p]; rl=np.linalg.norm(rest[E[:,0]]-rest[E[:,1]],axis=1); X=X.copy(); P=X.copy(); cp=np.zeros_like(X); cn=np.zeros_like(X)
    for t in range(steps):
        if t%every==0:
            for i in range(len(X)):
                q,nn,_,_=bvh.find_nearest(X[i].tolist()); cp[i]=q; cn[i]=nn
        run(X,P,w,E.astype(np.int64),rl,C,K,cn,cp,thr,mu,g,1/60/sub,sub,damp)
    return X
