# reface.py W FULL.PKL LABELS KEYS FRONTDIR : houses get the storeys, walls, gates, shops and colours that the street photographs show, in the finished city.
#   LABELS  lines "key look floors tint [gate w|b|g|t|n] [shop] [green|red|zinc roof]"; KEYS json: key -> house of the map ("nc.json", "tc.json")
# Every sheet needs it once, also one without labels: seven pictures that hardly any house had make room for new ones.
import sys,json,math,random,pickle,collections,re,os,numpy as np,shapely
from shapely.geometry import Polygon,Point
from shapely.strtree import STRtree
W_,PKL,LAB,KEYS=sys.argv[1:5]; PRE=sys.argv[5] if len(sys.argv)>5 else ''; O=os.path.dirname(PKL); D=pickle.load(open(PKL,'rb')); TM=json.load(open(O+'/tmed.json'))
if D.get('reface'): sys.exit('refaced already')
BR=(.847,.757,.655); NEWT={'pnl_a':(9,3.4,(.876,.876,.874)),'pgw':(4.5,3.4,(.876,.876,.874)),'pgb':(4.5,3.4,(.876,.876,.874)),'pgg':(4.5,3.4,(.876,.876,.874)),'shu_a':(9,3.9,(.876,.876,.874)),'alu_a':(9,4.2,(.87,.87,.868)),'scr_a':(4,3.3,(.95,.95,.95))}
RET={'yw_a':BR,'yw_u':BR,'hov_a':BR,'gat_a':BR,'gat_b':BR,'gat_c':BR}      # printed again, of lighter brick
OLDTM={k:np.array(v) for k,v in TM.items()}; TILE=D['tile']
if 'pnl_a' not in TM:
    for k,(w,h,c) in NEWT.items(): TM[k]=list(c)
    for k,c in RET.items(): TM[k]=list(c)
for k,(w,h,c) in NEWT.items(): TILE[k]=(w,h)
hexc=lambda h:np.array([int(h[i:i+2],16)/255 for i in(0,2,4)])
def tf(t,h): c=hexc(h)*.95/np.array(TM[t]); return tuple(float(v) for v in c/max(1,c.max()))
WALL=D['wall']; WID=D['wid']; WST=D['wst']; UN=[list(u) for u in D['units']]; W=np.array(D['walls'],float)
Q={}      # tile -> [corners (n,4,3), uv (n,4,2), colour (n,3), wall and house (n,2), looks at the street (n)]
for t,(v,uv,f,c) in WALL.items():
    n=len(WID[t]); assert len(v)==4*n,(t,len(v),n); Q[t]=[np.asarray(v,np.float64).reshape(n,4,3),np.asarray(uv,np.float64).reshape(n,4,2),np.asarray(c,np.float64).reshape(n,4,-1),np.asarray(WID[t]).reshape(n,2),np.asarray(WST[t]).reshape(n) if t in WST else np.zeros(n,np.int8)]
def add(t,q):
    if t in Q: Q[t]=[np.concatenate([a,b.astype(a.dtype)]) for a,b in zip(Q[t],q)]
    else: Q[t]=[np.asarray(a) for a in q]
def recol(c,a,b): c=c*(OLDTM[a]/np.array(TM[b])); return c/np.maximum(1,c.max(-1,keepdims=True))
# ---- the seven that leave, and the brick that got lighter
MOVE={'shop0':[('shop3',0,1)],'shop4':[('shop3',0,1)],'shop8':[('shop7',0,1)],'kv_up':[('neo_m',0,1)],'pub_a':[('arc_u',0,1)],'bay_u':[('yb_up',0,.5),('yb_up',.5,1)],'bb9':[('neo_g',0,.47),('neo_t',.47,1)]}
for t,to in MOVE.items():
    if t not in Q: continue
    v,uv,c,w,s=Q.pop(t)
    for n,a,b in to:
        q=v.copy(); y0,y1=v[:,0,1],v[:,2,1]; q[:,0,1]=q[:,1,1]=y0+(y1-y0)*a; q[:,2,1]=q[:,3,1]=y0+(y1-y0)*b; u=uv.copy(); u[:,:2,1]=0; u[:,2:,1]=1; add(n,[q,u,recol(c,t,n),w,s])
for t in RET:
    if t in Q: Q[t][2]=recol(Q[t][2],t,t)
