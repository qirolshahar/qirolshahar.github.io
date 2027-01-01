# mahalla.py FULL.PKL [ROADS.json..] : the houses along the inner streets, which no photograph shows, get the fronts such streets have in
# the pictures: long walls of brick or plaster, a sheet-metal gate, a door, few windows. The colonial fronts stay in the Russian quarter.
# And every front that somebody walking or driving can see from near by gets its real depth (a shape), not only those at the great streets.
# Heights, walls and roofs stay as they are: the light worked out for them stays right.
import sys,json,math,random,pickle,collections,os,numpy as np,shapely
from shapely.strtree import STRtree
PKL=sys.argv[1]; D=pickle.load(open(PKL,'rb')); O=os.path.dirname(PKL); TM=json.load(open(O+'/tmed.json')) if os.path.exists(O+'/tmed.json') else json.load(open(O+'/../../sam/out/tmed.json')); TILE=D['tile']
MORE='walls' in sys.argv      # (v154: hardly any wall that one sees from open ground or from a yard stays without a window)
if D.get('mahalla')==3 or D.get('mahalla')==2 and not MORE: sys.exit('has its inner streets already')
AGAIN=D.get('mahalla') in(1,2)      # (only what came later: the bare walls over open ground)
W=np.asarray(D['walls'],float); FREE=D['free']; U=[tuple(u) for u in D['units']]
GONE=('so_a','rc_a','rc_b','htl_u','arc_a','arc_u','neo_g','neo_m','neo_t','kv_a','col_a','sov_u','khr_u')      # what an inner street has none of
UPB='yw_u'; UPP='htl_u'
WIN={'brick':[('yw_a',5),('hov_a',4)],'clay':[('grg_a',3),('mah_a',3),('mah_plain',3)],'dark':[('kb_a',3),('mah_b',3),('rus_plain',2)],'mix':[('mah_c',3),('mah_a',2),('mah_plain',2)],'yel':[('yb_a',5),('mah_e',2)],'pan':[('pnl_a',5)]}
GATE={'brick':['gat_a','gat_b','gat_c'],'clay':['grg_a'],'dark':['mah_b','kb_a'],'mix':['mah_c'],'yel':['mah_e'],'pan':['pgw','pgb','pgg']}
SHARE={'brick':26,'clay':20,'dark':13,'mix':14,'yel':15,'pan':8}
def russian(x,z): return x<-300 and z>-760        # the quarter west of the citadel
lum=lambda t:np.array(TM[t],float)
Q={}
for t,(v,uv,f,c) in D['wall'].items(): n=len(D['wid'][t]); Q[t]=[np.asarray(v,float).reshape(n,4,3),np.asarray(uv,float).reshape(n,4,2),np.asarray(c,float).reshape(n,4,-1),np.asarray(D['wid'][t]).reshape(n,2),np.asarray(D['wst'][t]).reshape(n)]
UW=collections.defaultdict(list)
for i,u in enumerate(U): UW[int(u[8])].append(i)
H=collections.defaultdict(list)
for t in GONE:
    if t in Q:
        for i,(w,h) in enumerate(Q[t][3]):
            if int(h) in FREE and w>=0: H[int(h)].append((t,i))
dead=collections.defaultdict(set); deadu=set(); new=collections.defaultdict(list); NU=[]; cn=collections.Counter()
def give(t,w,h,a,d,s0,s1,ya,yb,u1,c,st):
    new[t].append((((a[0]+d[0]*s0,ya,a[1]+d[1]*s0),(a[0]+d[0]*s1,ya,a[1]+d[1]*s1),(a[0]+d[0]*s1,yb,a[1]+d[1]*s1),(a[0]+d[0]*s0,yb,a[1]+d[1]*s0)),((0,0),(u1,0),(u1,1),(0,1)),c,(w,h),st))
