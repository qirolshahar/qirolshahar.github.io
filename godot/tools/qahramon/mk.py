# mk.py: mesh helpers: clip by a field, normals/tangents, decimate, ambient shade, weights from the body, baking
import numpy as np; from ras import *
ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def tri(fq): fq=np.asarray(fq); return np.concatenate([fq[:,[0,1,2]],fq[:,[0,2,3]]])
def clip(T,f,*at):   # keep f>0; at: vertex attributes (n,k)
    at=[np.asarray(a,float).reshape(len(f),-1) for a in at]; out=[]; new={}; ex=[[] for _ in at]; n=len(f); fn=[]
    def cut(a,b):
        k=(a,b) if a<b else (b,a)
        if k not in new:
            t=f[k[0]]/(f[k[0]]-f[k[1]]); new[k]=n+len(new)
            for i,q in enumerate(at): ex[i].append(q[k[0]]*(1-t)+q[k[1]]*t)
        return new[k]
    pos=f>0; c=pos[T].sum(1); out+=T[c==3].tolist()
    for a,b,d in T[(c>0)&(c<3)]:
        q=[a,b,d]
        if pos[q].sum()==1:
            while not pos[q[0]]: q=q[1:]+q[:1]
            out.append([q[0],cut(q[0],q[1]),cut(q[0],q[2])])
        else:
            while pos[q[0]]: q=q[1:]+q[:1]
            x=cut(q[0],q[1]); y=cut(q[0],q[2]); out+= [[x,q[1],q[2]],[x,q[2],y]]
    T2=np.array(out); A=[np.vstack([q,np.array(e).reshape(-1,q.shape[1])]) for q,e in zip(at,ex)]; F2=np.concatenate([f,np.zeros(len(new))]); u,inv=np.unique(T2,return_inverse=True); return inv.reshape(-1,3),F2[u],[a[u] for a in A]
def normals(P,T):
    fn=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]); N=np.zeros_like(P); [np.add.at(N,T[:,c],fn) for c in range(3)]; return N/np.maximum(np.linalg.norm(N,axis=1),1e-12)[:,None]
def tangents(P,N,UV,T):   # UV with v down (glTF)
    e1=P[T[:,1]]-P[T[:,0]]; e2=P[T[:,2]]-P[T[:,0]]; d1=UV[T[:,1]]-UV[T[:,0]]; d2=UV[T[:,2]]-UV[T[:,0]]; r=d1[:,0]*d2[:,1]-d2[:,0]*d1[:,1]; r=np.where(abs(r)<1e-14,1e-14,r); t=(e1*d2[:,1:2]-e2*d1[:,1:2])/r[:,None]; b=(e2*d1[:,0:1]-e1*d2[:,0:1])/r[:,None]; ar=np.linalg.norm(np.cross(e1,e2),axis=1)[:,None]; t=t/np.maximum(np.linalg.norm(t,axis=1),1e-12)[:,None]*ar; b=b/np.maximum(np.linalg.norm(b,axis=1),1e-12)[:,None]*ar
    A=np.zeros_like(P);B=np.zeros_like(P); [np.add.at(A,T[:,c],t) for c in range(3)]; [np.add.at(B,T[:,c],b) for c in range(3)]; A-=N*(A*N).sum(1)[:,None]; A/=np.maximum(np.linalg.norm(A,axis=1),1e-12)[:,None]; w=np.where((np.cross(N,A)*(-B)).sum(1)>=0,1.,-1.); return np.c_[A,w]
def corners(T,uvc,*at):   # split vertices where the corner coordinates differ
    k=np.concatenate([T.reshape(-1,1).astype(float),np.round(uvc.reshape(-1,2),6)],1); u,i,inv=np.unique(k,axis=0,return_index=True,return_inverse=True); return inv.reshape(-1,3),uvc.reshape(-1,2)[i],[a[T.reshape(-1)[i]] for a in at]
