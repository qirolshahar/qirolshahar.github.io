# the houses along the streets get the fronts that really stand there: pale stone, yellow and brown brick, painted plaster, blue glass, shops.
# Only what the walls look like changes; plan, heights, roofs and the light worked out for them stay.
# usage: refront.py layout2.json full_in.pkl full_out.pkl
import sys,json,math,random,pickle,collections,numpy as np,shapely
from shapely.geometry import Polygon,LineString,Point
from shapely.ops import unary_union
from shapely.strtree import STRtree
L=json.load(open(sys.argv[1])); D=pickle.load(open(sys.argv[2],'rb')); WA=D['walls']; TILE=dict(D['tile'])
TILE.update({'shop9':(4.5,3.9),'kv_a':(9,3.8),'kv_up':(9,3.3),'bb9':(9,9.0),'yb_a':(8,3.6),'yb_up':(8,3.1),'kb_a':(8,3.6),'kb_up':(8,3.1),'so_a':(8,3.6),'rc_a':(9,4.6),'rc_b':(9,4.6),'gl9':(9,9.0),'par_a':(9,1.5),'par_b':(9,1.4)}); D['tile']=TILE
BL=L['buildings']; BP=[Polygon(b['p'][0],b['p'][1:]).buffer(0) for b in BL]; BD=[p.boundary for p in BP]; BT=STRtree(BD)
# ---- every picture on a wall: (tile, corners, uv, colour, wall, house, looks at a street)
Q=[]
for t,(v,uv,f,c) in D['wall'].items():
    if t=='eave': continue
    w=D['wid'][t]; st=D['wst'].get(t,np.zeros(len(w),np.int8)); v=v.reshape(-1,4,3); uv=uv.reshape(-1,4,2); c=c.reshape(-1,4,c.shape[-1])[:,0]
    for i in range(len(w)): Q.append([t,v[i],uv[i],tuple(c[i]),int(w[i,0]),int(w[i,1]),int(st[i])])
HQ=collections.defaultdict(list)
for i,q in enumerate(Q): HQ[q[5]].append(i)
UN=D['units']; UW=collections.defaultdict(list)
for i,u in enumerate(UN): UW[(u[8],round(float(u[2]),2))].append(i)
RDS=[(LineString(r['p']),r) for r in L['roads'] if r['kind'] in('primary','secondary','tertiary','unclassified')]; RT=STRtree([a for a,_ in RDS]); MAIN=unary_union([a.buffer(r['w']/2) for a,r in RDS]); shapely.prepare(MAIN); OLDT=[(839,-253,230),(263,485,150),(1152,-851,230),(960,-520,200)]; TMC=(-94.,281.)
def pick(r,o): return r.choices([a for a,_ in o],[b for _,b in o])[0]
PAINT=['ffffff','fbf3df','f6e6c4','f0d9a6','dfe9dc','d3e6dc','f3ddd3','e2e8ec','f6efe2']; PALE=['ffffff','fbf6ea','f4ecdc','efe4cf','f7f0e6']; BRK=['ffffff','fbf2e4','f4e6d6','eee2d2']; WORN=['ffffff','f6ecd6','efe0c4','e6efe6','f3e2d2','ecebe4']
hexc=lambda h:np.array([int(h[i:i+2],16)/255 for i in(0,2,4)])
SHOPS=[f'shop{k}' for k in range(10)]; ISS=lambda t:t.startswith('shop'); PLAIN=('mah_plain','rus_plain','pub_plain','gable'); KEEP=('dom_a','dom_b','mod_dom','sac_a')
drop=set(); NU=[]; stat=collections.Counter(); miss=0
def units(names,q,W,n,tint):
    v=q[1]; e,a=v[0],v[1]; l=math.hypot(a[0]-e[0],a[2]-e[2]); dx,dz=(a[0]-e[0])/l,(a[2]-e[2])/l; h=v[2][1]-v[0][1]
    for k in range(n): t=names[k%len(names)]; NU.append((t,float(e[0]+(a[0]-e[0])*k/n),float(v[0][1]),float(e[2]+(a[2]-e[2])*k/n),float(dx),float(dz),l/n/TILE[t][0],h/TILE[t][1],q[4],k/n,(k+1)/n,*map(float,tint)))
