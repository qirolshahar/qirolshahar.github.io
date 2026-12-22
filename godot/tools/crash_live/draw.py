# quick flat-shaded pictures of triangle nets (painter's algorithm)
import numpy as np
from PIL import Image, ImageDraw
PAL=np.array([[0.62,0.66,0.72],[0.9,0.45,0.2],[0.3,0.7,0.4],[0.3,0.5,0.85],[0.85,0.75,0.25],[0.7,0.35,0.7],[0.35,0.75,0.8],[0.85,0.3,0.35],[0.55,0.8,0.95],[0.45,0.7,0.95],[0.45,0.7,0.9],[0.6,0.85,0.95],[0.2,0.2,0.2],[0.6,0.5,0.3],[0.5,0.55,0.35],[0.4,0.4,0.6]])
def view(V,F,g=None,yaw=35,pitch=18,size=(760,420),scale=None,center=None,lines=None,edge=True,alive=None,pts=None):
    a,b=np.radians(yaw),np.radians(pitch); f=np.array([-np.cos(b)*np.cos(a),-np.sin(b),-np.cos(b)*np.sin(a)]); r=np.cross(f,[0,1,0]); r/=np.linalg.norm(r); u=np.cross(r,f)
    c=(V.max(0)+V.min(0))/2 if center is None else np.array(center); q=V-c; X=q@r; Y=q@u; D=q@f
    s=scale or min(size[0]/(np.ptp(X)+0.3),size[1]/(np.ptp(Y)+0.3)); px=np.stack([size[0]/2+X*s,size[1]/2-Y*s],1)
    im=Image.new('RGB',size,(236,238,241)); dr=ImageDraw.Draw(im)
    if F is not None and len(F):
        FF=F if alive is None else F[alive]; gg=np.zeros(len(F),int) if g is None else g; gg=gg if alive is None else gg[alive]
        n=np.cross(V[FF[:,1]]-V[FF[:,0]],V[FF[:,2]]-V[FF[:,0]]); n/=np.maximum(np.linalg.norm(n,axis=1),1e-9)[:,None]
        L=np.array([0.35,0.8,0.5]); L/=np.linalg.norm(L); sh=0.35+0.65*np.clip(n@L,0,1)+0.15*np.clip(-(n@f),0,1); back=(n@f)>0
        col=np.clip(PAL[gg%len(PAL)]*sh[:,None],0,1); col[back]*=0.55; col=(col*255).astype(int)
        o=np.argsort(-D[FF].mean(1)); T=px[FF]
        for k in o: dr.polygon([tuple(T[k,0]),tuple(T[k,1]),tuple(T[k,2])],fill=tuple(col[k]),outline=(tuple((col[k]*0.75).astype(int)) if edge else None))
    if lines is not None:
        for (i,j,c3) in lines: dr.line([tuple(px[i]),tuple(px[j])],fill=c3,width=2)
    if pts is not None:
        for i in pts: x,y=px[i]; dr.ellipse([x-2,y-2,x+2,y+2],fill=(220,30,30))
    return im
def sheet(ims,cols=2):
    w,h=ims[0].size; rows=(len(ims)+cols-1)//cols; o=Image.new('RGB',(w*cols,h*rows),(255,255,255))
    for k,i in enumerate(ims): o.paste(i,((k%cols)*w,(k//cols)*h))
    return o
