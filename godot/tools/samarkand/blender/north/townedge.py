# townedge.py (after newland.py, before bend.gd): the hills come down to the town's own height along the border z -980
# (they stood up to 16 m above it, and one saw through under them); near the mountain road the land stays as it is
import json,numpy as np
from scipy.spatial import cKDTree
S='/tmp/claude-0/s/512271166213/scratchpad/sam3/'
X0,X1,Z0=-1200.,1340.,-980.; o=np.load(S+'mt/new.npz'); xs,zs,old,W,E,ins=(o[k] for k in('xs','zs','old','W','E','ins')); X,Z=np.meshgrid(xs,zs)
n=json.load(open(S+'gameD/bin/net.json')); L=n['land']; raw=open(S+'gameD/bin/net.bin','rb').read(); city=np.frombuffer(raw,'<f4',L['nx']*L['nz']).reshape(L['nz'],L['nx'])
def town(x,z):
    st=L.get('step',20); u=np.clip((x-L.get('x0',-2600))/st,0,city.shape[1]-1.001); v=np.clip((z-L.get('z0',-1600))/st,0,city.shape[0]-1.001); i=u.astype(int); j=v.astype(int); u=u-i; v=v-j; g=city
    return np.where(u+v<1,g[j,i]+(g[j,i+1]-g[j,i])*u+(g[j+1,i]-g[j,i])*v,g[j+1,i+1]+(g[j+1,i]-g[j+1,i+1])*(1-u)+(g[j,i+1]-g[j+1,i+1])*(1-v))
j=json.load(open(S+'mt/orig/road.json')); road=np.concatenate([np.array(j[r]['line']).reshape(-1,3)[:,[0,2]]+[369,-2105] for r in('loop','spur')]); dl=cKDTree(road).query(np.c_[X.ravel(),Z.ravel()])[0].reshape(X.shape)
ss=lambda a:np.clip(a,0,1)**2*(3-2*np.clip(a,0,1))
out=np.maximum(np.maximum(X0-X,X-X1),0); d=np.hypot(out,np.maximum(Z0-Z,0)); cx=np.clip(X,X0,X1); TB=town(cx,np.full(X.shape,Z0))-.1
step=np.abs(old+(E-old)*W-TB)[np.argmin(abs(zs-Z0))]; step=np.interp(cx.ravel(),xs,np.convolve(np.pad(step,12,'edge'),np.ones(25)/25,'valid')).reshape(X.shape)
R=np.clip(60+step*11,60,220); W2=1-ss(d/R); W2*=ss((dl-9)/34)*(1-ss(out/120))*np.where((Z>Z0)&(out>0),0,1); W2[Z>Z0+15]=0
h=(Z>Z0)&(out<=0); T2=np.where(h,town(cx,np.minimum(Z,Z0+10))-4*(Z-Z0)/10,TB)
W3=1-(1-W)*(1-W2); E3=np.where(W3>1e-6,(E*W*(1-W2)+T2*W2)/np.maximum(W3,1e-6),E); E3[ins]=E[ins]; W3[ins]=W[ins]
new=o['new'].copy(); m=~ins; new[m]=(old+(E3-old)*W3)[m]
k=np.argmin(abs(zs-Z0)); q=(xs>=X0)&(xs<=X1); a=(o['new'][k]-TB[k])[q]; b=(new[k]-TB[k])[q]; print('over the town before',a.min().round(1),a.max().round(1),'after',b.min().round(2),b.max().round(2),'where',xs[q][np.abs(b)>.35])
sl=np.hypot(np.gradient(new,10,axis=0),np.gradient(new,10,axis=1)); z=(Z<Z0-15)&(d<230)&~ins&(out<=0); s0=np.hypot(np.gradient(o['new'],10,axis=0),np.gradient(o['new'],10,axis=1)); print('slope before',np.percentile(s0[z],[50,95,100]).round(2),'after',np.percentile(sl[z],[50,95,100]).round(2)); r=dl<9; print('road moved',np.abs(new-o['new'])[r].max())
np.stack([E3,W3],-1).astype('<f4').tofile(S+'mt/bend.bin'); u=(xs>=-4300); v=(zs>=-4600)&(zs<=-970); new[np.ix_(v,u)].astype('<f4').tofile(S+'mt/north.dat')