OUT=[]
for hb,ix in HQ.items():
    fr=[i for i in ix if Q[i][0] not in PLAIN]
    if not fr or any(Q[i][0] in KEEP for i in fr): OUT+=[Q[i] for i in ix]; continue
    a=WA[Q[fr[0]][4]]; m=Point((a[0]+a[2])/2,(a[1]+a[3])/2); k=int(BT.nearest(m)); b=BL[k]; p=BP[k]
    if BD[k].distance(m)>.2: miss+=1; OUT+=[Q[i] for i in ix]; continue
    r=random.Random(b['id']*31+5); c=p.centroid; dr=p.distance(MAIN); old=min(math.hypot(c.x-x,c.y-z)-d for x,z,d in OLDT)<0; statue=math.hypot(c.x-TMC[0],c.y-TMC[1])<240; tiles={Q[i][0] for i in fr}; st=b['st']; lv=b['lv']; was='modern' if any(t.startswith('mod') for t in tiles) else st; big='pub_b' in tiles; shop=any(ISS(t) for t in tiles); near=dr<26; west=c.x<-480
    lo=hi=None; tint=None; plain=None; pf=np.ones(3); BR=np.array([.75,.69,.65]); BB=np.array([.555,.52,.52])
    if big:
        if not statue and b.get('force') is None:
            lo=pick(r,[('pub_b',.30),('bb9',.42 if near else .12),('gl9',.16 if near else .10)] if not old else [('pub_b',.6),('bb9',.4)]); hi=lo; tint=(1,1,1)
            if lo=='pub_b': lo=hi=None
    elif shop: lo='shop'; hi=pick(r,[('kv_up',.5),('yb_up',.25),('kb_up',.1),('mah_up',.15)]); tint=hexc(r.choice(PALE))
    elif was=='modern':
        lo=pick(r,[('kv_a',.34),('mod_a',.14),('mod_b',.12),('yb_a',.18),('shop',.16),('rc_b',.06)] if near else [('kv_a',.25),('mod_a',.2),('mod_b',.25),('yb_a',.3)]); hi={'kv_a':'kv_up','mod_a':'mod_up','mod_b':'mod_up','yb_a':'yb_up','shop':'kv_up','rc_b':'kv_up'}[lo]
        if lo.startswith('mod') and hi=='mod_up': lo=hi=None
        else: tint=hexc(r.choice(BRK if lo=='yb_a' else PALE))
    elif st=='russian':
        lo=pick(r,[('rc_a',.32),('rc_b',.26),('kv_a',.07),('rus_a',.02),('rus_b',.04),('shop',.36 if near else 0)]); hi='rc_a' if lo in('rc_a','rc_b') else 'kv_up' if lo=='kv_a' else 'rus_a' if lo!='shop' else r.choice(['rc_a','kv_up']); tint=hexc(r.choice(PAINT if lo in('rc_a','rc_b','shop','kv_a') else BRK))
    elif st in('public','hotel'):
        lo=pick(r,[('kv_a',.42),('pub_a',.18),('rc_b',.16),('yb_a',.12),('rc_a',.12)]); hi={'kv_a':'kv_up','pub_a':'pub_a','rc_b':'rc_a','rc_a':'rc_a','yb_a':'yb_up'}[lo]; tint=hexc(r.choice(BRK if lo=='yb_a' else PALE))
        if lo=='pub_a': lo=hi=None
    elif st=='shed': pass
    else:      # the courtyard houses
        lo=pick(r,[('so_a',.26),('kb_a',.20),('yb_a',.14),('mah_a',.08),('mah_b',.08),('mah_c',.08),('mah_e',.10),('mah_d',.03 if old else 0),('mah_f',.03 if not near else 0),('shop',.15 if near else 0)]); hi={'kb_a':'kb_up','yb_a':'yb_up','shop':'yb_up','mah_e':'kb_up','mah_b':'kb_up'}.get(lo,'mah_up'); tint=hexc(r.choice(WORN if lo in('so_a','mah_a','mah_c','mah_d','mah_f') else BRK))
    if lo is None: OUT+=[Q[i] for i in ix]; stat['stays '+min(tiles)]+=1; continue
    tint=np.asarray(tint,float); T=lo; sh=[f'shop{(b["id"]+j*3)%10}' for j in range(7)] if lo=='shop' else None
    plain={'so_a':('mah_plain',np.array([.93,.90,.84])),'kb_a':('rus_plain',BB),'yb_a':('rus_plain',np.ones(3)),'rus_a':('rus_plain',BR),'rus_b':('rus_plain',BR),'mah_b':('rus_plain',BR),'mah_e':('rus_plain',BR)}.get(lo,('mah_plain',np.ones(3)) if lo.startswith('mah') else ('pub_plain',np.array([1,.97,.90])))
    stat[lo+' / '+hi]+=1; base={}; 
    for i in fr: y=float(Q[i][1][0][1]); base[Q[i][4]]=min(base.get(Q[i][4],1e9),y)
    flr=min(base.values()); tops={}
    for i in ix:
        q=list(Q[i]); v=q[1]; y=float(v[0][1])
        if q[0]=='gable': q[3]=tuple(np.clip(tint*.95,0,1)); OUT.append(q); continue
        if q[0] in PLAIN:
            k_=np.array(q[3][:3]); foot=y<flr-.02 and k_.max()<.80; q[0]=plain[0]; q[3]=tuple(np.clip(tint*plain[1]*(.78 if foot else 1),0,1)); OUT.append(q); continue
        ground=y<flr+.6; t=lo if ground else hi; l=float(math.hypot(v[1][0]-v[0][0],v[1][2]-v[0][2])); key=(q[4],round(y,2)); drop.update(UW.get(key,())); c_=tuple(tint)
        if t=='shop' and not q[6]: t='kv_a' if hi=='kv_up' else 'yb_a' if hi=='yb_up' else 'kb_a' if hi=='kb_up' else 'so_a'      # shops only where people pass
        if t=='shop':
            n=max(1,round(l/4.5)); 
            for j in range(n):
                g=lambda s,yy:(v[0][0]+(v[1][0]-v[0][0])*s,yy,v[0][2]+(v[1][2]-v[0][2])*s); y1=float(v[2][1]); OUT.append([sh[j%7],np.array([g(j/n,y),g((j+1)/n,y),g((j+1)/n,y1),g(j/n,y1)],np.float32),np.array([(0,0),(1,0),(1,1),(0,1)],np.float32),c_,q[4],q[5],q[6]])
            units(sh,q,4.5,n,c_); tops[q[4]]=1; continue
        W=TILE[t][0]; n=max(1,round(l/W)); hq=float(v[2][1]-v[0][1]); OUT.append([t,v,np.array([(0,0),(n,0),(n,1),(0,1)],np.float32),c_,q[4],q[5],q[6]]); tops[q[4]]=1
        if q[6]: units([t],q,W,n,c_)
    # a gable or a balustrade on the roof's edge, where the roof is flat and the front pale
    if lo in('kv_a','bb9','rc_a','rc_b','gl9') and lo!='gl9' and r.random()<.75:
        pt=r.choice(['par_a','par_b','par_b']); ph=[i for i in ix if Q[i][0] in PLAIN and .4<float(Q[i][1][2][1]-Q[i][1][0][1])<1.0]
        fronts=[Q[i] for i in fr if Q[i][6]]
        for i in ph:
            v=Q[i][1]; l=math.hypot(v[1][0]-v[0][0],v[1][2]-v[0][2])
            if l<6: continue
            for f in fronts:
                w=f[1]
                if abs(w[0][0]-v[0][0])+abs(w[0][2]-v[0][2])+abs(w[1][0]-v[1][0])+abs(w[1][2]-v[1][2])<.02 and abs(w[2][1]-v[0][1])<.03:
                    n=max(1,round(l/9)); e,a=v[0],v[1]; dx,dz=(a[0]-e[0])/l,(a[2]-e[2])/l
                    for j in range(n): NU.append((pt,float(e[0]+(a[0]-e[0])*j/n),float(v[0][1]),float(e[2]+(a[2]-e[2])*j/n),float(dx),float(dz),float(l/n/9),1.0,Q[i][4],j/n,(j+1)/n,*map(float,tint))); stat[pt]+=1
                    break
