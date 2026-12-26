# The rooms' building kit (Blender as a module). All lengths in metres, all places in the game's own frame of the building:
# x right, y up, z towards the street. Flat things (walls, floors, boxes) are "L": they get a light picture (one chart per flat
# side). Everything else (cloth, round things, models) is "V": lit corner by corner. "G" is glass, "E" gives light.
import bpy,math,os,json,random,numpy as np
from mathutils import Vector,Matrix
S='/tmp/claude-0/s/512271166213/scratchpad/ich/'; PH=S+'ph/'; OB=S+'ob/m/'; CACHE=S+'cache/'
bpy.ops.wm.read_factory_settings(use_empty=True); SC=bpy.context.scene
MATS={}; POLY=[]; CHART=[]; OBJ=[]; LAMPS=[]; ZONES=[]; COLL=[]; RNG=random.Random(7); CUR=dict(zone=0,off=Vector((0,0,0)),yaw=0.0)
def b(p): return (p[0],-p[2],p[1])
# ------------------------------------------------------------------------------------------------ surfaces
def img(path,data=False):
    k=bpy.data.images.load(path,check_existing=True); k.colorspace_settings.name='Non-Color' if data else 'sRGB'; return k
def M(name,tex=None,size=1.0,col=(1,1,1),rough=1.0,metal=0.0,nor=1.0,emit=None,pic=None,clear=0.0,rot=False,alpha=None,spec=.5,file=None,glass=None,sheer=0.0,dk=0.0,dye=False,veil=None):
    """a surface: tex = a Poly Haven surface of `size` metres, or pic = a picture of ours laid once (uv 0..1), or a plain colour"""
    if name in MATS: return name
    d=dict(tex=tex,size=size,col=tuple(col),rough=rough,metal=metal,nor=nor,emit=emit,pic=pic,clear=clear,rot=rot,alpha=alpha,spec=spec,glass=glass,sheer=sheer,dk=dk,veil=veil); MATS[name]=d
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; P=nt.nodes['Principled BSDF']; d['bl']=m
    def tx(p,data): t=nt.nodes.new('ShaderNodeTexImage'); t.image=img(p,data); return t
    def mix(sock,c,inp):
        x=nt.nodes.new('ShaderNodeMix'); x.data_type='RGBA'; x.blend_type='MULTIPLY'; x.inputs[0].default_value=1; nt.links.new(sock,x.inputs[6]); x.inputs[7].default_value=(*c,1); nt.links.new(x.outputs[2],inp)
    if tex or pic or file:
        if tex: f=PH+'t/'+tex+'/'; d['c'],d['n'],d['r']=f+'diff.jpg',f+'nor.jpg',f+'rough.jpg'; d['r']=d['r'] if os.path.exists(d['r']) else None; d['c']=_grey(tex) if dye else d['c']
        elif pic: d['c'],d['n'],d['r']=pic,None,None
        else: d.update(file)
        t=tx(d['c'],False); mix(t.outputs[0],col,P.inputs['Base Color'])
        if alpha: nt.links.new(t.outputs[1],P.inputs['Alpha'])
        if d['r']:
            r=tx(d['r'],True); y=nt.nodes.new('ShaderNodeMath'); y.operation='MULTIPLY'; y.inputs[1].default_value=rough; src=r.outputs[0]
            if d.get('orm'): sp=nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(src,sp.inputs[0]); src=sp.outputs[1]; d.get('mt') and nt.links.new(sp.outputs[2],P.inputs['Metallic'])
            nt.links.new(src,y.inputs[0]); nt.links.new(y.outputs[0],P.inputs['Roughness'])
        else: P.inputs['Roughness'].default_value=rough
        if d['n']:
            n=tx(d['n'],True); q=nt.nodes.new('ShaderNodeNormalMap'); q.inputs[0].default_value=nor; nt.links.new(n.outputs[0],q.inputs[1]); nt.links.new(q.outputs[0],P.inputs['Normal'])
    else: P.inputs['Base Color'].default_value=(*col,1); P.inputs['Roughness'].default_value=rough
    if not d.get('mt'): P.inputs['Metallic'].default_value=metal
    if glass: P.inputs['Alpha'].default_value=glass
    if sheer:
        out=nt.nodes['Material Output']; q=nt.nodes.new('ShaderNodeBsdfTranslucent'); q.inputs[0].default_value=(*col,1); y=nt.nodes.new('ShaderNodeMixShader'); y.inputs[0].default_value=sheer; nt.links.new(P.outputs[0],y.inputs[1]); nt.links.new(q.outputs[0],y.inputs[2]); nt.links.new(y.outputs[0],out.inputs[0])
    P.inputs['Specular IOR Level'].default_value=spec
    if veil: d['glass']=glass or .5; nt.links.new(nt.nodes.new('ShaderNodeBsdfTransparent').outputs[0],nt.nodes['Material Output'].inputs[0])      # the bright outdoors in a window pane, seen from inside only
    if emit:
        P.inputs['Emission Strength'].default_value=1.0; P.inputs['Emission Color'].default_value=(*emit,1)
        if pic: nt.links.new(t.outputs[0],P.inputs['Emission Color']); P.inputs['Emission Strength'].default_value=max(emit)
    return name
_TX=json.load(open(PH+'textures.json'))
def _grey(tex):
    """a cloth's weave without its colour, so that it can be dyed"""
    p=CACHE+'grey_'+tex+'.png'
    if not os.path.exists(p): from PIL import Image as I; a=np.asarray(I.open(PH+'t/'+tex+'/diff.jpg').convert('RGB')).astype(float); g=(a/255)**2.2@[.33,.34,.33]; g=np.clip(g/g.mean()*.62,0,1)**(1/2.2); I.fromarray((np.dstack([g]*3)*255).astype(np.uint8)).save(p)
    return p
