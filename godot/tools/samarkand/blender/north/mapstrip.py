# the small map's picture of the station road's strip (two metres a pixel, clear outside it)
import json,sys,numpy as np
from PIL import Image,ImageDraw
S='/tmp/claude-0/s/512271166213/scratchpad/sam3/'; j=json.load(open(S+'gameD/bin/net.json')); a=j['area']; w,h=int(a[2]-a[0]),int(a[3]-a[1]); N=j['north']; o=j['land']['nx']*j['land']['nz']*4; raw=open(S+'gameD/bin/net.bin','rb').read()
KC=np.frombuffer(raw,np.uint8,w*h,o).reshape(h,w); K=np.frombuffer(raw,np.uint8,int(N['w']*N['d']),o+2*w*h+int(N['nx']*N['nz'])*4).reshape(int(N['d']),int(N['w']))
C=np.array([[52,50,47],[118,121,126],[70,69,66],[52,78,46],[88,84,78],[78,77,75]],np.uint8); old=np.asarray(Image.open('/home/user/oyin/godot/models/samarkand/map.webp').convert('RGB')).astype(int); k=KC[::2,::2][:old.shape[0],:old.shape[1]]
T=np.zeros((256,4),np.uint8)
for v in np.unique(KC): T[v,:3]=C[int(np.abs(C.astype(int)-np.median(old[k==v],0)).sum(1).argmin())]; T[v,3]=255
print({int(v):(int((K==v).sum()),T[v].tolist()) for v in np.unique(K)})
im=T[K]; m=K!=255; f=im.astype(float); f[...,:3]*=m[...,None]; q=f.reshape(K.shape[0]//2,2,K.shape[1]//2,2,4).mean((1,3)); q[...,:3]=np.where(q[...,3:]>0,q[...,:3]*255/np.maximum(q[...,3:],1),0); im=Image.fromarray(np.clip(q,0,255).astype(np.uint8))
f=json.load(open(S+'out/fit.json')); d=ImageDraw.Draw(im)
b=json.load(open(S+'out/layout2.json'))['buildings'] if False else []
im.save(sys.argv[1],quality=88,method=6); im.convert('RGB').save(S+'pv/mapstrip.jpg'); print(im.size)
