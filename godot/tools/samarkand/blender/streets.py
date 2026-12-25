# what a driver sees on the streets of Samarkand: strips between the two halves, arrows, stop lines, patches, manholes, signs, boards, railings, hedges
# (run inside city.py, before the houses)
RD=[r for r in L['roads'] if r['kind']!='service']; RLN=[LineString(r['p']) for r in RD]; RDT=STRtree(RLN)
RANK={'primary':5,'primary_link':4.5,'secondary':4,'secondary_link':3.5,'tertiary':3,'unclassified':2,'residential':1,'living_street':0}
CRT=STRtree([Point(c) for c in L['crossings']]) if L['crossings'] else None; RS_=random.Random(77)
def tang(l,q): a=l.interpolate(max(0,q-.4)); b=l.interpolate(min(l.length,q+.4)); n=math.hypot(b.x-a.x,b.y-a.y) or 1; return (b.x-a.x)/n,(b.y-a.y)/n
def nearcross(p,d): return CRT is not None and len(CRT.query(p.buffer(d),predicate='intersects'))>0
# ---- traffic lights: on an arm over the street, before the crossing of the streets
SIG=[]; RL=[(LineString(r['p']),r) for r in L['roads'] if r['kind'] in('primary','secondary','tertiary')]; RT_=STRtree([a for a,_ in RL])
for x,z in L['lights']:
    P0=Point(x,z); near_=[RL[int(i)] for i in RT_.query(P0.buffer(7),predicate='intersects')]
    for l,r in near_:
        q=l.project(P0)
        for h_ in((1,) if r['one'] else (1,-1)):      # traffic along the line, and against it
            back=q if h_>0 else l.length-q
            if back<16: continue
            oth=max([o['w']/2 for lo,o in near_ if o is not r and abs(math.sin(math.atan2(lo.coords[-1][1]-lo.coords[0][1],lo.coords[-1][0]-lo.coords[0][0])-math.atan2(l.coords[-1][1]-l.coords[0][1],l.coords[-1][0]-l.coords[0][0])))>.5] or [3.0]); d_=oth+3.5
            if back<d_+2: continue
            a=l.interpolate(q-h_*d_); b=l.interpolate(q-h_*d_+h_*.5); dx,dz=(b.x-a.x)/.5,(b.y-a.y)/.5; o=r['w']/2+.85; X,Z=a.x-dz*o,a.y+dx*o
            if REG.contains(Point(X,Z)) and all(math.hypot(X-u[0],Z-u[2])>9 or math.cos(u[3]-math.atan2(dz,dx))<.5 for u in SIG):
                SIG.append((X,hg(X,Z)+KERB,Z,math.atan2(dz,dx),min(r['w']*(.5 if r['one'] else .30),5.5),r['id'],h_))
                w=r['w']; lo_,hi_=(-w/2+.3,w/2-.3) if r['one'] else (.25,w/2-.3); st=[(a.x-dz*o_,a.y+dx*o_) for o_ in np.linspace(lo_,hi_,5)]; strip('paint',LineString(st),.012,.012,-.2,.2)      # the line to stop at
                # arrows on the lanes, twice before the lights
                n=r['lanes'] if r['one'] else r['lanes']//2; lw=w/(r['lanes'] or 1)
                for back_ in(16,44):
                    q2=q-h_*(d_+back_)
                    if n<2 or not 4<q2<l.length-4: continue
                    c=l.interpolate(q2); ux,uz=tang(l,q2); ux*=h_; uz*=h_; vx,vz=-uz,ux
                    for k in range(n):
                        o_=(-w/2+(k+.5)*lw) if r['one'] else (k+.5)*lw; g=[[(-2.4,-.08),(-2.4,.08),(.9,.08),(.9,.30),(2.4,0),(.9,-.30),(.9,-.08)]]
                        if k==0: g.append([(-1.2,-.08),(-.4,-.55),(-.4,-.40+.0),(-.1,-.40),(-.55,-1.05),(-1.0,-.62),(-.72,-.62),(-1.55,-.08)])
                        if k==n-1: g.append([(-1.2,.08),(-1.55,.08),(-.72,.62),(-1.0,.62),(-.55,1.05),(-.1,.40),(-.4,.40),(-.4,.55)])
                        for s_ in g:
                            pg=Polygon([(c.x+ux*u+vx*(v+o_),c.y+uz*u+vz*(v+o_)) for u,v in s_]).buffer(0)
                            for p_ in polys(pg):
                                if REG.contains(p_): flat('paint',p_,.021)
