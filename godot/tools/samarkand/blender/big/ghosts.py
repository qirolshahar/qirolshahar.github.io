# ghosts.py SHEET [fix] : houses in the finished plan that belong to no house of the lists any more (raise.py did not find them) -> out
import sys,json,pickle,os,collections,numpy as np,shapely; from shapely import STRtree; from shapely.geometry import Polygon,Point
S='/tmp/claude-0/s/512271166213/scratchpad/'; w=sys.argv[1]; O=S+w+'/out'; I={'sam':'in_town','sam2':'in_south','sam4':'in_strip'}[w]; P=lambda p:Polygon(p[0],p[1:]).buffer(0); L=json.load(open(O+'/layout2.json')); J=json.load(open(S+'sam4/inf/'+I+'.json')); OLD=json.load(open(S+'old/v156/'+I+'.json'))+[b for b in json.load(open(S+'old/v156/layout2_'+w+'.json'))['buildings']]
A=[P(b['p']) for b in L['buildings']]+[P(b['p']) for b in J]; T=STRtree([a.buffer(.6) for a in A]); ids={b['id'] for b in L['buildings']}|{b['id'] for b in J}; GO=[P(b['p']) for b in OLD if b['id'] not in ids]; TG=STRtree([g.buffer(.6) for g in GO]); D=pickle.load(open(O+'/full.pkl','rb')); M=collections.defaultdict(list)
for k,x in D['wid'].items():
    V=np.asarray(D['wall'][k][0]).reshape(-1,4,3); m=V.mean(1)[:,[0,2]]; o=np.argsort(x[:,1],kind='stable'); u,s=np.unique(x[o,1],return_index=True)
    for h,a,b in zip(u,s,list(s[1:])+[len(o)]): M[int(h)].append(m[o[a:b]])
G=[]
for h,q in M.items():
    q=np.concatenate(q); c=Point(q.mean(0))
    near=lambda t,L_: max([float((shapely.distance(shapely.points(q),L_[i].exterior)<.7).mean()) for i in t.query(c.buffer(25),'intersects')] or [0])
    if near(T,A)<.5 and near(TG,GO)>.8: G.append((h,round(float(q[:,0].mean()),1),round(float(q[:,1].mean()),1)))
print(w,'numbers',len(M),'ghosts',len(G),G[:6])
if 'fix' in sys.argv and G:
    GA=np.array([g[0] for g in G]); nW=len(D['walls']); dead=np.zeros(nW,bool); W_=D['wid']
    for k in W_: w_=W_[k]; dead[w_[np.isin(w_[:,1],GA)&(w_[:,0]>=0),0]]=True
    for k in W_: w_=W_[k]; dead[w_[~np.isin(w_[:,1],GA)&(w_[:,0]>=0),0]]=False
    mp=np.cumsum(~dead)-1; mp[dead]=-1
    for k in W_:
        w_=W_[k]; a=~np.isin(w_[:,1],GA); V,U,F,C=D['wall'][k]; q=np.repeat(a,4); n=int(a.sum()); i=np.arange(n)[:,None]*4; D['wall'][k]=(np.asarray(V)[q],np.asarray(U)[q],np.concatenate([i+[0,1,2],i+[0,2,3]]).astype(np.int32),np.asarray(C)[q]); st=np.asarray(D['wst'][k]); D['wst'][k]=st[a] if len(st)==len(a) else st; w_=w_[a].copy(); w_[:,0]=np.where(w_[:,0]>=0,mp[w_[:,0]],w_[:,0]); D['wid'][k]=w_
    for k in D['roof']:
        r=D['roof'][k]; b=np.asarray(D['roofb'][k]); a=~np.isin(b,GA); F=np.asarray(r[2]).reshape(-1,3); F=F[a[F].all(1)]; t=np.cumsum(a)-1; D['roof'][k]=(np.asarray(r[0])[a],np.asarray(r[1])[a],t[F].astype(np.int32))+tuple(np.asarray(q)[a] for q in r[3:]); D['roofb'][k]=b[a]
    D['units']=[tuple(u[:8])+(int(mp[int(u[8])]),)+tuple(u[9:]) for u in D['units'] if int(u[8])<0 or mp[int(u[8])]>=0]; D['walls']=np.asarray(D['walls'])[~dead]; ns=np.asarray(D['nosolid'],int); D['nosolid']=mp[ns][mp[ns]>=0]; D['inf']=(int((~dead[:D['inf'][0]]).sum()),D['inf'][1]); pickle.dump(D,open(O+'/full.pkl.new','wb'),4); os.replace(O+'/full.pkl.new',O+'/full.pkl'); print('gone',nW,'->',len(D['walls']))
