# make.py GEO_DIR ROCKS_DIR OUT_DIR : the Blender mountain (v119..v139) set down on the plain north of the city.
# GEO_DIR: geo.json, geo.bin (its shapes as they were, tools/pass/dump.gd); ROCKS_DIR: cliffs_inst.npz (how each rock is turned).
# Takes away what lies under the plain, lays a skirt of foothills round it that runs out into the fields, and writes
# geo.json + geo.bin for tools/pass/build.gd, and the heights for the moving shade (heights.py reads top.npz).
import sys,json,math,numpy as np
from scipy.interpolate import LinearNDInterpolator,NearestNDInterpolator
from scipy import ndimage as nd
GEO,ROCKS,OUT=sys.argv[1:4]
AT=np.array([-1429.75,-10.1,-7424.7]); PLAIN=-66.3-AT[1]                 # where its own zero stands in the city's world; the plain as it sees it
H=json.load(open(GEO+'/geo.json')); B=np.memmap(GEO+'/geo.bin',np.uint8,'r')
def arr(h,k):
    if k not in h: return None
    a,n=h[k]; x=np.frombuffer(B[a:a+n].tobytes(),np.int32 if k=='i' else np.float32)
    return x.reshape(-1,3).copy() if k=='i' else x.reshape(-1,{'v':3,'n':3,'c':4,'u':2,'u2':2}[k]).copy()
def snoise(x,z,s,seed):                                                   # smooth noise, -1..1
    r=np.random.default_rng(seed).uniform(-1,1,(64,64)).astype('f4'); r=nd.zoom(r,8,order=3,mode='grid-wrap'); return nd.map_coordinates(r,[(z/s*8)%512,(x/s*8)%512],order=1,mode='grid-wrap')
parts=[]
quat=None
def quats():
    """for every rock: the two numbers it was given for the old sun -> how it is turned (x, y, z, w; game axes -> the rock's own)"""
    M=np.load(ROCKS+'/cliffs_inst.npz')['M']; SUN=np.load(ROCKS+'/small.npz')['SUN']; key=[];Q=[];F=[]
    from scipy.spatial.transform import Rotation as R
    for m in M:
        a=m[:3,:3]; i=np.linalg.inv(a); lo=i@SUN; lo/=np.abs(lo).sum(); oc=lo[:2] if lo[2]>=0 else (1-np.abs(lo[[1,0]]))*np.where(lo[:2]>=0,1,-1)
        s=np.linalg.norm(i,axis=1); assert np.ptp(s)/s.mean()<0.02,s; f=np.linalg.det(a)<0; F.append(float(f)); i=np.diag([-1. if f else 1.,1,1])@i
        g=np.array([[1,0,0],[0,0,-1],[0,1,0]],float)                      # game axes -> Blender's
        q=R.from_matrix(i/s.mean()@g).as_quat(); key.append(oc*0.5+0.5); Q.append(q*(1 if q[3]>=0 else -1))
    return np.array(key),np.array(Q),np.array(F)
KEY,Q,F=quats(); miss=0
for h in H:
    k=h['kind']
    if k in('valley','far'): continue
    v,n,c,u,u2,i=[arr(h,q) for q in('v','n','c','u','u2','i')]
    if i is None: i=np.arange(len(v)).reshape(-1,3)
    if k in('mountain','foot','drop','cliff','boulder'):
        i=i[(v[i][:,:,1]>PLAIN-1.2).any(1)]
        if not len(i): continue
        used,inv=np.unique(i,return_inverse=True); i=inv.reshape(-1,3).astype(np.int32); v,n,c,u,u2=[None if a is None else a[used] for a in(v,n,c,u,u2)]
    p=dict(name=h['name'],kind=k,cells=h['cells'],share=h['share'],v=v,n=n,c=c,u=u,u2=u2,i=i,q=None)
    if k=='cliff':
        d=((u2[:,None]-KEY[None])**2).sum(2); j=d.argmin(1); bad=(d.min(1)>4e-5)|(np.abs(u2-0.5).max(1)<1e-4); miss+=bad.sum(); p['q']=np.where(bad[:,None],0,Q[j]).astype('f4'); p['u2']=None; p['c'][:,2]=np.where(bad,.5,F[j])           # (1: a rock used mirrored, .5: a plain back, lit by its own face below)
    parts.append(p)
