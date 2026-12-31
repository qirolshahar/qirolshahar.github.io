# edges.py W FULL.PKL OUT.png METRES : what the ground beside the houses knows of them, one picture over the same map as the light:
#   grey: metres to the outer edge of the strip of concrete along the nearest wall (128: on it, 64 to a metre, less: on the concrete; 255: none),
#   alpha: how trodden the place is (the verges of the inner streets are dust and gravel, not grass)
# (kept without loss and not squeezed on the card: a straight edge stays straight between the points)
import sys,json,pickle,random,numpy as np
from PIL import Image
from scipy.spatial import cKDTree
W_,PKL,OUT,M=sys.argv[1],sys.argv[2],sys.argv[3],float(sys.argv[4]); D=pickle.load(open(PKL,'rb')); L=json.load(open(W_+'/out/layout2.json')); X0,Z0,X1,Z1=L['area']; W=np.asarray(D['walls'],float)
nx,nz=round((X1-X0)/M),round((Z1-Z0)/M); ho=np.full(len(W),-1,int); street=np.zeros(len(W),bool)
for t,w in D['wid'].items():
    if t in('eave','gable','par_a','par_b'): continue
    w=np.asarray(w); ok=w[:,0]>=0; ho[w[ok,0]]=w[ok,1]
for u in D['units']: street[int(u[8])]=True
yard=np.zeros(len(W),bool)
for t in('hov_a','hov_b'):
    if t in D['wid']: q=np.asarray(D['wid'][t]); yard[q[q[:,0]>=0,0]]=True
ok=np.flatnonzero((W[:,5]-W[:,4]>1.3)&(ho>=0)); a,b=W[ok,0:2],W[ok,2:4]; l=np.hypot(*(b-a).T); n=np.maximum(np.ceil(l/.4).astype(int),1); j=np.repeat(np.arange(len(ok)),n); k=np.arange(len(j))-np.repeat(np.cumsum(n)-n,n); t=(k+.5)/n[j]; P=a[j]+(b[j]-a[j])*t[:,None]
kind=np.zeros(len(ok))
for i,w in enumerate(ok):
    r=random.Random(int(ho[w])*5+1).random(); kind[i]=0 if r<(.55 if yard[w] else .16) else .35+.65*((r*7.7)%1)
T=cKDTree(P); G=np.zeros((nz,nx,2),np.uint8)
R=[r for r in L.get('roads',[]) if r['kind'] in('residential','living_street','unclassified','service')]; q=[]
for r in R:
    p=np.array(r['p'],float)
    for u,v in zip(p[:-1],p[1:]): m=max(1,int(np.hypot(*(v-u))/2)); q.append(np.c_[u+(v-u)*(np.arange(m)+.5)[:,None]/m,np.full(m,r['w']/2)])
q=np.concatenate(q) if q else np.zeros((1,3)); TR=cKDTree(q[:,:2]); xs=X0+(np.arange(nx)+.5)*M
for z0 in range(0,nz,200):
    zs=Z0+(np.arange(z0,min(nz,z0+200))+.5)*M; g=np.stack(np.meshgrid(xs,zs),-1).reshape(-1,2); d,i=T.query(g,distance_upper_bound=5.,workers=3); o=np.isfinite(d); s=j[np.where(o,i,0)]; e=b[s]-a[s]; f=np.clip(((g-a[s])*e).sum(1)/np.maximum(l[s]**2,1e-6),0,1); dd=np.where(o,np.hypot(*(g-a[s]-e*f[:,None]).T),4.)
    dr,ir=TR.query(g,distance_upper_bound=14.,workers=3); u=np.isfinite(dr); near=np.where(u,dr-q[np.where(u,ir,0),2],14.); dust=np.clip(1.25-near/7.,0,1)*u
    G[z0:z0+len(zs),:,0]=np.where(o,np.clip(128+(dd-np.where(kind[s]>0,.42+.62*kind[s],-2.))*64,0,255),255).round().reshape(len(zs),nx); G[z0:z0+len(zs),:,1]=(np.round(np.maximum(dust,.75*np.clip((3.4-dd)/2.2,0,1))*15)*17).reshape(len(zs),nx)
Image.fromarray(G).save(OUT); print(OUT,G.shape,'walls',len(ok))
