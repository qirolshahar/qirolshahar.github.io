# kit.py : a small box of shapes for the crash zone; game axes (x along the road, y up, z to the right), a list of pieces per material
import numpy as np
class Kit:
    def __init__(s): s.m={}
    def add(s,mat,V,F,N,UV,C=(1,1,1)):
        V=np.asarray(V,np.float64); b=s.m.setdefault(mat,dict(V=[],F=[],N=[],UV=[],C=[],n=0)); b['V'].append(V); b['F'].append(np.asarray(F,np.int64)+b['n']); b['N'].append(np.asarray(N,np.float64)); b['UV'].append(np.asarray(UV,np.float64)); b['C'].append(np.broadcast_to(np.asarray(C,np.float64),(len(V),3))); b['n']+=len(V)
    def grid(s,mat,P,C=(1,1,1),uv=None,flip=False):      # P: rows x cols x 3; a smooth sheet
        P=np.asarray(P,np.float64); r,c=P.shape[:2]; i=np.arange(r*c).reshape(r,c); q=np.stack([i[:-1,:-1],i[:-1,1:],i[1:,1:],i[1:,:-1]],-1).reshape(-1,4); F=np.concatenate([q[:,[0,1,2]],q[:,[0,2,3]]]); 
        if flip: F=F[:,::-1]
        V=P.reshape(-1,3); fn=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]); N=np.zeros_like(V)
        for k in range(3): np.add.at(N,F[:,k],fn)
        N/=np.maximum(np.linalg.norm(N,axis=1),1e-9)[:,None]
        if uv is None:
            du=np.concatenate([np.zeros((r,1)),np.cumsum(np.linalg.norm(np.diff(P,axis=1),axis=2),1)],1); dv=np.concatenate([np.zeros((1,c)),np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=2),0)],0); uv=np.stack([dv,du],-1)
        s.add(mat,V,F,N,np.asarray(uv).reshape(-1,2),C)
    def quad(s,mat,a,b,c,d,C=(1,1,1),step=1e9,uv=None):      # a flat face, cut finer than step; a->b->c->d seen from the front counterclockwise
        a,b,c,d=[np.asarray(p,np.float64) for p in(a,b,c,d)]; nu=max(1,int(np.ceil(max(np.linalg.norm(b-a),np.linalg.norm(c-d))/step))); nv=max(1,int(np.ceil(max(np.linalg.norm(d-a),np.linalg.norm(c-b))/step))); u=np.linspace(0,1,nu+1)[None,:,None]; v=np.linspace(0,1,nv+1)[:,None,None]; P=(a*(1-u)+b*u)*(1-v)+(d*(1-u)+c*u)*v
        n=np.cross(b-a,d-a); n/=max(np.linalg.norm(n),1e-9); r,k=P.shape[:2]; i=np.arange(r*k).reshape(r,k); q=np.stack([i[:-1,:-1],i[:-1,1:],i[1:,1:],i[1:,:-1]],-1).reshape(-1,4); F=np.concatenate([q[:,[0,1,2]],q[:,[0,2,3]]]); L=(np.linalg.norm(b-a),np.linalg.norm(d-a)); U=np.stack(np.broadcast_arrays(u[...,0]*L[0],v[...,0]*L[1]),-1) if uv is None else np.stack(np.broadcast_arrays(uv[0]+(uv[2]-uv[0])*u[...,0],uv[1]+(uv[3]-uv[1])*v[...,0]),-1)
        s.add(mat,P.reshape(-1,3),F,np.broadcast_to(n,(r*k,3)),U.reshape(-1,2),C)
    def box(s,mat,p,size,yaw=0.0,C=(1,1,1),step=1e9,skip='',pitch=0.0):      # skip: faces not seen, of 'lrbtfk' (-x +x bottom top +z -z)
        h=np.asarray(size,np.float64)/2; cy,sy=np.cos(yaw),np.sin(yaw); cp,sp=np.cos(pitch),np.sin(pitch); R=np.array([[cy,0,sy],[0,1,0],[-sy,0,cy]])@np.array([[cp,-sp,0],[sp,cp,0],[0,0,1]]); w=lambda x,y,z: np.asarray(p)+R@np.array([x*h[0],y*h[1],z*h[2]])
        for k,(a,b,c,d) in dict(f=((-1,-1,1),(1,-1,1),(1,1,1),(-1,1,1)),k=((1,-1,-1),(-1,-1,-1),(-1,1,-1),(1,1,-1)),r=((1,-1,1),(1,-1,-1),(1,1,-1),(1,1,1)),l=((-1,-1,-1),(-1,-1,1),(-1,1,1),(-1,1,-1)),t=((-1,1,1),(1,1,1),(1,1,-1),(-1,1,-1)),b=((-1,-1,-1),(1,-1,-1),(1,-1,1),(-1,-1,1))).items():
            if k not in skip: s.quad(mat,w(*a),w(*b),w(*c),w(*d),C,step)
    def tube(s,mat,path,r,n=8,C=(1,1,1),cap=False):      # round bar along a path; r one radius or one a point
        P=np.asarray(path,np.float64); r=np.broadcast_to(np.asarray(r,np.float64),(len(P),)); t=np.gradient(P,axis=0); t/=np.maximum(np.linalg.norm(t,axis=1),1e-9)[:,None]; ref=np.array([0,0,1.]) if np.abs(t[:,2]).max()<.9 else np.eye(3)[[1,0,2][int(np.argmin(np.abs(t[:,[1,0,2]]).max(0)))]]; a=np.cross(t,ref); a/=np.linalg.norm(a,axis=1)[:,None]; b=np.cross(t,a); g=np.linspace(0,2*np.pi,n+1); Q=P[:,None]+r[:,None,None]*(a[:,None]*np.cos(g)[None,:,None]+b[:,None]*np.sin(g)[None,:,None]); N=(a[:,None]*np.cos(g)[None,:,None]+b[:,None]*np.sin(g)[None,:,None])
        i=np.arange(len(P)*(n+1)).reshape(len(P),n+1); q=np.stack([i[:-1,:-1],i[:-1,1:],i[1:,1:],i[1:,:-1]],-1).reshape(-1,4); F=np.concatenate([q[:,[0,1,2]],q[:,[0,2,3]]]); L=np.concatenate([[0],np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]); uv=np.stack(np.broadcast_arrays(L[:,None],g[None]*r.max()),-1); V=Q.reshape(-1,3); c=np.cross(V[F[0,1]]-V[F[0,0]],V[F[0,2]]-V[F[0,0]])
        if c@N.reshape(-1,3)[F[0,0]]<0: F=F[:,::-1]
        s.add(mat,V,F,N.reshape(-1,3),uv.reshape(-1,2),C)
        if cap:
            for e,sg in((0,-1),(-1,1)):
                V=np.concatenate([[P[e]],Q[e][:-1]]); k=np.arange(n); F=np.stack([0*k,1+k,1+(k+1)%n],1); nn=t[e]*sg; c=np.cross(V[F[0,1]]-V[0],V[F[0,2]]-V[0]); F=F[:,::-1] if c@nn<0 else F; s.add(mat,V,F,np.broadcast_to(nn,V.shape),np.stack([(V-P[e])@a[e],(V-P[e])@b[e]],1),C)
    def sweep(s,mat,prof,x0,x1,step,z,y=0.0,C=(1,1,1),ends=False,mirror=1):      # a profile (dz,dy) drawn along the road, hard edges
        n=max(1,int(np.ceil((x1-x0)/step))); X=np.linspace(x0,x1,n+1); pr=[(z+a*mirror,y+b) for a,b in prof]; L=0
        for(z0,y0),(z1,y1) in zip(pr[:-1],pr[1:]):
            l=np.hypot(z1-z0,y1-y0); P=np.stack([np.stack([X,0*X+y0,0*X+z0],1),np.stack([X,0*X+y1,0*X+z1],1)],0); uv=np.stack([np.stack([X,0*X+L],1),np.stack([X,0*X+L+l],1)],0); s.grid(mat,P,C,uv,flip=mirror>0); L+=l
    def out(s):
        r={}
        for k,b in s.m.items(): r[k]=dict(V=np.concatenate(b['V']),F=np.concatenate(b['F']),N=np.concatenate(b['N']),UV=np.concatenate(b['UV']),C=np.concatenate(b['C']))
        return r
