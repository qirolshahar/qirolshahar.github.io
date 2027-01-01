# raise.py SHEET [dry] : real buildings where the town had small invented houses or nothing, and the right number of storeys (v157)
#   cand.pkl, one.pkl (find.py): footprints seen from above; verdicts.json: what each of them is, looked at one by one; towers.py: blocks no map has yet.
#   The invented houses on their ground go; where a courtyard quarter has more houses than the map, the missing ones are added in their true shape.
#   Works on the finished plan (full.pkl, layout2.json, the list of added houses), once.
#   raise.py SHEET front : at last, once: yard walls that stand before the face of a large building, or right before any house, go.
#   raise.py SHEET clear : afterwards, once: the invented houses that stand where the picture from above shows trees, a yard or parked cars go (empty.pkl, empty.py), the real
#   footprints, also the small ones, and the real trees (measured crowns) come in their place, and a yard wall closes the gap where both neighbours stand on the street.
import sys,json,pickle,os,random,math,collections,shutil,numpy as np,shapely,shapely.affinity
from shapely import STRtree
from shapely.geometry import Polygon,LineString,Point
S='/tmp/claude-0/s/512271166213/scratchpad/'; W=sys.argv[1]; DRY='dry' in sys.argv; CLR='clear' in sys.argv; FR='front' in sys.argv; TRM='trim' in sys.argv; OPN='open' in sys.argv; TRM=TRM or OPN; WAS={}; O=S+W+'/out'; IF=S+'sam4/inf/'+{'sam':'in_town','sam2':'in_south','sam4':'in_strip'}[W]+'.json'; sys.path.insert(0,S+'big'); from towers import TOWERS
lay=json.load(open(O+'/layout2.json')); INF=json.load(open(IF)); VD=json.load(open(S+'big/verdicts.json')); Pn=lambda p:Polygon(p[0],p[1:]).buffer(0)
MB=lay['buildings']; MP=[Pn(b['p']) for b in MB]; IP=[Pn(b['p']) for b in INF]; RD=[Pn(g) for k in('carriage','service','parking','walk','ped') for g in lay[k]]+[Pn(g) for g in lay['water']]
x0,z0,x1,z1=lay['area']; reg=shapely.box(x0+3,z0+3,x1-3,z1-3); TM,TI,TR=STRtree(MP),STRtree(IP),STRtree(RD)
AR=O+'/area.json'; AR=json.load(open(AR)) if os.path.exists(AR) else None; IN=Pn([AR['area']]+AR.get('holes',[])).buffer(-.5) if AR else reg; shapely.prepare(IN)
KEEP=[Polygon(l['p']).buffer(3) for l in json.load(open(O+'/lots.json'))]+([Point(b[0],b[2]).buffer(4) for b in json.load(open(S+'sam/out/bazaar.json'))] if W=='sam' else []); TK=STRtree(KEEP) if KEEP else None
def minus(g,t,L,d,skip=()):
    for j in t.query(g.buffer(d+.1)):
        if j not in skip and L[j].distance(g)<d: g=g.difference(L[j].buffer(d,join_style=2))
    return g
def biggest(g): q=[p for p in getattr(g,'geoms',[g]) if p.geom_type=='Polygon']; return max(q,key=lambda p:p.area) if q else None
def sharp(c):
    """a corner like a needle is no corner of a house"""
    c=[np.array(p[:2]) for p in c[:-1]]
    while len(c)>4:
        A=[]
        for i in range(len(c)):
            u=c[i-1]-c[i]; v=c[(i+1)%len(c)]-c[i]; A.append(math.degrees(math.acos(max(-1,min(1,float(u@v)/max(1e-9,np.hypot(*u)*np.hypot(*v)))))))
        i=int(np.argmin(A))
        if A[i]>42: break
        c.pop(i)
    return c
def neat(g,o=1.3):
    g=biggest(g.buffer(-o,join_style=2).buffer(o,join_style=2,mitre_limit=1.6).intersection(g))
    if g is None: return None
    g=Polygon(g.exterior,[h for h in g.interiors if Polygon(h).area>12]).simplify(.5)
    if g.geom_type!='Polygon' or g.is_empty: return None
    q=Polygon(sharp(list(g.exterior.coords)),[h for h in g.interiors]).buffer(0).intersection(g.buffer(.4)); return biggest(q)
ONE=pickle.load(open(S+'big/one.pkl','rb')); CA=pickle.load(open(S+'big/cand.pkl','rb')); key=lambda q:tuple(round(v,2) for v in q.bounds); sk={key(ONE[i]['p']) for i in VD['skip']}; lvl={key(ONE[int(i)]['p']):v for i,v in VD['lv'].items()}; isone={key(o['p']) for o in ONE}
new=[]; gone=set(); cut={}; n=collections.Counter(); placed=[]
def clear(g,who):
    """the invented houses on this ground go, or keep what is left of them when that is most of a house"""
    for j in TI.query(g,'intersects'):
        if j in gone: continue
        a=IP[j].intersection(g).area
        if a<.6: continue
        r=biggest(IP[j].difference(g.buffer(.15,join_style=2))); w=r.minimum_rotated_rectangle.area if r is not None else 0
        if r is not None and not INF[j].get('gate') and r.area>max(42,.5*IP[j].area) and r.area/w>.86 and min(w/10,9)>4: cut[j]=r.simplify(.3); IP[j]=r; n['cut smaller']+=1
        else: gone.add(j); cut.pop(j,None); n['small ones gone']+=1
