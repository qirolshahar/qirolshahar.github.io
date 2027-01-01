# h20c.bin -> h20d.bin: the land beside the town's own ground. It meets the town where it ends (rim.npy, from rim.py), and between that and
# the open land it is smooth: no towers and pits of one grid point (one stood 17 m high beside a street), no street folded and none steeper than one in seven
import pickle,json,numpy as np,shapely,scipy.sparse as sp
from scipy.sparse.linalg import spsolve
from scipy.ndimage import median_filter
HX,HZ,HS,HN,HM=-4300.,-6400.,20.,321,451; n=HN*HM; H=np.fromfile('h20c.bin','f4').reshape(HM,HN).astype(float); D=pickle.load(open('plan.pkl','rb')); CITY=D['CITY']; shapely.prepare(CITY)
def W(x,z):
    u=(x-HX)/HS; v=(z-HZ)/HS; i=np.floor(u).astype(int); j=np.floor(v).astype(int); u=u-i; v=v-j; lo=u+v<1; a,r,d,b=j*HN+i,j*HN+i+1,(j+1)*HN+i,(j+1)*HN+i+1; k=np.arange(len(x))
    return sp.coo_matrix((np.r_[np.where(lo,1-u-v,0),np.where(lo,u,1-v),np.where(lo,v,1-u),np.where(lo,0,u+v-1)],(np.r_[k,k,k,k],np.r_[a,r,d,b])),shape=(len(x),n)).tocsr()
E=json.load(open('net.json')); E=E['edges'] if isinstance(E,dict) else E; X=[]
for e in E:
    l=shapely.LineString(np.array(e['p'],float).reshape(-1,2)); s=np.arange(0,l.length+.01,2.)
    if len(s)<10: continue
    q=shapely.get_coordinates(shapely.line_interpolate_point(l,s)); ins=shapely.contains_xy(CITY,q[:,0],q[:,1]); inn=(q[:,0]>HX+2)&(q[:,0]<HX+HS*(HN-1)-2)&(q[:,1]>HZ+2)&(q[:,1]<HZ+HS*(HM-1)-2)&~ins; k=np.arange(4,len(q)-4); k=k[inn[k]&inn[k-4]&inn[k+4]]
    if len(k): X.append(np.hstack([q[k-4],q[k],q[k+4]]))
X=np.vstack(X); F=(W(X[:,0],X[:,1])-2*W(X[:,2],X[:,3])+W(X[:,4],X[:,5]))/8.
# the grade of the streets: between points 8 and 16 m apart
S_='/tmp/claude-0/s/512271166213/scratchpad/'; qa,qb=[],[]
for e in json.load(open('m/net.json'))['edges']+json.load(open(S_+'sam4/gameD/bin/net.json'))['edges']:
    l=shapely.LineString(np.array(e['p'],float).reshape(-1,2))
    if l.length<6: continue
    c=shapely.get_coordinates(shapely.line_interpolate_point(l,np.arange(0,l.length+.01,min(8.,l.length))))
    for w in(1,2):
        if len(c)>w: qa.append(c[:-w]); qb.append(c[w:])
qa=np.concatenate(qa); qb=np.concatenate(qb); inn=lambda q:(q[:,0]>HX+2)&(q[:,0]<HX+HS*(HN-1)-2)&(q[:,1]>HZ+2)&(q[:,1]<HZ+HS*(HM-1)-2)
k=inn(qa)&inn(qb)&(~shapely.contains_xy(CITY,qa[:,0],qa[:,1])|~shapely.contains_xy(CITY,qb[:,0],qb[:,1])); qa,qb=qa[k],qb[k]; U=sp.diags(1/np.hypot(*(qb-qa).T))@(W(qb[:,0],qb[:,1])-W(qa[:,0],qa[:,1])); U=U.tocsr(); STEEP=.14
# and how far a street leans to one side: a wide one hardly at all
va,vb,vw,vc=[],[],[],[]
for e in json.load(open('m/net.json'))['edges']+json.load(open(S_+'sam4/gameD/bin/net.json'))['edges']:
    l=shapely.LineString(np.array(e['p'],float).reshape(-1,2)); w=max(5.,float(e.get('w',6.)))
    if l.length<8 or e.get('u',0): continue
    s=np.arange(2.,l.length-1.,6.); c=shapely.get_coordinates(shapely.line_interpolate_point(l,s)); c2=shapely.get_coordinates(shapely.line_interpolate_point(l,s+1.)); d=c2-c; d/=np.maximum(np.hypot(*d.T),1e-6)[:,None]; o=np.c_[-d[:,1],d[:,0]]*w/2
    va.append(c-o); vb.append(c+o); vw.append(np.full(len(c),w)); vc.append(np.full(len(c),.05 if int(e.get('k',1))>=3 else .09))
