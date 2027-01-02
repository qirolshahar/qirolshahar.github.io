
# with the walls closed: how far is it to walk round each of them, and where is the narrowest gap on that way
import pickle,math,numpy as np,collections,json,heapq,time
from PIL import Image,ImageDraw,ImageFilter
import os; S=os.environ['WORK']+'/'
walls,geo,seg,_,own=pickle.load(open(S+'geo.pkl','rb')); good,fl,ends,H=pickle.load(open(S+'close.pkl','rb')); W=set(walls); bad=W-good
K=[k for g,(ks,t) in enumerate(geo) if g not in bad for k in ks]; A=np.array([[*k[0],*k[1]] for k in K]+[[*q[i],*q[(i+1)%4]] for *_,q in fl for i in range(4)]); lo=np.minimum(A[:,:2],A[:,2:]); hi=np.maximum(A[:,:2],A[:,2:])
R=.35; X=14; n=int(2*X/R); res={}; t0=time.time()
for w in good:
    (a0,a1),(b0,b1)=ends[w]; cx=(a0[0]+a1[0]+b0[0]+b1[0])/4; cz=(a0[1]+a1[1]+b0[1]+b1[1])/4; u=(b0[0]-a0[0],b0[1]-a0[1]); l=math.hypot(*u); m=(-u[1]/l,u[0]/l)
    k=(lo[:,0]<cx+X)&(hi[:,0]>cx-X)&(lo[:,1]<cz+X)&(hi[:,1]>cz-X); im=Image.new('L',(n,n),0); d=ImageDraw.Draw(im)
    for x0,z0,x1,z1 in A[k]: d.line([(x0-cx+X)/R,(z0-cz+X)/R,(x1-cx+X)/R,(z1-cz+X)/R],fill=255,width=1)
    a=np.array(im.filter(ImageFilter.MaxFilter(3)))>0
    def cell(s):
        for r_ in np.arange(.6,2.6,.2):
            x,y=int((m[0]*s*r_+X)/R),int((m[1]*s*r_+X)/R)
            if not a[y,x]: return x,y
    s0,s1=cell(1),cell(-1)
    if not s0 or not s1: res[w]=None; continue
    D=np.full((n,n),1e9); D[s0[1],s0[0]]=0; h=[(0,s0)]; F={}; way=None
    while h:
        q,p=heapq.heappop(h)
        if p==s1: way=q*R; break
        if q>D[p[1],p[0]]: continue
        for dx,dy,c in((1,0,1),(-1,0,1),(0,1,1),(0,-1,1),(1,1,1.414),(1,-1,1.414),(-1,1,1.414),(-1,-1,1.414)):
            x,y=p[0]+dx,p[1]+dy
            if 0<=x<n and 0<=y<n and not a[y,x] and q+c<D[y,x]: D[y,x]=q+c; F[x,y]=p; heapq.heappush(h,(q+c,(x,y)))
    if way is None: res[w]=None; continue
    P=[s1]
    while P[-1]!=s0: P.append(F[P[-1]])
    res[w]=(way,[(cx-X+(x+.5)*R,cz-X+(y+.5)*R) for x,y in P[::2]])
c=collections.Counter('closed' if r is None else '<10' if r[0]<10 else '<20' if r[0]<20 else '<30' if r[0]<30 else 'far' for r in res.values()); print(c,round(time.time()-t0,1)); pickle.dump(res,open(S+'round.pkl','wb'))