for h,qs in sorted(H.items()) if not AGAIN else ():
    r=random.Random(h*17+3); ws={int(Q[t][3][i,0]) for t,i in qs}; mx=np.mean([(W[w,0]+W[w,2])/2 for w in ws]); mz=np.mean([(W[w,1]+W[w,3])/2 for w in ws]); tall=max(W[w,5]-W[w,4] for w in ws)
    if tall>7.6: cn['tall']+=1; continue                    # (blocks of flats, institutes)
    if russian(mx,mz) and r.random()>.34: cn['colonial, stays']+=1; continue
    sty=r.choices(list(SHARE),list(SHARE.values()))[0]; cn[sty]+=1
    rows=collections.defaultdict(list)
    for t,i in qs: v=Q[t][0][i]; rows[int(Q[t][3][i,0]),round(float(v[0,1]),2)].append((t,i))
    foot={w:min(y for (k,y) in rows if k==w) for w in ws}; seen=[w for w in ws if UW.get(w)]; gw=max(seen,key=lambda w:np.hypot(*(W[w,2:4]-W[w,0:2]))) if seen else max(ws,key=lambda w:np.hypot(*(W[w,2:4]-W[w,0:2])))
    for (w,y0),q in rows.items():
        a=W[w,0:2]; d=W[w,2:4]-a; l=float(np.hypot(*d)); d=d/max(l,1e-6); S0=[];y1=[];pt=[];st=0
        for t,i in q:
            v=Q[t][0][i]; s=(v[:,[0,2]]-a)@d; S0.append((float(s.min()),float(s.max()))); y1.append(float(v[2,1])); pt.append(Q[t][2][i,0,:3]*lum(t)); st|=int(Q[t][4][i]); dead[t].add(i)
        paint=np.mean(pt,0); y1=float(np.median(y1)); hq=y1-y0; S0.sort(); sp=[list(S0[0])]
        for s,e in S0[1:]:
            if s<sp[-1][1]+.12: sp[-1][1]=max(e,sp[-1][1])
            else: sp.append([s,e])
        for i in UW.get(w,()):
            if y0-.1<U[i][2]<y1-.1 and U[i][0] in GONE: deadu.add(i)
        ground=y0<foot[w]+.3 and y0<W[w,4]+1.6
        for s0,s1 in sp:
            ln=s1-s0; seg=[]
            if not ground: t=UPB if sty in('brick','dark','yel') else UPP; m=max(1,round(ln/TILE[t][0])); seg=[(t,s0+ln*k/m,s0+ln*(k+1)/m) for k in range(m)] if ln>TILE[t][0]*.45 else [('rus_plain' if t==UPB else 'wpl_plain',s0,s1)]
            else:
                # one gate on the longest wall that looks at a street, then windows and bare wall in turn
                g=r.choice(GATE[sty]) if w==gw and ln>3.4 else None; rest=[(s0,s1)]
                if g:
                    wg=min(TILE[g][0]*r.uniform(.96,1.04),ln); wg=ln if ln-wg<1.6 else wg; at=(ln-wg)*r.choice((0,0,1,r.uniform(.25,.75))); at=0 if at<1.6 else ln-wg if ln-wg-at<1.6 else at; seg.append((g,s0+at,s0+at+wg)); rest=[q for q in((s0,s0+at),(s0+at+wg,s1)) if q[1]-q[0]>.05]
                for e0,e1 in rest:
                    le=e1-e0; k=[t for t,_ in WIN[sty]]; p=[z for _,z in WIN[sty]]; m=max(1,round(le/8.)); m=m if le>3.4 else 0
                    if not m: seg.append(('rus_plain' if sty in('brick','dark','yel') else 'mah_plain' if sty!='pan' else 'wpl_plain',e0,e1)); continue
                    last=None
                    for j in range(m):
                        t=r.choices(k,p)[0]
                        if t==last and len(k)>1: t=r.choices(k,p)[0]
                        if sty=='clay' and t=='grg_a' and g=='grg_a': t='mah_plain' if r.random()<.6 else 'mah_a'      # (one garage is enough)
                        if le/m<5.2 and t not in('hov_a','pnl_a') and not t.endswith('plain'): t={'brick':'hov_a','clay':'mah_plain','dark':'rus_plain','mix':'mah_plain','yel':'rus_plain'}.get(sty,t)
                        if not w==gw and not UW.get(w) and t in('mah_b','mah_c','mah_e','kb_a','grg_a'): t='rus_plain' if sty in('dark','yel') else 'mah_plain'
                        seg.append((t,e0+le*j/m,e0+le*(j+1)/m)); last=t
            for t,u0,u1 in seg:
                c=np.minimum(paint/lum(t),1.5); pl=t.endswith('plain'); n=(u1-u0)/6 if pl else 1. if t!='pnl_a' else max(1,round((u1-u0)/3))/3
                give(t,w,h,a,d,u0,u1,y0,y1,n,tuple(float(x) for x in c),0 if pl else st)
                if st and not pl and t!='pnl_a' or st and t=='pnl_a' and n>=1: NU.append((t,float(a[0]+d[0]*u0),float(y0),float(a[1]+d[1]*u0),float(d[0]),float(d[1]),(u1-u0)/TILE[t][0]/(n if t=='pnl_a' else 1),hq/TILE[t][1],w,u0/l,u1/l,*[float(x) for x in c]))
                cn['pieces']+=1
