# seamn.py OLDMODELS FULL : where the strip leaves the town (z -980) the town's houses and trees throw their shade on it, and the sky goes over into the town's
import sys,os
ARG=sys.argv[1:]; S='/tmp/claude-0/s/512271166213/scratchpad/'; os.environ['SAMW']=S+'sam'
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter1d
Image.MAX_IMAGE_PIXELS=None
src=open(S+'sam4/py/lamps.py').read(); src=src[:src.index("w=D['walls']")].replace("near=dn<20","near=(xy[:,1]<-930)&(((xy[:,0]>-380)&(xy[:,0]<30))|((xy[:,0]>300)&(xy[:,0]<560))|(xy[:,0]<-1000))").replace("for f_o in('under.pkl','station.pkl','rail.pkl'):","for f_o in():")
sys.argv=['lamps',S+'sam/light']; exec(compile(src,'lamps','exec')); G['V'],G['F']=solid()
t=G['V'][G['F']]; k=(t[...,2].min(1)<-930)&(((t[...,0].max(1)>-380)&(t[...,0].min(1)<30))|((t[...,0].max(1)>300)&(t[...,0].min(1)<560))|(t[...,0].min(1)<-1000)); G['F']=G['F'][k]; print('faces',k.sum()); init()
SUN=np.array([.6862,.6293,.3649],np.float32); SUN/=np.linalg.norm(SUN); A=np.cross(SUN,[0,1,0]); A/=np.linalg.norm(A); B=np.cross(SUN,A)
OX,OZ=-3360.,-4340.; O,F=ARG
def soft(a): return np.clip(a,0,1)
def cut(p,m): im=np.asarray(Image.open(p).convert('RGB')).astype(np.float32); return im
z0,z1=-1030.,-980.
s=cut(F+'/l_sun.webp',.4); s[-3:]=s[-4]; wr=lambda n,a:Image.fromarray(a.clip(0,255).round().astype(np.uint8)).save(n,lossless=True,method=3)
for x0,x1 in((-330.,-46.),(-1240.,-1042.),(330.,540.)):      # Bo'stonsaroy street, Kurchatov street, Daxbet street
    i0,i1=round((x0-OX)/.4),round((x1-OX)/.4); j0,j1=round((z0-OZ)/.4),s.shape[0]; X,Z=np.meshgrid(OX+(np.arange(i0,i1)+.5)*.4,OZ+(np.arange(j0,j1)+.5)*.4)
    p=np.stack([X.ravel(),hy(X.ravel(),Z.ravel())+.08,Z.ravel()],1).astype(np.float32); v=np.zeros(len(p),np.float32); r=np.random.default_rng(1); K=32
    for _ in range(K):
        q=np.sqrt(r.random(len(p)))*.006; a=r.random(len(p))*6.283; o=p.copy(); o[:,0]+=(r.random(len(p))-.5)*.4; o[:,2]+=(r.random(len(p))-.5)*.4
        v+=G['s'].run(o,(SUN+A*(q*np.cos(a))[:,None]+B*(q*np.sin(a))[:,None]).astype(np.float32))<0
    v=(v/K).reshape(X.shape); print('shaded',(v<.5).mean()); s[j0:j1,i0:i1,0]*=v
wr(F+'/l_sun.webp',s)
import zlib
d=np.frombuffer(zlib.decompress(open(F+'/sun.dat','rb').read()),np.uint8).reshape(1680,1980).copy(); d[(j0//5):]=s[2::5,2::5,0][j0//5:1680,:1980].clip(0,255); open(F+'/sun.dat','wb').write(zlib.compress(d.tobytes(),9))
a=cut(F+'/l_amb.webp',.8); a[-2:]=a[-3]; o=cut(O+'/l_amb.webp',.8)
for x0,x1 in((-318.,-57.),(-1200.,-1050.),(345.,525.)):
    i0,i1=round((x0-OX)/.8),round((x1-OX)/.8); q0=round((x0+1200)/.8); m=30; dd=(np.arange(m)[::-1]+.5)*.8; w=(1-dd/24)**2*(1+2*dd/24)
    old=o[1:5,q0:q0+i1-i0].mean(0); new=a[-5:-1,i0:i1].mean(0); print('sky old',old[:,0].mean().round(1),'new',new[:,0].mean().round(1),'lamps',old[:,1].mean().round(1),new[:,1].mean().round(1))
    rr=(gaussian_filter1d(old[:,0],4)+4)/(gaussian_filter1d(new[:,0],4)+4); a[-m:,i0:i1,0]*=1+(rr-1)[None]*w[:,None]; l=o[:m,q0:q0+i1-i0,1][::-1]; a[-m:,i0:i1,1]=a[-m:,i0:i1,1]*(1-w[:,None])+np.maximum(l,a[-m:,i0:i1,1])*w[:,None]
wr(F+'/l_amb.webp',a)