def D(name,tex,hexcol,**k):
    """a surface dyed to a wished colour"""
    c=[(int(hexcol[i:i+2],16)/255)**2.2/.62 for i in(0,2,4)]; return T(name,tex,tuple(min(1.,q) for q in c),dye=True,**k)
def T(name,tex,col=(1,1,1),**k): k.setdefault('size',max(.2,_TX[tex]['dimensions'][0]/1000)); return M(name,tex=tex,col=col,**k)
# ------------------------------------------------------------------------------------------------ flat things with a light picture
def chart(w,h,res): CHART.append([w,h,res]); return len(CHART)-1
def _tf(P):
    P=np.asarray(P,float); c,s=math.cos(CUR['yaw']),math.sin(CUR['yaw']); x=P[...,0]*c+P[...,2]*s; z=-P[...,0]*s+P[...,2]*c; o=CUR['off']; return np.stack([x+o[0],P[...,1]+o[1],z+o[2]],-1)
def _tn(N): N=np.asarray(N,float); c,s=math.cos(CUR['yaw']),math.sin(CUR['yaw']); return np.stack([N[...,0]*c+N[...,2]*s,N[...,1],-N[...,0]*s+N[...,2]*c],-1)
def poly(P,N,UV,mat,ch,st):
    N=np.asarray(N,float); N=np.tile(N,(len(P),1)) if N.ndim==1 else N; POLY.append((_tf(P),_tn(N),np.asarray(UV,float),mat,ch,np.asarray(st,float),CUR['zone']))
AX={'x':(np.array([0,0,-1.]),np.array([0,1.,0])),'X':(np.array([0,0,1.]),np.array([0,1.,0])),'z':(np.array([1.,0,0]),np.array([0,1.,0])),'Z':(np.array([-1.,0,0]),np.array([0,1.,0])),'y':(np.array([1.,0,0]),np.array([0,0,-1.])),'Y':(np.array([1.,0,0]),np.array([0,0,1.]))}
# (the right and up of a side seen from outside: 'x' = +x side, 'X' = -x side, 'z' = +z, 'Z' = -z, 'y' = top, 'Y' = underside)
NR={'x':(1,0,0),'X':(-1,0,0),'z':(0,0,1),'Z':(0,0,-1),'y':(0,1,0),'Y':(0,-1,0)}
def _uvm(mat,p,u,v,o):
    d=MATS[mat]; s=d['size'] if d['tex'] else 1.0; a,c=(p@u)/s+o[0],(p@v)/s+o[1]; return np.stack([c,-a],-1) if d['rot'] else np.stack([a,c],-1)
def box(x0,x1,y0,y1,z0,z1,mat,bev=.004,skip='',res=60,uvo=None,rot=None,fit=False,mats=None):
    """a box with softened edges; skip = sides never seen ('XxyYzZ'); fit = the picture is laid once over the front (+z) side"""
    lo,hi=np.minimum((x0,y0,z0),(x1,y1,z1)).astype(float),np.maximum((x0,y0,z0),(x1,y1,z1)).astype(float); bev=min(bev,float((hi-lo).min())*.45); o=uvo or ((RNG.random()*7,RNG.random()*7) if not fit else (0,0)); I={}
    for k in 'xXzZyY':
        u,v=AX[k]; n=np.array(NR[k],float); c=(lo+hi)/2; e=(hi-lo)/2; a=abs(e@np.abs(u))-bev; q=abs(e@np.abs(v))-bev; f=c+n*(e@np.abs(n)); P=np.array([f-u*a-v*q,f+u*a-v*q,f+u*a+v*q,f-u*a+v*q]); I[k]=(P,n,u,v,2*a,2*q)
    ch={}
    for k,(P,n,u,v,w,h) in I.items():
        if k in skip: continue
        mt=(mats or {}).get(k,mat); ch[k]=chart(w,h,res); uv=np.array([[0,0],[1,0],[1,1],[0,1]],float) if fit and k==(fit if isinstance(fit,str) else 'z') else np.full((4,2),.008) if fit and mt==mat and MATS[mt].get('pic') else _uvm(mt,P,u,v,o); poly(P,n,uv,mt,ch[k],[[0,0],[w,0],[w,h],[0,h]]); I[k]=(P,n,u,v,w,h,uv,mt)
    if bev<.0015: return
    ks=[k for k in I if k not in skip]
    for i,k in enumerate(ks):
        A=I[k]
        for j in ks[i+1:]:
            B=I[j]
            if abs(A[1]@B[1])>.5: continue
            # the edge both sides share: the two corners of A nearest to B's plane, and B's nearest to those
            ia=[t for t in range(4) if abs((A[0][t]-B[0][0])@B[1]+bev)<1e-6]; 
            if len(ia)!=2: continue
            ib=[min(range(4),key=lambda t:np.abs(B[0][t]-A[0][s]).sum()) for s in ia]; st=np.array([[0,0],[A[4],0],[A[4],A[5]],[0,A[5]]])[ia]; P=np.array([A[0][ia[0]],A[0][ia[1]],B[0][ib[1]],B[0][ib[0]]]); N=np.array([A[1],A[1],B[1],B[1]]); uv=np.array([A[6][ia[0]],A[6][ia[1]],A[6][ia[1]],A[6][ia[0]]])
            if np.cross(P[1]-P[0],P[3]-P[0])@(A[1]+B[1])<0: q=[1,0,3,2]; P,N,uv,st4=P[q],N[q],uv[q],np.array([st[1],st[0],st[0],st[1]])
            else: st4=np.array([st[0],st[1],st[1],st[0]])
            poly(P,N,uv,A[7],ch[k],st4)
