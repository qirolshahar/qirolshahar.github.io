# the lie of the land from measured bare-ground heights (GEDTM 30 m, checked with Copernicus GLO-30): what lies under houses is
# left out (there the satellite saw roofs), so that ravines and slopes keep their real steepness. -> hs/land.json
import json,sys,numpy as np,rasterio,shapely
from shapely.geometry import Polygon,LineString,Point
from shapely.ops import unary_union
from scipy.ndimage import map_coordinates,gaussian_filter,zoom
S='/tmp/claude-0/s/512271166213/scratchpad/'; K=float(sys.argv[1]) if len(sys.argv)>1 else 1.5
L=json.load(open(S+'sam/out/layout2.json')); G0=L['land']; L['roads']=L['roads']+[r for r in json.load(open(S+'sam2/out/layout.json'))['roads'] if r['id'] not in {q['id'] for q in L['roads']}]; gx,gz,st=G0['x0'],G0['z0'],G0['step']; old=np.array(G0['h']); n0=old.shape[0]; old=np.pad(old,((0,50),(0,0)),mode='edge'); nz,nx=old.shape
f=4; q=st/f; X,Z=np.meshgrid(gx+np.arange((nx-1)*f+1)*q,gz+np.arange((nz-1)*f+1)*q)
z=np.load(S+'sam2/dem/gedtm.npz'); t=rasterio.Affine(*z['t']); c,r=~t*(66.9660+X/85707.86,39.6530-Z/110990); D=map_coordinates(z['a']*.1,[r-.5,c-.5],order=1,mode='nearest')
rr=rasterio.open(S+'hs/dem/cop.tif'); A=rr.read(1); c,r=~rr.transform*(66.9660+X/85707.86,39.6530-Z/110990); C=map_coordinates(A,[r-.5,c-.5],order=1)
B=json.load(open(S+'hs/bld.json'))+json.load(open(S+'sam2/hs/bld.json')); bu=unary_union([Polygon(b['p'][0]).buffer(4) for b in B]); shapely.prepare(bu); pts=shapely.points(X,Z); inb=shapely.contains_properly(bu,pts)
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
ref=N[int((280-gz)/q),int((-90-gx)/q)]; N=(N-ref)*K
H=N[::f,::f]; m=(X[::f,::f]>-1200)&(X[::f,::f]<1340)&(Z[::f,::f]>1120)&(Z[::f,::f]<1800)
def info(n,h):
    a,b=np.gradient(h,st); s=np.hypot(a,b)*100; print(f'{n:10s} {h[m].min():.1f}..{h[m].max():.1f}  slope% mean {s[m].mean():.1f} p90 {np.percentile(s[m],90):.1f} p99 {np.percentile(s[m],99):.1f} max {s[m].max():.1f}')
info('old',old); info('new',H)
z_=gz+np.arange(nz)*st; e_=H-old; q_=(z_>=1100)&(z_<=1240); print('new minus the city\'s own, 1100..1240:',[(int(a),round(float(np.abs(e_[i,70:198]).mean()),2),round(float(np.abs(e_[i,70:198]).max()),2)) for i,a in enumerate(z_) if q_[i]])
w_=1-np.clip((z_-1220)/100,0,1); w_=(w_*w_*(3-2*w_))[:,None]; H=np.where(np.arange(nz)[:,None]<n0,old*w_+H*(1-w_),H); info('joined',H)
# how steep the streets become
from scipy.interpolate import RegularGridInterpolator as RI
g=RI((gz+np.arange(nz)*st,gx+np.arange(nx)*st),H); go=RI((gz+np.arange(nz)*st,gx+np.arange(nx)*st),old); sl=[]
for a in L['roads']:
    if a['kind'] in('primary','secondary','tertiary','unclassified','residential'):
        l=LineString(a['p']); u=np.arange(0,l.length,15.)
        if len(u)<2: continue
        p=np.array([l.interpolate(v).coords[0] for v in u]); p=p[(p[:,0]>-1200)&(p[:,0]<1340)&(p[:,1]>1120)&(p[:,1]<1800)]
        if len(p)<2: continue
        d=np.abs(np.diff(g(p[:,::-1])))/15*100; d0=np.abs(np.diff(go(p[:,::-1])))/15*100; i=int(d.argmax()); sl.append((d.max(),a['kind'],a['name'],tuple(p[i].round()),d.mean(),d0.mean(),len(d)))
w=np.array([s[6] for s in sl]); print('streets mean slope new',round(float((np.array([s[4] for s in sl])*w).sum()/w.sum()),2),'old',round(float((np.array([s[5] for s in sl])*w).sum()/w.sum()),2)); print(*sorted(sl,reverse=True,key=lambda s:s[0])[:14],sep='\n')
json.dump({'x0':gx,'z0':gz,'step':st,'h':[[round(float(v),2) for v in a] for a in H]},open(S+'sam2/hs/land.json','w'))
from PIL import Image
def hill(M,k=3):
    M=np.kron(M[110:175,70:198],np.ones((6,6))); M=gaussian_filter(M,4); a,b=np.gradient(M,20/6); n=np.stack([-b*k,-a*k,np.ones_like(b)],-1); n/=np.linalg.norm(n,axis=-1,keepdims=True); s=(n@np.array([-.5,-.5,.7])).clip(0,1); return (np.stack([s,s,s],-1)*255).astype('u1')
Image.fromarray(np.concatenate([hill(old),hill(H)],1)).save(S+'sam2/dem/hill.jpg')