def stand(g,lv,kind,src):
    for p in placed:
        if p.intersects(g): g=g.difference(p.buffer(.15,join_style=2))
    g=biggest(g)
    if g is None or g.area<60: n['no room']+=1; return
    clear(g,src); placed.append(g); new.append((g,lv,kind,src)); n[src]+=1
NT=shapely.union_all([Polygon(c).buffer(16) for _,c in TOWERS])
far=lambda g:TK is not None and len(TK.query(g,'intersects'))>0 or NT.intersects(g)      # (a yard of cars, the market; what stood where the new blocks were built)
if not CLR and not FR and not TRM:
    for lv,c in TOWERS:
        g=Polygon(c)
        if not IN.contains(g.centroid): continue
        g0=g.area; old=[j for j in TM.query(g,'intersects') if MP[j].intersection(g).area>.25*MP[j].area and MB[j]['lv']<9]; g=neat(minus(minus(g,TM,MP,.15,old),TR,RD,.3))
        if g is None or g.area<.5*g0: print('no room for a tower',c[0]); continue
        for j in old: VD['away'].append(MB[j]['id'])
        stand(g,lv,'flats','towers')
    for o in sorted(ONE,key=lambda o:-o['p'].area):
        q=o['p']; k=key(q)
        if k in sk or not IN.contains(q.centroid) or far(q): continue
        g=neat(minus(minus(q,TM,MP,.15),TR,RD,.3))
        if g is None or g.area<max(90,.5*q.area): n['little left']+=1; continue
        v=lvl.get(k); lv,kind=(v if v else (2 if g.area>330 and random.Random(int(g.area*7)).random()<.3 else 1,'house')); stand(g,lv,kind,'big')
# the quarters of courtyards: what stands there in reality and is neither on the map nor among the added houses
def box_of(g):
    c=np.array(g.minimum_rotated_rectangle.exterior.coords)[:4]; e=[c[1]-c[0],c[2]-c[1]]; m=[np.hypot(*v) for v in e]; i=int(m[1]>m[0]); return c.mean(0),e[i]/m[i],m[i],m[1-i]
def split(g,out,d=0):
    if g.area<150 or d>4: out.append(g); return
    c,u,l,w=box_of(g); t=np.array([-u[1],u[0]]); a=c-t*200; b=c+t*200; h=Polygon([a,b,b+u*400,a+u*400])
    for q in(g.intersection(h),g.difference(h.buffer(.01))):
        for r in getattr(q,'geoms',[q]):
            if r.geom_type=='Polygon' and r.area>18: split(r,out,d+1)
if not CLR and not FR and not TRM:
    for o in CA:
        q=o['p']
        if key(q) in isone or not IN.contains(q.centroid) or far(q): continue
        g=minus(q,TM,MP,.15); g=minus(g,TR,RD,.4); k=[j for j in TI.query(g.buffer(.5)) if j not in gone]
        for j in k: g=g.difference(IP[j].buffer(.15,join_style=2))
        for p in placed:
            if p.intersects(g): g=g.difference(p.buffer(.15,join_style=2))
        g=g.buffer(-2.1,join_style=2).buffer(2.1,join_style=2)
        for h in getattr(g,'geoms',[g]):
            if h.geom_type!='Polygon' or h.area<48: continue
            P=[]; split(h,P)
            for r in P:
                r=neat(r,1.6)
                if r is None or r.area<40 or min(box_of(r)[2:])<4.2: continue
                placed.append(r); new.append((r,2 if random.Random(int(r.area*13)).random()<.12 else 1,'yard','courts')); n['courts']+=1
