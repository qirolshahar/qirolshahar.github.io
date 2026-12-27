# streets, crossings, pavements, heights -> what the cars, people and police of the game go by
# usage: gamedata.py layout2.json full.pkl OUTDIR
import sys,json,math,pickle,collections,random,numpy as np,shapely
from shapely.geometry import Polygon,LineString,Point,MultiPoint
from shapely.ops import unary_union,substring
from shapely.strtree import STRtree
from PIL import Image,ImageDraw
L=json.load(open(sys.argv[1])); D=pickle.load(open(sys.argv[2],'rb')); OUT=sys.argv[3]; X0,Z0,X1,Z1=L['area']; R9=random.Random(5)
G=L['land']; GX,GZ,ST=G['x0'],G['z0'],G['step']; H=np.array(G['h'])
def hgt(x,z):
    u=(np.asarray(x,float)-GX)/ST; v=(np.asarray(z,float)-GZ)/ST; i=np.clip(u.astype(int),0,H.shape[1]-2); j=np.clip(v.astype(int),0,H.shape[0]-2); a=u-i; b=v-j; h00,h10,h01,h11=H[j,i],H[j,i+1],H[j+1,i],H[j+1,i+1]
    return np.where(a+b<1,h00+(h10-h00)*a+(h01-h00)*b,h11+(h01-h11)*(1-a)+(h10-h11)*(1-b))
RANK={'primary':5,'primary_link':4.5,'secondary':4,'secondary_link':3.5,'tertiary':3,'unclassified':2,'residential':1,'living_street':0,'service':-1}
RD=[r for r in L['roads'] if r['kind']!='living_street' and len(r['p'])>1 and len(r['p'])==len(r['nodes'])]; print('roads',len(RD),'of',len(L['roads']))
NP={}; use=collections.Counter()
for r in RD:
    for n,p in zip(r['nodes'],r['p']): NP[n]=p
    for n in r['nodes'][1:-1]: use[n]+=2
    for n in(r['nodes'][0],r['nodes'][-1]): use[n]+=1
# ---- pieces between the places where streets meet
SEG=[]
for r in RD:
    i0=0
    for i in range(1,len(r['nodes'])):
        if use[r['nodes'][i]]>2 or i==len(r['nodes'])-1:
            SEG.append(dict(a=r['nodes'][i0],b=r['nodes'][i],p=[tuple(q) for q in r['p'][i0:i+1]],r=r)); i0=i
deg=collections.defaultdict(list)
for k,s in enumerate(SEG): deg[s['a']].append(k); deg[s['b']].append(k)
alive=[True]*len(SEG)
sig_=lambda r:(r['one'],r['lanes'],round(r['w'],1),r['kind']=='service')
def flip(s): s['a'],s['b']=s['b'],s['a']; s['p']=s['p'][::-1]
for n in list(deg):      # a street that only goes on is one piece
    ks=[k for k in deg[n] if alive[k]]
    if len(ks)!=2 or ks[0]==ks[1]: continue
    s,t=SEG[ks[0]],SEG[ks[1]]
    if sig_(s['r'])!=sig_(t['r']) or {s['a'],s['b']}=={t['a'],t['b']}: continue
    if s['b']!=n:
        if s['r']['one']: s,t=t,s; ks=ks[::-1]
        else: flip(s)
    if s['b']!=n: continue
    if t['a']!=n:
        if t['r']['one']: continue
        flip(t)
    s['p']=s['p']+t['p'][1:]; s['b']=t['b']; alive[ks[1]]=False; deg[t['b']]=[ks[0] if k==ks[1] else k for k in deg[t['b']]]; s['r']=max(s['r'],t['r'],key=lambda q:len(q['name']))
SEG=[s for s,a in zip(SEG,alive) if a and LineString(s['p']).length>.5]
# ---- places where streets meet: nodes close to one another are one crossing
par={}
def find(a):
    while par.setdefault(a,a)!=a: par[a]=par[par[a]]; a=par[a]
    return a
