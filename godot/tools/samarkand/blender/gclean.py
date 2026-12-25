# gclean.py BIN : the scans cleaned for walking: loose pieces of scanned trees go, Registan's square is levelled (people and
# flower pots the photographs caught) and marked as floor, which the game paves itself (colour red = 0)
import json,sys,os,shutil,numpy as np,shapely
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components as cc
from scipy import ndimage as nd
B=sys.argv[1]+'/'
if not os.path.exists(B+'scan_raw.bin') or os.path.getmtime(B+'scan_raw.bin')<os.path.getmtime(B+'scan.bin')-1 and '--fresh' in sys.argv:shutil.copy(B+'scan.bin',B+'scan_raw.bin');shutil.copy(B+'scan.json',B+'scan_raw.json')
d=json.load(open(B+'scan_raw.json'));f=np.fromfile(B+'scan_raw.bin',np.uint8);FL={q['name']:q for q in json.load(open(B+'floor.json'))}
g=lambda p,k,t,w:np.frombuffer(f[p[k][0]:p[k][0]+p[k][1]].tobytes(),t).reshape(-1,w).copy()
P=d['parts'];A=[dict(p=g(p,'p','<f4',3)+np.array(p['o'],np.float32),n=g(p,'n','<f4',3),uv=g(p,'uv','<f4',2),col=g(p,'col',np.uint8,4),i=g(p,'i','<i4',3)) for p in P]
for mon in('registan','goramir','bibixonim'):
    J=[j for j,p in enumerate(P) if p['mon']==mon];V=np.concatenate([A[j]['p'] for j in J]);off=np.cumsum([0]+[len(A[j]['p']) for j in J]);F=np.concatenate([A[j]['i']+o for j,o in zip(J,off)]);_,w=np.unique(np.round(V/.02).astype(np.int64),axis=0,return_inverse=True);T=w.ravel()[F];m=T.max()+1
    _,l=cc(coo_matrix((np.ones(len(T)*2),(np.r_[T[:,0],T[:,1]],np.r_[T[:,1],T[:,2]])),shape=(m,m)),directed=False);c=l[T[:,0]];ar=np.bincount(c,np.linalg.norm(np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]),axis=1)/2);keep=c==ar.argmax();print(mon,'loose triangles gone',int((~keep).sum()));k=0
    for j in J:n=len(A[j]['i']);A[j]['i']=A[j]['i'][keep[k:k+n]];k+=n
    if mon!='registan':continue
    q=FL[mon];H=np.array(q['h'],np.float32).reshape(q['d'],q['w']);H[H<-900]=np.nan;x0,z0=q['x0'],q['z0'];W_,D_=q['w'],q['d']
    # the highest thing over every metre: where it stays under 2.5 m there is only the square
    top=np.full((D_,W_),-99.,np.float32)
    for j in J:
        a=A[j];t=a['p'][a['i']];n_=6;r=np.random.default_rng(1);ar_=np.linalg.norm(np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]),axis=1)/2;k=np.maximum(2,np.ceil(ar_*6)).astype(int);i=np.repeat(np.arange(len(t)),k);u=r.random((len(i),2));s=u.sum(1)>1;u[s]=1-u[s];s=t[i,0]+(t[i,1]-t[i,0])*u[:,:1]+(t[i,2]-t[i,0])*u[:,1:];ix=(s[:,0]-x0).astype(int).clip(0,W_-1);iz=(s[:,2]-z0).astype(int).clip(0,D_-1);np.maximum.at(top,(iz,ix),s[:,1])
    h0=np.where(np.isfinite(H),H,np.nanmedian(H));flat=nd.median_filter(h0,21);lev=np.abs(h0-flat)<.45;op=(top-flat<2.6)&(top>-90)&np.isfinite(H)&lev;op=nd.binary_opening(op,iterations=2);lab,n=nd.label(op);sz=np.bincount(lab.ravel());sz[0]=0;big=sz.argmax();op=lab==big;hl,hn=nd.label(~op);hs=np.bincount(hl.ravel());op|=hs[hl]<60;PL=shapely.Polygon([(696+a_/3,-403+b_/3) for a_,b_ in((322,497),(472,470),(526,762),(360,790))]);X_,Z_=np.meshgrid(np.arange(W_)+x0+.5,np.arange(D_)+z0+.5);op=shapely.contains_xy(PL,X_,Z_)&(op|(top-flat<2.6));inn=op;F0=nd.gaussian_filter(nd.median_filter(h0,9),2.0);print('square',int(op.sum()),'m2',[int(v) for v in(np.flatnonzero(op.any(0)).min()+x0,np.flatnonzero(op.any(0)).max()+x0,np.flatnonzero(op.any(1)).min()+z0,np.flatnonzero(op.any(1)).max()+z0)],'height',F0[op].min().round(2),F0[op].max().round(2));np.save(B+'square.npy',op)
    sn=0
    for j in J:
        a=A[j];p=a['p'];ix=(p[:,0]-x0).astype(int).clip(0,W_-1);iz=(p[:,2]-z0).astype(int).clip(0,D_-1);h=nd.map_coordinates(F0,[p[:,2]-z0-.5,p[:,0]-x0-.5],order=1,mode='nearest');low=p[:,1]-h;s=inn[iz,ix]&(np.abs(low)<2.8);p[s,1]=h[s];a['n'][s]=(0,1,0);fl=shapely.contains_xy(PL,p[:,0],p[:,2])&op[iz,ix]&(np.abs(p[:,1]-h)<.35)&(s|(a['n'][:,1]>.8));a['col'][fl,0]=0;sn+=int(s.sum())
    print('levelled corners',sn)
