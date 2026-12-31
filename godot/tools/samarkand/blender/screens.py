# screens.py W FULL.PKL : the bent screens of pierced sheet metal that stand on both sides of the road to the station, between the pavement and the houses. Once, after reface.py.
import sys,json,math,pickle,collections,numpy as np,shapely
from shapely.geometry import LineString,Point
from shapely.strtree import STRtree
W_,PKL=sys.argv[1:3]; D=pickle.load(open(PKL,'rb')); L=json.load(open(W_+'/out/layout2.json')); F=D['flat']
if D.get('screens'): sys.exit('they stand already')
SIDE=[(1293683458,1),(136894992,1)]; Z0,Z1=-1566.,-1136.; R={r['id']:r for r in L['roads']}
def tri(l): v,f=np.asarray(F[l][0],float),np.asarray(F[l][2]).reshape(-1,3); return v[f]
def tree(ls): t=np.concatenate([tri(l) for l in ls if l in F]); n=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]); t=t[np.abs(n[:,1])>.6*np.maximum(np.linalg.norm(n,axis=1),1e-9)]; t=t[(t[:,:,2].min(1)<Z1+60)&(t[:,:,2].max(1)>Z0-60)&(t[:,:,0].min(1)<-60)&(t[:,:,0].max(1)>-330)]; return t,STRtree(shapely.polygons(t[:,:,[0,2]]))
road=tree(['asphalt','asphalt2','service','parking']); walk=tree(['walk','ped','lane','kerb','stone','granite']); allg=tree([k for k in F if k not in('paint','track','patch','patch2','yellow','hole','cap')]); W=np.asarray(D['walls'],float); near=np.flatnonzero((W[:,1]>Z0-40)&(W[:,1]<Z1+40)&(W[:,0]>-330)&(W[:,0]<-60)&(W[:,5]-W[:,4]>1.5)); HT=STRtree(shapely.linestrings(W[near][:,:4].reshape(-1,2,2)))
on=lambda t,x,z:len(t[1].query(Point(x,z),predicate='intersects'))>0
def ground(x,z):
    best=None
    for i in allg[1].query(Point(x,z),predicate='intersects'):
        a,b,c=allg[0][int(i)]; M=np.array([[a[0],b[0],c[0]],[a[2],b[2],c[2]],[1,1,1]])
        try: k=np.linalg.solve(M,[x,z,1])
        except np.linalg.LinAlgError: continue
        y=float(k@[a[1],b[1],c[1]]); best=y if best is None else max(best,y)
    return best
new=[]; mid=np.mean([np.array(R[i]['p'])[:,0].mean() for i,_ in SIDE])
for rid,_ in SIDE:
    r=R[rid]; g=LineString(r['p']); out=1 if np.array(r['p'])[:,0].mean()>mid else -1; pts=[]
    for s in np.arange(0,g.length,1.):
        p=g.interpolate(s); q=g.interpolate(min(s+.5,g.length)); p0=g.interpolate(max(s-.5,0)); d=np.array([q.x-p0.x,q.y-p0.y]); d/=max(np.hypot(*d),1e-6); n=np.array([d[1],-d[0]]); n=n if n[0]*out>0 else -n
        if not Z0<p.y<Z1: continue
        o=r['w']/2-.6; last=None; ok=False
        while o<r['w']/2+9:
            x,z=p.x+n[0]*o,p.y+n[1]*o
            if on(road,x,z): last=o
            elif on(walk,x,z): last=o
            elif o-(last or o)>.45: ok=True; break
            o+=.15
        hd=HT.query_nearest(Point(p.x+n[0]*o,p.y+n[1]*o),return_distance=True)[1]; pts.append((s,p.x,p.y,n[0],n[1],o-.1,ok and (len(hd)==0 or hd[0]>.7)))
    P=np.array(pts,float); off=P[:,5].copy()
    good=P[:,6]>0; run=[]; 
    for i in range(len(P)+1):
        if i<len(P) and good[i] and (not run or abs(off[i]-off[run[-1]])<.9): run.append(i); continue
        if len(run)>=8:
            q=np.array([[P[j,1]+P[j,3]*np.median(off[max(run[0],j-6):min(run[-1],j+6)+1]),P[j,2]+P[j,4]*np.median(off[max(run[0],j-6):min(run[-1],j+6)+1])] for j in run]); new.append((q,P[run].mean(0)[3:5]))
        run=[i] if i<len(P) and good[i] else []
WL=[list(w) for w in D['walls']]; h=max(int(np.asarray(w)[:,1].max()) for w in D['wid'].values() if len(w))+1; V=[];U=[];C=[];I=[];UN=[]; tot=0
for q,n in new:
    g=LineString(q); m=max(1,round(g.length/4)); e=[g.interpolate(g.length*i/m) for i in range(m+1)]
    for a,b in zip(e[:-1],e[1:]):
        a,b=np.array([a.x,a.y]),np.array([b.x,b.y]); l=float(np.hypot(*(b-a))); ys=[ground(*(a+(b-a)*t)) for t in(.02,.5,.98)]; ys=[y for y in ys if y is not None]
        if l<2.4 or not ys: continue
        y0=min(ys)-.10; y1=max(ys)+3.25; tot+=l
        d=(b-a)/l; f=np.array([-d[1],d[0]])
        for A,B_,o in((a,b,f),(b,a,-f)):      # one face to the road, one to the houses
            A,B_=A+o*.05,B_+o*.05; k=len(WL); WL.append([A[0],A[1],B_[0],B_[1],y0,y1]); dd=(B_-A)/l; V.append([(A[0],y0,A[1]),(B_[0],y0,B_[1]),(B_[0],y1,B_[1]),(A[0],y1,A[1])]); U.append([(0,0),(1,0),(1,1),(0,1)]); C.append([(.97,.98,1.)]*4); I.append((k,h)); UN.append(('scr_a',float(A[0]),y0,float(A[1]),float(dd[0]),float(dd[1]),l/4,(y1-y0)/3.3,k,0.,1.,.97,.98,1.))
    h+=1
n=len(V); i=np.arange(n)*4; f=np.concatenate([np.stack([i,i+1,i+2],1),np.stack([i,i+2,i+3],1)]); D['wall']['scr_a']=(np.array(V,np.float32).reshape(-1,3),np.array(U,np.float32).reshape(-1,2),f,np.array(C,np.float32).reshape(-1,3)); D['wid']['scr_a']=np.array(I); D['wst']['scr_a']=np.ones(n,np.int8); D['units']=list(D['units'])+UN; D['walls']=np.array(WL,D['walls'].dtype); D['screens']=1
pickle.dump(D,open(PKL,'wb'),4); print('runs',len(new),[ (round(float(q[0][0])),round(float(q[0][1])),round(float(q[-1][1]))) for q,_ in new][:24],'metres',round(tot),'panels',n//2)
