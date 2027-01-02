# relight.py MODELS OLD NEW WALLS GROUND OUT bad.pkl fill.pkl trees_was.json trees_now.json : after walls and trees have been taken out or put in, their light is
# worked out anew round about them only (the whole city takes three hours). OLD, NEW: what is solid, before and after (soldump.gd); WALLS: the
# walls with their places in l_wall (wdump.gd); GROUND: ground dump. Writes l_sun, l_amb, l_wall, sun.dat and heights.dat into OUT
import sys,os,json,math,pickle,zlib,struct,time,numpy as np,numba as nb
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree
from embreex import rtcore_scene
from embreex.mesh_construction import TriangleMesh
Image.MAX_IMAGE_PIXELS=None; T0=time.time()
M,OLD,NEW,WD,GR,OUT,BAD,FILL,TW,TN=sys.argv[1:11]; ONLY=os.environ.get('ONLY','samarkand,samarkand2,samarkand3').split(','); SUN=np.array([.6862,.6293,.3649]); rng=np.random.default_rng(3)
BX={'samarkand':(-1200,-980,1340,1120),'samarkand2':(-1200,1120,1340,1800),'samarkand3':(-4000,-4400,1340,-980)}
bad=np.array(pickle.load(open(BAD,'rb'))[1],float); fl=pickle.load(open(FILL,'rb'))[1]; F=[]
for q in fl:
    c=np.array(q[2]); m=c.mean(0); e=c-m; u=max(e.tolist(),key=lambda v:math.hypot(*v)); L=math.hypot(*u); F.append([m[0],m[1],u[0]/max(L,1e-3),u[1]/max(L,1e-3),L+.1,.3])
F=np.array(F); TWAS=np.array(json.load(open(TW))).reshape(-1,13); TNOW=np.array(json.load(open(TN))).reshape(-1,13); KN=["plane0","plane1","plane2","arch0","arch1","arch2","elm0","elm1","mul0","mul1","pop0","jun0","pine0","pine1","hedge","bush"]
key=lambda t:(round(t[1],1),round(t[3],1)); wk={key(t) for t in TWAS}; nk={key(t) for t in TNOW}; T_OUT=np.array([t for t in TWAS if key(t) not in nk]).reshape(-1,13); T_IN=np.array([t for t in TNOW if key(t) not in wk]).reshape(-1,13); print('trees out',len(T_OUT),'in',len(T_IN))
def tris(D,d,walls):
    o=[]
    for dd,i,k,ox,oy,oz,n in json.load(open(D+'/idx.json')):
        if dd==d and (k!='ground')==walls: P=np.fromfile(f'{D}/{dd}_{i}.bin',np.float32).reshape(-1,3,3)+np.array([ox,oy,oz],np.float32); o.append(P)
    return np.concatenate(o) if o else np.zeros((0,3,3),np.float32)
def scene(T,o): s=rtcore_scene.EmbreeScene(); TriangleMesh(s,(T-o).astype(np.float32)); return s
def free(s,o,d): return s.run(o.astype(np.float32),d.astype(np.float32),query='OCCLUDED')<0
JS=[(0,0),(.006,.004),(-.005,.006),(.003,-.007),(-.006,-.004)]; SU=[]
a=np.cross(SUN,[0,1,0]); a/=np.linalg.norm(a); b=np.cross(SUN,a); SU=[(SUN+a*x+b*y)/np.linalg.norm(SUN+a*x+b*y) for x,y in JS]
NR=48; u=(np.arange(NR)+.5)/NR; ph=np.arange(NR)*2.399963; HEMI=np.c_[np.sqrt(u)*np.cos(ph),np.sqrt(1-u),np.sqrt(u)*np.sin(ph)]           # cosine weighted about +y
def sky(s,P,N=None):
    """how much of the sky each spot sees, weighted by the cosine"""
    if N is None: V=np.zeros(len(P)); [np.add(V,free(s,P,np.broadcast_to(h,P.shape)),out=V) for h in HEMI]; return V/NR
    a=np.where(np.abs(N[:,1:2])<.9,np.array([[0,1.,0]]),np.array([[1.,0,0]])); t=np.cross(a,N); t/=np.linalg.norm(t,axis=1)[:,None]; c=np.cross(N,t); V=np.zeros(len(P))
    for h in HEMI: d=t*h[0]+N*h[1]+c*h[2]; V+=free(s,P,d)*(d[:,1]>0)
    return V/NR
