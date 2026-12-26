# Works out the light of a room built with kit.py and writes it for the game: cache/<name>.dat (shapes, light, reflections; pack.gd turns it into models/rooms/<name>.res)
# and <name>_t.webp / <name>_n.webp (surfaces, a grid of layers). QUICK=1 is a fast rough run; LOOK="x y z tx ty tz fov;..." also renders pictures.
import bpy,math,os,json,time,struct,numpy as np,zstandard,cv2
import kit; from kit import *
from PIL import Image
QUICK=int(os.environ.get('QUICK','0')); TH=int(os.environ.get('TH','4')); OUT=os.environ.get('OUT','/home/user/oyin/godot/models/rooms/'); SUN=np.array([0.6862,0.6293,0.3649]); T0=time.time()
def say(*a): print('ROOM',*a,'%.0fs'%(time.time()-T0),flush=True)
def _cy(spp,den=False):
    SC.render.engine='CYCLES'; c=SC.cycles; c.device='CPU'; c.samples=spp; c.use_adaptive_sampling=False; c.use_denoising=den; c.max_bounces=10; c.diffuse_bounces=7; c.glossy_bounces=3; c.transmission_bounces=4; c.transparent_max_bounces=8; c.sample_clamp_indirect=8; c.sample_clamp_direct=0; c.caustics_reflective=c.caustics_refractive=False; c.blur_glossy=1; SC.render.threads_mode='FIXED'; SC.render.threads=TH; SC.view_settings.view_transform='Raw'; SC.render.film_transparent=False; SC.render.use_persistent_data=True
_DN=[0]
def denoise(a):
    h,w=a.shape[:2]; sc=bpy.data.scenes.new('dn'); im=bpy.data.images.new('dn',w,h,float_buffer=True,alpha=False); im.colorspace_settings.name='Non-Color'; q=np.ones((h,w,4),np.float32); q[...,:3]=a; im.pixels.foreach_set(q.ravel()); im.update(); g=bpy.data.node_groups.new('dn','CompositorNodeTree'); g.interface.new_socket('Image',in_out='OUTPUT',socket_type='NodeSocketColor'); i=g.nodes.new('CompositorNodeImage'); i.image=im; d=g.nodes.new('CompositorNodeDenoise'); o=g.nodes.new('NodeGroupOutput'); g.links.new(i.outputs[0],d.inputs[0]); g.links.new(d.outputs[0],o.inputs[0]); sc.compositing_node_group=g; sc.render.use_compositing=True
    cam=bpy.data.objects.new('dc',bpy.data.cameras.new('dc')); sc.collection.objects.link(cam); sc.camera=cam; sc.render.engine='CYCLES'; sc.cycles.samples=1; sc.render.resolution_x=w; sc.render.resolution_y=h; sc.view_settings.view_transform='Raw'; sc.render.image_settings.file_format='OPEN_EXR'; sc.render.image_settings.color_depth='32'; _DN[0]+=1; f=CACHE+f'dn_{os.getpid()}_{_DN[0]}.exr'; sc.render.filepath=f; bpy.ops.render.render(write_still=True,scene=sc.name); r=bpy.data.images.load(f); r.colorspace_settings.name='Non-Color'; q=np.empty(w*h*4,np.float32); r.pixels.foreach_get(q); bpy.data.images.remove(r); bpy.data.images.remove(im); bpy.data.scenes.remove(sc); os.remove(f); return q.reshape(h,w,4)[...,:3].copy()
def pack(sizes,A):
    """rectangles into an A x A sheet (best-fit skyline); returns places or None"""
    order=sorted(range(len(sizes)),key=lambda i:(-sizes[i][1],-sizes[i][0])); sky=[(0,0,A)]; P=[None]*len(sizes)
    for i in order:
        w,h=sizes[i]; best=None
        for k in range(len(sky)):
            x=sky[k][0]; y=0; r=w; j=k
            if x+w>A: break
            while r>0: y=max(y,sky[j][1]); r-=sky[j][2]; j+=1
            if y+h<=A and (best is None or (y+h,x)<best[:2]): best=(y+h,x,y,k)
        if best is None: return None
        t,x,y,k=best; P[i]=(x,y); n=[]; e=x+w
        for (sx,sy,sw) in sky:
            a,b_=max(sx,x),min(sx+sw,e)
            if a>=b_: n.append((sx,sy,sw)); continue
            if sx<x: n.append((sx,sy,x-sx))
            if sx<=x<sx+sw or (sx>x and not any(q[0]==x and q[1]==t for q in n)): n.append((x,t,w))
            if sx+sw>e: n.append((e,sy,sx+sw-e))
        n.sort(); m=[]
        for q in n:
            if m and m[-1][1]==q[1] and m[-1][0]+m[-1][2]==q[0]: m[-1]=(m[-1][0],q[1],m[-1][2]+q[2])
            else: m.append(q)
        sky=m
    return P
def small(k,least=38,net=.36):
    """flat things too narrow for a picture of their light (mouldings, shelves, legs) get it in their corners instead, like the furniture"""
    q={}; keep=[]
    for p in POLY:
        w,h,rs=CHART[p[4]]
        if min(w,h)*rs*k<least*k: q.setdefault(p[6],[]).append(p)
        else: keep.append(p)
    for zo,L in q.items():
        V=[];F=[];U=[];N=[];mt=[];X=[]; ms=sorted({p[3] for p in L})
        for P,Nn,uv,m,ch,st,_ in L:
            P=np.asarray(P,float); Nn=np.asarray(Nn,float); la=max(np.linalg.norm(P[1]-P[0]),np.linalg.norm(P[2]-P[3])); lc=max(np.linalg.norm(P[3]-P[0]),np.linalg.norm(P[2]-P[1])); st_=.17 if min(la,lc)>.12 else net; nu=max(1,int(np.ceil(la/st_))); nv=max(1,int(np.ceil(lc/st_))); o=len(V); ea,ec=min(.5,.03/max(la,1e-6)),min(.5,.03/max(lc,1e-6)); Q=lambda a,c:np.array([(1-a)*(1-c),a*(1-c),a*c,(1-a)*c])@P
            for j in range(nv+1):
                for i in range(nu+1): a,c=i/nu,j/nv; w=np.array([(1-a)*(1-c),a*(1-c),a*c,(1-a)*c]); V.append(w@P); U.append(w@uv); n=w@Nn; N.append(n/(np.linalg.norm(n)+1e-9)); X.append(Q(min(max(a,ea),1-ea),min(max(c,ec),1-ec))-V[-1])
            F+=[(o+j*(nu+1)+i,o+j*(nu+1)+i+1,o+(j+1)*(nu+1)+i+1,o+(j+1)*(nu+1)+i) for j in range(nv) for i in range(nu)]; mt+=[ms.index(m)]*(nu*nv)
        me=bpy.data.meshes.new('narrow'); me.from_pydata([b(p) for p in V],[],F); [me.materials.append(MATS[m]['bl']) for m in ms]; me.polygons.foreach_set('material_index',mt); vi=np.array(F).ravel(); u=me.uv_layers.new(name='UV'); u.data.foreach_set('uv',np.array(U,np.float32)[vi].ravel()); me.polygons.foreach_set('use_smooth',[True]*len(F)); me.normals_split_custom_set([b(N[i]) for i in vi]); t=me.attributes.new('shift','FLOAT_VECTOR','POINT'); t.data.foreach_set('vector',np.array([b(x) for x in X],np.float32).ravel()); t=me.attributes.new('nar','FLOAT','POINT'); t.data.foreach_set('value',np.ones(len(V),np.float32)); me.update(); o=put(me,'V','narrow'); o['zone']=zo
    used=sorted({p[4] for p in keep}); at={c:i for i,c in enumerate(used)}; CHART[:]=[CHART[c] for c in used]; say('narrow',len(POLY)-len(keep),'of',len(POLY)); POLY[:]=[(p[0],p[1],p[2],p[3],at[p[4]],p[5],p[6]) for p in keep]
def clusters(co,nn):
    """corners that share a place and a way of facing; returns for each corner its cluster"""
    _,pid=np.unique(np.concatenate([np.round(co*2000),np.round(nn*3)],1).astype(np.int64),axis=0,return_inverse=True); return pid.ravel()