U=[]
for u in UN:
    t=u[0]
    if t in MOVE:
        for n,a,b in MOVE[t]:
            r=list(u); h=u[7]*TILE[t][1]; r[0]=n; r[2]=u[2]+h*a; r[6]=u[6]*TILE[t][0]/TILE[n][0]; r[7]=h*(b-a)/TILE[n][1]; r[11:14]=[float(x) for x in recol(np.array(u[11:14],float),t,n)]; U.append(r)
    else:
        if t in RET: u[11:14]=[float(x) for x in recol(np.array(u[11:14],float),t,t)]
        U.append(u)
UN=U; print('pictures moved',{t:sum(1 for u in D['units'] if u[0]==t) for t in MOVE})
# ---- which walls belong to which house
names=list(Q); T_=np.concatenate([np.full(len(Q[t][3]),i) for i,t in enumerate(names)]); I_=np.concatenate([np.arange(len(Q[t][3])) for t in names]); WH=np.concatenate([Q[t][3] for t in names]); YL=np.concatenate([Q[t][0][:,:,1].min(1) for t in names]); YH=np.concatenate([Q[t][0][:,:,1].max(1) for t in names]); ST_=np.concatenate([Q[t][4] for t in names])
side=np.isin(T_,[i for i,t in enumerate(names) if t in('eave','gable','par_a','par_b')]); od=np.argsort(WH[:,1],kind='stable'); hs,st=np.unique(WH[od,1],return_index=True); OF={int(h):od[a:b] for h,a,b in zip(hs,st,list(st[1:])+[len(od)])}; UW=collections.defaultdict(list)
for i,u in enumerate(UN): UW[int(u[8])].append(i)
nI=D['inf'][1] if D.get('inf') and isinstance(D['inf'],tuple) else 10**9
FOOT={}      # house -> its great walls [(wall, base)], the top
def great(h):
    ix=OF[h]; ix=ix[~side[ix]]; ws=np.unique(WH[ix,0]); ws=ws[ws>=0]; o=[]
    for w in ws:
        j=ix[WH[ix,0]==w]
        if W[w,5]-W[w,4]<2.0 or abs(YL[j].min()-W[w,4])>.06: continue
        k=j[np.abs(YL[j]-W[w,4])<.06]; o.append((int(w),float(YH[k].min())))
    if not o: return None
    tp=max(W[w,5] for w,_ in o); return [(w,b) for w,b in o if W[w,5]>tp-.35],float(tp)
L=json.load(open(W_+'/out/layout2.json')); B=[b for b in L['buildings'] if b.get('p')]; PB=[Polygon(b['p'][0],b['p'][1:]).buffer(0) for b in B]; BID={b['id']:i for i,b in enumerate(B)}
MID=(W[:,0:2]+W[:,2:4])/2; HOF=np.full(len(W),-1,int); HOF[WH[~side,0]]=WH[~side,1]; ok=np.flatnonzero((HOF>=0)&(HOF<nI)&(W[:,5]-W[:,4]>2)); WT=STRtree(shapely.points(MID[ok]))
def houses(p):
    c=collections.Counter(); g=p.boundary
    for i in WT.query(p.buffer(.5),predicate='intersects'):
        w=ok[int(i)]
        if g.distance(Point(*MID[w]))<.30: c[int(HOF[w])]+=1
    o=[]
    for h,n in c.items():
        g_=great(h)
        if g_ and n>=.5*len(g_[0]): o.append(h)
    return o