print('houses',len(HQ),'not found',miss); [print('  ',k,v) for k,v in stat.most_common()]
W_=collections.defaultdict(list)
for q in OUT: W_[q[0]].append(q)
eave=D['wall']['eave'],D['wid']['eave'],D['wst'].get('eave'); D['wall']={'eave':eave[0]}; D['wid']={'eave':eave[1]}; D['wst']={'eave':eave[2]} if eave[2] is not None else {}
for t,q in W_.items():
    n=len(q); i=np.arange(n)[:,None]*4; D['wall'][t]=(np.concatenate([a[1] for a in q]).astype(np.float32),np.concatenate([a[2] for a in q]).astype(np.float32),np.concatenate([i+[0,1,2],i+[0,2,3]]).astype(np.int32),np.repeat(np.array([a[3] for a in q],np.float32),4,0)); D['wid'][t]=np.array([(a[4],a[5]) for a in q],np.int32); D['wst'][t]=np.array([a[6] for a in q],np.int8)
D['units']=[u for i,u in enumerate(UN) if i not in drop]+NU; print('units',len(UN),'->',len(D['units']),'taken',len(drop),'new',len(NU)); print(collections.Counter(u[0] for u in D['units']).most_common()); pickle.dump(D,open(sys.argv[3],'wb'))
