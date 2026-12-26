# how the sun falls on each shaped front, for 16 directions of the wall; read from its height picture
# usage: python sunmask.py FAC out.npz
import sys,json,numpy as np,math,os
import bpy
FAC,OUT=sys.argv[1:3]; ONLY=sys.argv[3].split(',') if len(sys.argv)>3 else None; EL=math.radians(39); N=16; SZ={'mah_a':(8,3.6),'mah_b':(8,3.6),'mah_c':(8,3.6),'mah_d':(8,3.6),'mah_e':(8,3.6),'mah_f':(8,3.6),'mah_up':(6,3.1),'rus_a':(9,4.6),'rus_b':(9,4.6),'pub_a':(9,3.8),'pub_b':(9,9.0),'dom_a':(13.2,8.4),'dom_b':(13.2,8.4),'sac_a':(8,5),'mod_a':(9,3.8),'mod_b':(9,3.6),'mod_up':(9,3.2),'mod_dom':(13.2,8.4),**{f'shop{k}':(4.5,3.9) for k in range(10)},'kv_a':(9,3.8),'kv_up':(9,3.3),'bb9':(9,9.0),'yb_a':(8,3.6),'yb_up':(8,3.1),'kb_a':(8,3.6),'kb_up':(8,3.1),'so_a':(8,3.6),'rc_a':(9,4.6),'rc_b':(9,4.6),'gl9':(9,9.0)}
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