def probes(vm):
    """a speck of its own for every cluster of corners, a little inside the surface and a little off it: a corner itself often touches
    the wall or the floor and would come out black"""
    nl=len(vm.loops); g=lambda src,n,k,t:(lambda q:(src.foreach_get(n,q),q)[1])(np.empty(len(src)*k,t)); vi=g(vm.loops,'vertex_index',1,np.int32); co=g(vm.vertices,'co',3,np.float32).reshape(-1,3)[vi].astype(float); nn=np.empty(nl*3,np.float32); vm.corner_normals.foreach_get('vector',nn); nn=nn.reshape(-1,3).astype(float); fn=np.repeat(g(vm.polygons,'normal',3,np.float32).reshape(-1,3),3,0).astype(float)
    pid=clusters(co,nn); n=pid.max()+1; cnt=np.bincount(pid,minlength=n); av=lambda a:np.stack([np.bincount(pid,a[:,k],minlength=n)/cnt for k in range(3)],1); cen=np.repeat(co.reshape(-1,3,3).mean(1),3,0); d=cen-co; L=np.linalg.norm(d,axis=1,keepdims=True)+1e-9; N=av(nn); N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-9
    # only at an edge do all the triangles lie to one side; there the speck moves inwards, elsewhere it stays
    T=co.reshape(-1,3,3); e1=np.roll(T,-1,1)-T; e2=np.roll(T,1,1)-T; l1,l2=[np.linalg.norm(e,axis=2,keepdims=True)+1e-9 for e in(e1,e2)]; e1/=l1; e2/=l2; an=np.arccos(np.clip((e1*e2).sum(2,keepdims=True),-1,1)); bi_=e1+e2; bi_/=np.linalg.norm(bi_,axis=2,keepdims=True)+1e-9
    ar=np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1)[:,None,None]; alt=ar/(np.linalg.norm(np.roll(T,-1,1)-np.roll(T,1,1),axis=2,keepdims=True)+1e-9); an_=an.reshape(-1,1); wt=np.bincount(pid,an_[:,0],minlength=n)[:,None]+1e-12; aw=lambda a:np.stack([np.bincount(pid,a[:,k]*an_[:,0],minlength=n) for k in range(a.shape[1])],1)/wt
    way=aw(bi_.reshape(-1,3)); sd=np.linalg.norm(way,axis=1,keepdims=True); sh=way/(sd+1e-9)*np.minimum(aw(alt.reshape(-1,1))*.45,.025)*np.clip((sd-.25)/.25,0,1); sh-=N*(sh*N).sum(1,keepdims=True)
    na=g(vm.attributes['nar'].data,'value',1,np.float32)[vi]; sx=g(vm.attributes['shift'].data,'vector',3,np.float32).reshape(-1,3)[vi].astype(float); nr=np.bincount(pid,na,minlength=n)/cnt>.5; sh[nr]=av(sx)[nr]; P=av(co)+sh+N*np.where(nr[:,None],.005,.004+.3*np.linalg.norm(sh,axis=1,keepdims=True))
    # thin curtains let the light through: they get a second speck on their back
    sl=np.array([next((q.get('sheer',0) for q in MATS.values() if q.get('bl') is m),0.) or 0. for m in vm.materials]); s_=np.bincount(pid,np.repeat(sl[g(vm.polygons,'material_index',1,np.int32)],3),minlength=n)/cnt; bi=np.nonzero(s_>0)[0]; P=np.concatenate([P,P[bi]-N[bi]*.010]); N=np.concatenate([N,-N[bi]]); n0=n; n=len(P)
    a=np.where(np.abs(N[:,2:3])<.9,np.array([[0,0,1.]]),np.array([[1.,0,0]])); u=np.cross(a,N); u/=np.linalg.norm(u,axis=1,keepdims=True)+1e-9; v=np.cross(N,u); e=.0006; V=np.stack([P+u*e,P-u*e*.5+v*e*.87,P-u*e*.5-v*e*.87],1).reshape(-1,3).astype(np.float32); me=bpy.data.meshes.new('probes'); me.vertices.add(3*n); me.vertices.foreach_set('co',V.ravel()); me.loops.add(3*n); me.loops.foreach_set('vertex_index',np.arange(3*n,dtype=np.int32)); me.polygons.add(n); me.polygons.foreach_set('loop_start',np.arange(0,3*n,3,dtype=np.int32)); me.update(calc_edges=True); ma=bpy.data.materials.get('probe') or bpy.data.materials.new('probe'); ma.use_nodes=True; me.materials.append(ma); ca=me.color_attributes.new('light','FLOAT_COLOR','CORNER'); me.color_attributes.active_color=ca; o=bpy.data.objects.new('probes',me); SC.collection.objects.link(o); o.visible_diffuse=o.visible_glossy=o.visible_transmission=o.visible_shadow=o.visible_camera=False
    return o,(pid,n0,bi,s_[bi],P,N)
def free(P,N,vm,flat):
    """which specks see the room: not those that lie inside a cushion, a wall or a neighbour (they look at backs, or at something a hair away)"""
    from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh
    T=[]
    for me in(vm,flat.data): me.calc_loop_triangles(); q=np.empty(len(me.loop_triangles)*3,np.int32); me.loop_triangles.foreach_get('vertices',q); c=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',c); T.append(c.reshape(-1,3)[q].reshape(-1,3,3))
    T=np.concatenate(T).astype(np.float32); sc=rs.EmbreeScene(); TriangleMesh(sc,T); gn=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); gn/=np.linalg.norm(gn,axis=1,keepdims=True)+1e-12; rg=np.random.default_rng(3); n=len(P); bad=np.zeros(n); m=20; a=np.where(np.abs(N[:,2:3])<.9,np.array([[0,0,1.]]),np.array([[1.,0,0]])); u=np.cross(a,N); u/=np.linalg.norm(u,axis=1,keepdims=True)+1e-9; v=np.cross(N,u)
    for i in range(m):
        z=math.sqrt(1-(i+.5)/m*.97); r_=math.sqrt(1-z*z); f=2.39996*i+rg.random(n)*.6; D=(u*np.cos(f)[:,None]+v*np.sin(f)[:,None])*r_+N*z; q=sc.run(P.astype(np.float32),D.astype(np.float32),output=1); pr=q['primID']; hit=pr>=0; back=np.zeros(n,bool); back[hit]=(gn[pr[hit]]*D[hit]).sum(1)>0; bad+=hit&((q['tfar']<.012)|(back&(q['tfar']<.6)))
    return bad/m<.55
def corner_light(pr,pid,spp):
    bpy.ops.object.select_all(action='DESELECT'); pr.select_set(True); bpy.context.view_layer.objects.active=pr; spp and _cy(spp); SC.render.bake.target='VERTEX_COLORS'; bpy.ops.object.bake(type='DIFFUSE'); q=np.empty(len(pr.data.loops)*4,np.float32); pr.data.color_attributes['light'].data.foreach_get('color',q); return q.reshape(-1,3,4)[...,:3].copy()      # three goes for each speck: how much they differ tells how grainy the light is