def rect(o,u,v,mat,res=60,uv=None,n=None,uvo=(0,0)):
    """one flat side: corner o, its two edges u and v (seen from the front: u right, v up)"""
    o,u,v=[np.asarray(q,float) for q in(o,u,v)]; w,h=np.linalg.norm(u),np.linalg.norm(v); N=np.cross(u,v)/(w*h) if n is None else n; P=np.array([o,o+u,o+u+v,o+v]); poly(P,N,np.array(uv,float) if uv is not None else _uvm(mat,P,u/w,v/h,uvo),mat,chart(w,h,res),[[0,0],[w,0],[w,h],[0,h]])
def wall(a,c,y0,y1,mat,holes=(),res=40,band=None):
    """one face of a wall from a to c (x,z), seen from the right-hand side of the way; holes [s0,s1,y0,y1] along it"""
    a,c=np.array([a[0],0,a[1]],float),np.array([c[0],0,c[1]],float); L=np.linalg.norm(c-a); u=(c-a)/L; n=np.cross(u,(0,1,0)); H=y1-y0; ch=chart(L,H,res); xs=sorted({0,L,*[q for h in holes for q in h[:2]]}); ys=sorted({y0,y1,*[q for h in holes for q in h[2:]],*([band[0]] if band else [])})
    for i in range(len(xs)-1):
        for j in range(len(ys)-1):
            p,q,r,s=xs[i],xs[i+1],ys[j],ys[j+1]; mx,my=(p+q)/2,(r+s)/2
            if any(h[0]<mx<h[1] and h[2]<my<h[3] for h in holes): continue
            P=np.array([a+u*p+[0,r,0],a+u*q+[0,r,0],a+u*q+[0,s,0],a+u*p+[0,s,0]]); m=band[1] if band and my<band[0] else mat; poly(P,n,_uvm(m,P,u,np.array([0,1.,0]),(0,0)),m,ch,[[p,r-y0],[q,r-y0],[q,s-y0],[p,s-y0]])
def floor(x0,x1,z0,z1,y,mat,res=70,down=False,holes=(),uvo=(0,0)):
    k='Y' if down else 'y'; u,v=AX[k]; ch=chart(x1-x0,z1-z0,res); xs=sorted({x0,x1,*[q for h in holes for q in h[:2]]}); zs=sorted({z0,z1,*[q for h in holes for q in h[2:]]})
    for i in range(len(xs)-1):
        for j in range(len(zs)-1):
            p,q,r,s=xs[i],xs[i+1],zs[j],zs[j+1]
            if any(h[0]<(p+q)/2<h[1] and h[2]<(r+s)/2<h[3] for h in holes): continue
            P=np.array([[p,y,s],[q,y,s],[q,y,r],[p,y,r]],float) if not down else np.array([[p,y,r],[q,y,r],[q,y,s],[p,y,s]],float)
            t=[[a[0]-x0,(z1-a[2]) if not down else (a[2]-z0)] for a in P]; poly(P,NR[k],_uvm(mat,P,u,v,uvo),mat,ch,t)
def strip(path,prof,mat,closed=False,res=30,smooth=False):
    """a moulding: prof = [(out,up)..] swept along path [(x,z)..] at y=0; `out` is to the right of the way (as with wall)"""
    pts=[np.array(p,float) for p in path]; n=len(pts); 
    def left(a,c): d=(c-a)/np.linalg.norm(c-a); return np.array([-d[1],d[0]])
    off=[]
    for i in range(n):
        A=left(pts[i-1],pts[i]) if (i>0 or closed) else None; B=left(pts[i],pts[(i+1)%n]) if (i<n-1 or closed) else None
        if A is None: off.append(B)
        elif B is None: off.append(A)
        else: m=(A+B); m/=np.linalg.norm(m); off.append(m/max(.2,m@A))
    for i in range(n if closed else n-1):
        j=(i+1)%n; L=np.linalg.norm(pts[j]-pts[i]); W=sum(math.dist(prof[k],prof[k+1]) for k in range(len(prof)-1)); ch=chart(L,W,res); t=0; o=RNG.random()*5
        for k in range(len(prof)-1):
            (a0,b0),(a1,b1)=prof[k],prof[k+1]; w=math.dist(prof[k],prof[k+1]); f=lambda q,a,y:np.array([pts[q][0]+off[q][0]*a,y,pts[q][1]+off[q][1]*a]); P=np.array([f(i,a0,b0),f(j,a0,b0),f(j,a1,b1),f(i,a1,b1)]); N=np.cross(P[1]-P[0],P[3]-P[0]); N/=max(1e-9,np.linalg.norm(N)); s=MATS[mat]['size'] if MATS[mat]['tex'] else 1; poly(P,N,[[o,t/s],[o+L/s,t/s],[o+L/s,(t+w)/s],[o,(t+w)/s]],mat,ch,[[0,t],[L,t],[L,t+w],[0,t+w]]); t+=w
# ------------------------------------------------------------------------------------------------ everything else: ordinary meshes
def obj(V,F,mat,UV=None,cls='V',smooth=True,sharp=None,name='o',mats=None):
    """V in the game's frame, F faces, UV per vertex; mats: a surface for each face"""
    V=_tf(V); me=bpy.data.meshes.new(name); me.from_pydata([b(p) for p in V],[],[tuple(int(i) for i in f) for f in F]); l=mats and sorted(set(mats)) or [mat]
    for m in l: me.materials.append(MATS[m]['bl'])
    if mats: me.polygons.foreach_set('material_index',[l.index(m) for m in mats])
    if UV is not None: u=me.uv_layers.new(name='UV'); ix=np.empty(len(me.loops),int); me.loops.foreach_get('vertex_index',ix); u.data.foreach_set('uv',np.asarray(UV,np.float32)[ix].ravel())
    me.polygons.foreach_set('use_smooth',[smooth]*len(me.polygons)); 
    if smooth and sharp: me.set_sharp_from_angle(angle=math.radians(sharp))
    me.update(); return put(me,cls,name)
