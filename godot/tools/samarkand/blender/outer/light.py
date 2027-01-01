# trees of the rest of the city (where the heights of all that grows, measured from space, have a crown) and its light:
# outer_light R: up to how high above the ground a place lies in the shade (x 0.1 m), G: how open it is to the sky, B: how much
# of the ground there is in the sun (worked out twice as fine, so that the edges of shadows come out straight);
# outer_soft, half as fine: R how green it is, G the light of the street lamps
# usage: light.py plan.pkl OUTDIR CHM.npz
import sys,pickle,math,json,numpy as np,shapely,cv2,time,numba
from shapely import STRtree
T0=time.time(); W=sys.argv[2]; S='/tmp/claude-0/s/512271166213/scratchpad/'
def say(*a): print('%4.0f'%(time.time()-T0),*a,flush=True)
D=pickle.load(open(sys.argv[1],'rb')); NEW=D['NEW']; R=pickle.load(open(W+'/houses.pkl','rb'))['R']; rng=np.random.default_rng(5)
HX,HZ,HS,HN,HM=-4300.,-6400.,20.,321,451; H=np.fromfile(W+'/h.bin','f4').reshape(HM,HN)
X0,Z0=-4260.,-6250.; RS=1.25; NX,NZ=5072,7040
ho={k[0]:k[3] for r in R for k in r[4]}; gs=np.array([h['g'] for h in D['H']],object); ht=STRtree(gs)
def fill(img,gg,val,ss=1):
    for g,v in zip(gg,val):
        for q in getattr(g,'geoms',[g]):
            if q.geom_type=='Polygon' and not q.is_empty: cv2.fillPoly(img,[np.round((np.array(q.exterior.coords)-[X0,Z0])/RS*16-8).astype('i4')]+[np.round((np.array(h.coords)-[X0,Z0])/RS*16-8).astype('i4') for h in q.interiors],float(v),shift=4)
hh=np.zeros((NZ,NX),'f4'); o=np.argsort([ho.get(k,3.) for k in range(len(gs))]); fill(hh,gs[o],[ho.get(k,3.)+.9 for k in o])
for r in R:
    for c in r[3]: cv2.line(hh,(int((c[0]-X0)/RS),int((c[1]-Z0)/RS)),(int((c[2]-X0)/RS),int((c[3]-Z0)/RS)),2.3,1)
