# how the sun falls on each shaped front, for 16 directions of the wall; read from its height picture
# usage: python sunmask.py FAC out.npz
import sys,json,numpy as np,math,os
import bpy
FAC,OUT=sys.argv[1:3]; ONLY=sys.argv[3].split(',') if len(sys.argv)>3 else None; EL=math.radians(39); N=16; _z=np.load(os.path.dirname(os.path.abspath(OUT))+'/fronts.npz'); SZ={k[:-5]:tuple(float(v) for v in _z[k]) for k in _z.files if k.endswith('_size')}
def load(p):
    im=bpy.data.images.load(p); im.colorspace_settings.name='Non-Color'; w,h=im.size; q=np.empty(w*h*4,np.float32); im.pixels.foreach_get(q); return q.reshape(h,w,4)[...,0]      # row 0 = the foot of the wall
res={}
for t,(W,H) in SZ.items():
    p=f'{FAC}/{t}_h.png'
    if ONLY and t not in ONLY: continue
    if not os.path.exists(p): print('no',t); continue
    h=(load(p)-.5)*3; R=256; ih,iw=h.shape; yy=(np.arange(R*2)+.5)/(R*2); g=h[(yy*ih).astype(int)][:,(yy*iw).astype(int)]; out=np.zeros((N,R,R),np.uint8)
    for k in range(N):
        th=math.radians(-90+(k+.5)*180/N); ln=math.cos(EL)*math.cos(th); lx=math.cos(EL)*math.sin(th); ly=math.sin(EL)      # towards the sun: out of the wall, along it, up
        lit=np.ones_like(g); mx=max(0,g.max()-g.min())
        T=min(mx/max(ln,.05),6.0); n=max(2,int(T/.03)); X=np.arange(R*2); 
        for i in range(1,n+1):
            t_=T*i/n; sx=(X+int(round(lx*t_/W*R*2)))%(R*2); sy=X+int(round(ly*t_/H*R*2)); ok=sy<R*2; q=np.full_like(g,-9); q[ok]=g[np.clip(sy,0,R*2-1)[ok]][:,sx]; lit=np.minimum(lit,1-np.clip((q-(g+ln*t_)-.012)/.02,0,1))
        out[k]=(lit.reshape(R,2,R,2).mean((1,3))*255).round().astype(np.uint8)
    res[t]=out; print(t,out.shape,[round(float(out[k].mean()/255),2) for k in(1,4,8,11,14)],flush=True)
np.savez_compressed(OUT,**res)