def put(me,cls='V',name='o',mw=None): o=bpy.data.objects.new(name,me); SC.collection.objects.link(o); o['cls']=cls; o['zone']=CUR['zone']; OBJ.append(o); (setattr(o,'matrix_world',mw) if mw is not None else None); return o
def lathe(c,prof,mat,seg=20,cls='V',sharp=40,uvs=1.0):
    """turned round an upright axis at c: prof = [(radius,height)..] from the bottom up"""
    n=len(prof); a=np.arange(seg+1)/seg*2*math.pi; V=[]; U=[]; t=0
    for i,(r,h) in enumerate(prof):
        t+=math.dist(prof[i-1],(r,h)) if i else 0
        for k in range(seg+1): V.append((c[0]+math.cos(a[k])*r,c[1]+h,c[2]+math.sin(a[k])*r)); U.append((k/seg*max(1,round(6.28*max(p[0] for p in prof)/uvs)),t/uvs))
    F=[(i*(seg+1)+k,(i+1)*(seg+1)+k,(i+1)*(seg+1)+k+1,i*(seg+1)+k+1) for i in range(n-1) for k in range(seg)]; return obj(V,F,mat,U,cls,sharp=sharp)
def tube(P,r,mat,seg=8,cls='V',caps=True,smoothpath=0):
    """a bent pipe through the points P"""
    P=[np.array(p,float) for p in P]
    for _ in range(smoothpath): P=[P[0]]+[q for i in range(len(P)-1) for q in(P[i]*.75+P[i+1]*.25,P[i]*.25+P[i+1]*.75)]+[P[-1]]
    V=[];U=[];F=[]; t=0; n0=None; R=r if hasattr(r,'__len__') else [r]*len(P)
    for i,p in enumerate(P):
        d=(P[min(i+1,len(P)-1)]-P[max(i-1,0)]); d/=np.linalg.norm(d); n0=np.cross(d,(0,1,0) if abs(d[1])<.9 else (1,0,0)) if n0 is None else n0-d*(n0@d); n0=n0/np.linalg.norm(n0); m=np.cross(d,n0); t+=np.linalg.norm(p-P[i-1]) if i else 0
        for k in range(seg+1): a=2*math.pi*k/seg; V.append(p+(n0*math.cos(a)+m*math.sin(a))*R[min(i,len(R)-1)]); U.append((k/seg,t))
    for i in range(len(P)-1):
        for k in range(seg): q=i*(seg+1)+k; F.append((q,q+1,q+seg+2,q+seg+1))
    if caps: F+=[tuple(range(seg-1,-1,-1)),tuple((len(P)-1)*(seg+1)+k for k in range(seg))]
    return obj(V,F,mat,U,cls,sharp=50)
def sheet(f,nu,nv,mat,uvs,cls='V',two=False,su=1.0,sv=1.0):
    """a curved sheet: f(u,v) -> point, u,v in 0..1"""
    V=[f(i/nu,j/nv) for j in range(nv+1) for i in range(nu+1)]; s=MATS[mat]['size'] if MATS[mat]['tex'] else 1; U=[(i/nu*uvs[0]/s,j/nv*uvs[1]/s) for j in range(nv+1) for i in range(nu+1)]; F=[(j*(nu+1)+i,j*(nu+1)+i+1,(j+1)*(nu+1)+i+1,(j+1)*(nu+1)+i) for j in range(nv) for i in range(nu)]
    if two: n=len(V); V=V+V; U=U+U; F=F+[tuple(q+n for q in g[::-1]) for g in F]
    return obj(V,F,mat,U,cls)
def curtain(x0,x1,z,y0,y1,mat,folds=9,depth=.055,gather=0.0,axis='x',seed=0,two=True):
    """a hanging curtain between x0 and x1 (or along z with axis='z'); its folds open towards the hem"""
    r=random.Random(seed); ph=[r.random()*6.28 for _ in range(6)]; L=abs(x1-x0); full=L*1.9
    def f(u,v):
        k=folds*2*math.pi*u; amp=depth*(.55+.6*v)*(1+.25*math.sin(u*9+ph[0])); d=amp*math.sin(k+ .5*math.sin(u*7+ph[1])*v)+.012*math.sin(3*k+ph[2])*v; s=x0+(x1-x0)*(u+.012*math.sin(k*2+ph[3])*v); y=y1+(y0-y1)*v+.004*math.sin(k+ph[4])*v
        return (s,y,z+d) if axis=='x' else (z+d,y,s)
    return sheet(f,folds*(6 if MATS[mat]['sheer'] else 8),16 if MATS[mat]['sheer'] else 9,mat,(full,y0-y1),two=two)