say('heights')
# ---- trees
q=np.load(sys.argv[3]); C=q['h'].astype('f4'); t=q['t']; pk=(C>=3.5)&(C==cv2.dilate(C,np.ones((5,5))))
j,i=np.nonzero(pk); X=t[2]+t[0]*(i+.5); Y=t[5]+t[4]*(j+.5); lon=X/6378137*180/np.pi; lat=np.degrees(2*np.arctan(np.exp(Y/6378137))-np.pi/2)
x=(lon-66.9660)*85707.86; z=(39.6530-lat)*110990; h=C[j,i]; p=shapely.points(x,z); shapely.prepare(NEW); k=shapely.contains(NEW,p); x,z,h,p=x[k],z[k],h[k],p[k]; say('crowns seen',len(x))
road=D['A'].buffer(1.3); shapely.prepare(road); k=~shapely.contains(road,p); d=ht.query_nearest(p[k],return_distance=True,all_matches=False); inn=np.ones(k.sum(),bool); inn[d[0][0]]=d[1]>1.3; k[np.nonzero(k)[0]]=inn
x,z,h=x[k],z[k],h[k]; o=np.argsort(-h); cell={}; keep=[]                                  # tall ones first; no crown inside another
for n in o:
    r=max(4.2,h[n]*.62); c=(int(x[n]//8),int(z[n]//8)); ok=True
    for a in range(-2,3):
        for b in range(-2,3):
            for m in cell.get((c[0]+a,c[1]+b),()):
                if (x[m]-x[n])**2+(z[m]-z[n])**2<max(r,h[m]*.55)**2: ok=False; break
            if not ok: break
        if not ok: break
    if ok: keep.append(n); cell.setdefault(c,[]).append(n)
x,z,h=x[keep],z[keep],h[keep]
# north of where that was measured: a tree in every third yard, and the green places
N0=-3990.; cen=np.array([g.centroid.coords[0] for g in gs]); idx=np.nonzero(cen[:,1]<N0)[0]; ex=[]
for n in idx:
    if rng.random()<.33:
        a=rng.uniform(0,2*np.pi); r=math.sqrt(gs[n].area)*.72+2.4; q_=(cen[n,0]+r*math.cos(a),cen[n,1]+r*math.sin(a)); pt=shapely.points(*q_)
        if shapely.contains(NEW,pt) and not shapely.contains(road,pt) and ht.query(pt,predicate='dwithin',distance=1.6).size==0: ex.append((*q_,rng.uniform(4.,8.)))
if ex: ex=np.array(ex); x=np.r_[x,ex[:,0]]; z=np.r_[z,ex[:,1]]; h=np.r_[h,ex[:,2]]
TALL=[20.6,19.1,23.4,13.0,14.2,15.9,10.6,9.0,6.4,5.7,21.2,5.3,15.3,13.8]; WIDEST=[11,10,12,9,10,11,6.4,5.4,4.6,4.5,2.4,1.5,7,6.4]; ROW=[0,1,2,3,4,5,9,10,11,12,13,14,15,16]
T=[]
for a,b,c in zip(x,z,h):
    r=rng.random()
    k=(8 if r<.45 else 9) if c<6.2 and r<.9 else (6 if r<.42 else 7 if r<.8 else 10 if r<.93 else 12) if c<12 else (10 if r<.5 else 0 if r<.65 else 1 if r<.8 else 6)
    s=np.clip(c/TALL[k],.5,1.25); w=s*rng.uniform(.88,1.06); T.append((k,a,b,rng.integers(16),w,s,rng.uniform(.15,.85),ROW[k]))
T=np.array(T,'f4')
import json as _j; from shapely.geometry import LineString as _L; _n=[]       # no trunk where the cars drive
for e in _j.load(open(W+'/net.json'))['edges']+_j.load(open(S+'sam4/gameD/bin/net.json'))['edges']:
    for o_ in e.get('lo',[0.]):
        g_=_L(np.array(e['p'],float).reshape(-1,2)); g_=g_ if abs(o_)<.05 else g_.offset_curve(-o_); _n+=[] if g_.is_empty else [g_]
_b=np.unique(shapely.STRtree(_n).query(shapely.points(T[:,1:3].astype('f8')),predicate='dwithin',distance=1.3)[0]); T=np.delete(T,_b,0); say('trees',len(T),'taken out of the lanes',len(_b)); 
# ---- shade
tr=np.zeros((NZ,NX),'f4')
for q_ in T:
    k=int(q_[0]); r=WIDEST[k]*q_[4]*.8; cv2.circle(tr,(int((q_[1]-X0)/RS),int((q_[2]-Z0)/RS)),max(1,int(round(r/RS))),float(TALL[k]*q_[5]*.93),-1)
gx=np.clip((X0+(np.arange(NX)+.5)*RS-HX)/HS,0,HN-1.001); gz=np.clip((Z0+(np.arange(NZ)+.5)*RS-HZ)/HS,0,HM-1.001); G=cv2.remap(H,np.broadcast_to(gx.astype('f4'),(NZ,NX)).copy(),np.broadcast_to(gz.astype('f4')[:,None],(NZ,NX)).copy(),cv2.INTER_LINEAR)
SUN=np.array([.6862,.6293,.3649])
@numba.njit(parallel=True,fastmath=True)
def shade(G,hh,tr,sx,sy,sz,rs,far):
    nz,nx=G.shape; out=np.zeros((nz,nx),np.float32); opn=np.zeros((nz,nx),np.float32); l=math.hypot(sx,sz); dx=sx/l; dz=sz/l; up=sy/l*rs
    for j in numba.prange(nz):
        for i in range(nx):
            g=G[j,i]; b=0.
            for s in range(1,far):
                a=i+dx*s; c=j+dz*s; ia=int(a); ic=int(c)
                if ia<0 or ic<0 or ia>=nx-1 or ic>=nz-1: break
                fa=a-ia; fc=c-ic
                t1=(hh[ic,ia]*(1-fa)+hh[ic,ia+1]*fa)*(1-fc)+(hh[ic+1,ia]*(1-fa)+hh[ic+1,ia+1]*fa)*fc
                t2=(tr[ic,ia]*(1-fa)+tr[ic,ia+1]*fa)*(1-fc)+(tr[ic+1,ia]*(1-fa)+tr[ic+1,ia+1]*fa)*fc
                v=max(t1,t2)+G[ic,ia]-g-s*up
                if v>b: b=v
            out[j,i]=b
            o=0.
            for k in range(8):
                ca=math.cos(k*.7853981+.2); sa=math.sin(k*.7853981+.2); m=0.
                for s in (1.2,2.6,5.,9.):
                    ia=int(i+ca*s+.5); ic=int(j+sa*s+.5)
                    if 0<=ia<nx and 0<=ic<nz:
                        v=(max(hh[ic,ia],tr[ic,ia]*.6)+G[ic,ia]-g)/(s*rs)
                        if v>m: m=v
                o+=1/math.sqrt(1+m*m)
            opn[j,i]=o/8
    return out,opn
a,b=shade(G,hh,tr,*SUN,RS,56); say('shade')
def fine(make,line=False):
    global RS
    o=np.zeros((NZ*2,NX*2),'f4'); RS=.625; make(o); RS=1.25; return o.astype('f2')
def houses_(o_):
    fill(o_,gs[o],[ho.get(k,3.)+.9 for k in o])
    for r in R:
        for c in r[3]: cv2.line(o_,(int((c[0]-X0)/RS),int((c[1]-Z0)/RS)),(int((c[2]-X0)/RS),int((c[3]-Z0)/RS)),2.3,1)
def trees_(o_):
    for q_ in T:
        k=int(q_[0]); r=WIDEST[k]*q_[4]*.8; n=5; v=float(TALL[k]*q_[5]*.93); ph=q_[3]
        for m in range(n): a_=ph+m*2.4; cv2.circle(o_,(int((q_[1]-X0+math.cos(a_)*r*.42)/RS),int((q_[2]-Z0+math.sin(a_)*r*.42)/RS)),max(1,int(round(r*.56/RS))),v*(.82+.18*((m*.37)%1)),-1)
ord_=o; o=np.argsort([ho.get(k,3.) for k in range(len(gs))]); hf=fine(houses_); tf=fine(trees_)
@numba.njit(parallel=True,fastmath=True)
def lit(G,hf,tf,sx,sy,sz,rs):
    nz,nx=hf.shape; out=np.zeros((nz//2,nx//2),np.float32); l=math.hypot(sx,sz); dx=sx/l/rs; dz=sz/l/rs; up=sy/l
    for J in numba.prange(nz//2):
        for I in range(nx//2):
            t=0.
            for k in range(4):
                i=I*2+(k&1); j=J*2+(k>>1); u=max(0.,min(G.shape[1]-1.01,i*.5-.25)); v=max(0.,min(G.shape[0]-1.01,j*.5-.25)); iu=int(u); iv=int(v); u-=iu; v-=iv
                g=(G[iv,iu]*(1-u)+G[iv,iu+1]*u)*(1-v)+(G[iv+1,iu]*(1-u)+G[iv+1,iu+1]*u)*v; d=.5; w=1.
                while d<62.:
                    ia=int(i+.5+dx*d); ic=int(j+.5+dz*d)
                    if ia<0 or ic<0 or ia>=nx or ic>=nz: break
                    y=g+d*up-G[ic>>1,ia>>1]
                    if y>25.: break
                    if hf[ic,ia]>y: w=0.; break
                    c=tf[ic,ia]
                    if c>y and y>c*.30: w=min(w,.14)
                    d+=.5 if d<16. else 1.
                t+=w
            out[J,I]=t*.25
    return out
su=lit(G,hf.astype('f4'),tf.astype('f4'),*SUN,.625); del hf,tf; o=ord_; say('sunny ground',su.mean().round(3))
b=cv2.GaussianBlur(b,(0,0),.8); tr_=tr>0; b=np.where(tr_&(hh<.1),b*.72,b)
# ---- how green: the picture from above, where there is one
t_=np.load(S+'size/esri_t.npy'); M=np.load(S+'size/esri_m.npy',mmap_mode='r'); ix=((X0+(np.arange(NX)+.5)*RS)*t_[2]+t_[0]).astype('f4'); iz=((Z0+(np.arange(NZ)+.5)*RS)*t_[3]+t_[1]).astype('f4'); gr=np.full((NZ,NX),.35,'f4')
for j0 in range(0,NZ,512):
    y0,y1=iz[j0],iz[min(NZ,j0+512)-1]; a0,a1=int(max(0,y0-4)),int(min(M.shape[0],y1+5))
    if a1-a0<10: continue
    m=cv2.GaussianBlur(np.asarray(M[a0:a1]),(0,0),1.6).astype('f4'); mm=cv2.remap(m,np.broadcast_to(ix,(min(512,NZ-j0),NX)).copy(),np.broadcast_to((iz[j0:j0+512]-a0)[:,None],(min(512,NZ-j0),NX)).copy(),cv2.INTER_LINEAR,borderValue=(-1,-1,-1)); ok=mm[...,0]>=0
    q_=mm.mean(-1)+12; g=(mm[...,1]-.5*(mm[...,0]+mm[...,2]))/q_; v=np.maximum(np.clip(((mm[...,1]-mm[...,2])/q_+.015)/.085,0,1),np.clip((g-.12)/.1,0,1)); gr[j0:j0+512]=np.where(ok&(mm.sum(-1)>3),v,gr[j0:j0+512])      # (yellowish earth is not grass: green must be more than red, or the blue very low as in yellow leaves)
say('green',gr.mean().round(3)); im=np.stack([su*255,np.clip(b,0,1)*255,np.clip(a*10,0,255)],-1).round().astype('u1')   # (b g r for cv2)
# street lamps: what reaches the ground under each
po=np.concatenate(list(pickle.load(open(W+'/poles.pkl','rb')).values())); la=np.zeros((NZ,NX),'f4')
for kind,px,_,pz,yaw in po:
    arm,hgt,pw=(2.3,9.2,1.) if kind==0 else (1.2,7.3,.62); px+=arm*math.cos(yaw); pz+=arm*math.sin(yaw); ci,cj=(px-X0)/RS,(pz-Z0)/RS; r=int(26/RS); i0,i1,j0,j1=max(0,int(ci)-r),min(NX,int(ci)+r),max(0,int(cj)-r),min(NZ,int(cj)+r); gx_,gy_=np.meshgrid(np.arange(i0,i1)+.5-ci,np.arange(j0,j1)+.5-cj); d2=(gx_**2+gy_**2)*RS*RS; la[j0:j1,i0:i1]+=pw*(hgt*hgt/(d2+hgt*hgt))**1.9
soft=np.dstack([0*gr,np.clip(la,0,1),gr])*255; soft=cv2.resize(soft,(NX//2,NZ//2),interpolation=cv2.INTER_AREA).round().astype('u1'); cv2.imwrite(W+'/outer_soft.png',soft)
new=np.zeros((NZ,NX),'u1'); fill(new,[NEW.buffer(40)],[1]); im[new==0]=(255,255,0)
cv2.imwrite(W+'/outer_light.png',im); T.tofile(W+'/trees.bin'); hh.astype('f2').tofile(W+'/hh.bin'); tr.astype('f2').tofile(W+'/tr.bin'); say('saved',(a>.3).mean().round(3))