nd=collections.Counter(); 
for s in SEG: nd[s['a']]+=1; nd[s['b']]+=1
LT=MultiPoint(L['lights']); 
for s in SEG:
    l=LineString(s['p']); ra=RANK[s['r']['kind']]
    if nd[s['a']]<3 or nd[s['b']]<3 or s['a']==s['b']: continue
    lim=34 if ra>=3 and l.distance(LT)<14 else 17 if ra>=3 else 9
    if l.length<lim: par[find(s['a'])]=find(s['b'])
for rnd in range(4):
    IN=collections.defaultdict(list)
    for k,s in enumerate(SEG):
        a,b=find(s['a']),find(s['b'])
        if a==b and LineString(s['p']).length<60: s['in']=True; continue
        s['in']=False; IN[a].append((k,0)); IN[b].append((k,1))
    again=False
    for s in SEG: s['t0']=s['t1']=0.0
    for c,ks in IN.items():
        if len(ks)<3: continue
        lit=min(LT.distance(Point(NP[n])) for n in [SEG[k]['a' if e==0 else 'b'] for k,e in ks])<16
        info=[]
        for k,e in ks:
            s=SEG[k]; l=LineString(s['p'] if e==1 else s['p'][::-1]); q=l.interpolate(l.length-min(12,l.length*.8)); z=l.interpolate(l.length); info.append((k,e,l,math.atan2(z.y-q.y,z.x-q.x),s['r']))
        for k,e,l,an,r in info:
            t=0.0
            for k2,e2,l2,a2,r2 in info:
                if k2==k or abs(math.sin(a2-an))<.42: continue
                if r2['kind']=='service' and r['kind']!='service': continue
                need=r2['w']/2+(3.6 if lit else 2.0)
                while t<min(l.length*.45,45) and l.interpolate(l.length-t).distance(l2)<need: t+=.5
            # the pieces inside the crossing count as well
            for s2 in SEG:
                if s2['in'] and find(s2['a'])==c and s2['r']['kind']!='service':
                    l2=LineString(s2['p']); d=np.array(s2['p'][-1])-np.array(s2['p'][0]); a2=math.atan2(d[1],d[0])
                    if abs(math.sin(a2-an))<.42: continue
                    while t<min(l.length*.45,45) and l.interpolate(l.length-t).distance(l2)<s2['r']['w']/2+(3.6 if lit else 2.0): t+=.5
            SEG[k]['t1' if e==1 else 't0']=t
    for s in SEG:
        if s['in']: continue
        L_=LineString(s['p']).length
        if L_-s['t0']-s['t1']<5.0 and find(s['a'])!=find(s['b']) and L_<60: par[find(s['a'])]=find(s['b']); again=True
    if not again: break
# ---- crossings with their lights
CL={}; cid={}
for c,ks in IN.items():
    ps=np.array([NP[SEG[k]['a' if e==0 else 'b']] for k,e in ks]); m=ps.mean(0); lit=len(ks)>2 and any(np.hypot(*(ps-np.array(l)).T).min()<16 for l in L['lights']); cid[c]=len(cid); CL[cid[c]]=dict(x=float(m[0]),z=float(m[1]),lit=lit,n=len(ks),rank=max(RANK[SEG[k]['r']['kind']] for k,e in ks))
