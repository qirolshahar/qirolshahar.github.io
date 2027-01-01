# the quarters round the city for the big map: outmap2.py roofs.bin (from ../outskirts_map.gd) -> models/samarkand/outmap.webp
# 4 m a pixel from -3904,-4864; houses a little lighter than the ground as in the town's own map, parks green, clear where nobody lives
import sys,os,numpy as np,cv2
H=os.path.dirname(os.path.abspath(__file__)); X0,Z0,M=-3904.,-4864.,4.; W,D=1500,1856; Q=3      # drawn three times as fine
r=np.fromfile(sys.argv[1],'<f4').reshape(-1,7)
def draw(kind):
    t=(r[r[:,0]==kind][:,1:].reshape(-1,3,2)-(X0,Z0))/M*Q*16; n=np.zeros((D*Q,W*Q),np.uint8)
    t=np.round(t[((t>-4000)&(t<16*Q*max(W,D)+4000)).all((1,2))]).astype(np.int32)
    for q in t: cv2.fillConvexPoly(n,q,255,cv2.LINE_8,4)
    print(kind,len(t)); return cv2.resize(n,(W,D),interpolation=cv2.INTER_AREA).astype('f4')/255
h=draw(1); l=draw(6)*(1-h)
near=np.clip(cv2.GaussianBlur((h>.15).astype('f4'),(0,0),7)*6,0,1)      # the land between and right round the houses
p=cv2.imread(H+'/outmap.png',-1); q=((p[...,0]==0)&(p[...,3]>0)&(p[...,3]<92)).astype('f4'); park=np.zeros((D//2,W//2),'f4'); park[58:58+900,88:88+650]=q[:D//2-58,:W//2-88]      # (outmap.png: 8 m a pixel from -3200,-4400)
park=cv2.resize(cv2.GaussianBlur(park,(0,0),.7),(W,D),interpolation=cv2.INTER_LINEAR); park=np.clip((park-.35)*3,0,1)*(1-h)
c=np.array([49,47,43],'f4')*(1-h[...,None])+np.array([80,77,71],'f4')*h[...,None]
c=c*(1-l[...,None])+np.array([66,64,61],'f4')*l[...,None]
c=c*(1-park[...,None])+np.array([48,72,43],'f4')*park[...,None]
a=np.clip(np.maximum(near,park*.9),0,1)
i=np.dstack([c[...,2],c[...,1],c[...,0],a*255]).round().astype(np.uint8)
o=H+'/../../../models/samarkand/outmap.webp'
from PIL import Image
Image.fromarray(i[...,[2,1,0,3]]).save(o,quality=80,method=6); print(i.shape,os.path.getsize(o))
