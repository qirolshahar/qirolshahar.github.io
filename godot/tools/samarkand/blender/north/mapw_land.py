# the lie of the land along the corridor to the station (as map_land.py), joined to the city's own at its north border -> hs/land.json
import json,sys,numpy as np,rasterio,shapely
from shapely.geometry import Polygon,LineString,Point
from shapely.ops import unary_union
from scipy.ndimage import map_coordinates,gaussian_filter,zoom
S='/tmp/claude-0/s/512271166213/scratchpad/'; K=float(sys.argv[1]) if len(sys.argv)>1 else 1.5
L=json.load(open(S+'sam4/out/layout.json')); G0=json.load(open(S+'sam2/out/layout2.json'))['land']; st=20; gx,gz=-3500,-3860; nx,nz=183,149; OH=np.array(G0['h'])
f=4; q=st/f; X,Z=np.meshgrid(gx+np.arange((nx-1)*f+1)*q,gz+np.arange((nz-1)*f+1)*q)
z=np.load(S+'sam4/dem/gedtm.npz'); t=rasterio.Affine(*z['t']); c,r=~t*(66.9660+X/85707.86,39.6530-Z/110990); D=map_coordinates(z['a']*.1,[r-.5,c-.5],order=1,mode='nearest')
rr=rasterio.open(S+'hs/dem/cop.tif'); A=rr.read(1); c,r=~rr.transform*(66.9660+X/85707.86,39.6530-Z/110990); C=map_coordinates(A,[r-.5,c-.5],order=1)
B=json.load(open(S+'sam4/hs/bld.json'))+json.load(open(S+'hs/bld.json')); bu=unary_union([Polygon(b['p'][0]).buffer(4) for b in B]); shapely.prepare(bu); pts=shapely.points(X,Z); inb=shapely.contains_properly(bu,pts)
rd=unary_union([LineString(a['p']).buffer(a['w']/2+3) for a in L['roads'] if a['kind']!='service']); shapely.prepare(rd); inr=shapely.contains_properly(rd,pts)
W=np.where(inr,1.0,np.where(inb,.03,.30)); V=.6*D+.4*C
# roofs and crowns stand above the ground: points higher than their neighbourhood count less
for it in range(4):
    s=22/q; M=gaussian_filter(V*W,s)/gaussian_filter(W,s); e=V-M; W2=W*np.where(e>0,np.exp(-(e/1.1)**2),1.0); M=gaussian_filter(V*W2,s)/gaussian_filter(W2,s); W=np.maximum(W2,1e-3)
def fine(s,w): return gaussian_filter(V*w,s/q)/gaussian_filter(w,s/q)
N=fine(26,W)
# the streets were graded by engineers: along each one the height runs evenly, across it lies level
from scipy.ndimage import gaussian_filter1d
KN={'primary':(42,3.),'secondary':(36,2.4),'tertiary':(32,2.),'unclassified':(26,1.4),'residential':(22,1.),'living_street':(20,.8),'pedestrian':(20,.8)}
smp=lambda x,z:map_coordinates(N,[(z-gz)/q,(x-gx)/q],order=1,mode='nearest'); num=np.zeros_like(N); den=np.zeros_like(N)
from shapely.ops import linemerge
grp={}
for a in L['roads']:
    if a['kind'] in KN and len(a['p'])>1: grp.setdefault((a['kind'],a['name'] or a['id']),[]).append(a)
for (k,_),v in grp.items():
    m=linemerge([LineString(a['p']) for a in v]); w=max(a['w'] for a in v); sg,imp=KN[k]
    for l in ([m] if m.geom_type=='LineString' else m.geoms):
        n=max(2,int(l.length/4)+1); u=np.linspace(0,l.length,n); p=np.array([l.interpolate(d).coords[0] for d in u]); h=smp(p[:,0],p[:,1]); e=smp(p[:,0],p[:,1])
        h=gaussian_filter1d(h,sg/max(l.length/(n-1),.5),mode='nearest') if n>4 else h; t=np.clip(np.minimum(u,l.length-u)/30,0,1); h=e*(1-t)+h*t      # the ends keep the height of the crossing
        R=w/2+20
        for (x,zz),y in zip(p,h):
            i0,i1=max(0,int((x-R-gx)/q)),min(N.shape[1],int((x+R-gx)/q)+2); j0,j1=max(0,int((zz-R-gz)/q)),min(N.shape[0],int((zz+R-gz)/q)+2)
            if i0>=i1 or j0>=j1: continue
            d=np.hypot(X[j0:j1,i0:i1]-x,Z[j0:j1,i0:i1]-zz); a=np.clip((R-d)/(R-w/2-3),0,1); a=imp*(a*a*(3-2*a))**2; num[j0:j1,i0:i1]+=a*y; den[j0:j1,i0:i1]+=a
g1=np.clip(den/2.2,0,1); N=np.where(den>1e-6,N*(1-g1)+num/np.maximum(den,1e-6)*g1,N); N=gaussian_filter(N,7/q)
N=(N-720.42)*K
H=N[::f,::f].copy(); xs=gx+np.arange(nx)*st; zs=gz+np.arange(nz)*st
j0=int((-980-G0['z0'])/20); i0=int((gx-G0['x0'])/20); city=np.array([[OH[int((z-G0['z0'])/20),int(np.clip((x-G0['x0'])/20,0,OH.shape[1]-1))] if z>=G0['z0'] else np.nan for x in xs] for z in zs])
b=np.array([OH[j0,int(np.clip((x-G0['x0'])/20,0,OH.shape[1]-1))] for x in xs]); k=int((-980-gz)/20); off=b-H[k]; print('at the border: city',b[159:173].round(1),'new',H[k][159:173].round(1))
for j,z in enumerate(zs):
    if z>=-980: H[j]=city[j]
    else: t=np.clip(1-(-980-z)/190,0,1); H[j]+=off*t*t*(3-2*t)
