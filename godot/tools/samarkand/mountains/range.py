# range.py TILES_DIR OUT.webp : the mountains round Samarkand as one sees them from the town, from the open elevation tiles (terrarium, zoom 10).
# Each column is a direction (0 north, a quarter on east), each row a slope of the eye's line (LOW .. HIGH, top row highest).
#   red, green: which way the slope faces (x east, z south); blue: how far it is (0 .. 140 km); alpha: how much of the pixel is land
import sys,os,math,numpy as np
from numba import njit,prange
from PIL import Image
Z=10; LA,LO=39.654,66.966; W,H,SS=6144,192,3; LOW,HIGH=-.004,.092; EX=1.25; NEAR,FAR=9e3,138e3     # (EX: a little steeper than measured: a screen shows less than the eye)
f=[tuple(map(int,n[:-4].split('_'))) for n in os.listdir(sys.argv[1])]; X0=min(x for x,_ in f); Y0=min(y for _,y in f); X1=max(x for x,_ in f); Y1=max(y for _,y in f); D=np.zeros(((Y1-Y0+1)*256,(X1-X0+1)*256),np.float32)
for x,y in f: a=np.asarray(Image.open('%s/%d_%d.png'%(sys.argv[1],x,y)).convert('RGB'),np.float32); D[(y-Y0)*256:(y-Y0+1)*256,(x-X0)*256:(x-X0+1)*256]=a[...,0]*256+a[...,1]+a[...,2]/256-32768
from scipy.ndimage import median_filter; M_=median_filter(D,7); D=np.where(abs(D-M_)>150,M_,D)          # (a wrong height here and there stands up like a needle)
n=2.**Z; CX=((LO+180)/360*n-X0)*256; CY=((1-math.asinh(math.tan(math.radians(LA)))/math.pi)/2*n-Y0)*256; MPP=156543.034*math.cos(math.radians(LA))/n
print('metres a pixel %.0f'%MPP,'here %.0f m'%D[int(CY),int(CX)],'highest %.0f m'%D.max())
@njit
def at(D,x,y):
    i=int(x); j=int(y); u=x-i; v=y-j
    return (D[j,i]*(1-u)+D[j,i+1]*u)*(1-v)+(D[j+1,i]*(1-u)+D[j+1,i+1]*u)*v
@njit(parallel=True)
def look(D,he,w,h):
    O=np.zeros((h,w,4),np.float32)
    for c in prange(w):
        az=(c+.5)/w*2*math.pi; sx=math.sin(az); sy=-math.cos(az); r=NEAR; top=h                     # the lowest row not yet covered
        while r<FAR and top>0:
            x=CX+sx*r/MPP; y=CY+sy*r/MPP
            if x<2 or y<2 or x>D.shape[1]-3 or y>D.shape[0]-3: break
            e=(at(D,x,y)-he-r*r/(2*6371e3*1.16))/r*EX; row=int(math.ceil((HIGH-e)/(HIGH-LOW)*h-.5))
            if row<top:
                gx=(at(D,x+.7,y)-at(D,x-.7,y))/(1.4*MPP); gy=(at(D,x,y+.7)-at(D,x,y-.7))/(1.4*MPP); l=1/math.sqrt(1+gx*gx+gy*gy)
                for q in range(max(row,0),top): O[q,c,0]=-gx*l; O[q,c,1]=-gy*l; O[q,c,2]=r; O[q,c,3]=1.
                top=max(row,0)
            r+=40+r*.0006
    return O
O=look(D,D[int(CY)-2:int(CY)+3,int(CX)-2:int(CX)+3].mean()+30,W*SS,H*SS); o=O.reshape(H,SS,W,SS,4).sum((1,3)); m=o[...,3]; k=np.maximum(m,1); R=o[...,:3]/k[...,None]; a=m/SS**2
for r in range(H-2,-1,-1):                                                # above the ridge: as the ridge itself, so that its edge stays clean
    e=m[r]==0; R[r][e]=R[r+1][e]
im=np.dstack([R[...,0]*.5+.5,R[...,1]*.5+.5,R[...,2]/140e3,a]); Image.fromarray(np.round(np.clip(im,0,1)*255).astype(np.uint8)).save(sys.argv[2],lossless=True,exact=True,method=6); print(sys.argv[2],os.path.getsize(sys.argv[2])//1024,'KB'); t=(a>.5).argmax(0); print('ridge by direction',[round(float(HIGH-(t[i:i+W//24].min()+.5)/H*(HIGH-LOW)),3) for i in range(0,W,W//24)])
