# edgecut.py DIR keep.pkl SHEET...: which triangles of the town's ground go past the town's edge, and what is left of them (for edgecut.gd).
# keep.pkl (outer/cover.py): the town, and what the land beyond it does not cover
import numpy as np,pickle,shapely,sys
D=sys.argv[1]+'/'; C=pickle.load(open(sys.argv[2],'rb')); shapely.prepare(C)
for sh in sys.argv[3:]:
    A=np.fromfile(D+sh+'_tri.bin','f4').reshape(-1,11).astype(float); P=A[:,2:].reshape(-1,3,3)[:,:,[0,2]]; T=shapely.polygons(P); ar=shapely.area(T); k=np.nonzero(~shapely.covers(C,T)&(ar>1e-5))[0]
    I=shapely.intersection(T[k],C); out=[]; n=0; lost=0.
    for j,g in zip(k,I):
        lost+=ar[j]-g.area
        if ar[j]-g.area<.02: continue
        n+=1; a,b,c=P[j]; M=np.linalg.inv(np.array([[a[0]-c[0],b[0]-c[0]],[a[1]-c[1],b[1]-c[1]]])); up=(b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]); some=False
        for q in getattr(g,'geoms',[g]):
            if q.geom_type!='Polygon' or q.area<1e-3: continue
            for t in shapely.constrained_delaunay_triangles(q).geoms:
                if t.area<1e-5: continue
                z=np.array(t.exterior.coords)[:3]; s=(z[1,0]-z[0,0])*(z[2,1]-z[0,1])-(z[1,1]-z[0,1])*(z[2,0]-z[0,0]); z=z if s*up>0 else z[[0,2,1]]; w=(M@(z-c).T).T; w=np.clip(np.c_[w,1-w.sum(1)],0,1); w/=w.sum(1)[:,None]
                out.append(np.r_[A[j,0],A[j,1],1,w.ravel()]); some=True
        if not some: out.append(np.r_[A[j,0],A[j,1],0,np.zeros(9)])
    out=np.array(out).reshape(-1,12)
    out.astype('f4').tofile(D+sh+'_cut.bin'); print(sh,'triangles past the edge',n,'cut into',int(out[:,2].sum()),'m2 taken off',round(lost))