def cushion(c,w,h,d,mat,yaw=0,tilt=0,roll=0,puff=.5,n=10,uvs=None,seed=0):
    """a soft cushion w wide, h high, d thick, standing at c (its middle)"""
    r=random.Random(seed); s=MATS[mat]['size'] if MATS[mat]['tex'] else 1; V=[];U=[];F=[]; R=Matrix.Rotation(yaw,3,'Y')@Matrix.Rotation(tilt,3,'X')@Matrix.Rotation(roll,3,'Z'); p=[r.random()*6 for _ in range(4)]
    for sd in(1,-1):
        o=len(V)
        for j in range(n+1):
            for i in range(n+1):
                x,y=i/n*2-1,j/n*2-1; e=max(0,(1-abs(x)**2.6))*max(0,(1-abs(y)**2.6)); t=e**puff; pin=1-.06*(1-e)*(1-min(abs(x),abs(y)))*(abs(x)>.7 or abs(y)>.7); wr=.02*math.sin(x*5+p[0])*math.sin(y*4+p[1])*e
                q=R@Vector((x*w/2*pin,y*h/2*pin,sd*(d/2)*(t+wr))); V.append((c[0]+q.x,c[1]+q.y,c[2]+q.z)); U.append(((x+1)/2*w/s+p[2],(y+1)/2*h/s+p[3]))
        F+=[tuple((o+j*(n+1)+i,o+j*(n+1)+i+1,o+(j+1)*(n+1)+i+1,o+(j+1)*(n+1)+i)[::sd]) for j in range(n) for i in range(n)]
    return obj(V,F,mat,U)
def rbox(c,w,h,d,mat,r=.05,yaw=0,n=5,bulge=.0,cls='V',tilt=0,mids=2):
    """a soft block (upholstery): rounded edges, a little bulged; c = the middle of its underside"""
    s=MATS[mat]['size'] if MATS[mat]['tex'] else 1; V=[];U=[];F=[]; R=Matrix.Rotation(yaw,3,'Y')@Matrix.Rotation(tilt,3,'X'); e=np.array([w/2,h/2,d/2]); o0=(RNG.random()*3,RNG.random()*3); m=2*n+1
    g=[-1+ (1-math.cos(math.pi/2*i/n))*0 for i in range(0)]
    def ax(L): k=[-L+r*(1-math.cos(math.pi/2*i/n)) for i in range(n+1)]; mid=[-L+r+(2*L-2*r)*i/(mids+1) for i in range(1,mids+1)]; return k+mid+[-q for q in k[::-1]]
    for k in 'xXzZyY':
        u,v=AX[k]; nn=np.array(NR[k],float); A,B=ax(e@np.abs(u)),ax(e@np.abs(v)); o=len(V)
        for y in B:
            for x in A:
                p=u*x+v*y+nn*(e@np.abs(nn)); q=np.clip(p,-(e-r),e-r); dd=p-q; l=np.linalg.norm(dd); p=q+dd/l*r if l>1e-9 else p; bx=1-(abs(x)/(e@np.abs(u)))**2; by=1-(abs(y)/(e@np.abs(v)))**2; p=p+nn*bulge*max(0,bx)*max(0,by); w3=R@Vector(p+np.array([0,h/2,0])); V.append((c[0]+w3.x,c[1]+w3.y,c[2]+w3.z)); U.append((x/s+o0[0],y/s+o0[1]))
        a=len(A); F+=[(o+j*a+i,o+j*a+i+1,o+(j+1)*a+i+1,o+(j+1)*a+i) for j in range(len(B)-1) for i in range(a-1)]
    q=obj(V,F,mat,U,cls); me=q.data; import bmesh; bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-5); bm.to_mesh(me); bm.free(); return q
# ------------------------------------------------------------------------------------------------ models
_MOD={}; _FINE={}
def _conv(m,key,tex):
    """a model's own surface -> ours"""
    n=f'{key}~{m.name}'[:60]; d=dict(n=None,r=None,c=None); col=(1,1,1); ro,me,al=.6,0.,False; em=None
    P=next((x for x in m.node_tree.nodes if x.type=='BSDF_PRINCIPLED'),None) if m.use_nodes else None
    def find(s):
        if not s.is_linked: return None
        x=s.links[0].from_node; 
        for _ in range(8):
            if x.type=='TEX_IMAGE': return x
            q=[i for i in x.inputs if i.is_linked]
            if not q: return None
            x=q[0].links[0].from_node
    def path(x):
        i=x.image; p=CACHE+'img/'+''.join(ch if ch.isalnum() else '_' for ch in f'{key}_{i.name}')[:90]+'.png'
        if not os.path.exists(p):
            os.makedirs(CACHE+'img',exist_ok=True); w,h=i.size; k=max(w,h)/tex; j=i.copy(); 
            if k>1: j.scale(max(4,int(w/k)),max(4,int(h/k)))
            j.filepath_raw=p; j.file_format='PNG'; j.save(); bpy.data.images.remove(j)
        return p
    if P:
        c=find(P.inputs['Base Color']); 
        if c: d['c']=path(c)
        else: col=tuple(P.inputs['Base Color'].default_value)[:3]
        q=find(P.inputs['Roughness'])
        if q: d['r']=path(q); d['orm']=True; d['mt']=P.inputs['Metallic'].is_linked; ro=1.0; me=0. if d['mt'] else P.inputs['Metallic'].default_value
        else: ro,me=P.inputs['Roughness'].default_value,P.inputs['Metallic'].default_value
        q=find(P.inputs['Normal']); d['n']=path(q) if q else None; al=P.inputs['Alpha'].is_linked or P.inputs['Alpha'].default_value<.9
        e=P.inputs['Emission Color']; 
    glass=P is not None and not P.inputs['Alpha'].is_linked and P.inputs['Alpha'].default_value<.75 or (P is not None and P.inputs['Transmission Weight'].default_value>.5)
    if d['c']: M(n,file=d,col=(1,1,1),rough=ro,metal=me,alpha=al and not glass,glass=.3 if glass else None)
    else: M(n,col=col,rough=max(.08,ro),metal=me,glass=.3 if glass else None)
    MATS[n]['px']=tex; return n