PARK=collections.defaultdict(list); RT=STRtree([LineString(r['p']) for r in RD])
E=[]
def lanes(r):
    n=max(1,r['lanes']); w=r['w']
    if r['kind']=='service' or w<5: return [0.0] if r['one'] or r['kind']=='service' else [.9]
    if r['one']: lw=w/n; return [-w/2+(k+.5)*lw for k in range(n)]
    k_=max(1,n//2); lw=w/2/k_; return [(k+.5)*lw for k in range(k_)]
VM={'primary':14.5,'primary_link':9,'secondary':13.0,'secondary_link':9,'tertiary':11.5,'unclassified':9.5,'residential':8.0,'service':5.0}
for s in SEG:
    if s['in']: continue
    r=s['r']; l=LineString(s['p']); a,b=cid[find(s['a'])],cid[find(s['b'])]; q=substring(l,s['t0'],l.length-s['t1'])
    if q.length<2: continue
    q=q.simplify(.05); p=np.array(q.coords)
    for h in((1,) if r['one'] else (1,-1)): E.append(dict(a=a if h>0 else b,b=b if h>0 else a,p=p[::h].copy(),lo=lanes(r),w=r['w'],rank=RANK[r['kind']],v=VM[r['kind']],name=r['name'],one=r['one'],svc=r['kind']=='service',id=r['id'],low=int(r.get('low',0))))
# the other way of the same street
for e in E: e['rev']=-1
for i in range(len(E)-1):
    a,b=E[i],E[i+1]
    if not a['one'] and a['rev']<0 and b['id']==a['id'] and len(a['p'])==len(b['p']) and np.allclose(b['p'][::-1],a['p']): a['rev']=i+1; b['rev']=i
def end_dir(p): 
    l=LineString(p); a=l.interpolate(max(0,l.length-6)); b=l.interpolate(l.length); return math.atan2(b.y-a.y,b.x-a.x)
OUTE=collections.defaultdict(list); INE=collections.defaultdict(list)
for i,e in enumerate(E): OUTE[e['a']].append(i); INE[e['b']].append(i)
for c,ins in INE.items():
    if CL[c]['lit']:
        best=max(ins,key=lambda i:(E[i]['rank'],E[i]['w'])); base=end_dir(E[best]['p'])
        for i in ins: E[i]['ph']=0 if abs(math.cos(end_dir(E[i]['p'])-base))>.707 else 1
        if len({E[i]['ph'] for i in ins})<2: CL[c]['lit']=False
for i,e in enumerate(E):
    c=CL[e['b']]; e.setdefault('ph',0)
    if not c['lit']: e['ph']=-1 if (c['n']<3 or e['rank']>=c['rank']) else -2      # -1 drives on, -2 gives way
# where a car can go on to
for i,e in enumerate(E):
    A=end_dir(e['p']); nx=[]
    for j in OUTE[e['b']]:
        f=E[j]
        if j==e['rev']: continue
        if f['svc'] and not e['svc']: continue
        p=f['p']; l=LineString(p); q0,q1=l.interpolate(0),l.interpolate(min(6,l.length)); B=math.atan2(q1.y-q0.y,q1.x-q0.x); t=math.atan2(math.sin(B-A),math.cos(B-A))
        if abs(t)>2.75: continue
        nx.append((j,round(t,3)))      # + is to the right
    e['nx']=nx
edge_of=lambda x,z:min(x-X0,X1-x,z-Z0,Z1-z)<14
# streets that lead nowhere are not driven by the town's cars (only by the police and by you)
dead=[False]*len(E); ch=True
while ch:
    ch=False
    for i,e in enumerate(E):
        if dead[i]: continue
        x,z=e['p'][-1]
        if not any(not dead[j] for j,_ in e['nx']) and not edge_of(x,z): dead[i]=True; ch=True
for i,e in enumerate(E): e['nx']=[(j,t) for j,t in e['nx'] if not dead[j]]; e['dead']=dead[i]; e['out']=edge_of(*e['p'][-1]) and not e['nx']
LN=sum(LineString(e['p']).length for e in E if not e['dead'] and not e['svc'])
print('edges',len(E),'dead',sum(dead),'driven km',round(LN/1000,1),'crossings',len(CL),'lit',sum(c['lit'] for c in CL.values()),'ways out',sum(e['out'] for e in E))
# ---- cars at the kerb (on narrow streets half on the verge), clear of the lanes
BP=[Polygon(b['p'][0]).buffer(0) for b in L['buildings']]; BT=STRtree(BP); CX=STRtree([Point(c) for c in L['crossings']]); PK=[]; TR=STRtree([Point(t[0],t[2]) for t in D['trees'] if t[3]!=7]); LA=STRtree([Point(a[0],a[2]) for a in D['lamps']]+[Point(a[0],a[2]) for a in D['sign']]+[Point(a[0],a[2]) for a in D['sig']]); DR=[r for r in RD if r['kind']!='service']; DRL=[LineString(r['p']) for r in DR]; DT=STRtree(DRL); LOTP=unary_union([Polygon(l['p']).buffer(9) for l in D['lots']]); shapely.prepare(LOTP)
JP=STRtree([Point(c['x'],c['z']) for c in CL.values() if c['n']>2]); JR=[c['lit'] for c in CL.values() if c['n']>2]
for x,y,z,yaw,mv in D['cars']:
    if mv: continue
    p=Point(x,z); i=int(DT.nearest(p)); r,l=DR[i],DRL[i]; q=l.project(p); a=l.interpolate(q); d=math.hypot(x-a.x,z-a.y)
    if d<.5: continue
    o=r['w']/2+(.18 if r['w']<7.5 else -.50 if r['w']<8.5 else -.88); X,Z=a.x+(x-a.x)/d*o,a.y+(z-a.y)/d*o; b=shapely.box(-1.0,-2.5,1.0,2.5); t=yaw; c_,s_=math.cos(t),math.sin(t); b=Polygon([(X+c_*u-s_*v,Z+s_*u+c_*v) for u,v in((-2.5,-1),(2.5,-1),(2.5,1),(-2.5,1))])
    if len(CX.query(p.buffer(7),predicate='intersects')) or len(BT.query(b,predicate='intersects')) or len(TR.query(b.buffer(.25),predicate='intersects')) or len(LA.query(b.buffer(.2),predicate='intersects')) or LOTP.intersects(b): continue
    if any(p.distance(JP.geometries[int(k)])<(24 if JR[int(k)] else 13) for k in JP.query(p.buffer(24),predicate='intersects')): continue
    PK.append((X,Z,math.atan2(c_,s_))); PARK[r['id']].append(q)      # the game's turn: its nose along +z
for e in E:
    if len(PARK.get(e['id'],[]))>=2:
        if len(e['lo'])>1: e['lo']=e['lo'][:-1]
        elif e['one']: e['lo']=[-.6 if e['w']>5 else 0.0]
        elif e['w']<8.5: e['lo']=[1.25 if e['w']>7.5 else 1.20]
# whoever would still stand in somebody's lane goes
def lanes_of(e):
    a=np.array(e['p'],float); t=np.gradient(a,axis=0); t/=np.maximum(np.linalg.norm(t,axis=1,keepdims=True),1e-6); return [LineString(a+np.stack([-t[:,1],t[:,0]],1)*o_) for o_ in e['lo']]
LNS=[l for e in E if not e['dead'] and not e['svc'] and len(e['p'])>1 for l in lanes_of(e)]; LNT=STRtree(LNS); n_=len(PK)
def carbox(X,Z,y): fx,fz=math.sin(y),math.cos(y); return Polygon([(X+fx*u+fz*v,Z+fz*u-fx*v) for u,v in((-2.35,-.9),(2.35,-.9),(2.35,.9),(-2.35,.9))])
PK=[p for p in PK if not len(LNT.query(carbox(*p).buffer(1.12),predicate='intersects'))]; print('spots in a lane, left out',n_-len(PK))
print('cars at the kerb',len(PK))
# ---- pavements people walk on
WK=unary_union([Polygon(a[0],a[1:]).buffer(.05) for k in('walk','ped') for a in L[k]]); OB=[Polygon(b['p'][0]).buffer(.55) for b in L['buildings']]; OT=STRtree(OB); TT=STRtree([Point(t[0],t[2]).buffer(.45) for t in D['trees']]); C=unary_union([Polygon(a[0],a[1:]).buffer(0) for a in L['carriage']]); shapely.prepare(C); shapely.prepare(WK)
PATH=[]
def okw(p): return X0+3<p.x<X1-3 and Z0+3<p.y<Z1-3 and WK.contains(p) and not C.contains(p) and not len(OT.query(p,predicate='intersects')) and not len(TT.query(p,predicate='intersects')) and not LOTB.contains(p)
LOTB=unary_union([Polygon(l['p']).buffer(.3) for l in D['lots']]); shapely.prepare(LOTB)
for r in RD:
    if r['kind']=='service' or r.get('low'): continue
    l=LineString(r['p']); 
    for sd in((1,-1) if not r['one'] else (1,-1)):
        run=[]; runs=[]; off=None
        for q in np.arange(0,l.length+.01,2.0):
            a=l.interpolate(max(0,q-.5)); b=l.interpolate(min(l.length,q+.5)); n=math.hypot(b.x-a.x,b.y-a.y) or 1; ux,uz=(b.x-a.x)/n,(b.y-a.y)/n; c=l.interpolate(q); got=None
            for o in((off,) if off else ())+((2.4,2.9,3.5,4.2,2.0) if RANK[r['kind']]>=3 else (1.3,1.7,2.2,1.0)):
                o=min(max(o,(off-.5) if off else 0),(off+.5) if off else 99); p=Point(c.x-uz*(r['w']/2+o)*sd,c.y+ux*(r['w']/2+o)*sd)
                if okw(p): got=p; break
            if got is None: runs.append(run); run=[]; off=None; continue
            off=o; run.append((got.x,got.y))
        runs.append(run); PATH+=[(LineString(u).simplify(.12),r) for u in runs if len(u)>=8]
PG=STRtree([p for p,_ in PATH]); keep=[]
for i,(p,r) in sorted(enumerate(PATH),key=lambda q:-q[1][0].length):      # two along the same strip: the longer one
    if any(p.intersection(PATH[j][0].buffer(1.2)).length>.45*p.length for j in keep): continue
    keep.append(i)
PATH=[PATH[i] for i in keep]; PG=STRtree([p for p,_ in PATH]); LK=[[] for _ in PATH]
for i,(p,r) in enumerate(PATH):      # the ends join the nearest pavement
    for e,q in((0,0.0),(1,p.length)):
        a=p.interpolate(q); best=[]
        for j in PG.query(a.buffer(16),predicate='intersects'):
            j=int(j); o=PATH[j][0]
            if j==i: continue
            t=o.project(a); b=o.interpolate(t); ln=LineString([a,b]); 
            if ln.length>16 or ln.intersection(C).length>.6 or len(OT.query(ln,predicate='intersects')): continue
            best.append((ln.length,j,t))
        for d,j,t in sorted(best)[:3]: LK[i].append((round(q,2),j,round(t,2),0,-1,0)); LK[j].append((round(t,2),i,round(q,2),0,-1,0))
ZB=[]; CLX=np.array([(c['x'],c['z']) for c in CL.values()]); RL=[(LineString(r['p']),r) for r in RD if RANK[r['kind']]>=1 and not r.get('low')]; RQ=STRtree([a for a,_ in RL])
for x,z in L['crossings']:
    P=Point(x,z); rs=[RL[int(k)] for k in RQ.query(P.buffer(16),predicate='intersects')]
    if not rs: continue
    l,r=min(rs,key=lambda q:q[0].distance(P)); q=l.project(P); a,b=l.interpolate(max(0,q-1)),l.interpolate(min(l.length,q+1)); n=math.hypot(b.x-a.x,b.y-a.y) or 1; vx,vz=-(b.y-a.y)/n,(b.x-a.x)/n; ends=[]
    for sg in(1,-1):
        t=0.0
        while t<30 and C.contains(Point(x+vx*sg*(t+.3),z+vz*sg*(t+.3))): t+=.3
        if t>=30: break
        ends.append((x+vx*sg*(t+.3),z+vz*sg*(t+.3)))
    if len(ends)<2 or math.dist(*ends)<3: continue
    hits=[]
    for q_ in ends:
        a=Point(q_); bb=None
        for j in PG.query(a.buffer(9),predicate='intersects'):
            j=int(j); o=PATH[j][0]; t=o.project(a); b=o.interpolate(t); d=a.distance(b)
            if LineString([a,b]).intersection(C).length>.8: continue
            if bb is None or d<bb[0]: bb=(d,j,t)
        hits.append(bb)
    if None in hits or hits[0][1]==hits[1][1]: continue
    k=int(np.argmin(np.hypot(CLX[:,0]-x,CLX[:,1]-z))); c=CL[k]; ang=math.atan2(b_y:=0,1); lit=-1; ph=0
    if c['lit'] and math.hypot(c['x']-x,c['z']-z)<44:      # walkers go while the cars they walk across stand
        an=math.atan2(vx,-vz); best=None
        for i in INE[k]+OUTE[k]:
            if E[i]['ph'] not in(0,1): continue
            s=abs(math.sin(end_dir(E[i]['p'])-an))
            if i in INE[k] and (best is None or s<best[0]): best=(s,E[i]['ph'])
        if best: lit=k; ph=best[1]
    zi=len(ZB); ZB.append([*[round(v,2) for v in ends[0]],*[round(v,2) for v in ends[1]],lit,ph,k]); (d0,j0,t0),(d1,j1,t1)=hits; LK[j0].append((round(t0,2),j1,round(t1,2),1,zi,0)); LK[j1].append((round(t1,2),j0,round(t0,2),1,zi,1))
print('pavements',len(PATH),round(sum(p.length for p,_ in PATH)/1000,1),'km','joined',sum(len(k)>0 for k in LK),'zebras',len(ZB),'with lights',sum(z[4]>=0 for z in ZB))
# every zebra a car meets on its way: where to stop before it
ZT=STRtree([LineString([z[:2],z[2:4]]) for z in ZB])
for e in E:
    l=LineString(e['p']); e['zb']=[]
    if e['low']: continue
    for k in ZT.query(l,predicate='intersects'):
        q=l.intersection(ZT.geometries[int(k)])
        if q.geom_type=='Point': e['zb'].append((round(l.project(q),1),int(k)))
    e['zb'].sort()
# ---- what lies where: 1 street, 2 pavement, 3 lawn, 4 house, 5 yard road; and how high above the land
W_,H_=int(X1-X0),int(Z1-Z0); KIND=Image.new('L',(W_,H_),0); UP=np.zeros((H_,W_),np.uint8)
def paint(im,polys,v):
    for a in polys:
        x=[q[0] for q in a[0]]; z=[q[1] for q in a[0]]; x0,z0=int(min(x)-X0)-1,int(min(z)-Z0)-1; w,h=int(max(x)-min(x))+4,int(max(z)-min(z))+4
        if w>4000 or h>4000 or w<1: continue
        m=Image.new('L',(w,h),0); d=ImageDraw.Draw(m); d.polygon([(q[0]-X0-x0-.5,q[1]-Z0-z0-.5) for q in a[0]],fill=255)
        for g in a[1:]:
            if len(g)>2: d.polygon([(q[0]-X0-x0-.5,q[1]-Z0-z0-.5) for q in g],fill=0)
        im.paste(v,(x0,z0),m)
paint(KIND,L['green'],3); paint(KIND,L['ped'],2); paint(KIND,L['walk'],2); paint(KIND,L['parking'],5); paint(KIND,L['service'],5)
GR=lambda g:[[list(q.exterior.coords)]+[list(h.coords) for h in q.interiors] for q in (g.geoms if hasattr(g,'geoms') else [g]) if q.geom_type=='Polygon']
paint(KIND,L['carriage'],1); paint(KIND,[b['p'] for b in L['buildings']],4); K=np.asarray(KIND); BIGL=unary_union([LineString(r['p']).buffer(r['w']/2) for r in L['roads'] if r['kind'] in('primary','secondary','tertiary')]); shapely.prepare(BIGL)
xs,zs=np.meshgrid(X0+np.arange(0,W_,8)+4,Z0+np.arange(0,H_,8)+4); kh=.05+.09*np.clip((34-shapely.distance(shapely.points(xs.ravel(),zs.ravel()),BIGL))/14,0,1); kh=np.repeat(np.repeat(kh.reshape(xs.shape),8,0),8,1)[:H_,:W_]
UP=np.where(K==2,np.round(kh*100),np.where(K==3,np.round(kh*100-4),np.where(K==5,2,0))).clip(0,255).astype(np.uint8)
# ---- the way of the signal's own lights
SG=[]
for x,y,z,yaw,L_,rid,h_ in D['sig']:
    d=(math.cos(yaw),math.sin(yaw)); best=None
    for k,c in CL.items():
        if not c['lit'] or math.hypot(c['x']-x,c['z']-z)>60: continue
        for i in INE[k]:
            t=end_dir(E[i]['p']); q=E[i]['p'][-1]; s=math.hypot(q[0]-x,q[1]-z)+(0 if math.cos(t)*d[0]+math.sin(t)*d[1]>.6 else 60)
            if best is None or s<best[0]: best=(s,k,E[i]['ph'])
    SG.append([*([best[1],best[2]] if best and best[0]<45 else [-1,0]),round(x,2),round(z,2)])
j=dict(area=[X0,Z0,X1,Z1],land=dict(x0=GX,z0=GZ,step=ST,nx=int(H.shape[1]),nz=int(H.shape[0])),cross=[[round(c['x'],2),round(c['z'],2),int(c['lit']),c['n'],c['rank']] for c in CL.values()],
 edges=[dict(a=e['a'],b=e['b'],p=[round(float(v),2) for q in e['p'] for v in q],lo=[round(v,2) for v in e['lo']],w=e['w'],k=e['rank'],v=e['v'],n=e['name'],o=int(e['one']),s=int(e['svc']),u=e['low'],ph=e['ph'],nx=[v for t in e['nx'] for v in t],dead=int(e['dead']),out=int(e['out']),rev=e['rev'],zb=[v for t in e['zb'] for v in t]) for e in E],
 paths=[dict(p=[round(v,2) for q in p.coords for v in q],l=[v for t in sorted(k) for v in t],k=RANK[r['kind']]) for (p,r),k in zip(PATH,LK)],zebras=ZB,sig=SG,park=[[round(v,2) for v in p] for p in PK],stops=[[round(v,3) for v in s[:4]] for s in D['stops']],
 lots=[{k:v for k,v in l.items() if k in('kind','x','z','yaw','y','lane','hw','df','db')} for l in D['lots']],names=[n for n in L['names'] if X0<n[0]<X1 and Z0<n[1]<Z1])
json.dump(j,open(OUT+'/net.json','w'),separators=(',',':')); open(OUT+'/net.bin','wb').write(H.astype('<f4').tobytes()+K.tobytes()+UP.tobytes()); print('net.json',len(json.dumps(j))//1000,'KB',K.shape,{int(k):int((K==k).sum()) for k in np.unique(K)})
if len(sys.argv)>4:      # a picture to look at
    s=1.0; im=Image.fromarray(np.array([[200,200,190],[110,110,112],[165,150,150],[120,165,90],[215,190,160],[140,140,140]],np.uint8)[K]); d=ImageDraw.Draw(im)
    for e in E: d.line([(q[0]-X0,q[1]-Z0) for q in e['p']],fill=(90,90,255) if not e['dead'] and not e['svc'] else (150,150,150) if e['svc'] else (255,160,60),width=2)
    for p,_ in PATH: d.line([(q[0]-X0,q[1]-Z0) for q in p.coords],fill=(0,130,60),width=1)
    for z in ZB: d.line([(z[0]-X0,z[1]-Z0),(z[2]-X0,z[3]-Z0)],fill=(255,255,255) if z[4]>=0 else (255,255,0),width=3)
    for c in CL.values():
        if c['n']>2: r=6 if c['lit'] else 2; d.ellipse([c['x']-X0-r,c['z']-Z0-r,c['x']-X0+r,c['z']-Z0+r],outline=(255,0,0),width=2)
    im.save(sys.argv[4])
