# mapimg.py NETDIR OUT.webp : the small map's picture, drawn from what the ground is made of (one pixel is two metres)
import sys,json,numpy as np
from PIL import Image
j=json.load(open(sys.argv[1]+'/net.json')); x0,z0,x1,z1=j['area']; w,h=int(x1-x0),int(z1-z0); n=j['land']['nx']*j['land']['nz']*4
K=np.frombuffer(open(sys.argv[1]+'/net.bin','rb').read(),np.uint8,w*h,n).reshape(h,w); C=np.array([[52,50,47],[118,121,126],[70,69,66],[52,78,46],[88,84,78],[78,77,75]],np.uint8)
print({int(a):int(b) for a,b in zip(*np.unique(K,return_counts=True))})
def order(): # which colour each kind had in the picture before (the third argument)
    o=np.asarray(Image.open(sys.argv[3]).convert('RGB')).astype(int); k=K[:o.shape[0]*2:2,:o.shape[1]*2:2]; return {int(v):int(np.abs(C.astype(int)-np.median(o[k==v],0)).sum(1).argmin()) for v in np.unique(K)}
m=order(); print('colour of each kind',m); T=np.zeros((256,3),np.uint8)
for a,b in m.items(): T[a]=C[b]
Image.fromarray(T[K]).resize((w//2,h//2),Image.LANCZOS).save(sys.argv[2],quality=88,method=6)