# where the scan has no floor the city's ground is missing too (it was cut out for the scan): slabs from the kerb to the scan's own floor
FT=json.load(open(sys.argv[1]+'/../../out/fit.json'));cj=json.load(open(B+'city.json'));cf=np.memmap(B+'city.bin',np.uint8,'r')
G_=np.concatenate([np.frombuffer(cf[r['ground'][0]:sum(r['ground'])].tobytes(),'<f4').reshape(-1,3,3)+np.array(r.get('o',[0,0,0]),np.float32)*[1,0,1] for r in cj['parts'] if r['kind']=='solid' and r['ground'][1]])
def pts(t,k_):
    c_=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]);a_=np.linalg.norm(c_,axis=1);t=t[np.abs(c_[:,1])>.8*a_];a_=a_[np.abs(c_[:,1])>.8*a_]/2;k=np.maximum(1,np.ceil(a_*k_)).astype(int);i=np.repeat(np.arange(len(t)),k);u=np.random.default_rng(1).random((len(i),2));s_=u.sum(1)>1;u[s_]=1-u[s_];return t[i,0]+(t[i,1]-t[i,0])*u[:,:1]+(t[i,2]-t[i,0])*u[:,1:]
for mon in('registan','goramir','bibixonim'):
    PG=shapely.Polygon(FT[mon]['cut']).buffer(0);big_=PG.buffer(1.6);x0,z0,x1,z1=[int(np.floor(v))-1 for v in big_.bounds[:2]]+[int(np.ceil(v))+1 for v in big_.bounds[2:]];w,h_=x1-x0+1,z1-z0+1     # nodes on whole metres
    def low(p,pick):
        ix=np.round(p[:,0]-x0).astype(int);iz=np.round(p[:,2]-z0).astype(int);ok=(ix>=0)&(iz>=0)&(ix<w)&(iz<h_);k=iz[ok]*w+ix[ok];y=p[ok,1];o=np.lexsort((y,k));k=k[o];y=y[o];R=np.full(w*h_,np.nan);st=np.flatnonzero(np.r_[True,k[1:]!=k[:-1]]) if len(k) else np.array([],int);cn=np.diff(np.r_[st,len(k)]);R[k[st]]=y[st+(cn*pick).astype(int).clip(0,np.maximum(cn-1,0))];return R.reshape(h_,w)
    m=(G_[:,:,0].max(1)>x0)&(G_[:,:,0].min(1)<x1)&(G_[:,:,2].max(1)>z0)&(G_[:,:,2].min(1)<z1);city=low(pts(G_[m],14),.3)
    J=[j for j,p in enumerate(P) if p['mon']==mon];scan=low(np.concatenate([pts(A[j]['p'][A[j]['i']],14) for j in J]),.2);med=np.nanmedian(scan);scan[np.abs(scan-med)>3.4]=np.nan
    X,Z=np.meshgrid(np.arange(w)+x0,np.arange(h_)+z0);inside=shapely.contains_xy(PG,X,Z);city[shapely.contains_xy(PG.buffer(-1.5),X,Z)]=np.nan
    loc=nd.generic_filter(np.where(np.isfinite(scan),scan,np.nan),lambda v:np.nanmedian(v) if np.isfinite(v).sum()>4 else np.nan,9);scan[np.abs(scan-loc)>.7]=np.nan
    K=np.where(np.isfinite(city),city-.02,np.where(np.isfinite(scan),scan-.10,np.nan));fx=np.isfinite(K);j_=nd.distance_transform_edt(~fx,return_distances=False,return_indices=True);Y=K[tuple(j_)]
    for _ in range(400):
        Y2=(np.roll(Y,1,0)+np.roll(Y,-1,0)+np.roll(Y,1,1)+np.roll(Y,-1,1))/4;Y=np.where(fx,Y,Y2)
    deep=nd.distance_transform_edt(shapely.contains_xy(PG,X,Z))
    miss=~np.isfinite(scan)&shapely.contains_xy(big_,X,Z)&~(np.isfinite(city)&~shapely.contains_xy(PG.buffer(.8),X,Z))&((deep<16) if mon!='goramir' else True);miss|=shapely.contains_xy(big_,X,Z)&(deep<2.6);miss=nd.binary_dilation(miss,iterations=1)&shapely.contains_xy(big_,X,Z)
    c=miss[:-1,:-1]|miss[1:,:-1]|miss[:-1,1:]|miss[1:,1:];c&=shapely.contains_xy(big_,X[:-1,:-1]+.5,Z[:-1,:-1]+.5);qz,qx=np.nonzero(c);nn=np.stack([qz*w+qx,qz*w+qx+1,(qz+1)*w+qx+1,(qz+1)*w+qx],1);tr=np.concatenate([nn[:,[0,1,2]],nn[:,[0,2,3]]]);us,iv=np.unique(tr,return_inverse=True);iv=iv.reshape(-1,3)
    v=np.stack([X.ravel()[us],Y.ravel()[us],Z.ravel()[us]],1).astype(np.float32);gy,gx=np.gradient(Y);n=np.stack([-gx.ravel()[us],np.ones(len(us)),-gy.ravel()[us]],1);n/=np.linalg.norm(n,axis=1)[:,None]
    co=np.full((len(us),4),255,np.uint8);co[:,0]=0;big_j=min(J,key=lambda j:np.hypot(*(np.array(P[j]['o'])[[0,2]]-[X.mean(),Z.mean()])));a=A[big_j]
    t_=a['p'][a['i'][:200]];up_=np.cross(t_[:,1]-t_[:,0],t_[:,2]-t_[:,0]);agree=np.sign((up_*a['n'][a['i'][:200,0]]).sum());f_=np.cross(v[iv[0,1]]-v[iv[0,0]],v[iv[0,2]]-v[iv[0,0]])[1]
    if np.sign(f_)!=agree:iv=iv[:,::-1]
    b=len(a['p']);A[big_j]=dict(p=np.concatenate([a['p'],v]),n=np.concatenate([a['n'],n.astype(np.float32)]),uv=np.concatenate([a['uv'],np.zeros((len(us),2),np.float32)]),col=np.concatenate([a['col'],co]),i=np.concatenate([a['i'],(iv+b).astype(a['i'].dtype)]));np.savez(sys.argv[1]+'/../../tmpl/dbg_'+mon+'.npz',city=city,scan=scan,miss=miss,Y=Y,x0=x0,z0=z0,inside=inside);print(mon,'slabs',len(iv),'to',P[big_j]['key'],'height',Y.ravel()[us].min().round(2),Y.ravel()[us].max().round(2),'of nodes city',int(np.isfinite(city).sum()),'scan',int(np.isfinite(scan).sum()))
out=open(B+'scan.bin','wb')
def put(a):a=np.ascontiguousarray(a);o=out.tell();out.write(a.tobytes());return [o,a.nbytes]
for p,a in zip(P,A):
    o=np.array(p['o'],np.float32);used,inv=np.unique(a['i'].ravel(),return_inverse=True);p.update(p=put((a['p'][used]-o).astype('<f4')),n=put(a['n'][used].astype('<f4')),uv=put(a['uv'][used].astype('<f4')),col=put(a['col'][used]),i=put(inv.astype('<i4')),nv=len(used),nt=len(a['i']))
out.close();json.dump(d,open(B+'scan.json','w'));print('CLEAN',sum(p['nt'] for p in P))
