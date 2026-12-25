# the floor of the scanned places on a 1 m grid (from their light shapes): people and shadows stand on it
# usage: python gfloor.py W BIN  -> BIN/floor.json
import sys,json,numpy as np,shapely
from scipy import ndimage as nd
W,B=sys.argv[1:3]; FT=json.load(open(W+'/out/fit.json')); T=json.load(open(B+'/scan.json')); D=open(B+'/scan.bin','rb').read(); out=[]
for n in ('registan','goramir','bibixonim'):
    PG=shapely.Polygon(FT[n]['cut']).buffer(.3); x0,z0,x1,z1=[int(np.floor(v)) for v in PG.bounds[:2]]+[int(np.ceil(v)) for v in PG.bounds[2:]]; w,d=x1-x0,z1-z0; G=[[] for _ in range(w*d)]; pts=[]
    for p in T['parts']:
        if p['mon']!=n: continue
        P=np.frombuffer(D,'<f4',p['p'][1]//4,p['p'][0]).reshape(-1,3)+np.array(p['o']); I=np.frombuffer(D,'<i4',p['i'][1]//4,p['i'][0]).reshape(-1,3); t=P[I]; c=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]); a=np.linalg.norm(c,axis=1); up=np.abs(c[:,1])/np.maximum(a,1e-9)>.85; t=t[up]; a=a[up]/2
        # even points on the level triangles, four to the square metre
        k=np.maximum(1,np.ceil(a*6)).astype(int); i=np.repeat(np.arange(len(t)),k); r=np.random.default_rng(1).random((len(i),2)); r[r.sum(1)>1]=1-r[r.sum(1)>1]; pts.append(t[i,0]+(t[i,1]-t[i,0])*r[:,:1]+(t[i,2]-t[i,0])*r[:,1:])
    q=np.concatenate(pts); ix=((q[:,2]-z0).astype(int).clip(0,d-1)*w+(q[:,0]-x0).astype(int).clip(0,w-1)); o=np.lexsort((q[:,1],ix)); ix=ix[o]; y=q[o,1]; st=np.flatnonzero(np.r_[True,ix[1:]!=ix[:-1]]); cnt=np.diff(np.r_[st,len(ix)]); H=np.full(w*d,np.nan); H[ix[st]]=y[st+(cnt*.25).astype(int)]; H=H.reshape(d,w)
    med=np.nanmedian(H); H[np.abs(H-med)>3.2]=np.nan                       # roofs and ledges are no floor
    loc=nd.generic_filter(H,lambda v:np.nanmedian(v) if np.isfinite(v).sum()>4 else np.nan,7); H[np.abs(H-loc)>.8]=np.nan
    bad=~np.isfinite(H); j=nd.distance_transform_edt(bad,return_distances=False,return_indices=True); H=H[tuple(j)]; H=nd.median_filter(H,3)
    X,Z=np.meshgrid(np.arange(w)+x0+.5,np.arange(d)+z0+.5); inn=shapely.contains_xy(PG,X,Z); H=np.where(inn,H,-999.)
    out.append(dict(name=n,x0=x0,z0=z0,w=w,d=d,h=[round(float(v),2) for v in H.ravel()])); print(n,w,d,'median',round(float(med),2),'empty',int((bad&inn).sum()),'of',int(inn.sum()),'range',H[inn].min().round(2),H[inn].max().round(2))
json.dump(out,open(B+'/floor.json','w'))