print('parts',len(parts),'corners of rocks without a turn (their backs)',miss)
import numba as nb
@nb.njit(cache=True)
def raster(P,W,H,Z):
    for i in range(0,len(P),3):
        a,b,c=P[i],P[i+1],P[i+2]
        x0=max(int(math.floor(min(a[0],b[0],c[0]))),0); x1=min(int(math.ceil(max(a[0],b[0],c[0]))),W-1); y0=max(int(math.floor(min(a[1],b[1],c[1]))),0); y1=min(int(math.ceil(max(a[1],b[1],c[1]))),H-1)
        d=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0])
        if abs(d)<1e-9: continue
        for y in range(y0,y1+1):
            for x in range(x0,x1+1):
                px,py=x+.5,y+.5; w1=((px-a[0])*(c[1]-a[1])-(py-a[1])*(c[0]-a[0]))/d; w2=((b[0]-a[0])*(py-a[1])-(b[1]-a[1])*(px-a[0]))/d
                if w1>=-1e-6 and w2>=-1e-6 and w1+w2<=1+1e-6:
                    z=a[2]+(b[2]-a[2])*w1+(c[2]-a[2])*w2
                    if z>Z[y,x]: Z[y,x]=z
# ---- the skirt: on a net of 10 m. The mountain comes out of the plain where its slopes cross it; round it lie loose stone and
# earth, then low hills that run out into the fields. Where its own picture was cut off straight its edge is carried on.
I=[(-420,230,-150,660),(-160,270,645,1125)]
P=np.concatenate([arr(h,'v') for h in H if h['kind'] in('mountain','foot')]); O=np.concatenate([arr(h,'v') for h in H if h['kind'] in('mountain','foot','drop','ledge','spur')])
S=10.; X0,X1,Z0,Z1=-420-340,270+440,-150-340,1125+60; gx=np.arange(X0,X1+1,S); gz=np.arange(Z0,Z1+1,S); xx,zz=np.meshgrid(gx,gz)
out=lambda r:np.hypot(np.maximum(np.maximum(r[0]-xx,xx-r[1]),0),np.maximum(np.maximum(r[2]-zz,zz-r[3]),0))
d=np.minimum(out(I[0]),out(I[1]))
near=NearestNDInterpolator(P[:,[0,2]],P[:,1]); lin=LinearNDInterpolator(P[:,[0,2]],P[:,1])
# how high its own ground stands at every spot, where there is any (its picture has gaps)
q_=5; Zo=np.full((xx.shape[0]*q_,xx.shape[1]*q_),-999.); T_=np.concatenate([p['v'][p['i']].reshape(-1,3) for p in parts if p['kind'] in('mountain','foot','drop','ledge','spur')]); raster(np.c_[(T_[:,0]-X0)/S*q_+q_/2,(T_[:,2]-Z0)/S*q_+q_/2,T_[:,1]].astype('f8'),Zo.shape[1],Zo.shape[0],Zo)
Zo=Zo.reshape(xx.shape[0],q_,xx.shape[1],q_).transpose(0,2,1,3).reshape(xx.shape+(q_*q_,)); full=(Zo>-900).mean(2)>0.9; top=np.where(full,Zo.max(2),-200.)
own=top>PLAIN+0.4; D=nd.distance_transform_edt(~own)*S                     # metres from what shows of the mountain
ex=np.clip(xx,*I[0][:2]); ez=np.clip(zz,*I[0][2:]); fx=np.clip(xx,*I[1][:2]); fz=np.clip(zz,*I[1][2:]); w=out(I[1])<out(I[0]); cx=np.where(w,fx,ex); cz=np.where(w,fz,ez)
E0=np.maximum(np.where(d>0,near(cx,cz),np.where(own,top,PLAIN)),PLAIN)-PLAIN; lev=[E0]+[nd.gaussian_filter(E0,q) for q in(1.5,3,6,10)]; at=np.interp(d,[0,20,50,100,170],[0,1,2,3,4]); lo_=np.floor(at).astype(int).clip(0,3); fr=at-lo_; stack=np.stack(lev)
take=lambda q:np.take_along_axis(stack,q[None],0)[0]
carry=(take(lo_)*(1-fr)+take(lo_+1)*fr)*(1-np.clip(d/230,0,1))**2*(d>0)
n01=lambda s_,q:np.clip(snoise(xx,zz,s_,q)*0.5+0.5,0,1)
ring=np.clip(D/60,0,1)*np.clip((400-D)/230,0,1); ring=ring*ring*(3-2*ring)
hills=ring*(13*n01(230,1)**1.6+4.5*n01(95,2)+1.2*n01(38,3))
scree_=6.5*np.exp(-D/13)*(0.55+0.9*n01(60,4))
h=np.maximum(carry,hills+scree_); h=nd.gaussian_filter(h,0.6)
h*=np.clip((1090-zz)/130,0,1)                                            # (the town's own ground begins there)
LINE=np.concatenate([arr(q,'v') for q in H if q['kind'] in('spur','ledge')]); road=np.full(xx.shape,9e9); np.minimum.at(road,(np.round((LINE[:,2]-Z0)/S).astype(int),np.round((LINE[:,0]-X0)/S).astype(int)),0.); rd=nd.distance_transform_edt(road>1)*S
Y=PLAIN+h; rim=(D>395)|(zz>1085); Y[h<0.12]=PLAIN+0.12; Y[rim]=PLAIN-1.5
Y=np.where(rd<28,np.minimum(Y,top-0.8),Y); inn=nd.distance_transform_edt(own)*S; Y=np.where(own&(inn>12),np.minimum(Y,top-1.0),Y)
keep=(D>0)&(D<400); keep=nd.binary_dilation(keep,iterations=1); nz_,nx_=Y.shape; id_=np.arange(nz_*nx_).reshape(nz_,nx_)
gy,gxx=np.gradient(Y,S); N=np.dstack([-gxx,np.ones_like(Y),-gy]); N/=np.linalg.norm(N,axis=2,keepdims=True)
# its colour: that of the mountain's edge near it, further out dry grass (the shader lays the grain over it)
from PIL import Image; Image.MAX_IMAGE_PIXELS=None
def look(tex,K):
    im=np.asarray(Image.open(tex).convert('RGB').resize((416,512) if 'mountain' in tex else (256,288),Image.BOX)).astype('f4')/255; vs=np.concatenate([arr(h,'v') for h in H if h['kind']==K]); us=np.concatenate([arr(h,'u') for h in H if h['kind']==K]); return vs,im[np.clip((us[:,1]*im.shape[0]).astype(int),0,im.shape[0]-1),np.clip((us[:,0]*im.shape[1]).astype(int),0,im.shape[1]-1)]