va,vb,vw,vc=(np.concatenate(q) for q in(va,vb,vw,vc)); k=inn(va)&inn(vb)&(shapely.distance(CITY,shapely.points((va+vb)/2))>28);      # (beside the town its own edge says how high)
va,vb,vw,vc=va[k],vb[k],vw[k],vc[k]; V=(sp.diags(1/vw)@(W(vb[:,0],vb[:,1])-W(va[:,0],va[:,1]))).tocsr()
R=np.load('rim.npy'); M=W(R[:,0],R[:,1]); y=R[:,2]
jj,ii=np.divmod(np.arange(n),HN); pt=shapely.points(HX+ii*HS,HZ+jj*HS); near=~shapely.dwithin(D['SPUR'],pt,45.); deep=shapely.contains(CITY.buffer(-45),pt); free=near&~deep&~shapely.dwithin(D['LOT']['yard'],pt,30.); dist=shapely.distance(CITY,pt)
h0=np.where(free&(abs(H-median_filter(H,7)).ravel()>2.5),median_filter(H,7).ravel(),H.ravel()); stay=np.where(dist<60,.002,.002+.03*np.clip((dist-60)/110,0,1))
g=np.arange(n).reshape(HM,HN); a=g[:,1:-1].ravel(); b=g[1:-1].ravel()
def second(c,o): m=len(c); return sp.coo_matrix((np.r_[np.ones(m),-2*np.ones(m),np.ones(m)],(np.tile(np.arange(m),3),np.r_[c-o,c,c+o])),shape=(m,n)).tocsr()
L=sp.vstack([second(a,1),second(b,HN)]).tocsr(); pa=np.r_[g[:,:-1].ravel(),g[:-1].ravel()]; pb=np.r_[g[:,1:].ravel(),g[1:].ravel()]; ne=len(pa); Gr=sp.coo_matrix((np.r_[-np.ones(ne),np.ones(ne)],(np.tile(np.arange(ne),2),np.r_[pa,pb])),shape=(ne,n)).tocsr()/HS; Gr=Gr[free[pa]|free[pb]]
k=np.asarray(abs(M[:,free]).sum(1)).ravel()>0; M=M[k]; y=y[k]; k=np.asarray(abs(F[:,free]).sum(1)).ravel()>0; F=F[k]; X=X[k]; U=U[np.asarray(abs(U[:,free]).sum(1)).ravel()>0]; k=np.asarray(abs(V[:,free]).sum(1)).ravel()>0; V=V[k]; vc=vc[k]
def say(t,h): q=abs(V@h); print('   lean 50/90/99 %',np.percentile(q,(50,90,99)).round(3),'of the wide ones',np.percentile(q[vc<.06],(50,90,99)).round(3)); f=F@h; e=M@h-y; s=Gr@h; print(t,'rim 50/90/99 %',np.percentile(abs(e),(50,90,99)).round(2),'over 1 m',(abs(e)>1).sum(),'folds over .15',(abs(f)>.15).sum(),'most',abs(f).max().round(2),'steeper than .5',(abs(s)>.5).sum(),'most',abs(s).max().round(2),'streets steeper than .15',(abs(U@h)>.151).sum(),'most',abs(U@h).max().round(2))
def fit(h0,free,first=6.):
    wf=np.zeros(len(X)); ws=np.zeros(Gr.shape[0]); wu=np.zeros(U.shape[0]); wv=np.zeros(V.shape[0]); LIM,CAP=.11,.42; base=h0.copy(); base[free]=0; h=h0
    for it in range(60):
        e=M@h-y if it else np.zeros(len(y)); we=first/(1+(e/.35)**2)**.5 if it else np.full(len(y),first)
        f=F@h; s=Gr@h; wf=wf*.95+np.maximum(abs(f)/LIM-1,0)*3; ws=ws*.95+np.maximum(abs(s)/CAP-1,0)*4; ts=np.sign(s)*CAP*.9; u=U@h; wu=wu*.96+np.maximum(abs(u)/STEEP-1,0)*12; tu=np.sign(u)*STEEP*.97; v=V@h; wv=np.minimum(wv*.95+np.maximum(abs(v)/vc-1,0)*1.5,40.); tv=np.sign(v)*vc*.9
        A=sp.diags(stay[free])+.02*(L[:,free].T@L[:,free])+M[:,free].T@sp.diags(we)@M[:,free]+F[:,free].T@sp.diags(wf*64)@F[:,free]+Gr[:,free].T@sp.diags(ws*64)@Gr[:,free]+U[:,free].T@sp.diags(wu*200)@U[:,free]+V[:,free].T@sp.diags(wv*40)@V[:,free]
        r=stay[free]*h0[free]-.02*(L[:,free].T@(L@base))+M[:,free].T@(we*(y-M@base))-F[:,free].T@(wf*64*(F@base))+Gr[:,free].T@(ws*64*(ts-Gr@base))+U[:,free].T@(wu*200*(tu-U@base))+V[:,free].T@(wv*40*(tv-V@base)); h=base.copy(); h[free]=spsolve(A.tocsc(),r)
        if it>4 and (abs(F@h)>LIM*1.2).sum()==0 and (abs(Gr@h)>CAP*1.25).sum()==0 and (abs(U@h)>.1502).sum()==0: break
    return h
say('before',H.ravel()); h=fit(h0,free); say('by the rim alone',h)
# the corners both nets share (seam.py) keep the town's own number where that fits in; where it does not it is one the town itself has no ground for
SF=np.load('seamfix.npz'); fx=SF['fix'].ravel(); v=SF['val'].ravel(); good=fx&(abs(v-h)<=.5); print('shared corners',fx.sum(),'of them out of place, within a square of the edge',(fx&~good&(dist+shapely.distance(CITY.boundary,pt)<29)).sum())
h1=np.where(good,v,h); free=free&~good; h=fit(h1,free,20.); say('with the good shared corners',h); np.savez('seamfix2.npz',fix=SF['fix'],val=h.reshape(HM,HN)); it=0
say('after %d'%it,h); d=h-H.ravel(); print('moved over .5 m',(abs(d)>.5).sum(),'most',abs(d).max().round(1)); G2=h.reshape(HM,HN); q=abs(G2-median_filter(G2,5)); print('spikes over 4 m',(q>4).sum(),'most',q.max().round(1)); G2.astype('f4').tofile('h20d.bin')
