# the land of the rest of the city gives way where a street folds: h20b.bin -> h20c.bin (least squares over the 20 m grid, the town's own edge stays)
import pickle,json,numpy as np,shapely,scipy.sparse as sp,sys
from scipy.sparse.linalg import spsolve
HX,HZ,HS,HN,HM=-4300.,-6400.,20.,321,451; H=np.fromfile('h20b.bin','f4').reshape(HM,HN).astype(float); D=pickle.load(open('plan.pkl','rb')); CITY=D['CITY']; shapely.prepare(CITY)
N=json.load(open('net.json')); E=N['edges'] if isinstance(N,dict) else N; print(type(N),list(N)[:6] if isinstance(N,dict) else '',len(E))
rows=[]
def W(x,z):
    u=(x-HX)/HS; v=(z-HZ)/HS; i=np.floor(u).astype(int); j=np.floor(v).astype(int); u=u-i; v=v-j; lo=u+v<1
    a,r,d,b=j*HN+i,j*HN+i+1,(j+1)*HN+i,(j+1)*HN+i+1; n=np.arange(len(x)); z0=np.zeros(len(x))
    return sp.coo_matrix((np.r_[np.where(lo,1-u-v,0),np.where(lo,u,1-v),np.where(lo,v,1-u),np.where(lo,0,u+v-1)],(np.r_[n,n,n,n],np.r_[a,r,d,b])),shape=(len(x),HN*HM)).tocsr()
X=[];A=[]
for e in E:
    p=np.array(e['p'],float).reshape(-1,2); l=shapely.LineString(p); s=np.arange(0,l.length+.01,2.); 
    if len(s)<10: continue
    q=shapely.get_coordinates(shapely.line_interpolate_point(l,s)); ins=shapely.contains_xy(CITY,q[:,0],q[:,1]); k=np.arange(4,len(q)-4); inn=(q[:,0]>HX+2)&(q[:,0]<HX+HS*(HN-1)-2)&(q[:,1]>HZ+2)&(q[:,1]<HZ+HS*(HM-1)-2); ok=~(ins[k]|ins[k-4]|ins[k+4])&inn[k]&inn[k-4]&inn[k+4]; k=k[ok]
    if len(k): X.append(np.hstack([q[k-4],q[k],q[k+4]]))
X=np.vstack(X); F=(W(X[:,0],X[:,1])-2*W(X[:,2],X[:,3])+W(X[:,4],X[:,5]))/8.; h=H.ravel().copy(); f=F@h; LIM=.13
print('points',len(X),'folds over .19:',(abs(f)>.19).sum(),'over .13',(abs(f)>.13).sum(),'over .10',(abs(f)>LIM).sum(),'most',abs(f).max())
jj,ii=np.divmod(np.arange(HN*HM),HN); near=shapely.dwithin(CITY,shapely.points(HX+ii*HS,HZ+jj*HS),29.)|shapely.dwithin(D['SPUR'],shapely.points(HX+ii*HS,HZ+jj*HS),45.); free=~near; h0=h.copy()
def lap():
    g=np.arange(HN*HM).reshape(HM,HN); a=g[:,1:-1].ravel(); b=g[1:-1].ravel(); m=HN*HM
    L1=sp.coo_matrix((np.r_[np.ones(len(a)),-2*np.ones(len(a)),np.ones(len(a))],(np.tile(np.arange(len(a)),3),np.r_[a-1,a,a+1])),shape=(len(a),m)); L2=sp.coo_matrix((np.r_[np.ones(len(b)),-2*np.ones(len(b)),np.ones(len(b))],(np.tile(np.arange(len(b)),3),np.r_[b-HN,b,b+HN])),shape=(len(b),m)); return sp.vstack([L1,L2]).tocsr()
g=np.arange(HN*HM).reshape(HM,HN); pa=np.r_[g[:,:-1].ravel(),g[:-1].ravel()]; pb=np.r_[g[:,1:].ravel(),g[1:].ravel()]; ne=len(pa)
Gr=sp.coo_matrix((np.r_[-np.ones(ne),np.ones(ne)],(np.tile(np.arange(ne),2),np.r_[pa,pb])),shape=(ne,HN*HM)).tocsr()/HS; keep=free[pa]|free[pb]; Gr=Gr[keep]; CAP=.5; g0=Gr@h; gw=np.zeros(len(g0)); Gf=Gr[:,free]; print('steeper than',CAP,(abs(g0)>CAP).sum(),'of',len(g0))
L=lap(); w=np.zeros(len(f)); P=sp.diags(np.ones(free.sum())); Ff=F[:,free]; Lf=L[:,free]
for it in range(40):
    f=F@h; w=np.maximum(w*.97,0); w+=np.maximum(abs(f)/LIM-1,0)*3; 
    gs=Gr@h; gw=gw*.97+np.maximum(abs(gs)/CAP-1,0)*4; kg=gw>0; tg=np.sign(g0)*CAP*.95
    if (abs(f)>LIM*1.15).sum()==0 and (abs(gs)>CAP*1.15).sum()==0: break
    k=w>0; M=P*.02+Ff[k].T@sp.diags(w[k]*64)@Ff[k]+.03*(Lf.T@Lf)+Gf[kg].T@sp.diags(gw[kg]*64)@Gf[kg]           # stay where it was, bend its surroundings along
    r=-(Ff[k].T@(w[k]*64*f0[k])) if it else -(Ff[k].T@(w[k]*64*f[k]))
    if it==0: f0=f.copy()
    r=r-Gf[kg].T@(gw[kg]*64*(g0[kg]-tg[kg]))
    d=spsolve(M.tocsc(),r); h=h0.copy(); h[free]+=d
f=F@h; d=h-h0; print('steeper',(abs(Gr@h)>CAP*1.1).sum(),abs(Gr@h).max()); print('after',it,'folds over .19:',(abs(f)>.19).sum(),'over .13',(abs(f)>.13).sum(),'over .10',(abs(f)>LIM).sum(),'most',abs(f).max()); print('nodes moved over 5 cm',(abs(d)>.05).sum(),'over .5 m',(abs(d)>.5).sum(),'most',abs(d).max())
k=abs(f)>.15; print(np.round(X[k][:,2:4]).astype(int).tolist()[:12])
h.reshape(HM,HN).astype('f4').tofile('h20c.bin')