MT=sys.argv[4]; a,b=look(MT+'/mountain.webp','mountain'),look(MT+'/foot.webp','foot'); pv=np.concatenate([a[0],b[0]]); pc=np.concatenate([a[1],b[1]]); nc=NearestNDInterpolator(pv[:,[0,2]],pc)
C=nc(cx,cz); C=np.dstack([nd.gaussian_filter(C[...,q],2.0) for q in range(3)]); gone=np.clip((D-20)/75,0,1); col=np.dstack([C,1-gone])
q=(keep[:-1,:-1]|keep[1:,1:]|keep[1:,:-1]|keep[:-1,1:])&~(rim[:-1,:-1]&rim[1:,1:]&rim[1:,:-1]&rim[:-1,1:])
jj,ii=np.nonzero(q); A,Bq,Cq,D=id_[jj,ii],id_[jj,ii+1],id_[jj+1,ii],id_[jj+1,ii+1]; T=np.concatenate([np.stack([A,Bq,D],1),np.stack([A,D,Cq],1)]); cell=np.concatenate([(jj//40)*4+ii//40]*2)
V=np.stack([xx,Y,zz],2).reshape(-1,3); N=N.reshape(-1,3); col=col.reshape(-1,4)
ALL=sorted({c for h in H for c in h['cells']})
for c in np.unique(cell):
    t=T[cell==c]; us,inv=np.unique(t,return_inverse=True); parts.append(dict(name='skirt_%d'%c,kind='skirt',cells=ALL,share=[],v=V[us],n=N[us],c=col[us],u=None,u2=None,i=inv.reshape(-1,3),q=None))
print('skirt',len(T),'triangles, up to',round(float(h.max()),1),'m')
# ---- what one stands on and bumps into
hard=np.concatenate([p['v'][p['i']].reshape(-1,3) for p in parts if p['kind'] in('mountain','foot','drop','skirt')]).astype('<f4'); hard.tofile(OUT+'/hard.dat'); print('hard',len(hard)//3)
# ---- how high everything stands, half a metre by half a metre (for the moving shade)
lo=np.array([AT[0]+X0,AT[2]-170]); W,Hh=int((X1-X0)*2),int((1290)*2); Zt=np.full((Hh,W),-999.)
for p in parts:
    if p['kind'] in('plant','bush','sign','post'): continue
    v=p['v'][p['i']].reshape(-1,3)+AT; raster(np.c_[(v[:,0]-lo[0])*2,(v[:,2]-lo[1])*2,v[:,1]].astype('f8'),W,Hh,Zt)
np.savez_compressed(OUT+'/top.npz',z=Zt.astype('f4'),lo=lo); print('top',Zt.shape,Zt[Zt>-900].min().round(1),Zt.max().round(1))
# ---- the mountain's shade on its skirt, and how much of the sky is seen from there
SUN=np.array([0.6862,0.6293,0.3649]); Zc=np.maximum(Zt,PLAIN+AT[1]); Z4=nd.maximum_filter(Zc,5)[::4,::4]
def see(v,n):
    p=v+AT; u=lambda x,z:nd.map_coordinates(Z4,[(z-lo[1])*.5,(x-lo[0])*.5],order=1,mode='nearest'); clear=np.ones(len(p)); f=math.hypot(SUN[0],SUN[2])
    for t in np.arange(5,190,2.5): clear=np.minimum(clear,np.clip((p[:,1]+1.2+t*SUN[1]/f-u(p[:,0]+SUN[0]/f*t,p[:,2]+SUN[2]/f*t))/2.5+.5,0,1))
    sky=np.zeros(len(p))
    for a in np.arange(16)*math.pi/8:
        h=np.zeros(len(p))
        for t in(4,8,14,22,34,50,75,110,160): h=np.maximum(h,(u(p[:,0]+math.cos(a)*t,p[:,2]+math.sin(a)*t)-p[:,1]-.6)/t)
        sky+=1-np.sin(np.arctan(h))**2
    return np.c_[clear,sky/16]
for p in parts:
    if p['kind']=='skirt': p['u']=see(p['v'],p['n'])
    if p['kind']=='cliff':
        b=p['c'][:,2]==.5
        if b.any(): p['c'][b,3]=see(p['v'][b]+p['n'][b]*1.0,None)[:,0]
# ---- write
f=open(OUT+'/geo.bin','wb'); G=[]
for p in parts:
    g=dict(name=p['name'],kind=p['kind'],cells=p['cells'],share=p['share'])
    for k,t in(('v','<f4'),('n','<f4'),('c','<f4'),('u','<f4'),('u2','<f4'),('q','<f4'),('i','<i4')):
        if p[k] is not None: b=np.ascontiguousarray(p[k],t).tobytes(); g[k]=[f.tell(),len(b)]; f.write(b)
    G.append(g)
json.dump(dict(at=AT.tolist(),parts=G),open(OUT+'/geo.json','w')); print('wrote',f.tell()/1e6,'MB; triangles',{k:sum(len(p['i']) for p in parts if p['kind']==k) for k in sorted({p['kind'] for p in parts})})