def sunv(s,P): V=np.zeros(len(P)); [np.add(V,free(s,P,np.broadcast_to(d,P.shape)),out=V) for d in SU]; return V/len(SU)
@nb.njit(cache=True)
def shade(T,A,k,c,n,sx,sy,x,z,x0,z0,dx,dz,t):
    """the triangles of one tree thrown on the ground along the sun: each takes away part of the light of the spots it covers"""
    H,W=A.shape; p=np.zeros((3,2))
    for i in range(len(T)):
        for q in range(3): a=T[i,q,0];y=T[i,q,1];b=T[i,q,2]; p[q,0]=(x+(c*a+n*b)*sx-dx*y*sy-x0)/k; p[q,1]=(z+(-n*a+c*b)*sx-dz*y*sy-z0)/k
        d=(p[1,0]-p[0,0])*(p[2,1]-p[0,1])-(p[1,1]-p[0,1])*(p[2,0]-p[0,0])
        if abs(d)<1e-9: continue
        i0=max(int(p[:,0].min()),0); i1=min(int(p[:,0].max()),W-1); j0=max(int(p[:,1].min()),0); j1=min(int(p[:,1].max()),H-1)
        for j in range(j0,j1+1):
            for q in range(i0,i1+1):
                px,py=q+.5,j+.5; w1=((px-p[0,0])*(p[2,1]-p[0,1])-(py-p[0,1])*(p[2,0]-p[0,0]))/d; w2=((p[1,0]-p[0,0])*(py-p[0,1])-(p[1,1]-p[0,1])*(px-p[0,0]))/d
                if w1>=0 and w2>=0 and w1+w2<=1: A[j,q]*=t
MESH={}
def tree_mesh(k,w):
    if (k,w) not in MESH: f=f"{os.environ['TREES']}/{k}_{w}.bin"; MESH[k,w]=np.fromfile(f,np.float32).reshape(-1,3,3).astype(np.float64) if os.path.exists(f) else np.zeros((0,3,3))
    return MESH[k,w]
def crown(T,bx,down,w,h,step,near=None):
    """0..1 how much leaf lies over the ground (down) or between it and the sun, `step` metres a spot; near: only the trees about these places"""
    f=max(1,round(step/.1)) if not down else max(1,round(step/.2)); k=step/f; out=np.zeros((h,w),np.float32); T=T[(T[:,1]>bx[0]-25)&(T[:,1]<bx[2]+25)&(T[:,3]>bx[1]-25)&(T[:,3]<bx[3]+25)]
    if near is not None and len(T): T=T[near.query(T[:,[1,3]])[0]<32]
    # tile by tile, each tree thrown on a small sheet of its own
    for t in T:
        n=KN[int(t[0])]; L=tree_mesh(n,'leaf'); W_=tree_mesh(n,'wood')
        if not len(L): continue
        R=(np.abs(L[...,[0,2]]).max()+.5)*t[5]; top=L[...,1].max()*t[6]; dx,dz=(0,0) if down else (SUN[0]/SUN[1],SUN[2]/SUN[1]); i0=max(int((t[1]-R-dx*top-bx[0])/step),0); i1=min(int((t[1]+R-bx[0])/step)+1,w); j0=max(int((t[3]-R-dz*top-bx[1])/step),0); j1=min(int((t[3]+R-bx[1])/step)+1,h)
        if i1<=i0 or j1<=j0: continue
        A=np.ones(((j1-j0)*f,(i1-i0)*f)); c,s=math.cos(t[4]),math.sin(t[4]); shade(L,A,k,c,s,t[5],t[6],t[1],t[3],bx[0]+i0*step,bx[1]+j0*step,dx,dz,.62); shade(W_,A,k,c,s,t[5],t[6],t[1],t[3],bx[0]+i0*step,bx[1]+j0*step,dx,dz,0.); a=1-A.reshape(j1-j0,f,i1-i0,f).mean((1,3)); out[j0:j1,i0:i1]=1-(1-out[j0:j1,i0:i1])*(1-a)
    return nd.gaussian_filter(out,1.9) if down else out