def decimate(P,T,UVc,ratio,keep=None):   # with Blender's collapse, texture coordinates kept; returns P,T,UVc
    import bpy
    me=bpy.data.meshes.new('d'); me.from_pydata(P.tolist(),[],T.tolist()); l=me.uv_layers.new(name='uv'); l.data.foreach_set('uv',UVc.reshape(-1)); o=bpy.data.objects.new('d',me); bpy.context.collection.objects.link(o); bpy.context.view_layer.objects.active=o; m=o.modifiers.new('d','DECIMATE'); m.ratio=ratio; m.use_collapse_triangulate=True
    if keep is not None: g=o.vertex_groups.new(name='k'); [g.add([int(i)],float(k),'REPLACE') for i,k in enumerate(keep) if k>0]; m.vertex_group='k'; m.vertex_group_factor=1.; m.invert_vertex_group=True
    bpy.ops.object.modifier_apply(modifier='d'); me=o.data; Q=np.zeros(len(me.vertices)*3); me.vertices.foreach_get('co',Q); me.calc_loop_triangles(); t=np.array([list(x.vertices) for x in me.loop_triangles]); lp=np.array([list(x.loops) for x in me.loop_triangles]); uv=np.zeros(len(me.loops)*2); me.uv_layers[0].data.foreach_get('uv',uv); bpy.data.objects.remove(o); return Q.reshape(-1,3),t,uv.reshape(-1,2)[lp]
def nearest(Q,P,T,*at):   # attributes of the nearest place on a surface
    from mathutils.bvhtree import BVHTree
    b=BVHTree.FromPolygons(P.tolist(),T.tolist()); out=[np.zeros((len(Q),a.shape[1])) for a in at]; D=np.zeros(len(Q))
    for i,q in enumerate(Q):
        c,n,t,d=b.find_nearest(q.tolist()); A=P[T[t]]; e0,e1,e2=A[1]-A[0],A[2]-A[0],np.array(c)-A[0]; g=np.array([[e0@e0,e0@e1],[e0@e1,e1@e1]]); w=np.linalg.solve(g+np.eye(2)*1e-14,[e0@e2,e1@e2]); w=np.clip([1-w.sum(),w[0],w[1]],0,1); w/=w.sum(); D[i]=(q-np.array(c))@np.array(n)
        for o,a in zip(out,at): o[i]=w@a[T[t]]
    return out,D
def shade(P,N,tris,n=48,dist=.35,eps=.0012):   # open sky from every point, 0..1
    from mathutils.bvhtree import BVHTree
    b=BVHTree.FromPolygons(tris[0].tolist(),tris[1].tolist()); g=(1+5**.5)/2; i=np.arange(n)+.5; ph=np.arccos(np.sqrt(1-i/n)); th=2*np.pi*i/g; L=np.stack([np.cos(th)*np.sin(ph),np.sin(th)*np.sin(ph),np.cos(ph)],1); r=np.zeros(len(P))
    for k,(p,q) in enumerate(zip(P,N)):
        a=np.array([1.,0,0]) if abs(q[0])<.8 else np.array([0,1.,0]); u=np.cross(a,q); u/=np.linalg.norm(u)+1e-12; v=np.cross(q,u); D=L[:,:1]*u+L[:,1:2]*v+L[:,2:]*q; o=(p+q*eps).tolist(); h=0
        for d in D:
            x=b.ray_cast(o,d.tolist(),dist)
            if x[0] is None: h+=1
            else: h+=(x[3]/dist)**1.5*.6
        r[k]=h/n
    return r
def tsnormal(low,high,H,W=None):   # low: (P,N,T4,UV,tris) high: (N,UVc,tris) -> tangent space normals of the fine form, mask
    W=W or H; P,N,T4,UV,T=low; sc=np.array([W,H]); a,m=bake(UV[T]*sc,np.concatenate([N[T],T4[T]],-1),H,W); hn,m2=bake(high[1]*sc,high[0][high[2]],H,W); m=(m>0)&(m2>0); n=a[...,:3]; t=a[...,3:6]; w=np.sign(a[...,6:7]); b=np.cross(n,t)*w; M=np.stack([t,b,n],-1); h=hn/np.maximum(np.linalg.norm(hn,axis=-1,keepdims=True),1e-9)
    M=np.where(m[...,None,None],M,np.eye(3)); x=np.linalg.solve(M.astype(np.float64),h[...,None].astype(np.float64))[...,0]; x/=np.maximum(np.linalg.norm(x,axis=-1,keepdims=True),1e-9); x[~m]=[0,0,1]; return x.astype(np.float32),m
def bump(n,h,px,m):   # add a height field (metres) with px metres per texel
    gy,gx=np.gradient(h); n=n.copy(); n[...,0]-=gx/px; n[...,1]+=gy/px; return n/np.linalg.norm(n,axis=-1,keepdims=True)
def top4(A):
    i=np.argsort(-A,1)[:,:4]; w=np.take_along_axis(A,i,1); w=np.where(w<.003,0,w); w/=np.maximum(w.sum(1),1e-9)[:,None]; return i.astype(np.uint8),w.astype(np.float32)