# ---- the strip in the middle of the wide streets
PAIR=collections.defaultdict(list); MED=[]; KEEP=[]
for r in RD:
    if r['one'] and r['kind'] in('primary','secondary') and not r['round'] and r['name']: PAIR[r['name']].append(r)
for nm,rs in PAIR.items():
    if 'niversitet bulvari' in nm or 'Registon' in nm: continue
    ls=[(LineString(r['p']),r) for r in rs]; pale='stonsaroy' in nm
    for l,r in ls:
        run=[]; runs=[]
        for q in np.arange(1.0,l.length,3.0):
            p=l.interpolate(q); dx,dz=tang(l,q); best=None
            if dx*.93+dz*.37<0 or not REG.contains(p): runs.append(run); run=[]; continue      # each pair once
            for m,o in ls:
                d=m.distance(p)
                if o is r or d>26: continue
                s=m.project(p); ex,ez=tang(m,s)
                if ex*dx+ez*dz<-.8 and (best is None or d<best[0]): best=(d,o,m.interpolate(s))
            ok=best is not None
            if ok:
                D_,o,b=best; gap=D_-r['w']/2-o['w']/2; t=(r['w']/2+gap/2)/D_; c=Point(p.x+(b.x-p.x)*t,p.y+(b.y-p.y)*t); ok=-3.4<gap<6.5 and not nearcross(c,3.4) and math.hypot(c.x-TMC[0],c.y-TMC[1])>66
                if ok:
                    for i in RDT.query(c.buffer(14),predicate='intersects'):
                        u=RD[int(i)]
                        if u['name']!=nm and RLN[int(i)].distance(c)<u['w']/2+3.0: ok=False; break
            if ok: run.append((c.x,c.y,gap))
            else: runs.append(run); run=[]
        runs.append(run)
        for run in runs:
            if len(run)<5: continue
            a=np.array(run); k=np.ones(5)/5; xy=np.stack([np.convolve(np.pad(a[:,i],2,'edge'),k,'valid') for i in(0,1)],1); md=dens(LineString(xy).simplify(.05),3.0); g_=float(np.median(a[:,2])); w=min(max(g_+1.0,1.0),4.6); MED.append(md.length)
            if pale and w<2.0:      # the low pale wall
                q0=0.0
                while q0<md.length-1:
                    pc=dens(shapely.ops.substring(md,q0,min(md.length,q0+2.96)),3.0); q0+=3.0
                    for ya,yb,wa,wb in((-.02,.38,-.27,-.21),(.38,.46,-.21,-.14),(.46,.46,-.14,.14),(.46,.38,.14,.21),(.38,-.02,.21,.27)): strip('kerb',pc,ya,yb,wa,wb,flip=True)
                w=.54; edge_=1.05
            else:      # two kerbs with bricks between them, or grass where there is room
                strip('kerb',md,-.02,.17,-w/2,-w/2,flip=True); strip('kerb',md,.17,-.02,w/2,w/2,flip=True); strip('kerb',md,.17,.17,-w/2,-w/2+.16); strip('kerb',md,.17,.17,w/2-.16,w/2)
                strip('green' if w>2.4 else 'ped',md,.165,.165,-w/2+.16,w/2-.16); edge_=w/2+.30
                for e_ in(0,md.length): x,z=md.interpolate(e_).coords[0]; ux,uz=tang(md,e_); s_=-1 if e_==0 else 1; ln=LineString([(x-uz*w/2,z+ux*w/2),(x+uz*w/2,z-ux*w/2)]); strip('kerb',ln,-.02,.17,0,0,flip=s_<0); strip('kerb',ln,-.02,.17,0,0,flip=s_>0)
                if w>2.4:
                    for q in np.arange(2,md.length-2,1.25): x,z=md.interpolate(q).coords[0]; HEDGE.append((x,z,RS_.uniform(.8,1.1)))
            for o in(-edge_,edge_): strip('yellow',md,.012,.012,o-.07,o+.07)
            for e_ in(0,md.length): KEEP.append((*md.interpolate(min(max(e_,.6),md.length-.6)).coords[0],*tang(md,e_)))
