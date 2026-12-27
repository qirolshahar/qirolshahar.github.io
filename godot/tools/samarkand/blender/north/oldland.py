# how high the mountain's own land lies round the station road: mt/old.npz (grid 10 m)
import glob,numpy as np,embreex.rtcore_scene as rs
from embreex.mesh_construction import TriangleMesh
S='/tmp/claude-0/s/512271166213/scratchpad/sam3/'; V=[];F=[];n=0; K={}
for f in sorted(glob.glob(S+'mt/*.v')):
    k=f.split('/')[-1][:-2]
    if any(q in k for q in('plant','bush','boulder','sign','Post')): continue
    v=np.fromfile(f,'<f4').reshape(-1,3); i=np.fromfile(f[:-2]+'.i','<i4').reshape(-1,3); K[k]=(v.min(0).round(),v.max(0).round(),len(v)); V.append(v); F.append(i+n); n+=len(v)
for k,q in K.items():
    if 'drop' not in k and 'cliff' not in k: print(k,q)
V=np.concatenate(V); F=np.concatenate(F); sc=rs.EmbreeScene(); TriangleMesh(sc,V.astype(np.float32),F.astype(np.int32)); xs=np.arange(-4600,701,10.); zs=np.arange(-5200,-959,10.); X,Z=np.meshgrid(xs,zs); o=np.stack([X.ravel(),np.full(X.size,900.),Z.ravel()],1).astype(np.float32); d=np.tile(np.array([0,-1,0],np.float32),(len(o),1)); r=sc.run(o,d,output=True); y=np.where(r['primID']>=0,900-r['tfar'],np.nan).reshape(X.shape); np.savez(S+'mt/old.npz',xs=xs,zs=zs,y=y); print('holes',np.isnan(y).mean())
A=lambda x,z:y[int((z+5200)/10),int((x+4600)/10)]
for z in(-1700,-1780,-1840,-1900,-2000): print(z,[(x,round(float(A(x,z)))) for x in range(-200,120,20)])
for z in(-1000,-1200,-1400,-1600): print(z,[(x,round(float(A(x,z)))) for x in range(-500,101,50)])
