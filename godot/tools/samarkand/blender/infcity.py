# raises the added houses with the very same rules as all others and joins them to what stands already
# usage: infcity.py OUTDIR infill.json [x0,z0,x1,z1]     (OUTDIR/{layout2.json,full_noinf.pkl} -> OUTDIR/full.pkl)
import sys,json,pickle,os,shutil,numpy as np
D_=sys.argv[1]; INF=json.load(open(sys.argv[2])); HERE=os.path.dirname(os.path.abspath(__file__)); OLD_=D_+'/full_noinf.pkl'
if not os.path.exists(OLD_): shutil.copy(D_+'/full.pkl',OLD_)
lay=json.load(open(D_+'/layout2.json')); area=','.join(str(v) for v in lay['area']); STRIP=os.path.abspath(D_).endswith('sam4/out')
src=open(HERE+'/city.py').read(); a=src.index("KERB=0.14"); b=src.index("STY={ # style"); c=src.index("res={'flat'")
head=src[:a]
if not STRIP: head=head.replace(head[head.index('REG=(lambda'):head.index('shapely.prepare(REG);')],'REG=box(*CUT); ')
ids={b_['id'] for b_ in INF}
mid=src[b:c].replace("for b in L['buildings']:\n    p=Polygon(b['p'][0],b['p'][1:]).buffer(0)","for b in [q_ for q_ in L['buildings'] if q_['id'] in IDS]:\n    p=Polygon(b['p'][0],b['p'][1:]).buffer(0)")
assert 'IDS' in mid
full=dict(lay); full['buildings']=lay['buildings']+INF; tmp=D_+'/_inf_layout2.json'; json.dump(full,open(tmp,'w')); shutil.copy(D_+'/lots.json',D_+'/_inf_lots.json')
sys.argv=['city.py',tmp,'x',area]+([D_+'/fit.json'] if os.path.exists(D_+'/fit.json') else [])
NS={'IDS':ids,'__name__':'x'}; exec(compile(head+"KERB=0.14\n"+mid,'city.py','exec'),NS); os.remove(tmp); os.remove(D_+'/_inf_lots.json')
WL,SQ,RF,WALLS,UNITS=[NS[k] for k in('WL','SQ','RF','WALLS','UNITS')]; D=pickle.load(open(OLD_,'rb')); nW=len(D['walls']); nB=1+max([int(v.max()) for v in D['roofb'].values() if len(v)]+[int(v[:,1].max()) for v in D['wid'].values() if len(v)])
D['walls']=np.concatenate([D['walls'],np.array(WALLS,np.float32)])
for k,q in WL.items():
    if not len(q): continue
    n=len(q); v=np.array([p for a in q for p in a[:4]],np.float32); u=np.array([p for a in q for p in a[4:8]],np.float32); c=np.repeat(np.array([a[8] for a in q],np.float32),4,0); i=np.arange(n)[:,None]*4; f=np.concatenate([i+[0,1,2],i+[0,2,3]]).astype(np.int32); w=np.array([a[9] for a in q],np.int32); w[:,0]=np.where(w[:,0]>=0,w[:,0]+nW,w[:,0]); w[:,1]+=nB
    st=np.array(SQ.get(k,[0]*n),np.int8); st=st if len(st)==n else np.zeros(n,np.int8)
    if k in D['wall']:
        V,U,F,C=D['wall'][k]; nq=len(V)//4; ow=D['wid'][k]; os_=D['wst'].get(k,np.zeros(nq,np.int8)); os_=os_ if len(os_)==nq else np.zeros(nq,np.int8)
        D['wall'][k]=(np.concatenate([V,v]),np.concatenate([U,u]),np.concatenate([F[:nq],f[:n]+len(V),F[nq:],f[n:]+len(V)]),np.concatenate([C,c])); D['wid'][k]=np.concatenate([ow,w]); D['wst'][k]=np.concatenate([os_,st])
    else: D['wall'][k]=(v,u,f,c); D['wid'][k]=w; D['wst'][k]=st
for k,m in RF.items():
    if not m.n: continue
    v,u,f,b=[np.concatenate(q) for q in(m.v,m.uv,m.f,m.b)]
    if k in D['roof']: V,U,F=D['roof'][k]; D['roof'][k]=(np.concatenate([V,v]),np.concatenate([U,u]),np.concatenate([F,f+len(V)])); D['roofb'][k]=np.concatenate([D['roofb'][k],b+nB])
    else: D['roof'][k]=(v,u,f); D['roofb'][k]=b+nB
D['units']=list(D['units'])+[tuple(q[:8])+(q[8]+nW,)+tuple(q[9:]) for q in UNITS]; D['tile'].update(NS['TILE']); D['inf']=(nW,nB)
pickle.dump(D,open(D_+'/full.pkl','wb')); print('joined: walls',nW,'+',len(WALLS),'units +',len(UNITS),'roof tris +',sum(sum(map(len,m.f)) for m in RF.values()),'wall quads +',sum(map(len,WL.values())))