print({k:int(v) for k,v in cn.items()})
for t in set(Q)|set(new):
    q=Q.get(t); m=np.ones(len(q[0]),bool) if q else None
    if q: m[list(dead.get(t,()))]=False; q=[z[m] for z in q]
    x=new.get(t)
    if x:
        k=q[2].shape[2] if q and len(q[2]) else next(z[2].shape[2] for z in Q.values()); c=np.zeros((len(x),4,k)); c[:,:,:3]=np.array([z[2] for z in x])[:,None]; c[:,:,3:]=1
        z=[np.array([z[0] for z in x],float),np.array([z[1] for z in x],float),c,np.array([z[3] for z in x]),np.array([z[4] for z in x])]; q=z if not q else [np.concatenate([a_,b_.astype(a_.dtype)]) for a_,b_ in zip(q,z)]
    Q[t]=q
U=[u for i,u in enumerate(U) if i not in deadu]+NU
# ---- depth for every front near to where one can walk or drive
F=D['flat']; P=[]
for k in('asphalt','asphalt2','lane','service','walk','ped','parking'):
    if k not in F: continue
    v=np.asarray(F[k][0],float); f=np.asarray(F[k][2]).reshape(-1,3); a=v[f]; n=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]); ar=np.linalg.norm(n,axis=1)/2; ok=(np.abs(n[:,1])>.6*2*np.maximum(ar,1e-9))&(ar>.4); a=a[ok]; ar=ar[ok]; rs=np.random.default_rng(3); m=np.minimum(np.ceil(ar/14).astype(int),60); j=np.repeat(np.arange(len(a)),m); q=rs.random((len(j),2)); o=q.sum(1)>1; q[o]=1-q[o]; P.append(a[j,0]+(a[j,1]-a[j,0])*q[:,:1]+(a[j,2]-a[j,0])*q[:,1:])
P=np.concatenate(P); g=np.floor(P[:,[0,2]]/3.5).astype(int); _,i=np.unique(g,axis=0,return_index=True); P=P[i]+[0,1.6,0]; print('places to look from',len(P))
from scipy.spatial import cKDTree
from embreex import rtcore_scene as rs_; from embreex.mesh_construction import TriangleMesh
V=[];Fc=[];b=0
for t,q in Q.items():
    if not len(q[0]) or t in('eave',): continue
    n=len(q[0]); V.append(q[0].reshape(-1,3)); i=np.arange(n)*4+b; Fc+=[np.stack([i,i+1,i+2],1),np.stack([i,i+2,i+3],1)]; b+=4*n