print('middle strips',len(MED),round(sum(MED)),'m')
# ---- patches in the asphalt, seams, manholes
np_=0
for r,l in zip(RD,RLN):
    if not l.intersects(REG) or r['kind']=='living_street': continue
    w=r['w']; rate={'primary':.010,'secondary':.026 if w<12 else .014,'tertiary':.032,'residential':.045,'unclassified':.04}.get(r['kind'],.012); q=RS_.uniform(4,20)
    if 'Registon' in r['name'] or 'niversitet' in r['name']: rate=.006
    while q<l.length-6:
        c=l.interpolate(q); ux,uz=tang(l,q); vx,vz=-uz,ux; q+=RS_.expovariate(rate)+3
        if not REG.contains(c): continue
        u=RS_.random(); kn='patch' if RS_.random()<.62 else 'patch2'
        if u<.12: L_,W_1,o_=RS_.uniform(.6,.95),w-.5,0.0      # a trench dug across
        elif u<.30: L_,W_1=RS_.uniform(9,26),RS_.uniform(.55,.9); o_=RS_.uniform(-w/2+.8,w/2-.8)      # a pipe laid along
        else: L_,W_1=RS_.uniform(1.0,5.5),RS_.uniform(.7,2.3); o_=RS_.uniform(-w/2+W_1/2+.15,w/2-W_1/2-.15) if w/2>W_1/2+.2 else 0
        n_=max(2,int(L_/3)+1); pts=[]
        for t in np.linspace(-L_/2,L_/2,n_):
            q1=min(max(q+t,0.3),l.length-.3); cc=l.interpolate(q1); tx,tz=tang(l,q1); pts.append((cc.x-tz*o_,cc.y+tx*o_))
        strip(kn,LineString(pts),.004,.004,-W_1/2,W_1/2); np_+=1
    if r['kind'] in('secondary','tertiary','residential') and l.length>25 and RS_.random()<.7:      # the seam where two bands of asphalt meet
        l2=dens(shapely.ops.substring(l,2,l.length-2),4.0); o_=RS_.uniform(-.25,.25); 
        if l2.within(REG): strip('patch',l2,.003,.003,o_-.035,o_+.035)
    q=RS_.uniform(6,30)
    while q<l.length-4:
        c=l.interpolate(q); ux,uz=tang(l,q); o_=RS_.choice([-1,1])*RS_.uniform(.8,max(.9,w/2-1.2)); x,z=c.x-uz*o_,c.y+ux*o_; q+=RS_.uniform(32,70)
        if REG.contains(Point(x,z)): t=np.linspace(0,2*math.pi,15)[:-1]; flat('hole',Polygon([(x+.34*math.cos(a_),z+.34*math.sin(a_)) for a_ in t]),.012)
print('patches',np_)
# ---- signs: seen by those who come towards them (the way they drive is the sign's own x)
SGN=[]; PEDS=unary_union([Polygon(a[0],a[1:]).buffer(.02) for k_ in('walk','ped','green') for a in L[k_]]); shapely.prepare(PEDS); CARR=unary_union([Polygon(a[0],a[1:]).buffer(0) for a in L['carriage']]); shapely.prepare(CARR)
S_={'ped':0,'main':1,'yield':2,'stop':3,'40':4,'nostop':5,'noentry':6,'keep':7,'oneway':8,'bus':9,'kids':10,'round':11,'park':12,'notruck':13,'60':14,'noleft':15}
def sg(kind,l,r,q,h_,sd=1,off=.62,force=False):
    if not 0<=q<=l.length: return
    c=l.interpolate(q); ux,uz=tang(l,q); ux*=h_; uz*=h_
    for o_ in(off,off+.5,off+1.0):
        x,z=c.x-uz*(r['w']/2+o_)*sd,c.y+ux*(r['w']/2+o_)*sd; p=Point(x,z)
        if REG.contains(p) and not CARR.contains(p) and all(math.hypot(x-s[0],z-s[2])>2.2 for s in SGN[-400:]): SGN.append((x,hg(x,z)+KERB*.9,z,math.atan2(uz,ux),S_[kind])); return True
