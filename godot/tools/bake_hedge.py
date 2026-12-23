# A clipped hedge as a seamless picture: hundreds of small photographed sprigs laid over each other, the deeper the darker.
# python3 tools/bake_hedge.py assets/trees/poplar_leaf.webp textures/plants/hedge  (then reimport)
import sys, numpy as np
from PIL import Image, ImageFilter
src=Image.open(sys.argv[1]).convert('RGBA'); out=sys.argv[2]; N=1024
rng=np.random.default_rng(5)
col=np.zeros((N,N,3),np.float32); col[:]=np.array([0.035,0.05,0.02]); nrm=np.zeros((N,N,2),np.float32); 
total=1150
for i in range(total):
    depth=(i/total)
    s=int(rng.uniform(150,235)); im=src.resize((s,s),Image.LANCZOS).rotate(rng.uniform(0,360),expand=True,resample=Image.BICUBIC)
    a=np.asarray(im,np.float32)/255.0; al=a[...,3]>0.45; h,w=al.shape
    lin=a[...,:3]**2.2
    tone=rng.uniform(0.82,1.2)*(0.10+1.02*depth**1.8)
    tint=np.array([rng.uniform(0.9,1.14),1.0,rng.uniform(0.8,1.1)],np.float32)
    x=rng.integers(0,N); y=rng.integers(0,N)
    ys=(np.arange(h)+y)%N; xs=(np.arange(w)+x)%N; yy,xx=np.meshgrid(ys,xs,indexing='ij')
    # shade under the sprig that is laid on top
    sh=np.asarray(Image.fromarray((al*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(5)),np.float32)/255.0
    ys2=(ys+5)%N; yy2,xx2=np.meshgrid(ys2,xs,indexing='ij'); col[yy2,xx2]*=(1.0-0.60*sh)[...,None]
    t=rng.uniform(-0.75,0.75,2)
    col[yy[al],xx[al]]=lin[al]*tone*tint
    lum=lin.mean(-1); gy,gx=np.gradient(lum)
    nrm[yy[al],xx[al],0]=t[0]-gx[al]*5.0; nrm[yy[al],xx[al],1]=t[1]-gy[al]*5.0
print('mean',col.mean((0,1)))
c=np.clip(col*1.25,0,1)**(1/2.2)
Image.fromarray((c*255).astype(np.uint8)).save(out+'_c.jpg',quality=92)
n=np.dstack([np.clip(nrm,-0.9,0.9),np.ones((N,N))*0.9]); n/=np.linalg.norm(n,axis=-1,keepdims=True)
Image.fromarray(((n*0.5+0.5)*255).astype(np.uint8)).save(out+'_n.jpg',quality=92)
