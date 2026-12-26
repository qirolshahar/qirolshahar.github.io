import json,numpy as np,rasterio
from scipy.ndimage import map_coordinates,gaussian_filter,minimum_filter
S='/tmp/claude-0/s/512271166213/scratchpad/'
d=json.load(open(S+'sam/dem/dem.json')); H=np.array(d['h']); L=json.load(open(S+'sam/out/layout2.json'))['land']; G=np.array(L['h'])
r=rasterio.open(S+'hs/dem/cop.tif'); A=r.read(1); print(r.crs,r.res,A.shape)
xs=np.arange(-2600,2601,20.); zs=np.arange(-1600,1601,20.); X,Zz=np.meshgrid(xs,zs); lon=66.9660+X/85800; lat=39.6530-Zz/111030
c,rw=~r.transform*(lon,lat); C=map_coordinates(A,[rw-.5,c-.5],order=1)
m=(X>-1200)&(X<1340)&(Zz>-980)&(Zz<1200)
def info(n,M):
    gz,gx=np.gradient(M,20); s=np.hypot(gx,gz)*100; print(f'{n:22s} min {M[m].min():.1f} max {M[m].max():.1f} range {np.ptp(M[m]):.1f}  slope% mean {s[m].mean():.1f} p90 {np.percentile(s[m],90):.1f} max {s[m].max():.1f}')
info('SRTM raw',H); info('Copernicus raw',C); info('game now',G)
for sg in (1,2,3,6): info(f'Cop blur {sg*20}m',gaussian_filter(C,sg))
print('corr hp',np.corrcoef((C-gaussian_filter(C,8))[m],(H-gaussian_filter(H,8))[m])[0,1])
P={'Registon':(840,-189),'haykal':(-90,280),'Gori Amir':(263,485),'Bibixonim':(1152,-851),'Siyob bozor':(1295,-927),'hokimiyat':(-50,-315),'Bulvar oxiri':(-650,1050),'Univ':(-320,941),'Ruhobod':(180,330),'janubi-sharq':(1200,1000),'shimoli-gʻarb':(-1100,-900)}
f=lambda M,x,z:map_coordinates(M,[[ (z+1600)/20],[(x+2600)/20]],order=1)[0]
b=[f(M,-90,280) for M in(H,C,G)]
for k,(x,z) in P.items(): print(f'{k:16s} srtm {f(H,x,z)-b[0]:6.1f} cop {f(C,x,z)-b[1]:6.1f} game {f(G,x,z)-b[2]:6.1f}')
print('---- bare ground (GEDTM)')
z=np.load(S+'hs/dem/gedtm.npz'); D=z['a']*.1; t=rasterio.Affine(*z['t']); c,rw=~t*(lon,lat); E=map_coordinates(D,[rw-.5,c-.5],order=1)
info('GEDTM raw',E)
for sg in (.7,1,1.5,2,3): info(f'GEDTM blur {sg*20:.0f}m',gaussian_filter(E,sg))
Q=gaussian_filter(E,1.); b.append(f(Q,-90,280)); 
for k,(x,zz) in P.items(): print(f'{k:16s} srtm {f(H,x,zz)-b[0]:6.1f} cop {f(C,x,zz)-b[1]:6.1f} gedtm {f(Q,x,zz)-b[3]:6.1f} game {f(G,x,zz)-b[2]:6.1f}')
from PIL import Image
def hill(M,k=3):
    M=np.kron(M[31:141,70:198],np.ones((6,6))); M=gaussian_filter(M,4); gz,gx=np.gradient(M,20/6); n=np.stack([-gx*k,-gz*k,np.ones_like(gx)],-1); n/=np.linalg.norm(n,axis=-1,keepdims=True); s=(n@np.array([-.5,-.5,.7])).clip(0,1); h=(M-M.min())/np.ptp(M); return (np.stack([s*(.5+.5*h),s*(.6+.2*h),s*(1-.5*h)],-1)*255).astype('u1')
Image.fromarray(np.concatenate([np.concatenate([hill(G),hill(Q)],1),np.concatenate([hill(gaussian_filter(C,1)),hill(gaussian_filter(H,1))],1)],0)).save(S+'hs/dem/hill.jpg')
