# the mountain's land bent to the station road: for every 10 m the height it shall have at the strip's edge and how much of that counts
import json,numpy as np
from scipy.spatial import cKDTree
import shapely
S='/tmp/claude-0/s/512271166213/scratchpad/sam4/'; R='/home/user/oyin/godot/models/mountain/'
o=np.load(S+'mt/old.npz'); y=o['y'].copy()
n=json.load(open(S+'gameD/bin/net.json')); N=n['north']; L=n['land']; raw=open(S+'gameD/bin/net.bin','rb').read()
a=n['area']; w,d=int(a[2]-a[0]),int(a[3]-a[1]); c=L['nx']*L['nz']; city=np.frombuffer(raw,'<f4',c).reshape(L['nz'],L['nx']); nh=np.frombuffer(raw,'<f4',N['nx']*N['nz'],c*4+2*w*d).reshape(N['nz'],N['nx'])
def samp(g,x0,z0,st,x,z):
    u=np.clip((x-x0)/st,0,g.shape[1]-1.001); v=np.clip((z-z0)/st,0,g.shape[0]-1.001); i=u.astype(int); j=v.astype(int); u=u-i; v=v-j
    return np.where(u+v<1,g[j,i]+(g[j,i+1]-g[j,i])*u+(g[j+1,i]-g[j,i])*v,g[j+1,i+1]+(g[j+1,i]-g[j+1,i+1])*(1-u)+(g[j,i+1]-g[j+1,i+1])*(1-v))
print('land keys',{k:v for k,v in L.items() if not isinstance(v,list)})
xs=np.arange(-4600,1751,10.); zs=np.arange(-5200,-959,10.); X,Z=np.meshgrid(xs,zs); old=np.full(X.shape,np.nan); m=min(len(o['xs']),len(xs)); old[:, :m]=y[:, :m]
j=json.load(open(R+'road.json')); q=j['north']; P=np.fromfile(R+'north.dat','<f4').reshape(int(q['h']),int(q['w']))
gx=((X-q['x'])/10).round().astype(int); gz=((Z-q['z'])/10).round().astype(int); ok=(gx>=0)&(gz>=0)&(gx<P.shape[1])&(gz<P.shape[0]); h=np.isnan(old)&ok; old[h]=P[gz[h],gx[h]]
h=np.isnan(old); old[h]=samp(city,L.get('x0',-2600),L.get('z0',-1600),L.get('step',20),X[h],np.maximum(Z[h],-980.) if False else Z[h])
ring=np.array(N['ring']).reshape(-1,2); poly=shapely.Polygon(ring,[np.array(h).reshape(-1,2) for h in N.get('pockets',[])]); line=poly.boundary; rp=np.concatenate([[l_.interpolate(s).coords[0] for s in np.arange(0,l_.length,4.)] for l_ in (line.geoms if hasattr(line,'geoms') else [line])]); rh=samp(nh,N['x0'],N['z0'],N['step'],rp[:,0],rp[:,1])
k=cKDTree(rp); pts=np.c_[X.ravel(),Z.ravel()]; dr,qi=k.query(pts,k=24); ww=1/(dr+3)**2; E=(rh[qi]*ww).sum(1)/ww.sum(1); dr=dr[:,0]; E=np.where(dr<8,rh[qi[:,0]],E)
ins=shapely.contains_xy(poly,pts[:,0],pts[:,1])
road=[]
for r in('loop','spur'): l=np.array(j[r]['line']).reshape(-1,3); road.append(np.c_[l[:,0]+369,l[:,2]-2105])
dl=cKDTree(np.concatenate(road)).query(pts)[0]
dc=np.where(pts[:,1]<-980,np.hypot(np.maximum(np.maximum(-1200-pts[:,0],pts[:,0]-1340),0),-980-pts[:,1]),0)
lim=np.minimum(np.maximum(dl-16,0),np.minimum(dc,np.maximum(45-pts[:,0],0))); RR=np.minimum(700,dr+lim); t=np.clip(dr/np.maximum(RR,.01),0,1); W=1-t*t*(3-2*t); W[ins]=1; W=W.reshape(X.shape); E=E.reshape(X.shape); W[pts[:,0].reshape(X.shape)>45]=0
new=old+(E-old)*W; ins=ins.reshape(X.shape); inn=samp(nh,N['x0'],N['z0'],N['step'],X,Z); new[ins]=inn[ins]
print('ring heights',rh.min().round(1),rh.max().round(1),'old minus new at ring',np.percentile((old-new)[(dr.reshape(X.shape)<8)],[0,10,50,90,100]).round(1))
sl=np.hypot(np.gradient(new,10,axis=0),np.gradient(new,10,axis=1)); nr=(dr.reshape(X.shape)<300)&~ins; print('slope near ring pct',np.percentile(sl[nr],[50,90,99,100]).round(2)); s2=(sl>1)&nr; print('steep at',X[s2].min() if s2.any() else 0,X[s2].max() if s2.any() else 0,s2.sum())
np.savez(S+'mt/new.npz',xs=xs,zs=zs,old=old,new=new,W=W,E=E,ins=ins)
np.stack([E,W],-1).astype('<f4').tofile(S+'mt/bend.bin'); json.dump(dict(x=-4600,z=-5200,nx=len(xs),nz=len(zs)),open(S+'mt/bend.json','w'))
u=(xs>=-4300); v=(zs>=-4600)&(zs<=-970); g=new[np.ix_(v,u)].astype('<f4'); g.tofile(S+'mt/north.dat'); json.dump(dict(x=float(xs[u][0]),z=float(zs[v][0]),w=int(u.sum()),h=int(v.sum())),open(S+'mt/north.json','w')); print('north',g.shape,g.nbytes)
import cv2
def pic(a,f): b=np.clip((a+90)/250*255,0,255).astype(np.uint8); b=cv2.applyColorMap(b,cv2.COLORMAP_TURBO); cv2.polylines(b,[np.round((ring-[xs[0],zs[0]])/10).astype(np.int32)],True,(255,255,255),1); cv2.imwrite(f,b)
pic(old,S+'pv/old.png'); pic(new,S+'pv/new.png')