def _outward(me):
    """closed pieces of a model that are inside out are turned round: the game only draws the side a surface faces"""
    from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
    g=lambda src,n,k,t:(lambda q:(src.foreach_get(n,q),q)[1])(np.empty(len(src)*k,t)); nv=len(me.vertices); co=g(me.vertices,'co',3,np.float32).reshape(-1,3).astype(float); me.calc_loop_triangles(); T=g(me.loop_triangles,'vertices',3,np.int32).reshape(-1,3); tp=g(me.loop_triangles,'polygon_index',1,np.int32); sc=np.ptp(co,0).max()
    _,w=np.unique(np.round(co/sc*20000).astype(np.int64),axis=0,return_inverse=True); w=w.ravel(); e=np.concatenate([w[T[:,[0,1]]],w[T[:,[1,2]]]]); k,c=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(w.max()+1,)*2),directed=False); ct=c[w[T[:,0]]]
    A,B,C=co[T[:,0]],co[T[:,1]],co[T[:,2]]; ar=np.linalg.norm(np.cross(B-A,C-A),axis=1)/2; cn=np.bincount(ct,minlength=k); m=np.stack([np.bincount(ct,((A+B+C)/3)[:,i]*ar,minlength=k) for i in range(3)],1)/np.maximum(np.bincount(ct,ar,minlength=k),1e-20)[:,None]; o=m[ct]; vol=np.bincount(ct,np.einsum('ij,ij->i',A-o,np.cross(B-o,C-o))/6,minlength=k); tot=np.bincount(ct,np.abs(np.einsum('ij,ij->i',A-o,np.cross(B-o,C-o)))/6,minlength=k); bad=(vol<-.35*tot)&(cn>=8)
    fl=np.zeros(len(me.polygons),bool); fl[tp]=bad[ct]
    if not fl.any(): return
    import bmesh; ls=g(me.polygons,'loop_start',1,np.int32); lt=g(me.polygons,'loop_total',1,np.int32); cn_=np.empty(len(me.loops)*3,np.float32); me.corner_normals.foreach_get('vector',cn_); cn_=cn_.reshape(-1,3).copy(); vi=g(me.loops,'vertex_index',1,np.int32); fi=np.repeat(np.arange(len(lt)),lt); old={}
    for f in np.nonzero(fl)[0]:
        for q in range(ls[f],ls[f]+lt[f]): old[(int(f),int(vi[q]))]=cn_[q]
    bm=bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table(); [bm.faces[int(f)].normal_flip() for f in np.nonzero(fl)[0]]; bm.to_mesh(me); bm.free(); me.update(); vi=g(me.loops,'vertex_index',1,np.int32); fn=g(me.polygons,'normal',3,np.float32).reshape(-1,3)
    for f in np.nonzero(fl)[0]:
        for q in range(ls[f],ls[f]+lt[f]): v=old[(int(f),int(vi[q]))]; cn_[q]=v if v@fn[f]>=0 else -v
    me.normals_split_custom_set([tuple(v) for v in cn_]); print('ROOM turned round',me.name,int(fl.sum()),'of',len(fl),flush=True)
def load(name,tris=6000,tex=512,drop=()):
    """a downloaded model, thinned to about `tris` triangles, kept in a cache; returns its mesh and its box (game frame)"""
    k=f'{name}_{tris}_{tex}'
    if k in _MOD: return _MOD[k]
    f=CACHE+k+'.blend'; src=OB+name+'.glb' if os.path.exists(OB+name+'.glb') else PH+f'm/{name}/{name}.gltf'
    if not os.path.exists(f):
        old=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=src); new=[o for o in bpy.data.objects if o not in old]; nn=[o.name for o in new]; ms=[o for o in new if o.type=='MESH' and len(o.data.polygons) and not any(q in o.name for q in drop)]; bpy.context.view_layer.update()
        for o in ms: w=o.matrix_world.copy(); o.data=o.data.copy(); (o.shape_key_clear() if o.data.shape_keys else None); o.parent=None; o.matrix_world=Matrix(); o.data.transform(w); (o.data.flip_normals() if w.determinant()<0 else None); o.modifiers.clear()
        bpy.ops.object.select_all(action='DESELECT'); [o.select_set(True) for o in ms]; bpy.context.view_layer.objects.active=ms[0]; (bpy.ops.object.join() if len(ms)>1 else None); o=bpy.context.view_layer.objects.active
        o.data.calc_loop_triangles(); n=len(o.data.loop_triangles)
        import bmesh; bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-5); bm.to_mesh(o.data); bm.free()
        if n>tris*1.1: d=o.modifiers.new('d','DECIMATE'); d.ratio=tris/n; d.use_collapse_triangulate=True; bpy.ops.object.modifier_apply(modifier='d')
        me=o.data; me.name=k; me.use_fake_user=True; me['full']=n
        if me.uv_layers: me.uv_layers[0].name='UV'; [me.uv_layers.remove(u) for u in list(me.uv_layers)[1:]]
        me['mats']=json.dumps([_conv(m,name,tex) if m else '' for m in me.materials]); me['matd']=json.dumps({q:{a:c for a,c in MATS[q].items() if a!='bl'} for q in json.loads(me['mats']) if q}); 
        for i,q in enumerate(json.loads(me['mats'])): me.materials[i]=MATS[q]['bl'] if q else None
        bpy.data.libraries.write(f,{me},fake_user=True); [bpy.data.objects.remove(bpy.data.objects[x]) for x in nn if x in bpy.data.objects]; bpy.data.meshes.remove(me)
    with bpy.data.libraries.load(f) as (a,c): c.meshes=[k]
    me=c.meshes[0]; _outward(me); D=json.loads(me['matd'])
    for i,q in enumerate(json.loads(me['mats'])):
        if q and q not in MATS: MATS[q]=D[q]; MATS[q]['bl']=me.materials[i]
        elif q: me.materials[i]=MATS[q]['bl']
    co=np.empty(len(me.vertices)*3,np.float32); me.vertices.foreach_get('co',co); co=co.reshape(-1,3); g=np.stack([co[:,0],co[:,2],-co[:,1]],1); _MOD[k]=(me,g.min(0),g.max(0)); return _MOD[k]
