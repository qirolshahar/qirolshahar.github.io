# gutter.py DIR SHEET... : the strip of road along every kerb, where dust, sand and dry leaves gather. It lies over the seam
# between the asphalt and the kerb, where the bare ground below showed as a line of grass (gutter_dump.gd before, gutter_in.gd after)
#   DIR/<sheet>_s.bin: one row a piece: a(x y z) b(x y z) c d (outer edge), gap a, gap b, fade a, fade b, metres along
import sys,numpy as np
from shapely import STRtree,polygons,points
D=sys.argv[1]; ROAD=(0,1,2,3); REACH=.95
for sh in sys.argv[2:]:
    K=np.fromfile(f'{D}/{sh}_k.bin','f4').reshape(-1,12).astype(float); K=K[K[:,11]==10]; G=np.fromfile(f'{D}/{sh}_g.bin','f4').reshape(-1,10).astype(float); G=G[np.isin(G[:,9],ROAD)]
    T=G[:,:9].reshape(-1,3,3); tree=STRtree(polygons(T[:,:,[0,2]])); N=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); N=N/np.where(abs(N[:,1:2])<1e-9,1e-9,N[:,1:2])
    def road(p):                      # which piece of road lies under each point (-1: none)
        o=np.full(len(p),-1,int); a,b=tree.query(points(p),predicate='intersects'); o[a]=b; return o
    def high(t,p): return T[t,0,1]-(N[t,0]*(p[:,0]-T[t,0,0])+N[t,2]*(p[:,1]-T[t,0,2]))
    P=K[:,:9].reshape(-1,3,3)[:,:,[0,2]]; d=np.stack([np.hypot(*(P[:,i]-P[:,(i+1)%3]).T) for i in range(3)],1); i=d.argmax(1); r=np.arange(len(P)); a,b=P[r,i],P[r,(i+1)%3]; n=K[:,9:11]; n=n/np.maximum(np.hypot(*n.T),1e-6)[:,None]
    f=(a>b)[:,0]|((a[:,0]==b[:,0])&(a[:,1]>b[:,1])); a,b=np.where(f[:,None],b,a),np.where(f[:,None],a,b); ok=d.max(1)>.05; a,b,n=a[ok],b[ok],n[ok]
    _,u=np.unique(np.c_[a,b,n*3].round(1),axis=0,return_index=True); a,b,n=a[u],b[u],n[u]; L=np.hypot(*(b-a).T)
    gap=np.zeros((len(a),3)); 
    for j,t in enumerate((.15,.5,.85)):
        q=a+(b-a)*t; g=np.full(len(a),9.)
        for w in np.arange(.02,1.25,.06):
            e=g>8; g[np.flatnonzero(e)[road(q[e]+n[e]*w)>=0]]=w
        gap[:,j]=g
    # a road beside it, and nothing else within the strip's reach
    ok=((gap<8).sum(1)>=2); gp=np.where(gap<8,gap,0).max(1); q=a+(b-a)*.5+n*(gp+.55)[:,None]; ok&=road(q)>=0; a,b,n,gp,L=a[ok],b[ok],n[ok],gp[ok],L[ok]
    key={}; 
    for s in range(len(a)):
        for p in(a[s],b[s]): key.setdefault(tuple((p*10).round().astype(int)),[]).append(s)
    def corner(p,s):
        w=key[tuple((p*10).round().astype(int))]; w=[k for k in w if n[k]@n[s]>.2]; m=n[w].sum(0); m/=np.hypot(*m); g=gp[w].max(); return m*min(1/max(m@n[s],.5),1.6),g,float(len(w)>1)
    R=[]
    for s in range(len(a)):
        ma,ga,fa=corner(a[s],s); mb,gb,fb=corner(b[s],s); R.append(np.r_[a[s],b[s],a[s]+ma*(ga+REACH),b[s]+mb*(gb+REACH),ga,gb,fa,fb,L[s]])
    R=np.array(R); m=(R[:,0:2]+R[:,2:4])/2+n*(gp+.5)[:,None]; t=road(m); ok=t>=0; R,t=R[ok],t[ok]; y=np.stack([high(t,R[:,2*k:2*k+2]) for k in range(4)],1)
    for k in(2,3):                     # the outer edge lies on whatever road is there
        u=road(R[:,2*k:2*k+2]); h=u>=0; y[h,k]=high(u[h],R[h,2*k:2*k+2])
    np.c_[R,y].astype('f4').tofile(f'{D}/{sh}_s.bin'); print(sh,'kerb pieces',len(f),'-> road side',len(R),'km',round(R[:,12].sum()/1000,1),'gap 50/90/99 %',np.percentile(R[:,8],[50,90,99]).round(2))