def clean(pr,a,ok_=None):
    """takes the grain out of the light measured at the specks: a wide average first, then finer ones only where they differ by more than chance"""
    from scipy.spatial import cKDTree
    me=pr.data; n=len(me.polygons); g=lambda src,nm,t:(lambda q:(src.foreach_get(nm,q),q)[1])(np.empty(len(src)*3,t)); P=g(me.vertices,'co',np.float32).reshape(n,3,3).mean(1).astype(float); N=g(me.polygons,'normal',np.float32).reshape(-1,3).astype(float)
    v=a.astype(float); lw=np.array([.3,.55,.15]); L=v@lw; m0=np.median(L,1); lim=np.maximum(m0*2.5,np.percentile(L,50)*.2)[:,None]; k=np.minimum(1,lim/np.maximum(L,1e-9)); v=v*k[...,None]; L=v@lw      # a stray bright ray
    x=v.mean(1); s2=L.var(1,ddof=1)/3; est=None; ok_=np.ones(n,bool) if ok_ is None else ok_; wo=ok_.astype(float)
    for rad in(.16,.07,.03):
        # cells of half the radius and one way of facing; their sums stand for all the specks in them
        key=np.concatenate([np.floor(P/(rad*.5)),np.round(N*2.5)],1).astype(np.int64); _,c=np.unique(key,axis=0,return_inverse=True); c=c.ravel(); q=c.max()+1; cn=np.bincount(c,wo,minlength=q); cq=np.maximum(cn,1e-9); av=lambda z:np.stack([np.bincount(c,z[:,i]*wo,minlength=q)/cq for i in range(z.shape[1])],1); cp,cd,cx=av(P),av(N),av(x); cs=np.bincount(c,s2*wo,minlength=q)/cq; cp[cn<.5]=1e3; cd/=np.linalg.norm(cd,axis=1,keepdims=True)+1e-9
        K=min(28,q); d,i=cKDTree(np.concatenate([cp/rad,cd*1.6],1)).query(np.concatenate([P/rad,N*1.6],1),k=K,workers=TH,distance_upper_bound=1.5); ok=i<q; i=np.where(ok,i,0); w=np.where(ok,np.exp(-2.2*d*d),0)*np.minimum(cn[i],6); W=w.sum(1)+1e-12; m=np.einsum('ij,ijk->ik',w,cx[i])/W[:,None]; se=np.einsum('ij,ij->i',w*w/np.minimum(cn[i],1e9)*1.0,cs[i])/W**2; none=W<1e-9; m[none]=x[none] if est is None else est[none]
        if est is None: est=m; continue
        dl=(m-est)@lw; f=np.clip(1-3.0*se/np.maximum(dl*dl,1e-12),0,1)*np.where(ok_,1,.0); est=est+f[:,None]*(m-est)
    dl=(x-est)@lw; est=est+(np.clip(1-3.0*(s2+(.03*m0)**2)/np.maximum(dl*dl,1e-12),0,1)*np.where(ok_,1,.0))[:,None]*(x-est)      # and what a speck itself has seen
    # those inside something take the light of the nearest ones that see the room, a little dimmer as in a crease
    if (~ok_).any() and ok_.any(): d,i=cKDTree(np.concatenate([P[ok_],N[ok_]*.05],1)).query(np.concatenate([P[~ok_],N[~ok_]*.05],1),k=4,workers=TH); w=1/(d+.004); est[~ok_]=np.einsum('ij,ijk->ik',w/w.sum(1,keepdims=True),est[ok_][i])*.8
    return np.maximum(est,0).astype(np.float32)
def corners(pr,pid,a,ok_=None):
    """the light of every corner out of the three goes at every speck"""
    pid,n,bi,sh=pid[:4]; v=clean(pr,a,ok_); f=v[:n].copy(); f[bi]=f[bi]*(1-sh[:,None])+v[n:]*sh[:,None]; return f[pid]
def filled(a,thr):
    """texels that lie inside something (black) and the gaps between the charts take the light of what is next to them"""
    a=a.copy(); w=(a.sum(-1)>thr).astype(np.float32); a*=w[...,None]
    for _ in range(5):
        bl=cv2.blur(a*w[...,None],(3,3)); bw=cv2.blur(w,(3,3)); n0=(w<.5)&(bw>1e-4); a[n0]=bl[n0]/bw[n0][:,None]; w[n0]=1
    return a
