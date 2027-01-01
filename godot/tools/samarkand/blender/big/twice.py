# twice.py SHEET [fix] : houses in the finished plan that stand in one another (a large one is made of several pieces; raise.py may have missed some when it took the old one out): the older goes
import sys,json,pickle,os,collections,numpy as np,shapely; from shapely import STRtree; from shapely.geometry import Polygon,MultiPoint
S='/tmp/claude-0/s/512271166213/scratchpad/'; w=sys.argv[1]; O=S+w+'/out'; I={'sam':'in_town','sam2':'in_south','sam4':'in_strip'}[w]; P=lambda p:Polygon(p[0],p[1:]).buffer(0); L=json.load(open(O+'/layout2.json')); J=json.load(open(S+'sam4/inf/'+I+'.json')); OLD=json.load(open(S+'old/v156/'+I+'.json'))+json.load(open(S+'old/v156/layout2_'+w+'.json'))['buildings']
D=pickle.load(open(O+'/full.pkl','rb')); D0=pickle.loads(__import__('zstandard').ZstdDecompressor().decompress(open(S+'old/v156/'+w+'.pkl.zst','rb').read(),max_output_size=1<<32)); nB0=1+max(int(v[:,1].max()) for v in D0['wid'].values() if len(v)); del D0
M=collections.defaultdict(list)
for k,x in D['wid'].items():
    V=np.asarray(D['wall'][k][0]).reshape(-1,4,3); m=V[:,:,[0,2]].reshape(len(V),-1); o=np.argsort(x[:,1],kind='stable'); u,s=np.unique(x[o,1],return_index=True)
    for h,a,b in zip(u,s,list(s[1:])+[len(o)]): M[int(h)].append(m[o[a:b]].reshape(-1,2))
H=sorted(M); g=[]
for h in H:
    q=np.concatenate(M[h]); g.append(MultiPoint(q).convex_hull)
g=np.array(g,object); ok=np.array([x.geom_type=='Polygon' and x.area>4 for x in g]); T=STRtree(g); dup=collections.Counter(); G=set(); ex=[]
cur=[P(b['p']) for b in L['buildings']]+[P(b['p']) for b in J]; TC=STRtree(cur); MP_={h:np.concatenate(M[h]) for h in H}
def fits(h):      # how well the walls of this number lie on the outline of one of today's houses
    q=MP_[h]; c=g[i_[h]].centroid; best=0
    for k in TC.query(g[i_[h]].buffer(1),'intersects'): best=max(best,float((shapely.distance(shapely.points(q),cur[k].exterior)<.75).mean())*(1 if shapely.contains_xy(cur[k].buffer(.9),q[:,0],q[:,1]).mean()>.8 else .3))
    return best
i_={h:i for i,h in enumerate(H)}
for i in np.nonzero(ok)[0]:
    for j in T.query(g[i],'intersects'):
        if j<=i or not ok[j]: continue
        a=g[i].intersection(g[j]).area; r=a/min(g[i].area,g[j].area)
        if r<.45 or a<6: continue
        old_i,old_j=H[i]<nB0,H[j]<nB0
        if old_i and old_j: dup['both old']+=1; continue
        fi,fj=fits(H[i]),fits(H[j]); k='old in new' if old_i and not old_j else 'both new'; dup[k]+=1
        if a>.8*min(g[i].area,g[j].area) and (k=='old in new' or fi+.15<fj or a>.9*max(g[i].area,g[j].area)): G.add(H[i]); ex.append((round(a),round(fi,2),round(fj,2),k,[round(v) for v in g[i].centroid.coords[0]]))
print(w,'numbers',len(H),'old below',nB0,dict(dup),'to go',len(G)); print(sorted(ex,reverse=True)[:14])
pickle.dump(G,open(S+f'big/twice_{w}.pkl','wb'))
left=[]
for i in np.nonzero(ok)[0]:
    if H[i] in G: continue
    f=None
    for j in T.query(g[i],'intersects'):
        if j==i or not ok[j] or H[j] in G: continue
        a=g[i].intersection(g[j]).area
        if a>.45*g[i].area and a>6 and H[j]>=nB0:
            f=fits(H[i]) if f is None else f
            if f<.6: left.append((round(f,2),round(a),round(g[i].area),[round(v) for v in g[i].centroid.coords[0]],H[i]<nB0)); break
print('left over, fits badly',len(left),sorted(left)[:12])
if 'fix' in sys.argv and G:
    GA=np.array(sorted(G)); nW=len(D['walls']); dead=np.zeros(nW,bool); W_=D['wid']
    for k in W_: w_=W_[k]; dead[w_[np.isin(w_[:,1],GA)&(w_[:,0]>=0),0]]=True
    for k in W_: w_=W_[k]; dead[w_[~np.isin(w_[:,1],GA)&(w_[:,0]>=0),0]]=False
    mp=np.cumsum(~dead)-1; mp[dead]=-1
    for k in W_:
        w_=W_[k]; a=~np.isin(w_[:,1],GA); V,U,F,C=D['wall'][k]; q=np.repeat(a,4); n=int(a.sum()); i=np.arange(n)[:,None]*4; D['wall'][k]=(np.asarray(V)[q],np.asarray(U)[q],np.concatenate([i+[0,1,2],i+[0,2,3]]).astype(np.int32),np.asarray(C)[q]); st=np.asarray(D['wst'][k]); D['wst'][k]=st[a] if len(st)==len(a) else st; w_=w_[a].copy(); w_[:,0]=np.where(w_[:,0]>=0,mp[w_[:,0]],w_[:,0]); D['wid'][k]=w_
    for k in D['roof']:
        r=D['roof'][k]; b=np.asarray(D['roofb'][k]); a=~np.isin(b,GA); F=np.asarray(r[2]).reshape(-1,3); F=F[a[F].all(1)]; t=np.cumsum(a)-1; D['roof'][k]=(np.asarray(r[0])[a],np.asarray(r[1])[a],t[F].astype(np.int32))+tuple(np.asarray(q)[a] if hasattr(q,'__len__') and len(q)==len(a) else q for q in r[3:]); D['roofb'][k]=b[a]
    D['units']=[tuple(u[:8])+(int(mp[int(u[8])]),)+tuple(u[9:]) for u in D['units'] if int(u[8])<0 or mp[int(u[8])]>=0]; D['walls']=np.asarray(D['walls'])[~dead]; ns=np.asarray(D['nosolid'],int); D['nosolid']=mp[ns][mp[ns]>=0]; D['inf']=(int((~dead[:D['inf'][0]]).sum()),D['inf'][1]) if D.get('inf') else None
    if 'raised' in D and D['raised']: D['raised']=(int((~dead[:D['raised'][0]]).sum()),D['raised'][1])
    for k in('raised0',): D[k]=(int((~dead[:D[k][0]]).sum()),D[k][1]) if D.get(k) else D.get(k)
    pickle.dump(D,open(O+'/full.pkl.new','wb'),4); os.replace(O+'/full.pkl.new',O+'/full.pkl'); print('gone: walls',nW,'->',len(D['walls']))
