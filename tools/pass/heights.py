# heights.py HEIGHTS.dat OUT_DIR/top.npz : sets the mountain into the heights the moving shade is drawn from (scripts/sunway.gd; written
# first by godot/tools/samarkand/blender/heights.py). The land's own net of 8 m follows the slopes, the squares of half a metre hold
# what stands out of it. Can be run again: what lay there from an earlier run is taken away first.
import sys,struct,zlib,math,numpy as np
from scipy import ndimage as nd
F_,TOP=sys.argv[1:3]; X0,Z0=-4104.,-7608.; GS=8.; FAR=2.5; T=128.; ZERO=34; PLAIN=-66.3; EDGE=-6250.
b=open(F_,'rb').read(); h=struct.unpack('<8i',b[:32]); n=h[1]; FW,FH,lf,nx,nz,ll=h[2:8]; L=np.frombuffer(b,'<i4',n*4,32).reshape(-1,4); o=32+n*16
F=np.frombuffer(zlib.decompress(b[o:o+lf]),np.uint8).reshape(FH,FW,2).copy(); LAND=np.frombuffer(zlib.decompress(b[o+lf:o+lf+ll]),'<f4').reshape(nz,nx).copy(); o+=lf+ll
tiles={(i,j):b[o+a:o+a+c] for i,j,a,c in L.tolist()}
code=lambda q:np.clip(np.round(np.where(q>48,160+(q-48)/3.5,q/.3))+ZERO,0,255).astype(np.uint8)
d=np.load(TOP); Z=d['z']; lo=d['lo']; Z=np.where(Z<-900,PLAIN,np.maximum(Z,PLAIN)); H,W=Z.shape
# only the free land north of the town
i0,i1=int(math.ceil((lo[0]-X0)/GS)),int((lo[0]+W/2-X0)//GS); j0,j1=max(int(math.ceil((lo[1]-Z0)/GS)),0),int((EDGE-8-Z0)//GS)
low=nd.minimum_filter(Z,25); low=nd.gaussian_filter(low,10); jj,ii=np.mgrid[j0:j1+1,i0:i1+1]; LAND[j0:j1+1,i0:i1+1]=nd.map_coordinates(low,[(Z0+jj*GS-lo[1])*2-.5,(X0+ii*GS-lo[0])*2-.5],order=1,mode='nearest')
old=[k for k in tiles if (k[0]+1)*T>lo[0] and k[0]*T<lo[0]+W/2 and (k[1]+1)*T<=EDGE]; [tiles.pop(k) for k in old]; f0=max(int((lo[1]-Z0)/FAR),0),int((EDGE-Z0)/FAR),int((lo[0]-X0)/FAR),int((lo[0]+W/2-X0)/FAR); F[f0[0]:f0[1],f0[2]:f0[3]]=ZERO
land=lambda x,z:nd.map_coordinates(LAND,[(z-Z0)/GS,(x-X0)/GS],order=1,mode='nearest'); new=0
for j in range(int(lo[1]//T),int((lo[1]+H/2)//T)+1):
    for i in range(int(lo[0]//T),int((lo[0]+W/2)//T)+1):
        a=int((i*T-lo[0])*2),int((j*T-lo[1])*2); zz,xx=np.mgrid[0:256,0:256]; y,x=zz+a[1],xx+a[0]; ok=(y>=0)&(y<H)&(x>=0)&(x<W)&((j*T+(zz+.5)*.5)<EDGE-10); q=np.zeros((256,256))
        q[ok]=Z[y[ok],x[ok]]-land(i*T+(xx[ok]+.5)*.5,j*T+(zz[ok]+.5)*.5); q[np.abs(q)<.2]=0; c=code(q)
        if (c==ZERO).all() or (i,j) in tiles: continue
        t=np.zeros((256,256,2),np.uint8); t[...,0]=c; tiles[(i,j)]=zlib.compress(t.tobytes(),9); new+=1
        fx=((i*T+(xx+.5)*.5-X0)/FAR).astype(int); fz=((j*T+(zz+.5)*.5-Z0)/FAR).astype(int); m=(fx>=0)&(fx<FW)&(fz>=0)&(fz<FH); s=np.zeros((60,60)); k=np.zeros((60,60)); np.add.at(s,(fz[m]-fz.min(),fx[m]-fx.min()),q[m]); np.add.at(k,(fz[m]-fz.min(),fx[m]-fx.min()),1)
        r,cc=np.nonzero(k>=12); v=code(s[r,cc]/k[r,cc]); r+=fz.min(); cc+=fx.min(); g=(r>=0)&(r<FH)&(cc<FW); F[r[g],cc[g],0]=v[g]
far=zlib.compress(F.tobytes(),9); ld=zlib.compress((np.round(LAND*50)/50).astype('<f4').tobytes(),9); T_=[];B=[];o=0
for (i,j),c in sorted(tiles.items(),key=lambda q:(q[0][1],q[0][0])): T_+=[i,j,o,len(c)]; B.append(c); o+=len(c)
open(F_,'wb').write(struct.pack('<8i',h[0],len(B),FW,FH,len(far),nx,nz,len(ld))+np.array(T_,'<i4').tobytes()+far+ld+b''.join(B)); print('HEIGHTS squares',n,'->',len(B),'new',new,'taken away',len(old),'MB',(32+len(T_)*4+len(far)+len(ld)+o)/1e6,'was',len(b)/1e6)