# the two great streets were built on banks and in cuttings: nowhere steeper than 8 in the hundred, level at the crossings with the tunnels
from scipy.interpolate import RegularGridInterpolator as RI
def lines(n,ok): return [LineString(r['p']) for r in L['roads'] if r['name'].startswith(n) and r['kind']=='primary' and ok(r)]
def axis(ls,pts):
    u=unary_union(ls); out=[]
    for a,b in zip(pts[:-1],pts[1:]):
        a,b=np.array(a,float),np.array(b,float); d=(b-a)/np.hypot(*(b-a)); m=np.array([-d[1],d[0]]); n=max(1,int(np.hypot(*(b-a))/8))
        for k in range(n):
            q=a+(b-a)*k/n; c=LineString([q-m*70,q+m*70]).intersection(u); c=[g for g in (c.geoms if hasattr(c,'geoms') else [c]) if not g.is_empty]
            if c: v=np.array([g.centroid.coords[0] for g in c]); out.append(v.mean(0) if len(c)>1 else v[0])
            else: out.append(q)
    out=np.array(out); return np.stack([gaussian_filter1d(out[:,0],3,mode='nearest'),gaussian_filter1d(out[:,1],3,mode='nearest')],1)
BO=axis(lines("Bo'stonsaroy",lambda r:1)+lines("Ibn Sino",lambda r:1),[(-180,-984),(-178,-1090),(-192,-1500),(-195,-1800),(-182,-1862),(-160,-1945)])
RU=axis(lines("Rudakiy",lambda r:1),[(-16,-1845),(-190,-1866),(-300,-1885),(-400,-1920),(-533,-1997),(-814,-2205),(-1100,-2365),(-1500,-2530),(-2102,-2776),(-2230,-2856),(-2354,-2930),(-2626,-3082),(-2853,-3150),(-3000,-3180),(-3190,-3232)])
np.save(S+'sam4/out/axis_bo.npy',BO); np.save(S+'sam4/out/axis_ru.npy',RU)
G=RI((zs,xs),H); fz=4; Xf,Zf=np.meshgrid(np.arange(gx,gx+(nx-1)*20+.1,20/fz),np.arange(gz,gz+(nz-1)*20+.1,20/fz)); F=G(np.stack([Zf,Xf],-1)); num=np.zeros_like(F); den=np.zeros_like(F)+1e-9; kp=np.zeros_like(F)
def grade(A,name,flat_at,G_=.08):
    d=np.r_[0,np.cumsum(np.hypot(*np.diff(A,axis=0).T))]; h=G(A[:,::-1]); up=np.array([(h-G_*np.abs(d-q)).max() for q in d]); dn=np.array([(h+G_*np.abs(d-q)).min() for q in d]); g=.7*up+.3*dn; g=gaussian_filter1d(g,4,mode='nearest')
    if name=='bo': g=np.clip(g,h[0]-.085*d,h[0]+.085*d)                     # it begins where the city ends
    for c,w,lv in flat_at:                                   # level over the tunnels
        q=np.hypot(A[:,0]-c[0],A[:,1]-c[1]); t=np.clip((w+70-q)/70,0,1); t=t*t*(3-2*t); g=g*(1-t)+lv*t
    print(name,'length',round(d[-1]),'heights',g[::12].round(1).tolist(),'steepest %',round(float(np.abs(np.diff(g)/np.diff(d)).max()*100),1)); return g
X1=(-190,-1864); X2=(-2229,-2864); l1=float(G([X1[::-1]])[0]); l2=float(G([X2[::-1]])[0]); print('crossings',round(l1,2),round(l2,2)); FL=[(X1,62,l1),(X2,62,l2)]
for A,n in((BO,'bo'),(RU,'ru')):
    g=grade(A,n,FL)
    for (x,z),y in zip(A,g):
        R=95; i0,i1=max(0,int((x-R-gx)/5)),min(F.shape[1],int((x+R-gx)/5)+2); j0,j1=max(0,int((z-R-gz)/5)),min(F.shape[0],int((z+R-gz)/5)+2); r=np.hypot(Xf[j0:j1,i0:i1]-x,Zf[j0:j1,i0:i1]-z); a=np.exp(-(r/16)**2)+1e-7*np.clip((R-r)/R,0,1); num[j0:j1,i0:i1]+=a*y; den[j0:j1,i0:i1]+=a; kp[j0:j1,i0:i1]=np.maximum(kp[j0:j1,i0:i1],np.clip((R-r)/(R-24),0,1))
k_=kp*kp*(3-2*kp); F=F*(1-k_)+num/den*k_; j=int((-980-gz)/5); F[j:]=G(np.stack([Zf,Xf],-1))[j:]; H=F[::fz,::fz].copy()
s=np.hypot(*np.gradient(H,20))*100; A_=(lambda _q:Polygon(_q['area'],_q.get('holes',[])))(json.load(open(S+'sam4/out/area.json'))); m=np.array([[A_.contains(Point(x,z)) for x in xs] for z in zs]); print('slopes in the corridor %: mean',s[m].mean().round(1),'p90',np.percentile(s[m],90).round(1),'p99',np.percentile(s[m],99).round(1),'max',s[m].max().round(1))
json.dump({'x0':gx,'z0':gz,'step':st,'h':[[round(float(v),2) for v in a] for a in H]},open(S+'sam4/hs/land.json','w'))