def _refine(me,L):
    """long triangles are cut so that light can change along them"""
    k=f"{me.name}_{L:.3g}"
    if k in _FINE: return _FINE[k]
    import bmesh; me=me.copy(); bm=bmesh.new(); bm.from_mesh(me); most=len(bm.faces)*1.6+600
    for _ in range(5):
        e=[x for x in bm.edges if x.calc_length()>L]
        if not e or len(bm.faces)>most: break
        bmesh.ops.subdivide_edges(bm,edges=e,cuts=1,use_grid_fill=True); bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4])
    bm.to_mesh(me); bm.free(); _FINE[k]=me; return me
def _dress(me,own,s):
    me=me.copy(); fm=[next((v for k,v in own.items() if k!='all' and k in (me.materials[i].name if me.materials[i] else '')),own.get('all')) for i in range(len(me.materials))]; n=len(me.loops); vi=np.empty(n,int); me.loops.foreach_get('vertex_index',vi); co=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3)[vi]*float(np.mean(s)); no=np.empty(len(me.polygons)*3); me.polygons.foreach_get('normal',no); no=no.reshape(-1,3); lt=np.empty(len(me.polygons),int); me.polygons.foreach_get('loop_total',lt); mi=np.empty(len(me.polygons),int); me.polygons.foreach_get('material_index',mi); f=np.repeat(np.arange(len(lt)),lt); a=np.abs(no[f]).argmax(1); k=np.arange(n); u=np.where(a==0,co[:,1],co[:,0]); v=np.where(a==2,co[:,1],co[:,2]); sz=np.array([MATS[q]['size'] if q and MATS[q]['tex'] else 1. for q in fm]); do=np.array([q is not None for q in fm]); L=me.uv_layers[0] if me.uv_layers else me.uv_layers.new(name='UV'); uv=np.empty(n*2); L.data.foreach_get('uv',uv); uv=uv.reshape(-1,2); m=mi[f]; uv=np.where(do[m][:,None],np.stack([u,v],1)/sz[m][:,None],uv); L.data.foreach_set('uv',uv.astype(np.float32).ravel())
    for i,q in enumerate(fm):
        if q: me.materials[i]=MATS[q]['bl']
    return me
def model(name,p,yaw=0.0,scale=1.0,tris=6000,tex=512,size=None,sit=True,mid=True,rx=0,rz=0,tint=None,fine=.2,turn=0.0,cls='V',own=None,**k):
    """stand a model at p (the middle of its foot). size=(axis,metres) fits it to a wished size; turn puts its front to +z first"""
    me,lo,hi=load(name,tris,tex,**k); T=Matrix.Rotation(turn,4,'Y'); c=[T@Vector((x,y,z)) for x in(lo[0],hi[0]) for y in(lo[1],hi[1]) for z in(lo[2],hi[2])]; l2=np.array([[q.x,q.y,q.z] for q in c]).min(0); h2=np.array([[q.x,q.y,q.z] for q in c]).max(0)
    s=np.array([scale]*3 if not hasattr(scale,'__len__') else scale,float)
    if size: s=s*0+size[1]/(h2-l2)['xyz'.index(size[0])]
    m=Vector((-(l2[0]+h2[0])/2 if mid else 0,-l2[1] if sit else 0,-(l2[2]+h2[2])/2 if mid else 0)); W=Matrix.Translation(Vector(p))@Matrix.Rotation(yaw,4,'Y')@Matrix.Rotation(rx,4,'X')@Matrix.Rotation(rz,4,'Z')@Matrix.Diagonal((*s,1))@Matrix.Translation(m)@T
    C=Matrix.Translation(CUR['off'])@Matrix.Rotation(CUR['yaw'],4,'Y'); W=C@W; B=Matrix(((1,0,0,0),(0,0,-1,0),(0,1,0,0),(0,0,0,1)))
    if fine: me=_refine(me,fine/float(np.mean(s)))
    if own: me=_dress(me,own,s)
    if tint:
        me2=me.copy(); 
        for i,q in enumerate(me2.materials):
            n0=next((n for n,d in MATS.items() if d.get('bl') is q),None); n1=f"{n0}#{'_'.join('%02x'%int(t*255) for t in tint)}"
            if n1 not in MATS: d=dict(MATS[n0]); M(n1,file=dict(c=d['c'],n=d['n'],r=d['r'],orm=d.get('orm'),mt=d.get('mt')),col=tint,rough=d['rough'],metal=d['metal'],alpha=d['alpha']) if d.get('c') else M(n1,col=tint,rough=d['rough'],metal=d['metal']); MATS[n1]['px']=tex
            me2.materials[i]=MATS[n1]['bl']
        me=me2
    o=put(me,cls,name,B@W@B.inverted()); return o
def size_of(name,tris=6000,tex=512): _,lo,hi=load(name,tris,tex); return hi-lo
# ------------------------------------------------------------------------------------------------ light
def lamp(p,w,h,power,col=(1,.80,.58),d=(0,-1,0),kind='AREA',spread=180,dk=0.0):
    """a lamp of the evening set (dk: how strongly it also burns by day): an area w x h at p shining along d (or a point of radius w)"""
    l=bpy.data.lights.new('l',kind); l.energy=power; l.color=col; p=_tf(p); d=_tn(d)
    if kind=='AREA': l.shape='RECTANGLE'; l.size=w; l.size_y=h; l.spread=math.radians(spread)
    else: l.shadow_soft_size=w
    o=bpy.data.objects.new('lamp',l); SC.collection.objects.link(o); o.location=b(p); o.rotation_euler=Vector(b(d)).to_track_quat('-Z','Y').to_euler(); o['lamp']=1; o['e']=power; o['dk']=dk; LAMPS.append(o); return o
