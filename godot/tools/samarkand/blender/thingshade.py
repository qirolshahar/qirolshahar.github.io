# thingshade.py WORK [BAZAAR.json] : what small.py puts on the ground throws its shade into the light of bake.py: the stalls' roofs
# and counters, the parks' fences. Run once after bake.py (the untouched light is kept as g_sun0.npy, g_sky0.npy)
import sys,os,json,math,pickle,shutil,numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as nd
W=sys.argv[1]; L=json.load(open(W+'/out/layout2.json')); X0,Z0,X1,Z1=L['area']; I=W+'/light/'; D=pickle.load(open(W+'/out/full.pkl','rb')); SX,SZ=.6862/.6293,.3649/.6293; K=4
for n in('g_sun','g_sky'):
    if not os.path.exists(I+n+'0.npy') or os.path.getmtime(I+n+'.npy')>os.path.getmtime(I+n+'0.npy')+1: shutil.copy2(I+n+'.npy',I+n+'0.npy')
sun,sky=np.load(I+'g_sun0.npy').astype(np.float32),np.load(I+'g_sky0.npy').astype(np.float32); m=(X1-X0)/sun.shape[1]; ms=(X1-X0)/sky.shape[1]
def lay(a,mm,polys,to,blur):
    """polys: outlines in metres; where one lies the light falls to `to` of itself"""
    cells={}
    for p in polys: p=np.asarray(p,float); c=p.mean(0); cells.setdefault((int((c[0]-X0)//60),int((c[1]-Z0)//60)),[]).append(p)
    for (i,j),q in cells.items():
        x0,z0=X0+i*60-8,Z0+j*60-8; n=int(round(76/mm)); u,v=int(round((x0-X0)/mm)),int(round((z0-Z0)/mm)); im=Image.new('L',(n*K,n*K)); d=ImageDraw.Draw(im); [d.polygon([((x-X0)/mm*K-u*K,(z-Z0)/mm*K-v*K) for x,z in p],fill=255) for p in q]
        s=nd.gaussian_filter(np.asarray(im).astype(np.float32)/255,blur*K)[::1,::1].reshape(n,K,n,K).mean((1,3)); a0,b0,a1,b1=max(u,0),max(v,0),min(u+n,a.shape[1]),min(v+n,a.shape[0])
        if a1>a0 and b1>b0: a[b0:b1,a0:a1]*=1-(1-to)*s[b0-v:b1-v,a0-u:a1-u]
def rect(q,x0,x1,z0,z1,h0,h1):      # a sheet over the ground, h0 high at z0 and h1 at z1, and where its shade falls
    c,s=math.cos(q[3]),math.sin(q[3]); o=[]
    for x,z,h in((x0,z0,h0),(x1,z0,h0),(x1,z1,h1),(x0,z1,h1)): o.append((q[0]+x*c-z*s-SX*h,q[2]+x*s+z*c-SZ*h))
    return o
hull=lambda p:[tuple(v) for v in np.asarray(__import__('scipy.spatial',fromlist=['x']).ConvexHull(p).points)[__import__('scipy.spatial',fromlist=['x']).ConvexHull(p).vertices]]
if len(sys.argv)>2:
    B=json.load(open(sys.argv[2])); lay(sun,m,[rect(q,-1.6,1.6,-1.25,1.45,2.12,2.52) for q in B],.04,.25); lay(sun,m,[hull(rect(q,-1.35,1.35,-.12,.72,0,0)+rect(q,-1.35,1.35,-.12,.72,.95,.74)) for q in B],.04,.2)
    lay(sky,ms,[rect(q,-1.6,1.6,-1.25,1.45,0,0) for q in B],.62,.5); lay(sky,ms,[rect(q,-1.35,1.35,-.12,.72,0,0) for q in B],.35,.4)
F=[(q[0],q[1],q[2],q[3]) for q in D.get('pfence',[])]
if F: lay(sun,m,[hull(rect(q,-1.02,1.02,-.11,.11,-.05,-.05)+rect(q,-1.02,1.02,-.11,.11,.38,.38)) for q in F],.10,.2); lay(sun,m,[hull(rect(q,-1.18,-.82,-.18,.18,0,0)+rect(q,-1.18,-.82,-.18,.18,1.7,1.7)) for q in F],.20,.2); lay(sun,m,[hull(rect(q,-.8,.8,0,.01,.38,.38)+rect(q,-.8,.8,0,.01,1.45,1.45)) for q in F],.70,.3); lay(sky,ms,[rect(q,-1,1,-.35,.35,0,0) for q in F],.78,.5)
np.save(I+'g_sun.npy',sun.astype(np.float16)); np.save(I+'g_sky.npy',sky.astype(np.float16)); t=max(os.path.getmtime(I+k+'.npy') for k in('g_sun','g_sky')); [os.utime(I+k+'0.npy',(t,t)) for k in('g_sun','g_sky')]; print('stalls',len(sys.argv)>2,'fence',len(F),'texel',m,ms)