def hole_fill(a,w):
    """what is hidden under furniture takes the light from round it, from near by where it can"""
    L=[(a*w[...,None],w)]
    while min(L[-1][1].shape)>1: p,q=L[-1]; h,k=p.shape[:2]; p2=cv2.copyMakeBorder(p,0,h%2,0,k%2,cv2.BORDER_CONSTANT); q2=cv2.copyMakeBorder(q,0,h%2,0,k%2,cv2.BORDER_CONSTANT); L.append((p2.reshape(p2.shape[0]//2,2,p2.shape[1]//2,2,3).sum((1,3)),q2.reshape(q2.shape[0]//2,2,q2.shape[1]//2,2).sum((1,3))))
    c=None
    for p,q in L[::-1]:
        v=p/np.maximum(q,1e-9)[...,None]; t=np.clip(q,0,1)[...,None]; c=v if c is None else v*t+cv2.resize(c,(p.shape[1]*1,p.shape[0]*1),interpolation=cv2.INTER_LINEAR).reshape(p.shape)*(1-t)
    return c
def rim(c,k):
    """the hidden spots are filled from beside them; a spot at their rim that is much darker than the wall further on (half under a moulding) counts as hidden too"""
    lw=np.array([.3,.55,.15],np.float32); hid=(k<.5).astype(np.uint8); o=hole_fill(c,k)
    if not hid.any() or min(k.shape)<8: return o
    near=(cv2.dilate(hid,np.ones((5,5),np.uint8))>0)&(k>.5); far=k*(~near)
    if not near.any() or far.sum()<.2*k.sum(): return o
    d=near&(c@lw<.72*(hole_fill(c,far)@lw)); return hole_fill(c,k*(~d)) if d.any() else o
def tidy(a,m,PL,sz,pad=14,hid=None):
    """takes the grain out of the light picture"""
    lw=np.array([.3,.55,.15],np.float32); l=a@lw; med=np.median(l[m&(l>0)]) if m.any() else 1.; big=[(w-2+2*pad,h-2+2*pad) for w,h in sz]; B=1024
    while True:
        Q=pack(big,B) if max(max(q) for q in big)<=B else None
        if Q: break
        B+=256
    sh=np.zeros((B,B,3),np.float32)+med
    for (x,y),(w,h),(u,v) in zip(PL,sz,Q): c=a[y+1:y+h-1,x+1:x+w-1]; k=(m[y+1:y+h-1,x+1:x+w-1]&((c@lw>.004*med) if hid is None else ~hid[y+1:y+h-1,x+1:x+w-1])).astype(np.float32); c=rim(c,k) if k.any() else c*0; sh[v:v+h-2+2*pad,u:u+w-2+2*pad]=cv2.copyMakeBorder(c.astype(np.float32),pad,pad,pad,pad,cv2.BORDER_REPLICATE if min(c.shape[:2])<=pad else cv2.BORDER_REFLECT_101)
    import gather; sh=gather.dots(sh); o=gather.still(np.maximum(denoise(sh),0),sh,np.ones(sh.shape[:2],bool)); out=np.zeros_like(a); say('light picture cleaned in a sheet of',B)
    for (x,y),(w,h),(u,v) in zip(PL,sz,Q): out[y:y+h,x:x+w]=o[v+pad-1:v+pad-1+h,u+pad-1:u+pad-1+w]
    return out
def smooth_rgb9e5(a):
    a=np.clip(a,0,65408.); m=a.max(-1); e=np.maximum(-16,np.floor(np.log2(np.maximum(m,1e-12))))+16; d=np.exp2(e-24); big=np.floor(m/d+.5)==512; e=e+big; d=np.exp2(e-24); q=np.floor(a/d[...,None]+.5).astype(np.uint32); return (q[...,0]|(q[...,1]<<9)|(q[...,2]<<18)|(e.astype(np.uint32)<<27)).astype('<u4')
def _world(sky,strength=1.0):
    w=SC.world or bpy.data.worlds.new('w'); SC.world=w; w.use_nodes=True; nt=w.node_tree; bg=nt.nodes.get('Background') or nt.nodes.new('ShaderNodeBackground')
    if 'grad' not in nt.nodes:
        g=nt.nodes.new('ShaderNodeTexGradient'); g.name='grad'; tc=nt.nodes.new('ShaderNodeTexCoord'); s=nt.nodes.new('ShaderNodeSeparateXYZ'); r=nt.nodes.new('ShaderNodeValToRGB'); nt.links.new(tc.outputs['Generated'],s.inputs[0]); nt.links.new(s.outputs[2],r.inputs[0]); nt.links.new(r.outputs[0],bg.inputs[0]); r.color_ramp.elements[0].position=0; r.color_ramp.elements[0].color=(.62,.68,.74,1); e=r.color_ramp.elements.new(.35); e.color=(.36,.46,.62,1); r.color_ramp.elements[-1].color=(.20,.31,.52,1)
        x=nt.nodes.new('ShaderNodeMix'); x.data_type='RGBA'; q=nt.nodes.new('ShaderNodeMath'); q.operation='LESS_THAN'; q.inputs[1].default_value=-.004; nt.links.new(s.outputs[2],q.inputs[0]); nt.links.new(q.outputs[0],x.inputs[0]); nt.links.new(r.outputs[0],x.inputs[6]); x.inputs[7].default_value=(.44,.415,.385,1); nt.links.new(x.outputs[2],bg.inputs[0])      # sunlit ground
    bg.inputs[1].default_value=sky*strength
def right_way(vm,V,F,names,mt):
    """turns round what was built with its skin facing inwards. A piece is wrong when its back looks into the room (at fronts of other things) and its front
    does not, or when it is a body with a volume below nothing. Flat pieces are only named."""
    import bmesh; from embreex import rtcore_scene as rs; from embreex.mesh_construction import TriangleMesh; from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    g=lambda q,k,n:(q.foreach_get(n,k),k)[1]; nt_=len(vm.polygons); co=g(vm.vertices,np.empty(len(vm.vertices)*3,np.float32),'co').reshape(-1,3).astype(float); vi=g(vm.loops,np.empty(len(vm.loops),np.int32),'vertex_index'); T=vi.reshape(-1,3); mi=g(vm.polygons,np.empty(nt_,np.int32),'material_index'); mn=[m.name for m in vm.materials]
    see=np.array([not(names[i] in MATS and (MATS[names[i]].get('glass') is not None or MATS[names[i]].get('veil'))) for i in mt])
    X=np.array([[b(V[f[0]]),b(V[f[k]]),b(V[f[k+1]])] for f,o in zip(F,see) if o for k in range(1,len(f)-1)],np.float32).reshape(-1,3,3); byb={d['bl'].name:n for n,d in MATS.items()}; vo=np.array([not(MATS[byb[q]].get('glass') is not None or MATS[byb[q]].get('veil')) for q in mn])[mi]
    A=np.concatenate([co[T].astype(np.float32),X]); solid=np.concatenate([vo,np.ones(len(X),bool)]); N=np.cross(A[:,1]-A[:,0],A[:,2]-A[:,0]); ar=np.linalg.norm(N,axis=1); N/=ar[:,None]+1e-12; ar=ar/2; B=A[solid]; NB=N[solid]; sc=rs.EmbreeScene(); TriangleMesh(sc,B); rg=np.random.default_rng(1); n=len(A); K=12; good=np.zeros((2,n))
    a=np.where(np.abs(N[:,2:3])<.9,np.array([[0,0,1.]]),np.array([[1.,0,0]])); u=np.cross(a,N); u/=np.linalg.norm(u,axis=1,keepdims=True)+1e-9; v=np.cross(N,u)
    for side in(0,1):
        s_=1-2*side
        for i in range(K):
            w=rg.dirichlet((1,1,1),n).astype(np.float32); z=math.sqrt((i+.5)/K); r=math.sqrt(1-z*z); f=2.39996*i+rg.random(n)*6.28; D=((u*np.cos(f)[:,None]+v*np.sin(f)[:,None])*r+N*z*s_).astype(np.float32); P=(np.einsum('ij,ijk->ik',w,A)+N*s_*2e-4).astype(np.float32); q=sc.run(P,D,output=1); h=q['primID']; k=h>=0; good[side,k]+=((NB[h[k]]*D[k]).sum(1)<0)&(q['tfar'][k]>.10)
    good/=K; _,w=np.unique(np.concatenate([np.round(co[vi]*5000),np.repeat(mi,3)[:,None]],1).astype(np.int64),axis=0,return_inverse=True); w=w.ravel().reshape(-1,3)
    fn=N[:nt_]; e=np.concatenate([w[:,[0,1]],w[:,[1,2]]]); k,c=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(w.max()+1,)*2),directed=False); ct=c[w[:,0]]; sm=lambda x:np.bincount(ct,x,minlength=k); at=ar[:nt_]; f_,b_=[sm(q[:nt_]*at)/np.maximum(sm(at),1e-12) for q in good]
    M_=co[T].mean(1); m=np.stack([sm(M_[:,i]*at) for i in range(3)],1)/np.maximum(sm(at),1e-20)[:,None]; o=m[ct]; t=np.einsum('ij,ij->i',co[T[:,0]]-o,np.cross(co[T[:,1]]-o,co[T[:,2]]-o))/6; vol,tot=sm(t),sm(np.abs(t)); cn=np.bincount(ct,minlength=k); area=sm(at)
    # a body without a gap, of whatever surfaces: its volume tells for certain
    _,w2=np.unique(np.round(co[vi]*5000).astype(np.int64),axis=0,return_inverse=True); w2=w2.ravel().reshape(-1,3); e2=np.concatenate([w2[:,[0,1]],w2[:,[1,2]],w2[:,[2,0]]]); k2,c2=connected_components(coo_matrix((np.ones(len(e2)),(e2[:,0],e2[:,1])),shape=(w2.max()+1,)*2),directed=False); g2=c2[w2[:,0]]; es=np.sort(e2,1); _,iv,ct_=np.unique(es[:,0].astype(np.int64)*(w2.max()+1)+es[:,1],return_inverse=True,return_counts=True); gap=np.bincount(np.tile(g2,3),(ct_[iv.ravel()]!=2),minlength=k2)
    v2=np.bincount(g2,np.einsum('ij,ij->i',co[T[:,0]]-m[ct[0]],np.cross(co[T[:,1]]-m[ct[0]],co[T[:,2]]-m[ct[0]]))/6,minlength=k2); turn=(gap==0)&(v2<-1e-9)&(np.bincount(g2,minlength=k2)>=8)
    bad=((b_>.30)&(f_<.12)&(b_>4*f_))|((vol<-.35*tot)&(cn>=8)&((b_>f_+.10)|((b_>f_-.10)&(b_>.40)))); first=np.full(k,-1); first[ct[::-1]]=np.arange(nt_)[::-1]
    for q in np.unique(mi[first[bad]]): z=np.nonzero(bad&(mi[first]==q))[0]; x=z[np.argmax(area[z])]; p=m[x]; say('TURNED ROUND',mn[q],len(z),'pieces',int(cn[z].sum()),'faces, area %.2f'%area[z].sum(),'front/back %.2f %.2f'%(f_[x],b_[x]),'largest at',[round(float(y),2) for y in(p[0],p[2],-p[1])])
    q=nt_; w=[]
    for f,o,m_ in zip(F,see,mt):
        if not o: continue
        l=len(f)-2; f0,b0=good[0,q:q+l].mean(),good[1,q:q+l].mean(); q+=l
        if b0>.3 and f0<.10: w.append((names[m_],np.mean([V[x] for x in f],0).round(2).tolist(),round(f0,2),round(b0,2)))
    for x in w[:12]: say('FLAT WRONG WAY?',*x)
    if os.environ.get('WIND'):      # what was left as it is, though its volume says otherwise
        z_=(vol<-.35*tot)&(cn>=8)&~bad
        for q in np.unique(mi[first[z_]]): z=np.nonzero(z_&(mi[first]==q))[0]; x=z[np.argmax(area[z])]; p=m[x]; say('left alone',mn[q],len(z),'pieces, area %.2f'%area[z].sum(),'front/back %.2f %.2f'%(f_[x],b_[x]),'largest at',[round(float(y),2) for y in(p[0],p[2],-p[1])])
    if os.environ.get('WIND'):      # triangles too large for a light kept at their corners
        L_=np.stack([np.linalg.norm(co[T[:,k]]-co[T[:,(k+1)%3]],axis=1) for k in range(3)],1).max(1); em={byb[q] for q in mn if MATS[byb[q]].get('emit')}; big=vo&(at>.05)&(L_>.55)&np.array([byb[q] not in em for q in mn])[mi]&(good[0,:nt_]+good[1,:nt_]>.1)
        for q in np.unique(mi[big]): z=np.nonzero(big&(mi==q))[0]; x=z[np.argmax(at[z])]; say('LARGE',mn[q],len(z),'triangles, area %.2f'%at[z].sum(),'longest %.2f'%L_[z].max(),'largest at',[round(float(y),2) for y in(M_[x,0],M_[x,2],-M_[x,1])])
    fl=bad[ct]&~(gap==0)[g2]|turn[g2]
    if turn.any(): say('CLOSED AND INSIDE OUT',int(turn.sum()),'bodies',sorted({mn[q] for q in mi[turn[g2]]}))
    if fl.any():
        cn_=np.empty(len(vm.loops)*3,np.float32); vm.corner_normals.foreach_get('vector',cn_); cn_=cn_.reshape(-1,3,3).copy(); old=T.copy(); bm=bmesh.new(); bm.from_mesh(vm); bm.faces.ensure_lookup_table(); [bm.faces[int(f)].normal_flip() for f in np.nonzero(fl)[0]]; bm.to_mesh(vm); bm.free(); vm.update(); new=g(vm.loops,np.empty(len(vm.loops),np.int32),'vertex_index').reshape(-1,3)
        for f in np.nonzero(fl)[0]:
            r=[-cn_[f][list(old[f]).index(q)] for q in new[f]]; cn_[f]=r
        vm.normals_split_custom_set([tuple(x) for x in cn_.reshape(-1,3)])
def cut(ob,L):
    """long triangles are halved until no edge is longer than L, so that the light kept at corners can change along them"""
    vm=ob.data; g=lambda q,k,n:(q.foreach_get(n,k),k)[1]; nt_=len(vm.polygons); vi=g(vm.loops,np.empty(nt_*3,np.int32),'vertex_index').reshape(-1,3); at=vm.attributes; nv=len(vm.vertices)
    P=g(vm.vertices,np.empty(nv*3,np.float32),'co').reshape(-1,3)[vi].astype(float); N=np.empty(nt_*9,np.float32); vm.corner_normals.foreach_get('vector',N); N=N.reshape(-1,3,3).astype(float); U=g(vm.uv_layers['UV'].data,np.empty(nt_*6,np.float32),'uv').reshape(-1,3,2).astype(float); W=np.concatenate([P,N,U,g(at['nar'].data,np.empty(nv,np.float32),'value')[vi][...,None],g(at['shift'].data,np.empty(nv*3,np.float32),'vector').reshape(-1,3)[vi]],2)
    M=np.stack([g(vm.polygons,np.empty(nt_,np.int32),'material_index'),g(at['zone'].data,np.empty(nt_,np.int32),'value')],1); em=np.array([bool(MATS[n].get('emit')) for n in [next(k for k,d in MATS.items() if d['bl'].name==m.name) for m in vm.materials]])
    for _ in range(12):
        E=np.stack([np.linalg.norm(W[:,k,:3]-W[:,(k+1)%3,:3],axis=1) for k in range(3)],1); a=np.linalg.norm(np.cross(W[:,1,:3]-W[:,0,:3],W[:,2,:3]-W[:,0,:3]),axis=1); k=E.argmax(1); l=E.max(1); q=(l>L)&(a>.012*l)&~em[M[:,0]]
        if not q.any(): break
        X=W[q]; k=k[q]; i=np.arange(len(X)); A,B,C=X[i,k],X[i,(k+1)%3],X[i,(k+2)%3]; m=(A+B)/2; m[:,3:6]/=np.linalg.norm(m[:,3:6],axis=1,keepdims=True)+1e-12; W=np.concatenate([W[~q],np.stack([A,m,C],1),np.stack([m,B,C],1)]); M=np.concatenate([M[~q],M[q],M[q]])
    n=len(W)
    if n==nt_: return vm
    o=np.argsort(M[:,0],kind='stable'); W,M=W[o],M[o]; me=bpy.data.meshes.new('cut'); me.from_pydata(W[...,:3].reshape(-1,3).tolist(),[],np.arange(3*n).reshape(-1,3).tolist()); [me.materials.append(m) for m in vm.materials]; me.polygons.foreach_set('material_index',M[:,0].astype(np.int32)); me.polygons.foreach_set('use_smooth',[True]*n); u=me.uv_layers.new(name='UV'); u.data.foreach_set('uv',W[...,6:8].astype(np.float32).ravel())
    me.attributes.new('nar','FLOAT','POINT').data.foreach_set('value',W[...,8].astype(np.float32).ravel()); me.attributes.new('shift','FLOAT_VECTOR','POINT').data.foreach_set('vector',W[...,9:12].astype(np.float32).ravel()); me.attributes.new('zone','INT','FACE').data.foreach_set('value',M[:,1].astype(np.int32)); me.update(); me.normals_split_custom_set(W[...,3:6].reshape(-1,3).tolist())
    ca=me.color_attributes.new('light','FLOAT_COLOR','CORNER'); me.color_attributes.active_color=ca; me.attributes.default_color_name='light'; ob.data=me; say('long triangles cut',nt_,'->',n); return me
def finish(name,yaw,atlas=2048,exposure=None,lamps_always=False,extra=None,ground=-.1,outer=None,pano=(512,256),spp=(40,36,48),net=.36,long=.55):
    """yaw: how the building is turned in the city"""
    if QUICK: atlas//=2; spp=(16,16,24); pano=(256,128)
    k=.5 if QUICK else 1.
    # ---- the light picture's plan
    small(k,net=net); f=1.1
    for _ in range(40):
        sz=[(max(5,int(round(w*r*k*f))+3)+2,max(5,int(round(h*r*k*f))+3)+2) for w,h,r in CHART]; PL=pack(sz,atlas) if max(max(q) for q in sz)<=atlas else None
        if PL: break
        f*=.95
    used=sum(a*c for a,c in sz)/atlas**2; say('charts',len(CHART),'scale %.2f'%f,'filled %.2f'%used)
    # ---- the flat things as one mesh
    V=[];N=[];U=[];L=[];F=[];mt=[];zn=[]; BX=[]; names=list(MATS); ix={n:i for i,n in enumerate(names)}
    for P,Nn,uv,m,ch,st,zo in POLY:
        o=len(V); V+=list(P); N+=list(Nn); U+=list(uv); x,y=PL[ch]; W,H=sz[ch]; w,h,_=CHART[ch]; L+=[((x+1.5+s/max(w,1e-6)*(W-3))/atlas,(y+1.5+t/max(h,1e-6)*(H-3))/atlas) for s,t in st]; F.append(tuple(range(o,o+len(P)))); mt.append(ix[m]); zn.append(zo); BX.append((x+1,y+1,x+W-1,y+H-1))
    V,N,U,L=[np.asarray(q,float) for q in(V,N,U,L)]; extra={**(extra or {}),'_box':BX,**({'ev':exposure} if exposure is not None else {})}; me=bpy.data.meshes.new('flat'); me.from_pydata([b(p) for p in V],[],F); [me.materials.append(MATS[n]['bl']) for n in names]; me.polygons.foreach_set('material_index',mt); u=me.uv_layers.new(name='UV'); u.data.foreach_set('uv',U.astype(np.float32).ravel()); l=me.uv_layers.new(name='LM'); l.data.foreach_set('uv',L.astype(np.float32).ravel()); me.polygons.foreach_set('use_smooth',[True]*len(F)); me.normals_split_custom_set([b(n) for n in N]); me.update(); flat=bpy.data.objects.new('flat',me); SC.collection.objects.link(flat); u.active_render=True; me.uv_layers.active=l
    say('flat',len(V),'corners')
    # ---- the rest as one mesh
    cn={}
    for o in OBJ: o.data.calc_loop_triangles(); q=cn.setdefault(o.name.split('.')[0],[0,0]); q[0]+=len(o.data.loop_triangles); q[1]+=1
    print('ROOM heaviest',sorted(((v[0],v[1],k) for k,v in cn.items()),reverse=True)[:int(os.environ.get('HEAVY','18'))],flush=True)
    for o in OBJ:
        q=o.data
        if q.users>1: o.data=q=q.copy()
        z=q.attributes.new('zone','INT','FACE'); z.data.foreach_set('value',[int(o['zone'])]*len(q.polygons))
        if 'nar' not in q.attributes: q.attributes.new('nar','FLOAT','POINT'); q.attributes.new('shift','FLOAT_VECTOR','POINT')
        if not q.uv_layers: q.uv_layers.new(name='UV')
        q.uv_layers[0].name='UV'
        for a in [a.name for a in q.color_attributes]: q.color_attributes.remove(q.color_attributes[a])
    bpy.context.view_layer.update(); bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in OBJ]; bpy.context.view_layer.objects.active=OBJ[0]; bpy.ops.object.join(); ob=bpy.context.view_layer.objects.active; bpy.ops.object.transform_apply(location=True,rotation=True,scale=True); vm=ob.data; vm.uv_layers['UV'].active_render=True
    md=ob.modifiers.new('t','TRIANGULATE'); bpy.ops.object.modifier_apply(modifier='t'); vm=ob.data; ca=vm.color_attributes.new('light','FLOAT_COLOR','CORNER'); vm.color_attributes.active_color=ca; vm.attributes.default_color_name='light'; say('shapes',len(vm.polygons),'triangles')
    right_way(vm,V,F,names,mt); vm=cut(ob,long)
    if os.environ.get('WIND'): return
    # ---- lights
    c,s=math.cos(yaw),math.sin(yaw); ls=np.array([SUN[0]*c-SUN[2]*s,SUN[1],SUN[0]*s+SUN[2]*c]); sl=bpy.data.lights.new('sun','SUN'); sl.energy=2.35*math.pi; sl.color=(1,.93,.82); sl.angle=math.radians(.9); so=bpy.data.objects.new('sun',sl); SC.collection.objects.link(so); so.rotation_euler=Vector(b(-ls)).to_track_quat('-Z','Y').to_euler(); say('sun in the room frame',np.round(ls,2))
    em=[(n,MATS[n]['bl'].node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value) for n in names if MATS[n]['emit']]
    def mode(day):
        _world(1.25 if day else 0); so.hide_render=not day
        for o in LAMPS:
            if o['lamp']==2: o.hide_render=not day
            else: o.data.energy=o['e']*(o['dk'] if day else 1); o.hide_render=o.data.energy<=0
        for n,e in em: MATS[n]['bl'].node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value=e*(MATS[n].get('dk',0) if day else 1)
    look=os.environ.get('LOOK')
    if look:
        cam=bpy.data.objects.new('cam',bpy.data.cameras.new('cam')); SC.collection.objects.link(cam); SC.camera=cam; cam.data.clip_start=.02
        for i,v in enumerate(look.split(';')):
            v=v.split(); p=[float(q) for q in v[:7]]; cam.location=b(p[:3]); cam.rotation_euler=(Vector(b(p[3:6]))-Vector(b(p[:3]))).to_track_quat('-Z','Y').to_euler(); cam.data.angle=math.radians(p[6])
            for day in ([1,0] if 'both' in v else [0] if 'night' in v else [1]):
                mode(day); _cy(int(os.environ.get('LSPP','48')),True); SC.view_settings.view_transform='AgX'; SC.view_settings.exposure=float(os.environ.get('LEXP','1.6' if day else '1.0')); SC.render.resolution_x,SC.render.resolution_y=[int(q) for q in os.environ.get('LRES','1280x720').split('x')]; SC.render.image_settings.file_format='JPEG'; SC.render.image_settings.quality=92; SC.render.filepath=os.environ.get('LOUT',S+'look_')+f'{name}_{i}{"" if day else "n"}.jpg'; bpy.ops.render.render(write_still=True); say('picture',SC.render.filepath)
        SC.view_settings.exposure=0
        if os.environ.get('ONLYLOOK'): return
    # ---- a second go with the light of the last one (REUSE=1), for changes in how it is written down
    kept=CACHE+name+('_q' if QUICK else '')+'_light.npz'
    if os.environ.get('REUSE') and os.path.exists(kept):
        z=np.load(kept); A=[z['a0'],z['a1']]; res=[z['r0'],z['r1']]; pn=list(z['pn']); q=np.load(kept.replace('_light','_raw')); A=[tidy(q[k].astype(np.float32),q['m'],PL,sz,hid=q['hid']) for k in('d0','d1')]
        if len(res[0])==len(z['hs']): pr,pid=probes(vm); ok_=z['hs']<.55; res=[corners(pr,pid,a,ok_) for a in res] if len(ok_)==len(pr.data.polygons) else [[]]; say('grain taken out')
        if len(res[0])==len(vm.loops) and len(pn)==2*len(ZONES): say('light of the last run'); return export(name,yaw,atlas,A,res,pn,pano,V,N,U,L,F,mt,zn,names,ob,lamps_always,extra)
    # ---- bake
    img_=bpy.data.images.new('bk',atlas,atlas,float_buffer=True,alpha=True); img_.colorspace_settings.name='Non-Color'
    for n in names: nt=MATS[n]['bl'].node_tree; t=nt.nodes.new('ShaderNodeTexImage'); t.image=img_; t.name='BAKE'; [setattr(q,'select',False) for q in nt.nodes]; t.select=True; nt.nodes.active=t
    bk=SC.render.bake; bk.use_pass_direct=bk.use_pass_indirect=True; bk.use_pass_color=False; bk.margin=0; bk.use_clear=True; res=[]
    A=[]
    def matt(on):
        for n in names:
            nt=MATS[n]['bl'].node_tree; P=nt.nodes['Principled BSDF']; i=P.inputs['Metallic']
            if on: MATS[n]['_m']=(i.default_value,i.links[0].from_socket if i.is_linked else None); [nt.links.remove(l) for l in list(i.links)]; i.default_value=0
            else: v,l=MATS[n].pop('_m'); i.default_value=v; l and nt.links.new(l,i)
    matt(True); pr,pid=probes(vm); say('probes',len(pr.data.polygons))
    def sheet(kind): img_.pixels.foreach_set(np.zeros(atlas*atlas*4,np.float32)); bk.target='IMAGE_TEXTURES'; bpy.ops.object.select_all(action='DESELECT'); flat.select_set(True); bpy.context.view_layer.objects.active=flat; bpy.ops.object.bake(type=kind); q=np.empty(atlas*atlas*4,np.float32); img_.pixels.foreach_get(q); q=q.reshape(atlas,atlas,4); return q[...,:3].copy(),q[...,3]>.5
    # where every texel lies and which way it looks
    _cy(1); pos,m=sheet('POSITION'); cid=np.full((atlas,atlas),-1,np.int32); fid=np.full((atlas,atlas),-1,np.int32)
    for i,((x,y),(w,h)) in enumerate(zip(PL,sz)): cid[y:y+h,x:x+w]=i
    for i,f_ in enumerate(F): cv2.fillPoly(fid,[np.round((L[list(f_)]*atlas-.5)*16).astype(np.int32)],i,lineType=cv2.LINE_8,shift=4)
    m&=cid>=0; from scipy.ndimage import distance_transform_edt as edt; far=edt((fid<0)|~m,return_distances=False,return_indices=True) if (m&(fid<0)).any() else None
    if far is not None: fid=np.where(m&(fid<0),fid[far[0],far[1]],fid)
    fN=np.array([b(q) for q in np.add.reduceat(N,[f_[0] for f_ in F],0)],np.float32); fN/=np.linalg.norm(fN,axis=1,keepdims=True)+1e-9; tN=fN[fid[m]]; tP=pos[m]+tN*.003; say('texels',int(m.sum()))
    # what falls straight in: the windows' sky, the sun, the lamps
    import gather; room_=gather.Room(vm,flat.data,L,names,MATS,atlas,TH); sP=np.concatenate([tP,pid[4]]); sN=np.concatenate([tN,pid[5]]); nt_=len(tP); Dt=[]; Ds=[]
    for day in(1,0):
        glow={names.index(n):(np.array(MATS[n]['emit'],float) if not MATS[n].get('pic') else gather.colour_of({**MATS[n],'col':(1,1,1)})*max(MATS[n]['emit']))*(MATS[n].get('dk',0) if day else 1) for n in names if MATS[n].get('emit')}; glow={k:v for k,v in glow.items() if v.max()>0}
        LS=gather.Lights(room_,LAMPS,glow,day,(np.array(b(ls),float),2.35*np.array([1,.93,.82],np.float32))); q=gather.straight(room_,LS,tP,tN,12 if QUICK else 40)[:,0]; a=np.zeros((atlas,atlas,3),np.float32); a[m]=q; Dt.append(a); Ds.append(np.array(gather.straight(room_,LS,pid[4],pid[5],8 if QUICK else 24,3))); say('straight light',['lamps','day'][day],LS.n,'lights',a[m].mean(0).round(3),Ds[-1].mean((0,1)).round(3))
    bk.use_pass_indirect=True; matt(False)
    Gt,Gs,ht,hs=gather.light(room_,Dt,m,tP,tN,cid[m],Ds,(pid[4],pid[5]),pid[0],pid[1],pid[2],pid[3],say,QUICK); hid=np.zeros((atlas,atlas),bool); hid[m]=ht>=.55; hid=cv2.dilate(hid.astype(np.uint8),np.ones((3,3),np.uint8))>0; hid&=m
    for d,g_ in zip(Dt,Gt): d[m]+=g_; A.append(tidy(d,m,PL,sz,hid=hid))
    res=[d+g_ for d,g_ in zip(Ds,Gs)]; hs=np.array(hs); np.savez(CACHE+name+('_q' if QUICK else '')+'_raw.npz',d0=Dt[0].astype(np.float16),d1=Dt[1].astype(np.float16),hid=hid,m=m); del Dt,Ds,Gt,Gs,room_
    # ---- what shiny things see: a round picture from the middle of each room
    pn=[]; cam=bpy.data.objects.new('pc',bpy.data.cameras.new('pc')); SC.collection.objects.link(cam); SC.camera=cam; cam.data.type='PANO'; cam.data.panorama_type='EQUIRECTANGULAR'; cam.data.clip_start=.05; SC.render.resolution_x,SC.render.resolution_y=pano; SC.render.image_settings.file_format='OPEN_EXR'; SC.render.image_settings.color_depth='32'
    for day in(1,0):
        mode(day); _cy(spp[2],True)
        for i,z in enumerate(ZONES): cam.location=b(z['eye']); cam.rotation_euler=(math.pi/2,0,0); f_=CACHE+f'pn_{name}_{i}.exr'; SC.render.filepath=f_; bpy.ops.render.render(write_still=True); r=bpy.data.images.load(f_); r.colorspace_settings.name='Non-Color'; q=np.empty(pano[0]*pano[1]*4,np.float32); r.pixels.foreach_get(q); pn.append(q.reshape(pano[1],pano[0],4)[::-1,:,:3].copy()); bpy.data.images.remove(r); os.remove(f_)
    say('reflections',len(pn)); np.savez(kept,a0=A[0],a1=A[1],r0=res[0],r1=res[1],pn=np.array(pn),hs=hs); ok_=hs<.55; say('specks inside something',int((~ok_).sum()),'of',len(ok_)); res=[corners(pr,pid,a,ok_) for a in res]; say('grain taken out'); export(name,yaw,atlas,A,res,pn,pano,V,N,U,L,F,mt,zn,names,ob,lamps_always,extra)
