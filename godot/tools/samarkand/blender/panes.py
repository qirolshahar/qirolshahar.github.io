# panes.py FACDIR OUTDIR [PICS] : what the glass of the fronts needs to know and to show
#   panes.png   for every front, in cells of 128 x 128: the window each point belongs to (left, right, bottom, top edge / 255); no window: 0
#   panes.jpg   (check) the windows found
#   behind.png  the finished rooms of the game seen through their own windows (PICS/<kind>_<n>.png), 4 x 3 cells of 512 x 288
#   ring.png    a street all round (PICS/ring_0..7.png), for what the glass mirrors, 1024 x 256: up is 48 degrees, down -14
import sys,os,re,numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as nd
FAC,OUT=sys.argv[1:3]; PICS=sys.argv[3] if len(sys.argv)>3 else None; here=os.path.dirname(os.path.abspath(__file__))
src=open(here+'/gtex.py').read(); exec(re.search(r"^FR=\[.*\]$",src,re.M).group(0)); T=open(here+'/city.py').read(); N=128
import json; TILE=json.load(open(OUT+'/tile.json')) if os.path.exists(OUT+'/tile.json') else {}
O=np.zeros((8*N,8*N,4),np.uint8); chk=Image.new('RGB',(8*N*2,8*N*2)); cnt={}
for i,k in enumerate(FR):
    g=np.asarray(Image.open(f'{FAC}/{k}_g.png').convert('L').resize((512,512),Image.BOX)).astype(float)/255; w,h=TILE.get(k,(8.0,3.6)); m=g>.4
    if k[:3]=='par': m[:]=False      # (there the clear part is air)
    # panes of one window lie less than 14 cm apart
    rx,ry=max(1,round(.14/w*512)),max(1,round(.14/h*512)); c=nd.binary_closing(np.pad(m,16),np.ones((ry+1,rx+1)))[16:-16,16:-16]; c=nd.binary_opening(c,np.ones((3,3))); L,n=nd.label(c); B=np.zeros((512,512,4),np.uint8); n_=0
    for j,s in enumerate(nd.find_objects(L)):
        if s is None: continue
        y0,y1,x0,x1=s[0].start,s[0].stop,s[1].start,s[1].stop
        if (x1-x0)/512*w<.18 or (y1-y0)/512*h<.18: continue
        n_+=1; Y0,Y1,X0,X1=max(0,y0-6),min(512,y1+6),max(0,x0-6),min(512,x1+6); q=np.array([x0/512,x1/512,1-y1/512,1-y0/512]); b=B[Y0:Y1,X0:X1]; free=b.max(2)==0; own=nd.binary_dilation(L[Y0:Y1,X0:X1]==j+1,iterations=5); b[free&own]=np.clip(np.round(q*255),0,255)
        b[L[Y0:Y1,X0:X1]==j+1]=np.clip(np.round(q*255),0,255)
    cnt[k]=n_; O[i//8*N:(i//8+1)*N,i%8*N:(i%8+1)*N]=B[2::4,2::4]
    im=Image.open(f'{FAC}/{k}_c.png').convert('RGB').resize((256,256)); d=ImageDraw.Draw(im)
    for q in np.unique(B.reshape(-1,4),axis=0):
        q=q.astype(int)
        if q.max(): d.rectangle([q[0]*256/255,256-q[3]*256/255,q[1]*256/255,256-q[2]*256/255],outline=(255,0,0))
    chk.paste(im,(i%8*256,i//8*256))
Image.fromarray(O,'RGBA').save(OUT+'/panes.png'); chk.save(OUT+'/panes.jpg'); print(cnt)
if PICS:
    K=['shop_-5','shop_0','shop_5','cafe_-5','cafe_0','cafe_5','clothes_-5','clothes_0','clothes_5','restaurant_-5','restaurant_0','restaurant_5']; A=Image.new('RGB',(4*512,3*288))
    for i,k in enumerate(K): A.paste(Image.open(f'{PICS}/{k}.png').convert('RGB').resize((512,288),Image.LANCZOS),(i%4*512,i//4*288))
    A.save(OUT+'/behind.png'); W,H=1024,256; az=(np.arange(W)+.5)/W*2*np.pi; el=np.radians(np.linspace(48,-14,H)); R=np.zeros((H,W,3)); Wt=np.zeros((H,W,1)); f=.5/np.tan(np.radians(26)); up0=.18
    for k in range(8):
        p=np.asarray(Image.open(f'{PICS}/ring_{k}.png').convert('RGB')).astype(float); a0=k*2*np.pi/8; F=np.array([np.sin(a0),up0,-np.cos(a0)]); F/=np.linalg.norm(F); Rr=np.array([np.cos(a0),0,np.sin(a0)]); U=np.cross(Rr,F); A_,E_=np.meshgrid(az,el); d=np.stack([np.sin(A_)*np.cos(E_),np.sin(E_),-np.cos(A_)*np.cos(E_)],-1)
        z=d@F; x=(d@Rr)/np.maximum(z,1e-3); y=(d@U)/np.maximum(z,1e-3); h,w=p.shape[:2]; px=(x*f*h/1.0+w/2); py=(h/2-y*f*h); ok=(z>.1)&(px>=0)&(px<w-1)&(py>=0)&(py<h-1); wt=np.where(ok,np.maximum(1-np.abs(px-w/2)/(w/2),0)**2*np.clip(np.minimum(py,h-1-py)/60,0.02,1),0)[...,None]
        s=p[np.clip(py,0,h-1).astype(int),np.clip(px,0,w-1).astype(int)]; R+=s*wt; Wt+=wt
    R=np.where(Wt>1e-6,R/np.maximum(Wt,1e-6),np.nan)
    for c in range(3):      # what no picture shows: the nearest row that one does
        q=R[...,c]; bad=np.isnan(q); ix=nd.distance_transform_edt(bad,return_distances=False,return_indices=True); R[...,c]=q[tuple(ix)]
    R=nd.gaussian_filter(R,(.7,.7,0),mode=('nearest','wrap','nearest')); Image.fromarray(np.clip(R,0,255).astype(np.uint8)).save(OUT+'/ring.png')