SC=rs_.EmbreeScene(); TriangleMesh(SC,np.concatenate(V)[np.concatenate(Fc)].astype(np.float32)); T_=cKDTree(P[:,[0,2]]); have={}
# ---- a house does not turn a bare wall to a park or an open place: some of its walls there get their windows
G_=[P]
if 'green' in F: v=np.asarray(F['green'][0],float); f=np.asarray(F['green'][2]).reshape(-1,3); m=v[f].mean(1)+[0,1.6,0]; G_.append(m[::max(1,len(m)//30000)])
nopen=sum(map(len,G_))
PG=np.concatenate(G_); TG_=cKDTree(PG[:,[0,2]]); PLAIN={'mah_plain':(('htl_u',52),('mah_a',22),(None,26)),'rus_plain':(('yw_a',58),('yb_a',16),(None,26)),'wpl_plain':(('htl_u',60),(None,40)),'wbr_plain':(('yw_a',62),(None,38)),'wst_plain':(('htl_u',60),(None,40))}; got=collections.Counter(); O_=[];E_=[];K_=[];OP_=[];yo=[];ye=[];yk=[]
for t in PLAIN:
    if t not in Q or not len(Q[t][0]): continue
    v=Q[t][0]; L_=np.hypot(v[:,1,0]-v[:,0,0],v[:,1,2]-v[:,0,2]); hq=v[:,2,1]-v[:,1,1]
    for i in np.flatnonzero((L_>4.4)&(hq>2.5)&(hq<6.9)):
        w,h=Q[t][3][i]
        if int(h) not in FREE or w<0 or v[i,0,1]>W[w,4]+(9. if MORE else 1.75): continue
        q=v[i]; d=(q[1]-q[0])/L_[i]; nx=np.array([-d[2],0,d[0]]); wn=W[w,2:4]-W[w,0:2]; nx*=1 if wn@d[[0,2]]>0 else -1; c=(q[0]+q[2])/2; k=[j for j in TG_.query_ball_point(c[[0,2]],48.) if (PG[j]-c)@nx>3.]
        if MORE: y_=[c+nx*.15]*9; yo.extend(y_); ye.extend([nx*math.cos(a_)+d*math.sin(a_)-np.array([0,.03,0]) for a_ in np.radians([-56,-40,-26,-12,0,12,26,40,56])]); yk.extend([(t,int(i))]*9)
        if len(k)<3 and not MORE: continue
        if MORE: k.sort(key=lambda j:np.hypot(*(PG[j]-c)[[0,2]])); r=random.Random(int(i)); k=r.sample(k[:60],min(8,len(k)))+r.sample(k[60:],min(6,len(k[60:])))
        for j in (k if MORE else random.Random(int(i)).sample(k,min(12,len(k)))): O_.append(PG[j]); E_.append(c+nx*.15-PG[j]); K_.append((t,int(i))); OP_.append(j<nopen)
if O_:
    O_=np.array(O_);E_=np.array(E_); le=np.linalg.norm(E_,axis=1); hit=np.zeros(len(O_),bool)
    for a in range(0,len(O_),200000): hit[a:a+200000]=SC.run(O_[a:a+200000].astype(np.float32),(E_[a:a+200000]/le[a:a+200000,None]).astype(np.float32),le[a:a+200000].astype(np.float32)-.05,query='OCCLUDED')>=0
    n=collections.Counter(k for k,h in zip(K_,hit) if not h); move=collections.defaultdict(list)
    no=collections.Counter(k for k,h,o in zip(K_,hit,OP_) if not h and o)
    yard=collections.Counter()
    if yo:      # open ground of four metres before the wall: a yard
        yo=np.array(yo,np.float32); ye=np.array(ye,np.float32); free=SC.run(yo,ye,np.full(len(yo),4.,np.float32),query='OCCLUDED')<0; yard.update(k for k,f_ in zip(yk,free) if f_)
        for k_,c in yard.items():
            if c>=5: n[k_]=max(n.get(k_,0),3)
    for (t,i),c in sorted(n.items()):
        if c<3: continue
        got['bare walls seen']+=1; h=int(Q[t][3][i,1]); r=random.Random(h*7+int(Q[t][3][i,0])); u=r.choices([a for a,_ in PLAIN[t]],[b if a or not MORE else 4 if no[t,i]>=2 else 22 for a,b in PLAIN[t]])[0]
        if u is None: continue
        if MORE and Q[t][0][i][0,1]>W[int(Q[t][3][i,0]),4]+1.75: u='yw_u' if u in('yw_a','yb_a') and 'yw_u' in Q and len(Q['yw_u'][0]) else 'htl_u'      # (an upper floor)
        q=Q[t][0][i]; l_=float(np.hypot(*(q[1]-q[0])[[0,2]])); m=max(1,round(l_/TILE[u][0]))
        if u in('mah_a','yb_a') and m>1: u='htl_u' if u=='mah_a' else 'yw_a'; m=max(1,round(l_/TILE[u][0]))
        hi=float(q[2,1]-q[1,1]); nv=1 if hi<4.7 else 2
        if nv>1 and u in('mah_a','yb_a'): u='htl_u' if u=='mah_a' else 'yw_a'; m=max(1,round(l_/TILE[u][0]))
        if nv>1 and u=='yw_a': u='yw_u' if 'yw_u' in Q and len(Q['yw_u'][0]) else 'htl_u'
        move[t,u].append((i,m,nv)); got[u]+=1
    gone=collections.defaultdict(list)
    for (t,u),x in move.items():
        i=[a for a,_,_ in x]; q=[z[i].copy() for z in Q[t]]; q[1][:]=np.array([((0,0),(m,0),(m,n_),(0,n_)) for _,m,n_ in x],float); q[2][:,:,:3]=np.minimum(q[2][:,:,:3]*lum(t)/lum(u),1.5); q[4][:]=0; gone[t]+=i
        w=q[3][:,0]; turn=((q[0][:,1]-q[0][:,0])[:,[0,2]]*(W[w,2:4]-W[w,0:2])).sum(1)<0; q[1][turn]=q[1][turn][:,[1,0,3,2]]
        Q[u]=[np.concatenate([a_,b_.astype(a_.dtype)]) for a_,b_ in zip(Q[u],q)]
    for t,i in gone.items(): m=np.ones(len(Q[t][0]),bool); m[i]=False; Q[t]=[z[m] for z in Q[t]]
print(dict(got))
SM={t for t in TILE if t+'_0_p' in np.load(O+'/fronts.npz').files}; ad=0; NO=('par_a','par_b','fen_a','scr_a')
OR=[];TG=[];KY=[]
for t,q in Q.items():
    if t not in SM or t.endswith('plain') or t in NO: continue
    for i in np.flatnonzero(q[4]==0):
        v=q[0][i]; w=int(q[3][i,0]); L_=np.hypot(*(v[1]-v[0])[[0,2]]); m=max(1,round(L_/TILE[t][0]))
        if w<0 or L_<1.2: continue
        d=(v[1]-v[0])/L_; nx=np.array([-d[2],0,d[0]]); wn=(W[w,2:4]-W[w,0:2]); s=1 if wn@d[[0,2]]>0 else -1; nx*=s; c=(v[0]+v[2])/2; k=[j for j in T_.query_ball_point(c[[0,2]],16.) if (P[j]-c)@nx>1.0][:400]
        if not k: continue
        r=random.Random(int(i)); k=r.sample(k,min(7,len(k)))
        for j in k:
            for e in (.2,.5,.8): x=v[0]+(v[1]-v[0])*e+[0,(v[2,1]-v[1,1])*.6,0]+nx*.12; OR.append(P[j]); TG.append(x-P[j]); KY.append((t,i))
OR=np.array(OR);TG=np.array(TG); ln=np.linalg.norm(TG,axis=1); hit=np.zeros(len(OR),bool)
for a in range(0,len(OR),200000):
    o=OR[a:a+200000].astype(np.float32); e=(TG[a:a+200000]/ln[a:a+200000,None]).astype(np.float32); hit[a:a+200000]=SC.run(o,e,ln[a:a+200000].astype(np.float32)-.05,query='OCCLUDED')>=0
see=sorted({k for k,h in zip(KY,hit) if not h}); by=collections.defaultdict(list)
for t,i in see: by[t].append(i)
cnt=collections.Counter()
for t,ix in by.items():
    q=Q[t]; keep=np.ones(len(q[0]),bool); add=[]
    for i in ix:
        v=q[0][i]; w=int(q[3][i,0]); a=W[w,0:2]; d=W[w,2:4]-a; l=float(np.hypot(*d)); d=d/max(l,1e-6); s=sorted((float((v[0][[0,2]]-a)@d),float((v[1][[0,2]]-a)@d))); u=q[1][i][:,0]; n=max(1,int(round(float(np.ptp(u)))));
        n=n if (s[1]-s[0])/n>TILE[t][0]*.45 else 1; vv=q[1][i][:,1]; nv=max(1,int(round(float(np.ptp(vv))))); y0,y1=float(v[:,1].min()),float(v[:,1].max()); c=q[2][i,0]; keep[i]=False
        for e in range(n):
            for g_ in range(nv):
                s0,s1=s[0]+(s[1]-s[0])*e/n,s[0]+(s[1]-s[0])*(e+1)/n; ya,yb=y0+(y1-y0)*g_/nv,y0+(y1-y0)*(g_+1)/nv
                add.append((((a[0]+d[0]*s0,ya,a[1]+d[1]*s0),(a[0]+d[0]*s1,ya,a[1]+d[1]*s1),(a[0]+d[0]*s1,yb,a[1]+d[1]*s1),(a[0]+d[0]*s0,yb,a[1]+d[1]*s0)),((0,0),(1,0),(1,1),(0,1)),c,tuple(q[3][i]),1)); U.append((t,float(a[0]+d[0]*s0),float(ya),float(a[1]+d[1]*s0),float(d[0]),float(d[1]),(s1-s0)/TILE[t][0],(yb-ya)/TILE[t][1],w,s0/l,s1/l,*[float(z) for z in c[:3]])); cnt[t]+=1
    q=[z[keep] for z in q]; z=[np.array([z[0] for z in add],float),np.array([z[1] for z in add],float),np.repeat(np.array([z[2] for z in add],float)[:,None],4,1),np.array([z[3] for z in add]),np.array([z[4] for z in add])]; Q[t]=[np.concatenate([a_,b_.astype(a_.dtype)]) for a_,b_ in zip(q,z)]
print('fronts that got their depth',sum(cnt.values()),dict(cnt.most_common(12)),'shapes in all',len(U),'before',len(D['units']))
D['wall'],D['wid'],D['wst']={},{},{}
for t,(v,uv,c,w,s) in Q.items():
    n=len(v); i=np.arange(n)*4; f=np.concatenate([np.stack([i,i+1,i+2],1),np.stack([i,i+2,i+3],1)]) if n else np.zeros((0,3),int); D['wall'][t]=(v.reshape(-1,3).astype(np.float32),uv.reshape(-1,2).astype(np.float32),f.astype(np.int32),c.reshape(4*n,-1).astype(np.float32)); D['wid'][t]=w; D['wst'][t]=s.astype(np.int8)
D['units']=U; D['mahalla']=3 if MORE else 2; pickle.dump(D,open(PKL+'.new','wb'),4); os.replace(PKL+'.new',PKL)