def dapple(m):
    r=np.random.default_rng(4); o=np.zeros(m.shape,np.float32)
    for sg,q,g in((.8,.93,.85),(1.35,.955,1.0)): n=nd.gaussian_filter(r.standard_normal(m.shape,np.float32),(sg*.85,sg*1.25)); n/=n.std(); t=np.quantile(n[::7,::7],q); o=np.maximum(o,np.clip((n-t)*1.5,0,1)*g)
    return o*m
ENC=lambda v:np.sqrt(np.clip(v,0,None)/2)*255; DEC=lambda e:(e/255.)**2*2
def strips(R,h,grow,sun):
    """spots (x, z) in the shade of boxes or beside them -> polygons as half planes, drawn by the caller"""
    o=[]
    for r,y in zip(R,h):
        c=np.array([[a*r[4]+0,b*r[5]] for a,b in((1,1),(1,-1),(-1,-1),(-1,1))]); q=np.c_[r[0]+c[:,0]*r[2]-c[:,1]*r[3],r[1]+c[:,0]*r[3]+c[:,1]*r[2]]
        if sun: q=np.r_[q,q-np.array([SUN[0],SUN[2]])/SUN[1]*y]
        o.append((q,grow))
    return o
def mask(polys,x0,z0,k,w,h):
    import cv2
    m=np.zeros((h,w),np.uint8)
    for q,g in polys:
        p=((q-[x0,z0])/k)
        if p[:,0].max()<-9 or p[:,1].max()<-9 or p[:,0].min()>w+9 or p[:,1].min()>h+9: continue
        c=cv2.convexHull((p*16).round().astype(np.int32)); cv2.fillPoly(m,[c],1,shift=4); cv2.polylines(m,[c],True,1,max(1,int(2*g/k)),shift=4)
    return m>0
@nb.njit(cache=True)
def raster(U,W,H,who,wb):
    for i in range(len(U)):
        a,b,c=U[i,0],U[i,1],U[i,2]; d=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
        if abs(d)<1e-9: continue
        x0=max(int(min(a[0],b[0],c[0])-.5),0); x1=min(int(max(a[0],b[0],c[0])+.5),W-1); y0=max(int(min(a[1],b[1],c[1])-.5),0); y1=min(int(max(a[1],b[1],c[1])+.5),H-1); e=.75/max(math.sqrt(abs(d)),1.)
        for y in range(y0,y1+1):
            for x in range(x0,x1+1):
                px,py=x+.5,y+.5; w1=((px-a[0])*(c[1]-a[1])-(py-a[1])*(c[0]-a[0]))/d; w2=((b[0]-a[0])*(py-a[1])-(b[1]-a[1])*(px-a[0]))/d
                if w1>=-e and w2>=-e and w1+w2<=1+e and (who[y,x]<0 or (w1>=0 and w2>=0 and w1+w2<=1)): who[y,x]=i; wb[y,x,0]=w1; wb[y,x,1]=w2
