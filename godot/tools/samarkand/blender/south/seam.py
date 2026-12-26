# seam.py OLDMODELS NEWMODELS SEAM : the new sheet's light goes over into the old one's where they meet
# (each was worked out without the houses and lamps of the other: near the seam the sky and the lamps of the new sheet are drawn to the old one's)
import sys,numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter1d,uniform_filter1d
O,N,S=sys.argv[1],sys.argv[2],float(sys.argv[3]); X0,X1=-1200,1340; Z0=-980
rd=lambda p:np.asarray(Image.open(p).convert('RGB')).astype(np.float32)
def edges(a): a[0]=a[1]; a[-1]=a[-2]; a[:,0]=a[:,1]; a[:,-1]=a[:,-2]; return a       # (the outermost row of a tile is half dark)
def wr(p,a): Image.fromarray(a.clip(0,255).round().astype(np.uint8)).save(p,lossless=True,method=3)
s=edges(rd(N+'/l_sun.webp')); wr(N+'/l_sun.webp',s)
for n in('l_rsun','l_ramb'): wr(f'{N}/{n}.webp',edges(rd(f'{N}/{n}.webp')))
a=edges(rd(N+'/l_amb.webp')); o=rd(O+'/l_amb.webp'); k=a.shape[1]/(X1-X0); ko=o.shape[1]/(X1-X0); assert abs(k-ko)<1e-3,(k,ko)
j=int((S-Z0)*ko); m=int(24*k); d=(np.arange(m)+.5)/k; w=(1-d/24)**2*(1+2*d/24)                              # over 24 metres
old=o[j-2:j+3].mean(0); new=a[1:5].mean(0); print('at the seam: sky old',old[:,0].mean().round(1),'new',new[:,0].mean().round(1),'lamps old',old[:,1].mean().round(1),'new',new[:,1].mean().round(1))
r=(gaussian_filter1d(old[:,0],3*k)+4)/(gaussian_filter1d(new[:,0],3*k)+4); a[:m,:,0]*=1+(r-1)[None]*w[:,None]
l=o[j:j+m]; a[:m,:,1]=a[:m,:,1]*(1-w[:,None])+np.maximum(l[:,:,1],a[:m,:,1])*w[:,None]
wr(N+'/l_amb.webp',a); print('sky now',a[1:5,:,0].mean().round(1),'lamps now',a[1:5,:,1].mean().round(1))