elif TRM:      # (last of all: a new house that reaches into another or onto a street is cut back)
    if OPN:      # (raise.py SHEET open, after the lane tests: what stands in a lane gives way, whoever drew it; big/inway.json, big/lanes.py)
        LC=pickle.load(open(S+'big/lanes.pkl','rb')); TL=STRtree(LC)
        for b,p in zip(MB,MP):
            c=[LC[k] for k in TL.query(p,'intersects') if LC[k].intersection(p).area>.02]
            if not c or not b.get('look'): continue
            g=biggest(p.difference(shapely.union_all(c).buffer(.1)).buffer(-.9,join_style=2).buffer(.9,join_style=2,mitre_limit=1.5).intersection(p))
            if g is None or g.area<14: print('  mapped and nothing left',b['id'],round(p.area),[round(v) for v in p.centroid.coords[0]]); continue
            WAS[b['id']]=p; b['p']=[[[round(float(x),2),round(float(z),2)] for x,z in list(g.simplify(.15).exterior.coords)[:-1]]]; n['mapped, cut back']+=1
        RD=LC; TR=TL
    for j,b in enumerate(INF):
        if OPN and b.get('gate'):
            if any(LC[k].intersection(IP[j]).area>.01 for k in TL.query(IP[j],'intersects')): gone.add(j); n['yard wall']+=1
            continue
        if not OPN and not b.get('seen') or b.get('gate'): continue
        q=IP[j]; w=sum(RD[k].intersection(q).area for k in TR.query(q,'intersects')); a=[MP[k] for k in TM.query(q,'intersects') if MP[k].intersection(q).area>1.5]+[IP[k] for k in TI.query(q,'intersects') if k!=j and (not INF[k].get('seen') or k<j) and IP[k].intersection(q).area>1.5]
        if OPN: a=[]
        if w<(.02 if OPN else .5) and not a: continue
        g=q
        for p in a: g=g.difference(p.buffer(.12,join_style=2))
        g=minus(g,TR,RD,.3); g=biggest(g.buffer(-1.2,join_style=2).buffer(1.2,join_style=2,mitre_limit=1.5).intersection(g)); gone.add(j); n['cut back']+=1
        if g is None or g.area<30: n['nothing left']+=1; continue
        g=Polygon(g.exterior,[h for h in g.interiors if Polygon(h).area>8]).simplify(.2); placed.append(g); new.append((g,b['lv'],'flats' if b['st']=='flats' else 'public' if b['st']=='public' else 'yard',b.get('seen') or 'courts'))
elif FR:
    HS=[(p,b['lv']>=3 or b['a']>330 or b['st'] in('public','flats') or b['look']['k'] in('sov','twr','dom','khr','doms') if b.get('look') else True) for b,p in zip(MB,MP)]+[(p,b['lv']>=3 or p.area>330 or b['look']['k'] in('sov','twr','dom','khr')) for b,p in zip(INF,IP) if not b.get('gate')]; TH=STRtree([h[0] for h in HS])
    for j,b in enumerate(INF):
        if not b.get('gate'): continue
        e=np.array(b['p'][0][:2]); L_=float(np.hypot(*(e[1]-e[0])))
        if L_<.3: continue
        u=(e[1]-e[0])/L_; t=np.array([-u[1],u[0]])
        for sg in(1,-1):      # (whichever side the house is on)
            for far_,large in((1.9,False),(7.5,True)):
                back=Polygon([e[0]+t*sg*.45,e[1]+t*sg*.45,e[1]+t*sg*far_,e[0]+t*sg*far_]); c=[HS[i][0].intersection(back) for i in TH.query(back,'intersects') if HS[i][1] or not large]; c=[g for g in c if g.area>.02]
                if not c: continue
                iv=sorted((min(x),max(x)) for x in ([(np.array(q)-e[0])@u for g in c_ for q in g.exterior.coords] for c_ in ([h for h in getattr(k,'geoms',[k]) if h.geom_type=='Polygon'] for k in c) if c_)); cov=0; at=0.
                for a_,b_ in iv: cov+=max(0,min(b_,L_)-max(a_,at)); at=max(at,min(b_,L_))
                if cov>(.6 if large else .78)*L_: gone.add(j); n['before a large one' if large else 'right before a house']+=1; break
            if j in gone: break