def layers(names,used):
    """surfaces -> layers of the picture sheet; models' own pictures share a layer when they do not repeat"""
    TILE,LAY=1024//(2 if QUICK else 1),[]; at_={}
    def get(p,sz,data,ch=3):
        i=Image.open(p); a=i.convert('RGBA') if ch==4 else i.convert('RGB'); a=a.resize((sz,sz),Image.LANCZOS) if a.size!=(sz,sz) else a; return np.asarray(a).astype(np.float32)/255
    def make(n,sz):
        d=MATS[n]; c=get(d['c'],sz,False); r=np.ones((sz,sz),np.float32)*(1.0 if not d.get('r') else 0); mt_=np.zeros((sz,sz),np.float32)
        if d.get('r'): q=get(d['r'],sz,True); r=q[...,1] if d.get('orm') else q[...,0]; mt_=q[...,2] if d.get('mt') else mt_+(1.0 if d['metal']>0 else 0)
        else: mt_+=1.0 if d['metal']>0 else 0
        n_=get(d['n'],sz,True) if d.get('n') else np.dstack([np.full((sz,sz),.5,np.float32)]*2+[np.ones((sz,sz),np.float32)]); xy=np.clip((n_[...,:2]-.5)*min(1.6,d['nor'])+.5,0,1); alpha=np.asarray(Image.open(d['c']).convert('RGBA').resize((sz,sz)))[...,3]/255. if d['alpha'] else np.ones((sz,sz)); return np.dstack([c,r]),np.dstack([xy,mt_,alpha])
    white=(np.ones((TILE,TILE,4),np.float32),np.dstack([np.full((TILE,TILE,2),.5,np.float32),np.ones((TILE,TILE,1),np.float32),np.ones((TILE,TILE,1),np.float32)])); LAY.append(white); share=[]
    for n in names:
        if n not in used: continue
        d=MATS[n]
        if not d.get('c'): at_[n]=(0,0,0,1); continue
        rep=used[n]; key=(d['c'],d.get('n'),d['nor'],d.get('r'))
        same=next((m for m in at_ if MATS[m].get('c') and (MATS[m]['c'],MATS[m].get('n'),MATS[m]['nor'],MATS[m].get('r'))==key and at_[m][3]==(1 if rep else at_[m][3])),None)
        if same: at_[n]=at_[same]; continue
        if rep or d.get('tex'): LAY.append(make(n,TILE)); at_[n]=(len(LAY)-1,0,0,1)
        else: share.append((min(TILE//2,d.get('px') or TILE//2),n))
    share.sort(reverse=True); cur=None
    for px,n in share:      # quarters (or sixteenths) of a layer
        px=max(px,TILE//4); 
        if cur is None or not any(c[2]>=px for c in cur[1]): LAY.append((np.zeros((TILE,TILE,4),np.float32),np.dstack([np.full((TILE,TILE,2),.5,np.float32),np.zeros((TILE,TILE,1),np.float32),np.ones((TILE,TILE,1),np.float32)]))); cur=(len(LAY)-1,[(0,0,TILE)])
        fr=cur[1]; fr.sort(key=lambda c:c[2]); i=next(i for i,c in enumerate(fr) if c[2]>=px); x,y,s=fr.pop(i)
        while s>px: s//=2; fr+=[(x+s,y,s),(x,y+s,s),(x+s,y+s,s)]
        a,c=make(n,px); LAY[cur[0]][0][y:y+px,x:x+px]=a; LAY[cur[0]][1][y:y+px,x:x+px]=c; at_[n]=(cur[0],x/TILE,y/TILE,px/TILE)
    return LAY,at_,TILE
def export(name,yaw,atlas,A,res,pn,pano,V,N,U,L,F,mt,zn,names,ob,lamps_always,extra):
    os.makedirs(OUT,exist_ok=True); vm=ob.data; nl=len(vm.loops); nt_=len(vm.polygons); g=lambda n,k,t,src=vm.loops:(lambda q:(src.foreach_get(n,q),q)[1])(np.empty(len(src)*k,t))
    vi=g('vertex_index',1,np.int32); co=g('co',3,np.float32,vm.vertices).reshape(-1,3)[vi]; nn=np.empty(nl*3,np.float32); vm.corner_normals.foreach_get('vector',nn); nn=nn.reshape(-1,3); uv=np.empty(nl*2,np.float32); vm.uv_layers['UV'].data.foreach_get('uv',uv); uv=uv.reshape(-1,2); mi=np.repeat(g('material_index',1,np.int32,vm.polygons),3); zo=np.empty(nt_,np.int32); vm.attributes['zone'].data.foreach_get('value',zo); zo=np.repeat(zo,3); gf=lambda a:np.stack([a[:,0],a[:,2],-a[:,1]],1); co,nn=gf(co),gf(nn); mn=[m.name for m in vm.materials]; byb={d['bl'].name:n for n,d in MATS.items()}; mnames=[byb[q] for q in mn]
    # corners that lie inside something (black) borrow the light of their neighbours; then a light smoothing takes the grain out
    P=np.round(co*2000).astype(np.int64); Q=np.round(nn*3).astype(np.int64); _,pid=np.unique(np.concatenate([P,Q],1),axis=0,return_inverse=True); pid=pid.ravel(); n=pid.max()+1; cnt=np.bincount(pid,minlength=n).astype(float); e=np.concatenate([np.stack([pid[0::3],pid[1::3]],1),np.stack([pid[1::3],pid[2::3]],1),np.stack([pid[2::3],pid[0::3]],1)]); e=np.concatenate([e,e[:,::-1]]); deg=np.bincount(e[:,0],minlength=n).astype(float); out=[]
    for r in res:
        a=np.stack([np.bincount(pid,r[:,k],minlength=n)/cnt for k in range(3)],1); nb=lambda a:np.stack([np.bincount(e[:,0],a[e[:,1],k],minlength=n)/np.maximum(deg,1) for k in range(3)],1)
        for _ in range(2): m=nb(a); lum=a.sum(1); ml=m.sum(1); dark=(lum<.12*ml)&(deg>0); a[dark]=m[dark]*.7
        a=a*.8+nb(a)*.2*(deg>0)[:,None]+a*.2*(deg==0)[:,None]
        out.append(a[pid])
    lum=lambda a:float((a@[.3,.55,.15]).mean()); 
    # how bright the room is to an eye used to it: the middle of its walls and floors by day and by lamplight
    occ=[a[a.sum(-1)>1e-4] for a in A]; med=[float(np.percentile(o@np.array([.3,.55,.15]),60)) if len(o) else 1. for o in occ]; say('typical light',med); ev=(extra or {}).get('ev'); med=[.42/2**ev,.40/2**ev*med[1]/max(med[0],1e-6)] if ev is not None else med; say('shown as if it were',[round(q,3) for q in med])      # ev: Blender's own exposure for this room
    # ---- which surfaces repeat
    used={}
    for i in range(len(names)):
        q=[p for p,m in enumerate(mt) if m==i]
        if q: used[names[i]]=True if not MATS[names[i]]['pic'] else False
    for i,m in enumerate(mnames):
        s=mi==i
        if not s.any(): continue
        u=uv[s]; lo=np.floor(u.min(0)+1e-3); fits=(u.max(0)-lo<=1.002).all()
        if fits and MATS[m].get('c'): uv[s]=np.clip(u-lo,.001,.999)
        used[m]=used.get(m,False) or not fits
    LAY,at_,T=layers(names,used); 
    def look(m):
        d=MATS[m]; l,x,y,s=at_[m]; col=np.clip(np.array(d['col'],float),0,1)**(1/2.2); return l,x,y,s,col,d['rough'],(1.0 if d.get('mt') else d['metal'])
    def verts(mat_of,uvs,cls): pass
    S_=[]; Ls=[look(m) if m in at_ else None for m in names]; Lv=[look(m) if m in at_ else None for m in mnames]; dec=zstandard.ZstdCompressor(level=12); blob=[]; meta=dict(name=name,parts=[],zones=[dict(lo=z['lo'],hi=z['hi'],eye=z['eye'],win=z.get('win',0)) for z in ZONES],atlas=atlas,pano=list(pano),lamps_always=lamps_always,typ=med,yaw=yaw,**{k:v for k,v in(extra or {}).items() if k[0]!='_'})
    def put_(a): r=np.ascontiguousarray(a).tobytes(); z=dec.compress(r); blob.append(z); return [sum(len(q) for q in blob[:-1]),len(z),len(r)]
    def part(kind,zone,pos,nor,uv_,uv2,col,c0,c1):
        key=np.concatenate([np.round(pos*4000),np.round(nor*60),np.round(uv_*8000),np.round((uv2 if uv2 is not None else uv_*0)*20000),np.round(col*255)],1).astype(np.int64); _,first,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); inv=inv.ravel(); k=len(first); cn=np.bincount(inv).astype(float); av=lambda a:np.stack([np.bincount(inv,a[:,j])/cn for j in range(a.shape[1])],1)
        c0,c1=av(c0),av(c1); idx=inv.reshape(-1,3)[:,::-1]      # Godot winds the other way round
        idx=idx[(idx[:,0]!=idx[:,1])&(idx[:,1]!=idx[:,2])&(idx[:,0]!=idx[:,2])]
        meta['parts'].append(dict(kind=kind,zone=zone,n=k,tris=len(idx),pos=put_(pos[first].astype('<f4')),nor=put_(nor[first].astype('<f4')),uv=put_(uv_[first].astype('<f4')),uv2=put_(uv2[first].astype('<f4')) if uv2 is not None else None,col=put_(np.clip(col[first],0,1).astype('<f4')),c0=put_(np.maximum(c0,2e-4).astype('<f2')),c1=put_(np.maximum(c1,2e-4).astype('<f2')),idx=put_(idx.astype('<i4'))))
    # flat: quads -> two triangles
    tri=np.array([[f[0],f[1],f[2],f[0],f[2],f[3]] for f in F]).reshape(-1); fm=np.repeat(np.array(mt),6); fz=np.repeat(np.array(zn),6)
    def cols(LK,mm,z,light):
        k=len(mm); t=np.array([[*q[4],q[0]/255.] if q else [0]*4 for q in LK]); r=np.array([q[5] if q else 0 for q in LK]); me=np.array([q[6] if q else 0 for q in LK]); c0=np.zeros((k,4)); c1=np.zeros((k,4)); c0[:,3]=r[mm]; c1[:,3]=z+me[mm]*.5
        if light: c0[:,:3]=light[0]; c1[:,:3]=light[1]
        return t[mm],c0,c1
    q=[i for i,m in enumerate(names) if m in at_]; off=np.array([[x[1],x[2],x[3]] if x else [0,0,1] for x in Ls]); uf=U[tri].copy(); uf[:,1]=1-uf[:,1]; uf=uf*off[fm][:,2:3]+off[fm][:,:2]
    cl,c0,c1=cols(Ls,fm,fz,None); bx=np.repeat(np.array(extra['_box'],float),6,0); c0[:,:3]=bx[:,:3]; c1[:,0]=bx[:,3]
    for z in sorted(set(zn)): s=fz==z; part('L',int(z),V[tri][s],N[tri][s],uf[s],L[tri][s],cl[s],c0[s],c1[s])
    off=np.array([[x[1],x[2],x[3]] if x else [0,0,1] for x in Lv]); uv[:,1]=np.where(True,1-uv[:,1],0); uv=uv*off[mi][:,2:3]+off[mi][:,:2]; cl,c0,c1=cols(Lv,mi,zo,out)
    glow=np.zeros((len(mnames),3)); al=np.zeros(len(mnames),int); av_=np.ones(len(mnames))
    for i,m in enumerate(mnames):
        d=MATS[m]; al[i]=2 if d.get('glass') else 1 if d['alpha'] else 0; av_[i]=d.get('glass') or 1.
        if d['emit']: glow[i]=np.array(d['emit'],float)/(1 if d.get('c') else np.maximum(np.array(d['col']),.02))
    veil=np.array([MATS[m].get('veil') or (0,0,0) for m in mnames],float); c0[:,:3]+=veil[mi]; side=np.where(veil.sum(1)>0,2.,0.)
    c1[:,:3]+=glow[mi]; c0[:,:3]+=glow[mi]*np.array([MATS[m].get('dk',0) for m in mnames])[mi][:,None]
    for a_,kind in((0,'V'),(1,'C'),(2,'A')):
        for z in sorted(set(zo.tolist())):
            s=(zo==z)&(al[mi]==a_)
            if s.any(): part(kind,int(z),co[s],nn[s],uv[s],np.stack([av_[mi][s],side[mi][s]],1) if a_==2 else None,cl[s],c0[s],c1[s])
    meta['glass']={}
    meta['light']=[put_(smooth_rgb9e5(filled(a,.002*t_))) for a,t_ in zip(A,med)]     # picture row 0 = v 0
    # reflections with ever softer copies
    mips=[]; p=[np.maximum(q,0) for q in pn]; w,h=pano; lv=0
    allm=[]
    for q in p:
        w,h=pano; m=q; one=[]
        while True:
            one.append(smooth_rgb9e5(m).tobytes()); 
            if w==1 and h==1: break
            w2,h2=max(1,w//2),max(1,h//2)
            if h>=8: k_=np.pad(np.pad(m,((0,0),(4,4),(0,0)),mode='wrap'),((2,2),(0,0),(0,0)),mode='edge'); m=cv2.GaussianBlur(k_,(0,0),1.1)[2:-2,4:-4]
            m=cv2.resize(m,(w2,h2),interpolation=cv2.INTER_AREA).reshape(h2,w2,3); w,h=w2,h2
        allm.append(b''.join(one))
    meta['refl']=[put_(np.frombuffer(q,np.uint8)) for q in allm]
    hd=json.dumps(meta).encode(); open(CACHE+name+'.dat','wb').write(struct.pack('<I',len(hd))+hd+b''.join(blob))
    k=len(LAY); gx=next(c for c in(8,7,6,5,4,3,2,1) if c*T<=8192 and (k%c==0 or c<=math.ceil(k/ c)+3)); gx=min(8192//T,max(1,math.ceil(math.sqrt(k)))); gy=math.ceil(k/gx); a=np.zeros((gy*T,gx*T,4),np.float32); c=np.zeros((gy*T,gx*T,4),np.float32); a[...,3]=1; c[...,3]=1
    for i,(p_,q_) in enumerate(LAY): y,x=i//gx*T,i%gx*T; a[y:y+T,x:x+T]=p_; c[y:y+T,x:x+T]=q_
    c=cv2.resize(c,(gx*T//2,gy*T//2),interpolation=cv2.INTER_AREA)      # relief, metal and holes at half the size: a quarter of the memory
    for t,x in(('t',a),('n',c[...,[2,1,3,0]])): Image.fromarray((np.clip(x,0,1)*255+.5).astype(np.uint8),'RGBA').save(OUT+f'{name}_{t}.webp',quality=84 if t=='t' else 90,method=4,exact=True)
    json.dump(dict(gx=gx,gy=gy,layers=k),open(CACHE+name+'_grid.json','w')); imp(name,gx,gy)
    say('written: triangles',sum(q['tris'] for q in meta['parts']),'corners',sum(q['n'] for q in meta['parts']),'layers',k,'grid',gx,gy,'files MB',[round(os.path.getsize(q)/1e6,1) for q in(CACHE+name+'.dat',OUT+name+'_t.webp',OUT+name+'_n.webp')])
def imp(name,gx,gy):
    for t in 'tn':
        f=OUT+f'{name}_{t}.webp.import'
        open(f,'w').write(f'''[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"

[deps]

source_file="res://models/rooms/{name}_{t}.webp"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
slices/horizontal={gx}
slices/vertical={gy}
''')