for x,z in L['crossings']:
    p=Point(x,z); 
    if not REG.contains(p): continue
    i=int(RDT.nearest(p)); l,r=RLN[i],RD[i]; q=l.project(p)
    if RANK.get(r['kind'],0)<2: continue
    for h_ in((1,) if r['one'] else (1,-1)):
        sg('ped',l,r,q-h_*3.2,h_)
        if r['one'] and r['w']>11: sg('ped',l,r,q-h_*3.2,h_,-1)
ND=collections.defaultdict(list)
for i,r in enumerate(RD):
    for j,n in enumerate(r['nodes']): ND[n].append((i,j))
done=collections.Counter()
for n,q_ in ND.items():
    rk=[RANK.get(RD[i]['kind'],0) for i,_ in q_]; top=max(rk)
    if len({i for i,_ in q_})<2 or top<2: continue
    x,z=RD[q_[0][0]]['p'][q_[0][1]] if len(RD[q_[0][0]]['p'])==len(RD[q_[0][0]]['nodes']) else (None,None)
    if x is None or not REG.contains(Point(x,z)): continue
    J=Point(x,z); lit=any(math.hypot(x-a,z-b)<22 for a,b in L['lights']); W1=max(RD[i]['w'] for (i,_),k in zip(q_,rk) if k==top)
    for (i,j),k in zip(q_,rk):
        r,l=RD[i],RLN[i]; q=l.project(J)
        if k<top and top>=3 and not lit:
            for h_ in((1,) if r['one'] else (1,-1)):
                if (q if h_>0 else l.length-q)>W1/2+6: sg('stop' if done['y']%9==4 else 'yield',l,r,q-h_*(W1/2+2.6),h_); done['y']+=1
        elif k==top and k>=3 and min(rk)<k:
            for h_ in((1,) if r['one'] else (1,-1)):
                if (q if h_>0 else l.length-q)>24 and done[(i,h_)]%2==0: sg('main',l,r,q-h_*15,h_)
                done[(i,h_)]+=1
    for (i,j),k in zip(q_,rk):      # where a one-way street comes out nobody may drive in
        r,l=RD[i],RLN[i]
        if r['one'] and k>=1 and l.length>25 and l.project(J)>l.length-1 and any(RD[a]['name']!=r['name'] for a,_ in q_) and not any(a!=i and RD[a]['one'] and RD[a]['name']==r['name'] for a,_ in q_):
            for sd in(1,-1): sg('noentry',l,r,l.length-(W1/2+3.2),-1,sd)
for r,l in zip(RD,RLN):
    if RANK.get(r['kind'],0)<4 or not l.intersects(REG): continue
    for h_ in((1,) if r['one'] else (1,-1)):
        q=30.0+RS_.uniform(0,30); k=RS_.randrange(6)
        while q<l.length-10: sg(('nostop','60','nostop','notruck','nostop','40')[k%6],l,r,q if h_>0 else l.length-q,h_); q+=RS_.uniform(85,135); k+=1
for x,z,ux,uz in KEEP:
    if REG.contains(Point(x,z)): SGN.append((x,hg(x,z)+.16,z,math.atan2(uz,ux),S_['keep'])); SGN.append((x,hg(x,z)+.16,z,math.atan2(-uz,-ux),S_['keep']))
for x,z,t,_ in L['names']:
    if 'maktab' in t.lower() or 'bog' in t.lower() and 'cha' in t.lower():
        p=Point(x,z); i=int(RDT.nearest(p)); l,r=RLN[i],RD[i]; q=l.project(p)
        if l.distance(p)<70 and REG.contains(p):
            for h_ in((1,) if r['one'] else (1,-1)): sg('kids',l,r,q-h_*30,h_)
