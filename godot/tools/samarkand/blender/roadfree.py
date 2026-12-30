# roadfree.py FULL.PKL NET.json : pieces of the added houses' walls and gates that stand on a carriageway go (the map of streets came later than the houses)
import sys,pickle,json,collections,numpy as np,shapely
from shapely.geometry import LineString
from shapely.strtree import STRtree
D=pickle.load(open(sys.argv[1],'rb')); W=np.asarray(D['walls'],float); a0=D['inf'][0]; E=json.load(open(sys.argv[2]))['edges']; B=np.array([LineString(np.array(e['p']).reshape(-1,2)).buffer(max(e['w']/2-.7,.9),cap_style=2) for e in E],object); T=STRtree(B); L=shapely.linestrings(W[:,:4].reshape(-1,2,2)); i,j=T.query(L,predicate='intersects'); own={}
for n,a in D['wid'].items():
    for k,h in a[:,:2] if len(a) else []: own[int(k)]=int(h)
bad=collections.defaultdict(list)
for k,e in zip(i,j):
    l=L[k].intersection(B[e]).length
    if k>=a0 and l>.05 and k in own and W[k,5]-W[k,4]>.4: bad[own[k]].append((round(l,1),int(k),E[e]['n'],E[e]['k'],E[e]['w']))
for h,q in bad.items():
    ks=[k for k,o in own.items() if o==h]; c=W[ks][:,:2].mean(0); print(h,'walls',len(ks),'at',c.round(),'size',(W[ks][:,:2].max(0)-W[ks][:,:2].min(0)).round(1),'high',round(W[ks][:,5].max()-W[ks][:,4].min(),1),sorted(q)[-1])
if len(sys.argv)>3:
    dr=set(int(x) for x in sys.argv[3].split(',')); gone=[k for k,o in own.items() if o in dr]; print('taken away',dr,len(gone))
    for n,(v,u,f,c) in list(D['wall'].items()):
        w=D['wid'][n]
        if not len(w): continue
        k=~np.isin(w[:,1],list(dr))
        if k.all(): continue
        m=np.repeat(k,4); q=np.arange(k.sum())[:,None]*4; D['wall'][n]=(v[m],u[m],np.concatenate([q+[0,1,2],q+[0,2,3]]).astype(np.int32),c[m]); D['wid'][n]=w[k]
        if n in D['wst']: D['wst'][n]=D['wst'][n][k]
    D['units']=[u for u in D['units'] if u[8] not in set(gone)]
    for n,b in D['roofb'].items(): v,u,f=D['roof'][n][:3]; f=np.asarray(f).reshape(-1,3); D['roof'][n]=(v,u,f[~np.isin(b[f[:,0]],list(dr))])
    D['nosolid']=np.array(sorted(set(D.get('nosolid',np.zeros(0,int)).tolist())|set(gone)),int); pickle.dump(D,open(sys.argv[1],'wb'))