else:
    WD=[LineString(r['p']).buffer(r['w']/2+11) for r in lay['roads'] if r.get('kind') in('primary','secondary','trunk') and len(r['p'])>1]; WIDE=STRtree(WD) if WD else None
    SEEN=[j for j,b in enumerate(INF) if b.get('seen')]; EM={e[1]:e[3:] for e in pickle.load(open(S+'big/empty.pkl','rb')) if e[0]==W}; MS=[]; EG=pickle.load(open(S+'big/ms.pkl','rb')); TMS=STRtree(EG)
    solid=EG+MP+[IP[j] for j in SEEN]; TS=STRtree(solid); tw=shapely.union_all([Polygon(c).buffer(15) for _,c in TOWERS]); shapely.prepare(tw)
    for j,b in enumerate(INF):
        if b.get('seen'): continue
        q=IP[j]
        if tw.intersects(q): gone.add(j); n['before the new blocks']+=1; continue
        e=EM.get(b['id'])
        if e is None: continue
        _,c,gd,roofy=e[:4]
        if c>=.35 or c>=.15 and gd<.65: continue
        r=q.buffer(3,join_style=2).difference(q); ring=shapely.union_all([solid[i].intersection(r) for i in TS.query(r,'intersects')]).area/r.area
        w14=q.buffer(14); dense=shapely.union_all([solid[i].intersection(w14) for i in TS.query(w14,'intersects')]).area/w14.area; verge=WIDE is not None and len(WIDE.query(q,'intersects'))>0
        if gd>=.5 or gd>=.42 and ring<.6 or ring<(.15 if roofy and gd<.3 else .42) and (dense<.2 or verge): gone.add(j); n['nothing there']+=1
    K=[j for j in range(len(INF)) if j not in gone]; KP=[IP[j] for j in K]; TK2=STRtree(KP); M=np.load(S+'size/esri_m.npy',mmap_mode='r'); ox,oz,kx,kz=np.load(S+'size/esri_t.npy')
    _C,_SM=pickle.load(open(S+'big/shift.pkl','rb')); _MD=np.median(np.array(list(_SM.values())),0)
    def moved(x,z):
        """how far the picture from above lies off the map here (metres), shift.py"""
        d=np.array(_SM.get((int(x//_C),int(z//_C)),_MD)); return d if np.abs(d-_MD).max()<3 else _MD
    def leafy(p):
        p=shapely.affinity.translate(p,*moved(*p.centroid.coords[0])); u=np.round(np.array(p.exterior.coords)*[kx,kz]+[ox,oz]).astype(int); a=u.min(0); b=u.max(0)+1; m=shapely.contains_xy(p,*(((np.stack(np.meshgrid(np.arange(a[0],b[0]),np.arange(a[1],b[1])),-1)+.5)-[ox,oz])/[kx,kz]).transpose(2,0,1)); x=np.asarray(M[a[1]:b[1],a[0]:b[0]])[m].astype(float)
        if len(x)<20: return 1.
        B_,g_,r_=x.T; l=x@[.11,.59,.30]; return float(((g_>r_)&(g_>B_*1.06)&(l<150)|(l<48)).mean())
    for q in sorted(EG,key=lambda g:-g.area):
        if q.area<45 or not IN.contains(q.centroid) or far(q): continue
        g=minus(minus(q,TM,MP,.15),TR,RD,.35)
        for i in TK2.query(g.buffer(.2)): g=g.difference(KP[i].buffer(.15,join_style=2))
        for h in getattr(g.buffer(-1.7,join_style=2).buffer(1.7,join_style=2),'geoms',[g.buffer(-1.7,join_style=2).buffer(1.7,join_style=2)]):
            if h.geom_type!='Polygon' or h.area<40: continue
            P=[]; split(h,P)
            for r in P:
                r=neat(r,1.5)
                if r is None or r.area<36 or min(box_of(r)[2:])<4.0 or leafy(r)>.6: continue
                placed.append(r); new.append((r,2 if random.Random(int(r.area*13)).random()<.12 else 1,'yard','courts')); n['real ones']+=1
print(W,dict(n),'area new',round(sum(g.area for g,*_ in new)),'taken',round(sum(Pn(INF[j]['p']).area for j in gone)),flush=True)
if DRY:
    pickle.dump(new,open(S+f'big/new_{W}.pkl','wb')); pickle.dump(gone,open(S+f'big/gone_{W}.pkl','wb')); sys.exit()
# ---- how they look
src=open(S+'sam4/py/looks.py').read(); g={'random':random}; i=src.index('VAR=[0]'); g['at']={}; g['INST']=(); g['CELL']={}; exec(src[i:src.index("stat=collections.Counter()")],g); NEW=[]; BASE={'sam':800000000,'sam2':810000000,'sam4':820000000}[W]; jit=g['jit']
FAM=[(['yw_a',('gat_a','gat_b','gat_c'),'yw_a'],'yw_u','rus_plain','BRK',.30),(['mah_a','grg_a','mah_a'],'htl_u','mah_plain','WORN',.24),(['kb_a','mah_b','kb_a'],'kb_up','rus_plain','BRK',.14),(['mah_a','mah_c','mah_a'],'htl_u','mah_plain','WORN',.14),(['yb_a','mah_e','yb_a'],'yb_up','rus_plain','BRK',.18)]
MAIN=STRtree(ML:=[LineString(r['p']).buffer(r['w']/2+22) for r in lay['roads'] if r.get('kind') in('primary','secondary','tertiary','trunk') and len(r['p'])>1]) if lay.get('roads') else None
def look(b,p,lv,kind,r,i):
    main=MAIN is not None and len(MAIN.query(p,'intersects'))>0
    if kind=='flats': k='twr' if lv>=7 else 'khr' if main else 'dom'; b['st']='flats'; g['make'](b,i,k,lv,[jit(r.choice(['f0e6d0','f2dcc0','eae4d8','e6ddd0','dfe6e4','ead9c4']),r)],'shop' if main else None,'flats',r); return
    if kind=='public': b['st']='public'; g['make'](b,i,'sov',max(lv,2),[jit(r.choice(['f2e8d2','ece6d8','f0ead8','e8dcc4']),r)],None,'yard',r); return
    if main and kind=='house': k=r.choice(['rc','yb','glz','arc','htl']); b['st']='russian'; g['make'](b,i,k,lv,[jit(r.choice(g['BRK'] if k in('yb','arc') else g['PAINT']),r)],None,'yard',r); return
    f,up,pl,co,_=r.choices(FAM,[q[4] for q in FAM])[0]; f=[r.choice(q) if isinstance(q,tuple) else q for q in f]; st=[[f,3.6,None]]+[[up,3.1,None]]*(lv-1); t=[jit(r.choice(g[co]),r)]; b['st']='mahalla'
    b['look']=dict(k='mah_a',stack=st,back=[[pl,q[1],None] for q in st],tint=t,plain=pl,roof=r.choices(['zinc','slate','red','flat'],[.5,.2,.15,.15])[0],kind=None,src='seen',poi=[],inst=None,par=.35,pt=None)
ring=lambda c:[[round(float(a),3),round(float(d),3)] for a,d in list(c.coords)[:-1]]
for i,(p,lv,kind,s) in enumerate(new):
    b=dict(id=BASE+300000*CLR+400000*TRM+100000*OPN+i,p=[ring(p.exterior)]+[ring(h) for h in p.interiors],st='mahalla',lv=lv,name='',h=None,a=round(p.area,1),infill=1,gate=0,seen=s); look(b,p,lv,kind,random.Random(BASE+300000*CLR+400000*TRM+100000*OPN+i*37),i); NEW.append(b)
for j,r in cut.items():
    if j not in gone: b=json.loads(json.dumps(INF[j])); b['p']=[ring(r.exterior)]; b['a']=r.area; NEW.append(b)
# the walls of the yards along the street where a small house went and the real one stands further back
GO=None
if CLR:      # which gaps are closed by a wall: those with a house on the street on both sides, and none close behind
    house=MP+[IP[j] for j in K if not INF[j].get('gate')]+placed; TH=STRtree(house); cap=[(j,LineString(INF[j]['p'][0][:2])) for j in gone if INF[j].get('infill')==2 and not tw.intersects(IP[j])]; wl=[(j,LineString(INF[j]['p'][0][:2])) for j in K if INF[j].get('gate')]; al=cap+wl; TA=STRtree([l for _,l in al]); par=list(range(len(al)))
    def top(i):
        while par[i]!=i: par[i]=par[par[i]]; i=par[i]
        return i
    for i,(_,l) in enumerate(al):
        for k in TA.query(l.buffer(1.6),'intersects'):
            if k!=i: par[top(i)]=top(int(k))
    ch_=collections.defaultdict(list); [ch_[top(i)].append(i) for i in range(len(al))]; GO=set(); lost=set()
    for c in ch_.values():
        if not any(i<len(cap) for i in c): continue
        pts=np.array([p for i in c for p in al[i][1].coords]); dd=((pts[:,None]-pts[None])**2).sum(-1); i0,i1=np.unravel_index(dd.argmax(),dd.shape); L_=math.sqrt(dd[i0,i1]); ends=[len(TH.query(Point(pts[k]).buffer(4.0),'intersects'))>0 for k in(i0,i1)]
        if all(ends) and L_<48: GO|={al[i][0] for i in c if i<len(cap)}; n['gap closed']+=1
        else:
            n['left open']+=1
            for i in c:
                if i>=len(cap) and not len(TH.query(al[i][1].buffer(1.8),'intersects')): lost.add(al[i][0])
    for j,l in cap:      # (a house right behind is the edge of the street itself)
        if j in GO:
            e=np.array(l.coords); u=(e[1]-e[0])/max(l.length,1e-6); f=np.array(INF[j]['p'][0]).mean(0)-e.mean(0); t=np.array([-u[1],u[0]]); t*=np.sign(t@f) or 1; back=Polygon([e[0]+t*.5,e[1]+t*.5,e[1]+t*5,e[0]+t*5]); w=shapely.union_all([house[i].intersection(back) for i in TH.query(back,'intersects')])
            if not w.is_empty:
                s_=np.array([q@u for g in getattr(w,'geoms',[w]) if g.geom_type=='Polygon' for q in np.array(g.exterior.coords)-e[0]]); 
                if len(s_) and s_.max()-s_.min()>.6*l.length: GO.discard(j); n['house behind']+=1
    gone|=lost; n['lone walls gone']+=len(lost)
nw=0
for j in gone:
    b=INF[j]
    if FR or TRM or b.get('infill')!=2 or b.get('gate') or GO is not None and j not in GO: continue
    a,c=b['p'][0][:2]; l=LineString([a,c])
    for p in placed:
        if p.distance(l)<1.2: l=l.difference(p.buffer(1.0))
    for q in getattr(l,'geoms',[l]):
        if q.is_empty or q.length<2.2: continue
        e=np.array(q.coords); u=e[-1]-e[0]; u/=np.hypot(*u); f=np.array(b['p'][0]).mean(0)-e.mean(0); t=np.array([-u[1],u[0]]); t*=np.sign(t@f) or 1; P=Polygon([e[0],e[-1],e[-1]+t*.36,e[0]+t*.36])
        if any(P.distance(MP[m])<.05 for m in TM.query(P.buffer(.1))): continue
        r=random.Random(int(j)*11); k=r.choice(['hov_a','hov_b']); pl='rus_plain' if k=='hov_a' else 'wpl_plain'; h=r.choice([2.4,2.6,2.6,2.9]); placed.append(P.buffer(-.02)); nw+=1
        NEW.append(dict(id=BASE+500000+50000*CLR+nw,p=[ring(P.exterior)],st='mahalla',lv=1,name='',h=None,a=P.area,infill=3,gate=2,seen='wall',look=dict(k=k,stack=[[k,h,None]],back=[[pl,h,None]],tint=[jit(r.choice(g['BRK'] if k=='hov_a' else g['WORN']),r)],plain=pl,roof='flat',kind=None,src='infill',poi=[],inst=None,par=.05,pt=None)))
# ---- storeys of houses the map has
ch=0
for b in MB:
    v=None if CLR or FR or TRM else VD['storeys'].get(str(b['id']))
    if not v or not b.get('look'): continue
    r=random.Random(b['id']*5); k0=b['look']['k']; lk=b['look']; main=MAIN is not None and len(MAIN.query(Pn(b['p']),'intersects'))>0
    k='twr' if v>=7 else 'sov' if k0=='sov' or b['st']=='public' and b['a']>420 else ('khr' if main else 'dom') if v>=4 else {'glz':'glz','htl':'htl','neo':'neo','arc':'arc','yb':'yb','col':'col'}.get(k0,'rc')
    g['make'](b,0,k,v,lk['tint'] if k0 not in('mah_b','mah_e','kb_a') or k not in('sov','dom','khr','rc') else [jit(r.choice(g['PAINT']),r)],lk.get('kind'),'seen',r); b['look'].update(poi=lk.get('poi') or [],inst=lk.get('inst')); b['lv']=v; ch+=1
    if v>=4 and b['st'] in('mahalla','russian'): b['st']='flats'
away=set() if CLR or FR or TRM else {int(i) for i in VD['away']}; RAISE=set(WAS) if CLR or FR or TRM else {b['id'] for b in MB if str(b['id']) in VD['storeys'] and b.get('look')}
# ---- what goes: its walls, roof and windows out of the plan
D=pickle.load(open(O+'/full.pkl','rb')); assert not D.get('opened' if OPN else 'trimmed' if TRM else 'fronted' if FR else 'cleared' if CLR else 'raised'),'done already'
out=[Pn(INF[j]['p']) for j in gone]+[Pn(INF[j]['p']) for j in cut if j not in gone]+[WAS.get(b['id'],Pn(b['p'])) for b in MB if b['id'] in RAISE or b['id'] in away]; OT=STRtree([q.buffer(.9) for q in out])
M=collections.defaultdict(list)
for k,w in D['wid'].items():
    V=np.asarray(D['wall'][k][0]).reshape(-1,4,3); m=V.mean(1)[:,[0,2]]; l=np.hypot(V[:,0,0]-V[:,1,0],V[:,0,2]-V[:,1,2])
    for h in np.unique(w[:,1]): s_=w[:,1]==h; M[int(h)].append((m[s_],l[s_]))
G=set()
for h,ms in M.items():
    m=np.concatenate([a for a,_ in ms]); 
    for j in OT.query(Point(m.mean(0)).buffer(6)):
        if shapely.contains_xy(OT.geometries[j],m[:,0],m[:,1]).mean()>.8 and shapely.distance(shapely.points(m),out[j].exterior).mean()<.9 : G.add(h); break
print('houses to go',len(out),'found in the plan',len(G),flush=True); nW=len(D['walls']); dead=np.zeros(nW,bool)
def quads(v,u,c): n_=len(v)//4; i=np.arange(n_)[:,None]*4; return (v,u,np.concatenate([i+[0,1,2],i+[0,2,3]]).astype(np.int32),c)
GA=np.array(sorted(G))
for k in list(D['wall']):
    w=D['wid'][k]; b=np.isin(w[:,1],GA); dead[w[b&(w[:,0]>=0),0]]=True
for k in list(D['wall']):      # (a wall that another house uses too stays)
    w=D['wid'][k]; b=np.isin(w[:,1],GA); dead[w[~b&(w[:,0]>=0),0]]=False
mp=np.cumsum(~dead)-1; mp[dead]=-1
for k in list(D['wall']):
    w=D['wid'][k]; a=~np.isin(w[:,1],GA); V,U,F,C=D['wall'][k]; q=np.repeat(a,4); D['wall'][k]=quads(np.asarray(V)[q],np.asarray(U)[q],np.asarray(C)[q]); w=w[a].copy(); w[:,0]=np.where(w[:,0]>=0,mp[w[:,0]],w[:,0]); D['wid'][k]=w; st=np.asarray(D['wst'][k]); D['wst'][k]=st[a] if len(st)==len(a) else st
for k in list(D['roof']):
    r=D['roof'][k]; V,U,F=r[:3]; F=np.asarray(F).reshape(-1,3); b=np.asarray(D['roofb'][k]); a=~np.isin(b,GA); F=F[a[F].all(1)]; t=np.cumsum(a)-1; D['roof'][k]=(np.asarray(V)[a],np.asarray(U)[a],t[F].astype(np.int32))+tuple(np.asarray(q)[a] if hasattr(q,'__len__') and len(q)==len(a) else q for q in r[3:]); D['roofb'][k]=b[a]
D['units']=[tuple(u[:8])+(int(mp[int(u[8])]),)+tuple(u[9:]) for u in D['units'] if int(u[8])<0 or mp[int(u[8])]>=0]; D['inf']=(int((~dead[:D['inf'][0]]).sum()),D['inf'][1]) if 'inf' in D else None; D['walls']=np.asarray(D['walls'])[~dead]; ns=np.asarray(D.get('nosolid',np.zeros(0,int)),int); D['nosolid']=mp[ns][mp[ns]>=0]; print('walls',nW,'->',len(D['walls']),'units',len(D['units']),flush=True)
if FR:
    D['fronted']=len(G); json.dump([b for j,b in enumerate(INF) if j not in gone],open(IF,'w')); pickle.dump(D,open(O+'/full.pkl.new','wb'),4); os.replace(O+'/full.pkl.new',O+'/full.pkl'); print('FRONTS FREE',W); sys.exit()
# ---- and up with the new ones, by the very same rules as all others (infcity.py)
b_=dict(lay); MB=[b for b in MB if b['id'] not in away]; lay['buildings']=MB; lay['land']=b_['land']; full=dict(lay); full['buildings']=MB+NEW; tmp=O+'/_inf_layout2.json'; json.dump(full,open(tmp,'w')); shutil.copy(O+'/lots.json',O+'/_inf_lots.json')
HERE=S+'sam4/py/'; STRIP=W=='sam4'; src=open(HERE+'city.py').read(); a=src.index("KERB=0.14"); b=src.index("STY={ # style"); c=src.index("res={'flat'"); head=src[:a]
if not STRIP: head=head.replace(head[head.index('REG=(lambda'):head.index('shapely.prepare(REG);')],'REG=box(*CUT); ')
ids={q['id'] for q in NEW}|RAISE; mid=src[b:c].replace("for b in L['buildings']:\n    p=Polygon(b['p'][0],b['p'][1:]).buffer(0)","for b in [q_ for q_ in L['buildings'] if q_['id'] in IDS]:\n    p=Polygon(b['p'][0],b['p'][1:]).buffer(0)"); assert 'IDS' in mid
os.chdir(O); sys.argv=['city.py',tmp,'x',','.join(str(v) for v in lay['area'])]+([O+'/fit.json'] if os.path.exists(O+'/fit.json') else []); NS={'IDS':ids,'__name__':'x'}; exec(compile(head+"KERB=0.14\n"+mid,'city.py','exec'),NS); os.remove(tmp); os.remove(O+'/_inf_lots.json')
WL,SQ,RF,WALLS,UNITS=[NS[k] for k in('WL','SQ','RF','WALLS','UNITS')]; nW=len(D['walls']); nB=1+max([int(v.max()) for v in D['roofb'].values() if len(v)]+[int(v[:,1].max()) for v in D['wid'].values() if len(v)])
D['walls']=np.concatenate([D['walls'],np.array(WALLS,np.float32).reshape(-1,np.asarray(D['walls']).shape[1])])
for k,q in WL.items():
    if not len(q): continue
    m=len(q); v=np.array([p for a in q for p in a[:4]],np.float32); u=np.array([p for a in q for p in a[4:8]],np.float32); c=np.repeat(np.array([a[8] for a in q],np.float32),4,0); w=np.array([a[9] for a in q],np.int32); w[:,0]=np.where(w[:,0]>=0,w[:,0]+nW,w[:,0]); w[:,1]+=nB; st=np.array(SQ.get(k,[0]*m),np.int8); st=st if len(st)==m else np.zeros(m,np.int8)
    if k in D['wall']:
        V,U,F,C=D['wall'][k]; os_=D['wst'].get(k,np.zeros(len(V)//4,np.int8)); os_=os_ if len(os_)==len(V)//4 else np.zeros(len(V)//4,np.int8); D['wall'][k]=quads(np.concatenate([V,v]),np.concatenate([U,u]),np.concatenate([C,c])); D['wid'][k]=np.concatenate([D['wid'][k],w]); D['wst'][k]=np.concatenate([os_,st])
    else: D['wall'][k]=quads(v,u,c); D['wid'][k]=w; D['wst'][k]=st
for k,m in RF.items():
    if not m.n: continue
    v,u,f,b=[np.concatenate(q) for q in(m.v,m.uv,m.f,m.b)]
    if k in D['roof']: r=D['roof'][k]; V,U,F=r[:3]; D['roof'][k]=(np.concatenate([V,v]),np.concatenate([U,u]),np.concatenate([F,f+len(V)]))+tuple(np.concatenate([q,np.full((len(v),)+np.asarray(q).shape[1:],np.nan,np.asarray(q).dtype)]) if hasattr(q,'__len__') and len(q)==len(V) else q for q in r[3:]); D['roofb'][k]=np.concatenate([D['roofb'][k],b+nB])
    else: D['roof'][k]=(v,u,f); D['roofb'][k]=b+nB
D['units']=list(D['units'])+[tuple(q[:8])+(q[8]+nW,)+tuple(q[9:]) for q in UNITS]; D['tile'].update(NS['TILE']); D['raised0']=D.get('raised0') or D.get('raised'); D['raised']=(nW,nB); D['opened' if OPN else 'trimmed' if TRM else 'cleared']=True
# ---- what stood on that ground: trees, benches, lamps, parked cars, fences
U_=shapely.union_all([p for p in placed]); shapely.prepare(U_); wide=U_.buffer(1.3); shapely.prepare(wide)
def free(k,zone,par=None):
    L_=D.get(k)
    if not L_: return
    ok=[not shapely.contains_xy(zone,float(t[0]),float(t[2])) for t in L_]; D[k]=[t for t,o in zip(L_,ok) if o]
    if par and D.get(par) is not None and len(D[par])==len(ok): D[par]=[t for t,o in zip(D[par],ok) if o]
    if not all(ok): print('  ',k,'gone',len(ok)-sum(ok),end='')
free('trees',wide,'tyaw'); [free(k,U_.buffer(.35)) for k in('lamps','bench','cars','fence','pfence','bowl','board','stops','sign')]; print()
if CLR:
    from scipy import ndimage as nd
    G_=lay['land']; H=np.array(G_['h']); ST=G_['step']
    def hg(x,z): u=(x-G_['x0'])/ST; v=(z-G_['z0'])/ST; i=min(max(int(u),0),H.shape[1]-2); j=min(max(int(v),0),H.shape[0]-2); a,b=u-i,v-j; return float(H[j,i]+(H[j,i+1]-H[j,i])*a+(H[j+1,i]-H[j,i])*b if a+b<1 else H[j+1,i+1]+(H[j+1,i]-H[j+1,i+1])*(1-a)+(H[j,i+1]-H[j+1,i+1])*(1-b))
    q=np.load(S+'chm/chm.npz'); h=q['h'].astype(np.float32); t=q['t']; a_=6378137.; X0,Z0=x0,z0; nx,nz=int(x1-x0),int(z1-z0); xs=X0+np.arange(nx)+.5; zs=Z0+np.arange(nz)+.5; ci=(np.radians(66.9660+xs/85707.86)*a_-t[2])/t[0]-.5; ri=(np.log(np.tan(np.pi/4+np.radians(39.6530-zs/110990)/2))*a_-t[5])/t[4]-.5
    Cs=nd.gaussian_filter(nd.map_coordinates(h,np.stack(np.broadcast_arrays(ri[:,None],ci[None])),order=1,mode='constant'),.8); mx=nd.maximum_filter(Cs,size=5); pk=np.argwhere((Cs==mx)&(Cs>=3.6)); pk=pk[np.argsort(-Cs[pk[:,0],pk[:,1]])]
    bare=shapely.union_all([Pn(INF[j]['p']).buffer(.8) for j in gone if not INF[j].get('gate')]); shapely.prepare(bare); allH=[Pn(b['p']) for b in MB]+[Pn(b['p']) for j,b in enumerate(INF) if j not in gone and j not in cut]+[Pn(b['p']) for b in NEW]; TB_=STRtree(allH); hard=STRtree(RD); cell=collections.defaultdict(list); R=random.Random(157); D['tyaw']=list(D['tyaw'])+[None]*(len(D['trees'])-len(D['tyaw'])); m0=len(D['trees'])
    for tr in D['trees']:
        if tr[3]!=7: cell[int(tr[0]//8),int(tr[2]//8)].append((tr[0],tr[2],6.))
    near=lambda x,z,r: any((x-u)**2+(z-v)**2<(r+w)**2*.25 for a in(-1,0,1) for b in(-1,0,1) for u,v,w in cell[int(x//8)+a,int(z//8)+b])
    inn=shapely.contains_xy(bare,X0+pk[:,1]+.5,Z0+pk[:,0]+.5)
    for j,i in pk[inn]:
        x,z=X0+i+.5,Z0+j+.5; ht=float(Cs[j,i])*1.06; p=Point(x,z); r=1.0
        while r<6.:
            w=[Cs[min(nz-1,max(0,int(j+r*math.sin(k*.785)))),min(nx-1,max(0,int(i+r*math.cos(k*.785))))] for k in range(8)]
            if np.mean(np.array(w)>ht*.5)<.6: break
            r+=.75
        sp=max(3.4,min(r*1.75,9.))
        if len(TB_.query(p.buffer(1.3),'intersects')) or any(RD[k].distance(p)<.9 for k in hard.query(p.buffer(1))) or near(x,z,sp): continue
        cell[int(x//8),int(z//8)].append((x,z,sp)); slim=ht/max(r*2,1); kd=(0 if r>3.5 else 3) if ht>15 else (3 if slim>3 else 0 if R.random()<.35 else 1) if ht>10 else (1 if R.random()<.62 else 2) if ht>6.5 else 2 if R.random()<.7 else 1 if R.random()<.6 else 4
        D['trees'].append((x,hg(x,z),z,kd,min(max(ht/{0:17,1:11,2:8,3:17,4:3.5}[kd],.55),1.45))); D['tyaw'].append(None)
    print('trees of the cleared ground',len(D['trees'])-m0,'tops there',int(inn.sum()),'had',m0)
json.dump(lay,open(O+'/layout2.json','w')); json.dump([b for j,b in enumerate(INF) if j not in gone and j not in cut]+NEW,open(IF,'w')); pickle.dump(D,open(O+'/full.pkl.new','wb'),4); os.replace(O+'/full.pkl.new',O+'/full.pkl')
print('RAISED',W,'new',len(NEW),'yard walls',nw,'other storeys',ch,'walls',nW,'+',len(WALLS),'units +',len(UNITS))