# ---- the great blue boards: where the lights ahead lead to
BRD=[]; GOAL=[('REGISTON',839,-253),('SIYOB BOZORI',1152,-800),('VOKZAL',-2600,-3300)]; BL=0
for s in SIG:
    r=next(o for o in L['roads'] if o['id']==s[5]); 
    if r['kind'] not in('primary','secondary') or r['w']<11: continue
    l=LineString(r['p']); q=l.project(Point(s[0],s[2]))-s[6]*62
    if not 6<q<l.length-6: continue
    c=l.interpolate(q); ux,uz=tang(l,q); ux*=s[6]; uz*=s[6]; o_=r['w']/2+1.0; x,z=c.x-uz*o_,c.y+ux*o_
    if CARR.contains(Point(x,z)) or not REG.contains(Point(x,z)): continue
    row=[]
    for g,(t,gx,gz) in enumerate(GOAL): a=math.atan2(ux*(gz-z)-uz*(gx-x),ux*(gx-x)+uz*(gz-z)); row.append(g*3+(1 if abs(a)<.70 or abs(a)>2.6 else 2 if a>0 else 0))      # left, ahead, right
    BRD.append((x,hg(x,z)+KERB,z,math.atan2(uz,ux),*row))
# ---- low iron railings where a lawn borders a wide street, hedges on the two new avenues
GRP=unary_union([Polygon(a[0],a[1:]).buffer(0) for a in L['green']]); shapely.prepare(GRP); RAIL=[]
for r,l in zip(RD,RLN):
    if RANK.get(r['kind'],0)<4 or not l.intersects(REG): continue
    hed='stonsaroy' in r['name'] or 'Ulug' in r['name']; sds=(1,-1) if not r['one'] else (1,-1)
    if 'niversitet bulvari' in r['name']: sds=(-bside(r),)
    for sd in sds:
        for q in np.arange(3,l.length-3,2.0):
            c=l.interpolate(q); ux,uz=tang(l,q); P=lambda o:Point(c.x-uz*(r['w']/2+o)*sd,c.y+ux*(r['w']/2+o)*sd)
            if not REG.contains(c) or math.hypot(c.x-TMC[0],c.y-TMC[1])<48 or nearcross(P(1),5.5): continue
            if hed:
                p=P(.75)
                if PEDS.contains(p) and PEDS.contains(P(1.6)) and not CARR.contains(P(.3)):
                    for t in(-.65,.65): HEDGE.append((p.x+ux*t,p.y+uz*t,RS_.uniform(.75,1.05)))
            elif r is not RGR and GRP.contains(P(2.1)) and GRP.contains(P(3.2)): p=P(2.0); RAIL.append((p.x,hg(p.x,p.y)+KERB-.05,p.y,math.atan2(uz,ux)))
# ---- where buses stop
STP=[]
for r,l in zip(RD,RLN):
    if RANK.get(r['kind'],0)<4 or l.length<120 or not l.intersects(REG): continue
    for h_ in((1,) if r['one'] else (1,-1)):
        q=70.0
        while q<l.length-40:
            c=l.interpolate(q); ux,uz=tang(l,q); ux*=h_; uz*=h_; o_=r['w']/2+2.5; x,z=c.x-uz*o_,c.y+ux*o_; ok=REG.contains(Point(x,z)) and PEDS.contains(LineString([(x-ux*2.2,z-uz*2.2),(x+ux*2.2,z+uz*2.2)]).buffer(.7)) and not nearcross(Point(x,z),12) and all(math.hypot(x-a[0],z-a[2])>240 for a in STP) and math.hypot(x-TMC[0],z-TMC[1])>70
            if ok: STP.append((x,hg(x,z)+KERB,z,math.atan2(uz,ux),r['id'],h_)); sg('bus',l,r,(q+h_*4.2),h_); q+=240
            else: q+=9
print('signs',len(SGN),collections.Counter(s[4] for s in SGN).most_common(16),'boards',len(BRD),'rail',len(RAIL),'hedge',len(HEDGE),'stops',len(STP),'signals',len(SIG))