net_done={}
for d in ONLY:
    bx=BX[d]; W0=tris(OLD,d,True); W1=tris(NEW,d,True); G=tris(NEW,d,False); O=np.array([(bx[0]+bx[2])/2,0,(bx[1]+bx[3])/2]); s0,s1,sg=scene(W0,O),scene(W1,O),scene(G,O)
    inb=lambda R:(R[:,0]>bx[0])&(R[:,0]<bx[2])&(R[:,1]>=bx[1])&(R[:,1]<bx[3]); B=bad[inb(bad)]; FF=F[inb(F)]; hb=np.minimum(B[:,7]-B[:,6],4.5); hf=np.full(len(FF),2.6); print(d,'walls out',len(B),'pieces in',len(FF),'%.0f s'%(time.time()-T0),flush=True)
    sun=np.array(Image.open(f'{M}/{d}/l_sun.webp').convert('RGB')); amb=np.array(Image.open(f'{M}/{d}/l_amb.webp').convert('RGB'))
    if d=='samarkand3': pj=json.load(open(f'{M}/{d}/patches.json'))['pieces']; PC=[dict(x0=p['box'][0],z0=p['box'][1],w=p['box'][2],h=p['box'][3],u=p['u'],v=p['v']) for p in pj]
    else: PC=[dict(x0=bx[0],z0=bx[1],w=bx[2]-bx[0],h=sun.shape[0]*.4,u=0,v=0)]
    Y=B[:,6]; cb=B[:,:2]; kt=cKDTree(cb)
    def spots(m,p,k):
        j,i=np.nonzero(m); x=p['x0']+(i+.5)*k; z=p['z0']+(j+.5)*k; P=np.c_[x,np.full(len(x),60.),z]-O
        # the ground under each: looked for from just over the nearest wall's foot
        if len(x):
            _,q=kt.query(np.c_[x,z]); P[:,1]=Y[q]+2.5; h=sg.run(P.astype(np.float32),np.broadcast_to(np.array([0,-1,0],np.float32),P.shape).copy(),query='DISTANCE'); ok=h<9; P[:,1]=np.where(ok,P[:,1]-h+.06,Y[q]+.06)
            if not ok.all(): hi=P[~ok].copy(); hi[:,1]=90; h2=sg.run(hi.astype(np.float32),np.broadcast_to(np.array([0,-1,0],np.float32),hi.shape).copy(),query='DISTANCE'); P[~ok,1]=np.where(h2<300,90-h2+.06,P[~ok,1])
        return j,i,P
    tot=[0,0]; calib=[]
    for p in PC:
        w,h=int(round(p['w']/.4)),int(round(p['h']/.4)); u0,v0=int(round(p['u']/.4)),int(round(p['v']/.4)); hit=(B[:,0]>p['x0']-9)&(B[:,0]<p['x0']+p['w']+9)&(B[:,1]>p['z0']-9)&(B[:,1]<p['z0']+p['h']+9); hif=(FF[:,0]>p['x0']-9)&(FF[:,0]<p['x0']+p['w']+9)&(FF[:,1]>p['z0']-9)&(FF[:,1]<p['z0']+p['h']+9); pb=(p['x0'],p['z0'],p['x0']+w*.4,p['z0']+h*.4)
        if not hit.any() and not hif.any(): continue
        A=sun[v0:v0+h,u0:u0+w,0].astype(np.float32)/255; h,w=A.shape
        # sun
        m=mask(strips(B[hit],hb[hit],.55,True),p['x0'],p['z0'],.4,w,h); mf=mask(strips(FF[hif],hf[hif],.3,True),p['x0'],p['z0'],.4,w,h); ck=cKDTree(np.r_[B[hit][:,:2],FF[hif][:,:2],T_OUT[:,[1,3]],T_IN[:,[1,3]]]); cn=crown(TNOW,pb,False,w,h,.4,ck); ci=crown(T_IN,pb,False,w,h,.4) if len(T_IN) else cn*0; co=crown(T_OUT,pb,False,w,h,.4) if len(T_OUT) else cn*0; dp=dapple(np.ones_like(A))
        m|=co>.04; al=m|mf; j,i,P=spots(al,p,.4); v1=sunv(s1,P); tot[0]+=len(P); full=v1*(1-cn[j,i]); new=full+(v1-full)*dp[j,i]*.62; o=A[j,i]; r=np.where(m[j,i],np.maximum(new,np.where(co[j,i]>.04,0,o)),np.minimum(o,np.maximum(new,0) if False else o*np.where(v1<.99,v1,1))); A2=A.copy(); A2[j,i]=r
        t=(ci>.01); q=A2*(1-ci); q=q+(A2-q)*dp*.62; A2=np.where(t,q,A2); sun[v0:v0+h,u0:u0+w,0]=(np.clip(A2,0,1)*255).round()
        # sky
        k=.8; w,h=int(round(p['w']/k)),int(round(p['h']/k)); u0,v0=int(round(p['u']/k)),int(round(p['v']/k)); E=amb[v0:v0+h,u0:u0+w,0].astype(np.float32); h,w=E.shape; K=DEC(E); m=mask(strips(B[hit],hb[hit],4.5,False),p['x0'],p['z0'],k,w,h); ci=crown(T_IN,pb,True,w,h,k) if len(T_IN) else K*0; co=crown(T_OUT,pb,True,w,h,k) if len(T_OUT) else K*0; j,i,P=spots(m,p,k); tot[1]+=len(P); a0,a1=sky(s0,P),sky(s1,P); e=K[j,i]; z=np.abs(a1-a0)<.02; calib.append(np.c_[e[z],a0[z]])
        C=.95; r=np.where(a0>.18,e*np.clip(a1/np.maximum(a0,.02),.5,3.5),np.maximum(e,a1*C)); r=np.where(a1>a0+.02,np.maximum(e,np.minimum(r,np.maximum(a1*1.02,e))),np.where(a1<a0-.02,np.minimum(e,r),e)); K[j,i]=r; 
        if co.max()>0:
            th=nd.binary_dilation(co>.03,iterations=2); ot=crown(TNOW,pb,True,w,h,k,ck)>.06; ok=~th&~ot&(K>.45); g=nd.gaussian_filter(ok.astype(np.float32),5); v=nd.gaussian_filter(np.where(ok,K,0),5)/np.maximum(g,1e-4); K=np.where(th&~ot&(g>1e-3),np.maximum(K,v),K)
        K=K*(1-.38*ci); ed=(np.abs(K-DEC(E))>.004); amb[v0:v0+h,u0:u0+w,0]=np.where(ed,ENC(K),E).clip(0,255).round()
    c=np.concatenate(calib); print('  spots',tot,'sky seen against baked',[(round(x,1),round(float(np.median(c[(c[:,1]>x-.05)&(c[:,1]<x+.05),0])),2)) for x in(.2,.4,.6,.8,.95) if ((c[:,1]>x-.05)&(c[:,1]<x+.05)).any()],'%.0f s'%(time.time()-T0),flush=True)
    os.makedirs(f'{OUT}/{d}',exist_ok=True); PK=dict(quality=90,method=4) if d=='samarkand3' else dict(lossless=True,method=3); Image.fromarray(sun).save(f'{OUT}/{d}/l_sun.webp',**PK); Image.fromarray(amb).save(f'{OUT}/{d}/l_amb.webp',**PK)
    # the walls beside them
    wl=np.array(Image.open(f'{M}/{d}/l_wall.webp').convert('RGB')); H,WW=wl.shape[:2]; PP=[];UU=[];NN=[]
    for dd,i,k,ox,oy,oz,n,ni,u2 in json.load(open(WD+'/idx.json')):
        if dd!=d or not u2: continue
        r=np.fromfile(f'{WD}/{dd}_{i}.bin',np.uint8); V=np.frombuffer(r[:n*12].tobytes(),np.float32).reshape(-1,3)+np.array([ox,oy,oz]); U=np.frombuffer(r[n*48:n*56].tobytes(),np.float32).reshape(-1,2); X=np.frombuffer(r[n*56:].tobytes(),np.int32).reshape(-1,3); c=V[X].mean(1)
        if not len(X): continue
        ds,_=kt.query(c[:,[0,2]],distance_upper_bound=9.); q=ds<9.
        if q.any(): PP.append(V[X[q]]); UU.append(U[X[q]])
    PP=np.concatenate(PP); UU=np.concatenate(UU).astype(np.float64)*[WW,H]; N=np.cross(PP[:,1]-PP[:,0],PP[:,2]-PP[:,0]); ln=np.linalg.norm(N,axis=1); g=ln>1e-6; PP,UU,N=PP[g],UU[g],-N[g]/ln[g][:,None]
    who=np.full((H,WW),-1,np.int32); wb=np.zeros((H,WW,2),np.float32); raster(UU,WW,H,who,wb); j,i=np.nonzero(who>=0); t=who[j,i]; w1,w2=np.clip(wb[j,i],0,1).T; P=PP[t,0]*(1-w1-w2)[:,None]+PP[t,1]*w1[:,None]+PP[t,2]*w2[:,None]; n=N[t]; ds,_=kt.query(P[:,[0,2]]); q=ds<9; j,i,P,n=j[q],i[q],P[q],n[q]; Q=P+n*.05-O
    a,b=free(s0,Q,np.broadcast_to(SUN,Q.shape)),free(s1,Q,np.broadcast_to(SUN,Q.shape)); nl=np.clip(n@SUN,0,1); o=wl[j,i].astype(np.float32); z=a&b&(nl>.3); kf=1.; print('  sun on walls by slant',[(round(x,1),round(float(np.median(o[z&(np.abs(nl-x)<.05),0]))/255,2)) for x in(.3,.4,.5,.6,.7,.77) if (z&(np.abs(nl-x)<.05)).any()]); ch=(nl>.02)&(a!=b); v0_,v1_=sunv(s0,Q[ch]),sunv(s1,Q[ch]); f=1.; r=o[ch,0]/255; r=np.where(v1_>v0_,np.maximum(r,np.minimum(1,f*v1_)),np.minimum(r,f*v1_)); ss=wl[...,0].copy(); ss[j[ch],i[ch]]=(r*255).round()
    nr,_=kt.query(P[:,[0,2]]); q=np.nonzero(nr<5.5)[0]; a0,a1=sky(s0,Q[q],n[q]),sky(s1,Q[q],n[q]); e=DEC(o[q,1]); c=np.abs(a1-a0)>.02; r=np.where(a0>.1,e*np.clip(a1/np.maximum(a0,.02),.4,3.5),np.maximum(e,a1*.9)); r=np.where(a1>a0,np.maximum(e,np.minimum(r,np.maximum(e,a1*1.1))),np.minimum(e,r)); gg=wl[...,1].copy(); gg[j[q][c],i[q][c]]=ENC(r[c]).clip(0,255).round(); wl[...,0]=ss; wl[...,1]=gg
    Image.fromarray(wl).save(f'{OUT}/{d}/l_wall.webp',lossless=True,method=3); print('  wall spots',len(j),'sun factor',round(float(kf),3),'sun changed',int(ch.sum()),'sky changed',int(c.sum()),'%.0f s'%(time.time()-T0),flush=True)