def portal(p,w,h,d):
    ZONES[CUR['zone']]['win']=1; l=bpy.data.lights.new('p','AREA'); l.shape='RECTANGLE'; l.size=w; l.size_y=h; l.cycles.is_portal=True; o=bpy.data.objects.new('portal',l); SC.collection.objects.link(o); o.location=b(_tf(p)); o.rotation_euler=Vector(b(_tn(d))).to_track_quat('-Z','Y').to_euler(); o['lamp']=2; LAMPS.append(o)
def zone(x0,x1,y0,y1,z0,z1,eye=None): ZONES.append(dict(lo=(x0,y0,z0),hi=(x1,y1,z1),eye=eye or ((x0+x1)/2,min(y1-.4,(y0+y1)/2+.1),(z0+z1)/2))); CUR['zone']=len(ZONES)-1; return CUR['zone']
class at:
    """with at(x,y,z,yaw): everything inside is placed in that frame"""
    def __init__(s,x,y,z,yaw=0): s.n=(Vector((x,y,z)),yaw)
    def __enter__(s): s.o=dict(CUR); p=_tf(s.n[0]); CUR['off']=Vector(p); CUR['yaw']=s.o['yaw']+s.n[1]
    def __exit__(s,*a): CUR['off'],CUR['yaw']=s.o['off'],s.o['yaw']
def solid(x0,x1,y0,y1,z0,z1,yaw=0): COLL.append([x0,x1,y0,y1,z0,z1])

def room(x0,x1,z0,z1,y0,y1,mat,holes={},res=40,mats={},band=None,skip=''):
    """the four walls of a room seen from inside; holes by wall: 'Z' back (z0), 'x' right (x1), 'z' front (z1), 'X' left (x0): [(from,to,low,high)..] in the room's own x or z"""
    for k,a,c,f in(('Z',(x0,z0),(x1,z0),lambda q:q-x0),('x',(x1,z0),(x1,z1),lambda q:q-z0),('z',(x1,z1),(x0,z1),lambda q:x1-q),('X',(x0,z1),(x0,z0),lambda q:z1-q)):
        if k in skip: continue
        wall(a,c,y0,y1,mats.get(k,mat),[(min(f(h[0]),f(h[1])),max(f(h[0]),f(h[1])),h[2],h[3]) for h in holes.get(k,())],res,band)
def rim(x0,x1,z0,z1,gaps={}):
    """the foot of a room's walls as open paths, with gaps where doors are (same letters as room)"""
    P=[]; 
    for k,a,c in(('Z',(x0,z0),(x1,z0)),('x',(x1,z0),(x1,z1)),('z',(x1,z1),(x0,z1)),('X',(x0,z1),(x0,z0))):
        i=0 if k in 'Zz' else 1; s=1 if c[i]>a[i] else -1; cuts=sorted([(min(g),max(g)) for g in gaps.get(k,())],key=lambda g:g[0]*s); p=list(a); 
        for g in cuts:
            e=list(a); e[i]=g[0] if s>0 else g[1]; (P.append([tuple(p),tuple(e)]) if abs(e[i]-p[i])>.02 else None); p=list(a); p[i]=g[1] if s>0 else g[0]
        if abs(c[i]-p[i])>.02: P.append([tuple(p),tuple(c)])
    # join the pieces that meet in a corner
    J=[P[0]]
    for q in P[1:]:
        if J[-1][-1]==q[0]: J[-1]=J[-1]+q[1:]
        else: J.append(q)
    if len(J)>1 and J[-1][-1]==J[0][0]: J[0]=J.pop()[:-1]+J[0]
    return J
def hung(new,name,tris,tex,flat=.5,down=84):
    """a garment model whose sleeves stand out, made to hang: sleeves turned down at the shoulders, the body flattened"""
    k=f'{new}_{tris}_{tex}'
    if k in _MOD: return new
    me,lo,hi=load(name,tris,tex); me=me.copy(); n=len(me.vertices); co=np.empty(n*3,np.float32); me.vertices.foreach_get('co',co); co=co.reshape(-1,3); P=np.stack([co[:,0],co[:,2],-co[:,1]],1); H=hi[1]-lo[1]; P=(P-np.array([(lo[0]+hi[0])/2,lo[1],(lo[2]+hi[2])/2]))/H
    xb=np.abs(P[P[:,1]<.16][:,0]).max(); ax,ay=xb*.90,.88
    for s in(-1,1):
        x=P[:,0]*s; arm=(x>xb*1.25); c=P[arm]; a=math.degrees(math.atan2(ay-c[:,1].mean(),c[:,0].mean()*s-ax)) if arm.sum()>10 else down; t=np.clip((x-xb*.80)/(xb*.42),0,1); w=t*t*(3-2*t)*np.where(x>xb*1.03,1,np.clip((P[:,1]-.60)/.12,0,1)); th=-np.radians(down-a)*w; dx,dy=x-ax,P[:,1]-ay; X=ax+dx*np.cos(th)-dy*np.sin(th); Y=ay+dx*np.sin(th)+dy*np.cos(th); on=w>0; P[on,0]=(X*s)[on]; P[on,1]=Y[on]
    P[:,2]*=flat; co[:]=np.stack([P[:,0],-P[:,2],P[:,1]],1); me.vertices.foreach_set('co',co.ravel()); me.update(); me.name=k; _MOD[k]=(me,P.min(0),P.max(0)); return new
