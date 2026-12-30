# sunjoin.py MODELS(town) MODELS2(south) : one map of the sun over the town and the south, every 2 m, for whoever stands there (sun.dat)
import sys,zlib,numpy as np
from PIL import Image
M,N=sys.argv[1:3]; f=lambda p,h:np.asarray(Image.open(p+'/l_sun.webp').convert('RGB').getchannel('R').resize((1270,h),Image.BOX)); a,b=f(M,1090),f(N,340)
o=np.concatenate([a[:1050],b]); open(M+'/sun.dat','wb').write(zlib.compress(o.tobytes(),9)); print('sun.dat',o.shape,'at the seam',a[1049].mean().round(1),b[0].mean().round(1))