# ---- the recipes
S9=('wpl_plain','wpl_plain')
def recipe(k,n,shop,r):
    up=lambda t,h,m:[[t,h]]*max(0,m); new=lambda m:[['nbk_u',6.2]]*(m//2)+([['htl_u',3.3]] if m%2 else [])
    if k=='pan': return [['pnl_a',3.4]]+up('htl_u',3.2,n-1),'wpl_plain'
    if k=='ybp': return [['hov_a',3.15]]+up('yw_u',3.1,n-1),'rus_plain'
    if k=='ywl': return [['yw_a',3.6]]+up('yw_u',3.1,n-1),'rus_plain'
    if k=='red': return [['glz_a' if shop else 'kb_a',3.9 if shop else 3.6]]+up('kb_up',3.2,n-1),'rus_plain'
    if k=='alu': return [['alu_a',4.2]]+up('htl_u',3.3,n-1),'wpl_plain'
    if k=='shu': return [['shu_a',3.9]]+up('htl_u',3.3,n-1),'wpl_plain'
    if k=='glz': return [['glz_a',3.9]]+up('htl_u',3.3,n-1),'wpl_plain'
    if k=='cafe': return [['caf_a',3.9]]+up('htl_u',3.3,n-1),'wpl_plain'
    if k=='htl': return [['glz_a' if shop else 'kv_a',3.9]]+up('htl_u',3.3,n-1),'wpl_plain'
    if k=='rc': return [['glz_a' if shop else ['rc_a','rc_b','rc_a'],3.9 if shop else 4.4 if n==1 else 4.2]]+up('rc_a',4.1,n-1),'wpl_plain'
    if k=='yb': return [['glz_a' if shop else 'yb_a',3.8 if shop else 3.6]]+up('yb_up',3.1,n-1),'rus_plain'
    if k=='arc': return [['glz_a' if shop else 'arc_a',3.9 if shop else 4.3]]+up('arc_u',3.8,n-1),'wbr_plain'
    if k=='neo': return [['glz_a' if shop else 'neo_g',4.1]]+up('neo_m',3.5,n-2)+([['neo_t',4.2]] if n>1 else []),'wst_plain'
    if k=='sov': return [['glz_a' if shop else 'kv_a',3.9]]*(n%2 or (n==1))+[['sov_u',7.2]]*(n//2),'wst_plain'
    if k=='khr': return [['glz_a' if shop else 'kv_a',3.9]]*(n%2)+[['khr_u',6.2]]*(n//2),'wpl_plain'
    if k=='nbk': return ([['glz_a' if shop else 'neo_g',4.1]]+new(n-1)),'wpl_plain'
    if k=='doms': return [['glz_a' if shop else 'neo_g',4.1]]+new(n-1),'wpl_plain'
    if k=='twr': return [['neo_g',4.2],['twr_u',3.05*(n-1)]],'wst_plain'
    if k=='dom': return [['dom_2',5.6]]*(n//2),'pub_plain'
    if k=='gls': return [['gl9',9.0]],'wst_plain'
    if k in('so_a','kb_a','mah_c'): return [[k,3.6]]+up('kb_up' if k=='kb_a' else 'htl_u',3.1,n-1),'rus_plain' if k=='kb_a' else 'wpl_plain'
    raise KeyError(k)
BACK={'glz_a':'wpl_plain','caf_a':'wpl_plain','alu_a':'wpl_plain','shu_a':'wpl_plain','pnl_a':'wpl_plain','hov_a':'rus_plain','neo_g':'neo_m','arc_a':'arc_u','gl9':'wst_plain','rc_b':'rc_a','yw_a':'yw_u','yb_a':'yb_up','kb_a':'kb_up','so_a':'wpl_plain','mah_c':'wpl_plain','kv_a':'htl_u'}
GATE={'pnl_a':{'w':'pgw','b':'pgb','g':'pgg','t':'pgg'},'hov_a':{'w':'gat_a','b':'gat_c','g':'gat_b','t':'gat_b'}}
NQ=collections.defaultdict(list); NU=[]; DEAD=np.zeros(len(T_),bool); DEADU=set(); DY=collections.defaultdict(float); RC={}; cn=collections.Counter(); DONE={}
def put(t,w,h,a,d,s0,s1,ya,yb,u0,u1,c,street): NQ[t].append((((a[0]+d[0]*s0,ya,a[1]+d[1]*s0),(a[0]+d[0]*s1,ya,a[1]+d[1]*s1),(a[0]+d[0]*s1,yb,a[1]+d[1]*s1),(a[0]+d[0]*s0,yb,a[1]+d[1]*s0)),((u0,0),(u1,0),(u1,1),(u0,1)),c,(w,h),street))
def reface(h,k,n,tint,gate,shop,roof,seed):
    g=great(h)
    if not g: cn['no walls']+=1; return
    ws,tp=g; r=random.Random(seed); st,pl=recipe(k,n,shop,r); base=float(np.median([b for _,b in ws])); hh=sum(q[1] for q in st)*r.uniform(.985,1.02)/sum(q[1] for q in st); top=base+sum(q[1] for q in st)*hh; dh=top-tp; pt=tf(pl,tint); wset={w for w,_ in ws}; ix=OF[h]
    streets=[(float(np.hypot(*(W[w,2:4]-W[w,0:2]))),w) for w,_ in ws if any(UN[i][8]==w for i in UW.get(w,()))]; gw=max(streets)[1] if streets else -1
    lookst={w for _,w in streets}
    for i in ix:
        if not side[i] and int(WH[i,0]) in wset: DEAD[i]=True
        else: DY[int(i)]=dh
    for w in {int(WH[i,0]) for i in ix}-wset:
        if w>=0 and W[w,4]>tp-.6: W[w,4:6]+=dh
    for w in wset:
        for i in UW.get(w,()): DEADU.add(i)
        a=W[w,0:2].copy(); d=W[w,2:4]-a; l=float(np.hypot(*d)); d=d/max(l,1e-6); y0=W[w,4]; W[w,5]=top; put(pl,w,h,a,d,0,l,y0,base,0,l/6,tuple(v*.78 for v in pt),0); y=base; s_=w in lookst
        for j,(t,hq) in enumerate(st):
            hq=hq*hh; tl=[t] if isinstance(t,str) else t
            if not s_: tl=[BACK.get(tl[0],tl[0])]
            wt=TILE[tl[0]][0]
            if tl[0].endswith('plain') or l<wt*(.5 if s_ else .7) and not(tl[0] in GATE and l>1.5):
                q=tl[0] if tl[0].endswith('plain') else pl; put(q,w,h,a,d,0,l,y,y+hq,0,l/6,tf(q,tint),0); y+=hq; continue
            seg=[(0,l,None)]
            if j==0 and s_ and w==gw and tl[0] in GATE and gate in GATE[tl[0]] and l>3.6:
                gt=GATE[tl[0]][gate]; wg=min(TILE[gt][0],l)
                if l-wg<1.7: seg=[(0,l,gt)]
                else: s=(l-wg)*r.uniform(.2,.8); s=0 if s<1.5 else l-wg if l-wg-s<1.5 else s; seg=[q for q in((0,s,None),(s,s+wg,gt),(s+wg,l,None)) if q[1]-q[0]>.05]
            for s0,s1,gt in seg:
                ln=s1-s0
                if gt is None and tl[0] in GATE and ln<4.3: c=tf(tl[0],tint); m=max(1,round(ln/3))/3 if tl[0]=='pnl_a' else ln/wt; put(tl[0],w,h,a,d,s0,s1,y,y+hq,0,m,c,int(s_)); continue
                m=1 if gt else max(1,round(ln/wt)); nv=1 if hq<TILE[tl[0]][1]*1.6 or len(st)<3 else max(1,round(hq/TILE[tl[0]][1]))
                for e in range(m):
                    q=gt or tl[e%len(tl)]; u0,u1=s0+ln*e/m,s0+ln*(e+1)/m; c=tf(q,tint)
                    for v in range(nv):
                        ya,yb=y+hq*v/nv,y+hq*(v+1)/nv; put(q,w,h,a,d,u0,u1,ya,yb,0,1,c,int(s_))
                        if s_: NU.append([q,float(a[0]+d[0]*u0),float(ya),float(a[1]+d[1]*u0),float(d[0]),float(d[1]),(u1-u0)/TILE[q][0],(yb-ya)/TILE[q][1],w,u0/l,u1/l,*c])
            y+=hq
    DY[-h-1]=dh; cn['houses']+=1; cn['new storeys']+=abs(dh)>1.2
LK=[]; V=json.load(open(KEYS)); V={v['k']:v for v in V}; GONE=set(); YARD={}
# what a photograph shows from the street has nothing before it: the houses and yard walls that were put there by rule (infcity.py) go
if nI<10**9:
    iw=np.flatnonzero(HOF>=nI); HT=STRtree(shapely.linestrings(W[iw][:,:4].reshape(-1,2,2)))
    for l in open(LAB):
        w=l.split()
        if not w or w[0][0]=='#' or w[0][0]!=PRE or w[0] not in V: continue
        v=V[w[0]]; p=np.array([v['x'],v['z']]); m=(np.array(v['a'])+np.array(v['e']))/2; e=[m+(np.array(q)-m)*.8 for q in(v['a'],v['e'])]; e=[q-(q-p)/max(np.hypot(*(q-p)),1e-6)*.7 for q in e]; g=Polygon([p,*e])
        if g.is_valid and g.area>.5: GONE|={int(h) for h in HOF[iw[HT.query(g,predicate='intersects')]]}
        # a yard whose wall stands at the pavement while its house lies further back: the wall takes the place of what was put there
        if w[1] in('pan','ybp','ywl'):
            r_=shapely.LineString([p,m-(m-p)/np.hypot(*(m-p))*.6]); hit=[(shapely.LineString(W[k][:4].reshape(2,2)).intersection(r_).distance(Point(p)),int(HOF[k])) for k in iw[HT.query(r_,predicate='intersects')]]
            if hit:
                dn,h=min(hit); gr=great(h)
                if gr and np.hypot(*(m-p))-dn>4 and h not in YARD: YARD[h]=[(w[1],w[3],next((q for q in w[4:] if q in('w','b','g','t','n')),'n'))]+[(*[float(x) for x in W[k,:5]],float(b),any(True for _ in UW.get(k,()))) for k,b in gr[0]]
    for h in GONE:
        for i in OF[h]: DEAD[i]=True
        for w in {int(WH[i,0]) for i in OF[h]}:
            if w>=0:
                W[w,5]=W[w,4]
                for i in UW.get(w,()): DEADU.add(i)
    print('put there by rule, gone again',len(GONE),'a yard wall in its place',len(YARD))
for l in open(LAB):
    w=l.split()
    if not w or w[0][0]=='#' or w[0][0]!=PRE or w[0] not in V: continue
    i=BID.get(V[w[0]]['id'])
    if i is None: cn['not on the map']+=1; continue
    k,n,tint=w[1],int(w[2]),w[3]; rest=w[4:]; gate=next((q for q in rest if q in('w','b','g','t','n')),'n'); shop=any(q in('shop','cafe','hotel') for q in rest); roof=next((q for q in rest if q in('green','red','zinc')),None); b=B[i]; lk=b.get('look') or {}; src=lk.get('src'); lv=max(b.get('lv') or 1,1)
    if src in('landmark','statue') or b.get('st')=='sacred': cn['stays '+str(src)]+=1; continue
    hs_=houses(PB[i])
    if not hs_: cn['house not found']+=1; continue
    for h in hs_:
        if roof: RC[h]=roof
        if k=='-' or h in DONE: continue
        if src=='flats' and n<.5*lv: cn['a wall before flats: stays']+=1; continue
        reface(h,k,n,tint,gate,shop and k not in('shu','alu','glz','cafe'),roof,V[w[0]]['id']); DONE[h]=1
    if k!='-': LK.append((PB[i].centroid.x,PB[i].centroid.y,k,n,tint,gate,shop,roof,i))
print('from pictures',dict(cn)); c0=cn['houses']
# ---- the houses beside them that no picture shows: the same kinds of wall, in the same shares
PLAINK=('pan','ybp','ywl','so_a','rc','arc','yb','kb_a','mah_c','red'); C=[q for q in LK if q[2] in PLAINK and q[3]<3 and not q[6]]; done={q[8] for q in LK}
if C:
    P=np.array([(q[0],q[1]) for q in C])
    for i,b in enumerate(B):
        if i in done or (b.get('look') or {}).get('src')!='neighbour' or b.get('st')=='sacred' or PB[i].area>650 or PB[i].area<25: continue
        c=PB[i].centroid; d=np.hypot(P[:,0]-c.x,P[:,1]-c.y); near=np.argsort(d)[:4]; near=near[d[near]<95]
        if len(near)<1 or (b.get('look') or {}).get('kind') in('shop','cafe','hotel','restaurant'): continue
        hs_=[h for h in houses(PB[i]) if h not in DONE]
        if not hs_ or not any(UW.get(w) for h in hs_ for w,_ in great(h)[0]): continue
        r=random.Random(b['id']*7+3); q=C[int(near[r.choices(range(len(near)),weights=[1/(8+d[j]) for j in near])[0]])]; o=r.randint(-7,5); tint=''.join('%02x'%max(0,min(250,int(q[4][z:z+2],16)+o+r.randint(-3,3))) for z in(0,2,4))
        for h in hs_: reface(h,q[2],q[3],tint,q[5] if q[5]!='n' or r.random()<.35 else r.choice('wbgb'),False,None,b['id']); DONE[h]=1
        if r.random()<.45 and q[7]:
            for h in hs_: RC[h]=q[7]
print('and beside them',cn['houses']-c0,'all',dict(cn))
# ---- back into the city
out={}; oi=0
for ti,t in enumerate(names):
    v,uv,c,w,s=Q[t]; m=T_==ti; ii=np.flatnonzero(m); dy=np.array([DY.get(int(i),0.) for i in ii]); v=v.copy(); v[:,:,1]+=dy[:,None]; keep=~DEAD[ii]; out[t]=[v[keep],uv[keep],c[keep],w[keep],s[keep]]
for t,q in NQ.items():
    z=[np.array([x[0] for x in q],float),np.array([x[1] for x in q],float),np.repeat(np.array([x[2] for x in q],float)[:,None],4,1),np.array([x[3] for x in q]),np.array([x[4] for x in q],np.int8)]
    out[t]=z if t not in out else [np.concatenate([a,b.astype(a.dtype)]) for a,b in zip(out[t],z)]
D['wall']={}; D['wid']={}; D['wst']={}
for t,(v,uv,c,w,s) in out.items():
    n=len(v); i=np.arange(n)*4; f=np.concatenate([np.stack([i,i+1,i+2],1),np.stack([i,i+2,i+3],1)]) if n else np.zeros((0,3),int); D['wall'][t]=(v.reshape(-1,3).astype(np.float32),uv.reshape(-1,2).astype(np.float32),f,c.reshape(4*n,-1).astype(np.float32)); D['wid'][t]=w; D['wst'][t]=s
D['units']=[tuple(u) for i,u in enumerate(UN) if i not in DEADU]+[tuple(u) for u in NU]; D['walls']=W.astype(D['walls'].dtype)
# the roofs go up and down with their walls; green, dark red and bare tin as the pictures show
TIN={'green':('zinc',(.42,.72,.56)),'red':('red',(1.,1.,1.)),'zinc':('zinc',(1.,1.,1.))}; R=D['roof']; RB=D['roofb']; COL={k:np.ones((len(R[k][0]),3),np.float32) for k in R}
for k in list(R):
    v,uv,f=R[k][:3]; v=np.array(v); hb=np.asarray(RB[k]); f=np.asarray(f).reshape(-1,3); f=f[~np.isin(hb[f[:,0]],list(GONE))]; d=np.array([DY.get(-int(h)-1,0.) for h in hb]); v[:,1]+=d.astype(v.dtype); R[k]=(v,uv,f)
mv=collections.defaultdict(list)
for k in('zinc','slate','red'):
    if k not in R: continue
    v,uv,f=R[k]; hb=np.asarray(RB[k]); f=np.asarray(f).reshape(-1,3); hf=hb[f[:,0]]; go=np.array([int(h) in RC for h in hf])
    if not go.any(): continue
    for h in np.unique(hf[go]):
        to,tc=TIN[RC[int(h)]]; ff=f[(hf==h)]; ux,inv=np.unique(ff.ravel(),return_inverse=True); mv[to].append((v[ux],np.asarray(uv)[ux],inv.reshape(-1,3),hb[ux],np.tile(np.array(tc,np.float32),(len(ux),1))))
    R[k]=(v,uv,f[~go])
for k,q in mv.items():
    v,uv,f=R[k]; V_,U_,F_,H_,C_=[v],[np.asarray(uv)],[np.asarray(f).reshape(-1,3)],[np.asarray(RB[k])],[COL[k]]; m=len(v)
    for a,b_,c,d,e in q: V_.append(a); U_.append(b_); F_.append(c+m); H_.append(d); C_.append(e); m+=len(a)
    R[k]=(np.concatenate(V_),np.concatenate(U_),np.concatenate(F_)); RB[k]=np.concatenate(H_); COL[k]=np.concatenate(C_)
for k in R: R[k]=(R[k][0],R[k][1],R[k][2],COL[k])
print('roofs painted',sum(len(q) for q in mv.values()),'of',len(RC))
# name boards on walls that have no shop any more go; the others sit on the new band
ch={h for h in DONE}; kb=[]; wl=np.array(sorted(w for h in ch for w,_ in great(h)[0]) if ch else [],int); lost=0
for b in D['board']:
    x,y,z=b[:3]; j=-1
    if len(wl):
        A=W[wl,0:2]; E=W[wl,2:4]-A; l2=np.maximum((E**2).sum(1),1e-6); t=np.clip(((np.array([x,z])-A)*E).sum(1)/l2,0,1); d=np.hypot(*(A+E*t[:,None]-[x,z]).T); j=int(d.argmin())
        if d[j]<.9:
            if W[wl[j],5]<y+.35 : lost+=1; continue
    kb.append(b)
D['board']=kb; print('boards gone',lost,'of',lost+len(kb)); D['reface']=1; D['newdoors']=sorted({int(x[3][0]) for q in NQ.values() for x in q})
json.dump(TM,open(O+'/tmed.json','w')); D['yardfront']=list(YARD.values()); pickle.dump(D,open(PKL,'wb'),4); print('walls',len(W),'units',len(D['units']))