# where the sun reaches, every 2 m
if 'samarkand' in ONLY and 'samarkand2' in ONLY:
    a=[np.asarray(Image.open(f'{OUT}/{d}/l_sun.webp').convert('RGB').getchannel('R').resize((1270,n),Image.BOX)) for d,n in(('samarkand',1090),('samarkand2',340))]; o=np.concatenate([a[0][:1050],a[1]]); w=np.frombuffer(zlib.decompress(open(M+'/samarkand/sun.dat','rb').read()),np.uint8).reshape(-1,1270); print('sun.dat',o.shape,w.shape,'changed spots',int((np.abs(o.astype(int)-w)>12).sum())); open(OUT+'/samarkand/sun.dat','wb').write(zlib.compress(o.tobytes(),9))
if 'samarkand3' in ONLY:                                    # (its own map: 1980 by 1680 spots from -3360, -4340)
    was=np.array(Image.open(M+'/samarkand3/l_sun.webp').convert('RGB'))[...,0].astype(np.float32); now=np.array(Image.open(OUT+'/samarkand3/l_sun.webp').convert('RGB'))[...,0].astype(np.float32); was,now=nd.uniform_filter(was,5),nd.uniform_filter(now,5); w=np.frombuffer(zlib.decompress(open(M+'/samarkand3/sun.dat','rb').read()),np.uint8).reshape(1680,1980).copy(); n=0
    for p in json.load(open(M+'/samarkand3/patches.json'))['pieces']:
        x0,z0,pw,ph=p['box']; i=np.arange(max(int((x0+3360)/2)+1,0),min(int((x0+pw+3360)/2)-1,1980)); j=np.arange(max(int((z0+4340)/2)+1,0),min(int((z0+ph+4340)/2)-1,1680))
        if not len(i) or not len(j): continue
        a=((i*2+1-3360-x0+p['u'])/.4).astype(int); b=((j*2+1-4340-z0+p['v'])/.4).astype(int); q=np.ix_(b,a); g=np.ix_(j,i); c=np.abs(now[q]-was[q])>12; w[g]=np.where(c,now[q],w[g]).round(); n+=int(c.sum())
    print('north sun.dat changed spots',n); open(OUT+'/samarkand3/sun.dat','wb').write(zlib.compress(w.tobytes(),9))
