# lawn.py GROUND.bin LAYOUT.json EDGE.png OUT.png METRES [PATCHES.json] : where lawn and bare earth meet they grow into each other.
# edges.py's grey goes up to 255 two metres from a wall and only its lower part (to 191: one metre) is read there; above that it now says
# how much of the ground is lawn (192 none .. 255 all). GROUND.bin: ground_dump.gd. Earth far from any house (parks, squares) is mostly grown over.
import sys,json,numpy as np,cv2
from PIL import Image
B,LAY,EDGE,OUT,M=sys.argv[1:5]+[float(sys.argv[5])]; X0,Z0,X1,Z1=json.load(open(LAY))['area']; nx,nz=round((X1-X0)/M),round((Z1-Z0)/M)
cls=np.zeros((nz,nx),np.uint8)
A=np.fromfile(B,'<f4').reshape(-1,7); q=np.round(((A[:,:6].reshape(-1,3,2)-[X0,Z0])/M-.5)*16).astype(np.int32); l=A[:,6].astype(int)
for w in sorted(set(l)-{7,8})+[8,7]:                                      # (whatever is not one of the two: 1)
    for t in q[l==w]: cv2.fillConvexPoly(cls,t,w if w in(7,8) else 1,shift=4)
print('lawn %.1f ha, earth %.1f ha'%((cls==7).sum()*M*M/1e4,(cls==8).sum()*M*M/1e4))
E=np.asarray(Image.open(EDGE)).copy(); P=json.load(open(sys.argv[6])) if len(sys.argv)>6 else None
if P:                                                                     # (the strip's picture lies in patches: back to the map, and out again)
    F=np.full((nz,nx,2),255,np.uint8); F[...,1]=0; at=[]
    for p in P['pieces']:
        x,z,w,d=p['box']; a=[round(v/M) for v in(p['u'],p['v'],w,d,x-X0,z-Z0)]; at.append(a); u,v,w,d,x,z=a; h=min(d,nz-z); k=min(w,nx-x); F[z:z+h,x:x+k]=E[v:v+h,u:u+k]
else: F=E
F=F[:nz,:nx]; wall=F[...,0]<250; far=cv2.distanceTransform((~wall).astype(np.uint8),cv2.DIST_L2,5)*M
soft=((cls==7)|(cls==8)).astype(np.float32); own=(cls==7).astype(np.float32); trod=F[...,1]/255.
own=np.where(cls==8,np.clip((far-9)/16,0,1)*.62*(1-.8*trod),own)           # parks: grass has come up everywhere but where one walks
b=lambda a,s:cv2.GaussianBlur(a.astype(np.float32),(0,0),s/M)
s=b(own*soft,1.9)/np.maximum(b(soft,1.9),1e-3); s=np.where(cls==7,np.maximum(s,own*.50),s)      # a lawn stays a lawn up to its kerb
g=F[...,0]; n=np.where(g>191,192+np.round(63*np.clip(s,0,1)),g).astype(np.uint8)
if P:
    for u,v,w,d,x,z in at:
        h=min(d,nz-z); k=min(w,nx-x); o=E[v:v+h,u:u+k,0]; m=n[z:z+h,x:x+k]; E[v:v+h,u:u+k,0]=np.where(o>191,m,o)
    hi=E[...,0]==255                                                      # (the rims beyond the patches: as their neighbours)
else: E[:nz,:nx,0]=n
Image.fromarray(E).save(OUT); print(OUT,E.shape)
