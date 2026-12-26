# road.py DL OUT : the motorway's face, 20.48 m across and 40.96 m along (it repeats), 1 cm a point: pale worn concrete in slabs, tar in joints and
# cracks, a dark line of oil down the middle of each lane, paint, and the grey asphalt of the shoulders. Photographs: Poly Haven (CC0)
import sys,numpy as np
from PIL import Image
from scipy import ndimage as nd
DL,OUT=sys.argv[1:3]; W,H=2048,4096; rng=np.random.default_rng(11)      # W across (z), H along (x)
def pic(n,size,px):      # tiled to the size: the photograph covers px points
    a=np.asarray(Image.open(f'{DL}/{n}').convert('RGB').resize((px,px),Image.LANCZOS)).astype(np.float32)/255; a=a**2.2; k=[-(-s//px) for s in size]; return np.tile(a,(k[0],k[1],1))[:size[0],:size[1]]
def noise(sx,sy,seed):   # smooth, repeats along the road
    r=np.random.default_rng(seed).normal(size=(H,W)).astype(np.float32); F=np.fft.rfft2(r); fy=np.fft.fftfreq(H)[:,None]; fx=np.fft.rfftfreq(W)[None]; n=np.fft.irfft2(F*np.exp(-2*np.pi**2*((fy*sy)**2+(fx*sx)**2)),(H,W)); return (n/n.std()).astype(np.float32)
z=(np.arange(W)+.5)/100-10.24; x=(np.arange(H)+.5)/100; Z,X=np.meshgrid(z,x); LANE=3.65; EDGE=1.5*LANE
g=lambda a: a@np.array([.3,.59,.11],np.float32)
con=pic('concrete_floor_worn_001_c.jpg',(H,W),1024); c2=pic('aerial_asphalt_01_c.jpg',(H,W),2048); dt=(g(con)/g(con).mean())*.55+(g(c2)/g(c2).mean())*.45
base=np.array([.455,.425,.378],np.float32)*np.clip(1+(dt-1)*.75,.4,1.7)[...,None]
base*=(1+.05*noise(70,500,1)+.035*noise(26,40,2)+.03*noise(5,260,3))[...,None]
slab=np.floor(X/5.12).astype(int)*7+np.floor((Z+EDGE)/LANE).astype(int); tone=rng.normal(1,.038,200)[slab%200]; base*=tone[...,None]
lane=(Z+LANE/2)%LANE-LANE/2      # metres from the middle of its own lane
oil=np.exp(-(lane/.34)**2)*(.42+.10*noise(9,320,4)+.07*noise(14,60,5)); tyre=sum(np.exp(-((np.abs(lane)-.80)/.24)**2) for _ in(0,))*(.13+.05*noise(7,420,6)); dirt=np.clip(oil,0,.8)+np.clip(tyre,0,.4)
base*=(1-np.clip(dirt,0,.72))[...,None]*np.array([1,.985,.96],np.float32)
drops=np.zeros((H,W),np.float32)
for _ in range(150): i=int(rng.normal(0,.30)*100+ (rng.integers(-1,2)*LANE+10.24)*100); j=rng.integers(0,H); r=rng.uniform(2,11); yy,xx=np.ogrid[-14:15,-14:15]; m=np.exp(-((xx/r)**2+(yy/(r*1.4))**2)**1.5)*rng.uniform(.2,.6); a=np.arange(j-14,j+15)%H; b=np.clip(np.arange(i-14,i+15),0,W-1); drops[np.ix_(a,b)]=np.maximum(drops[np.ix_(a,b)],m)
base*=(1-drops)[...,None]
tar=np.zeros((H,W),np.float32)
def crack(pts,w,k):      # a wandering dark line; pts (x,z) in metres
    P=np.array(pts); n=max(int(np.abs(np.diff(P,axis=0)).max()*100)+2,2)
    for a,b in zip(P[:-1],P[1:]):
        t=np.linspace(0,1,int(np.hypot(*(b-a))*130)+2); L=a+(b-a)*t[:,None]; i=((L[:,0]*100).astype(int))%H; j=np.clip(((L[:,1]+10.24)*100).astype(int),0,W-1); tar[i,j]=np.maximum(tar[i,j],k)
def wander(a,b,step,amp):
    n=max(int(np.hypot(b[0]-a[0],b[1]-a[1])/step),2); t=np.linspace(0,1,n+1); d=np.cumsum(rng.normal(0,amp,(n+1,2)),0); d-=d[0]+(d[-1]-d[0])*t[:,None]; return np.stack([a[0]+(b[0]-a[0])*t,a[1]+(b[1]-a[1])*t],1)+d
for k in range(8):       # joints across, a little askew and not all of them tarred
    x0=k*5.12+.3; sk=rng.uniform(-.25,.25); crack(wander((x0,-EDGE),(x0+sk,EDGE),.35,.008),1,.55 if k%3 else .95)
for zz in(-LANE/2,LANE/2,-EDGE,EDGE): crack([(p[0],p[1]) for p in wander((0,zz+.07),(40.96,zz+.07),.4,.004)],1,.85)
for _ in range(9): a=(rng.uniform(0,40),rng.uniform(-5.2,5.2)); crack(wander(a,(a[0]+rng.uniform(-3,3),np.clip(a[1]+rng.uniform(-2.6,2.6),-5.4,5.4)),.16,.035),1,.8)
for _ in range(5): zz=rng.uniform(-5,5); a=rng.uniform(0,36); crack(wander((a,zz),(a+rng.uniform(3,8),zz+rng.uniform(-.5,.5)),.2,.03),1,.7)
tar=np.maximum(nd.grey_dilation(tar,size=(2,2)),nd.gaussian_filter(tar,(2.2,2.2),mode='wrap')*2.4); tar=np.clip(tar*(.75+.25*noise(4,8,9)),0,1)
base=base*(1-tar[...,None]*.80)+np.array([.028,.027,.026],np.float32)*tar[...,None]*.5
# shoulders: grey asphalt
asp=pic('asphalt_02_c.jpg',(H,W),420); a2=g(asp)/g(asp).mean(); sh=np.array([.150,.150,.150],np.float32)*np.clip(1+(a2-1)*.55,.35,1.9)[...,None]*(1+.05*noise(40,300,12)+.03*noise(10,14,13))[...,None]; o=np.abs(Z); mix=np.clip((o-EDGE-.05+.012*noise(3,20,14))/.03,0,1)[...,None]; base=base*(1-mix)+sh*mix
gr=np.clip((o-8.9+.12*noise(20,40,15))/1.6,0,1)[...,None]*.42; base=base*(1-gr)+np.array([.30,.25,.185],np.float32)*gr      # blown sand at the outer edge
wear=np.clip(.80+.13*noise(5,9,16)+.10*noise(1.2,1.6,17),0,1); px=lambda d,w: np.clip((w-np.abs(d))*100+.5,0,1)
def paint(m,c,k=1.0):
    global base; m=(m*wear*k)[...,None]; base=base*(1-m)+np.array(c,np.float32)*m
d=(X%10.24); white=(d<3.6); dark=(d>=3.6)&(d<7.2)
for zz in(-LANE/2,LANE/2): paint(px(Z-zz,.065)*white,(.66,.65,.61)); paint(px(Z-zz,.065)*dark,(.035,.035,.034),.85)
paint(px(Z+EDGE-.16,.065),(.70,.36,.055)); paint(px(Z-EDGE+.16,.065),(.66,.65,.61))
b8=lambda a: Image.fromarray((np.clip(a,0,1)**(1/2.2)*255+.5).astype(np.uint8))
b8(base).save(f'{OUT}/road.webp',quality=90,method=4)
# the grain close up: brightness, relief, how rough
n=np.asarray(Image.open(f'{DL}/aerial_asphalt_01_n.jpg').convert('RGB').resize((1024,1024),Image.LANCZOS)).astype(np.float32); n2=np.asarray(Image.open(f'{DL}/concrete_floor_worn_001_n.jpg').convert('RGB').resize((1024,1024),Image.LANCZOS)).astype(np.float32); q=np.asarray(Image.open(f'{DL}/asphalt_02_c.jpg').convert('L').resize((1024,1024),Image.LANCZOS)).astype(np.float32); q=q-nd.gaussian_filter(q,30,mode='wrap'); q=np.clip(128+q*1.1,0,255); m=np.clip((n+n2)/2,0,255); Image.fromarray(np.stack([q,m[...,0],m[...,1]],-1).astype(np.uint8)).save(f'{OUT}/grit.webp',quality=92,method=4)
b8(base[::4,::4]).rotate(90,expand=True).save(f'{OUT}/_road.jpg',quality=88); b8(base[1000:1700,700:1700]).save(f'{OUT}/_road1.jpg',quality=90)
