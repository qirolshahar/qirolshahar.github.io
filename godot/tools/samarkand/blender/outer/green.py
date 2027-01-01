# green.py IN/OUT outer_soft.png : only how green the ground is (R), from the picture from above, as in light.py
import sys,cv2,numpy as np
S='/tmp/claude-0/s/512271166213/scratchpad/'; src=open(S+'outer/light.py').read().split('\n'); X0,Z0=-4260.,-6250.; RS=1.25; NX,NZ=5072,7040
a=[k for k,l in enumerate(src) if l.startswith("t_=np.load(S+'size/esri_t.npy')")][0]; b=[k for k,l in enumerate(src) if l.startswith('    q_=mm.mean(-1)+12;')][0]; exec('\n'.join(src[a:b+1]))
p=sys.argv[1]; q=cv2.imread(p,-1); n=cv2.resize(gr,(NX//2,NZ//2),interpolation=cv2.INTER_AREA); print('green before',round(float(q[...,2].mean())/255,3),'now',round(float(n.mean()),3)); q[...,2]=np.clip(n*255,0,255).round().astype('u1'); cv2.imwrite(p,q)
