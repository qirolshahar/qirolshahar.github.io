# the plan -> meshes (numpy), cut on the grid of the land so that every layer lies on it exactly
import sys,json,math,random,pickle,collections
import numpy as np, shapely, shapely.ops, mapbox_earcut as earcut
from shapely.geometry import Polygon,LineString,Point,box
from shapely.ops import unary_union
from shapely.strtree import STRtree
L=json.load(open(sys.argv[1])); OUT=sys.argv[2]; CUT=[float(v) for v in sys.argv[3].split(',')] if len(sys.argv)>3 else L['area']
L['roads']=[r for r in L['roads'] if not r.get('low')]
G=L['land']; GX,GZ,ST=G['x0'],G['z0'],G['step']; H=np.array(G['h']); rng=random.Random(11)
def hgt(x,z):
    u=(np.asarray(x)-GX)/ST; v=(np.asarray(z)-GZ)/ST; i=np.clip(u.astype(int),0,H.shape[1]-2); j=np.clip(v.astype(int),0,H.shape[0]-2); a=u-i; b=v-j
    h00,h10,h01,h11=H[j,i],H[j,i+1],H[j+1,i],H[j+1,i+1]
    return np.where(a+b<1,h00+(h10-h00)*a+(h01-h00)*b,h11+(h01-h11)*(1-a)+(h10-h11)*(1-b))      # two flat triangles a cell
def hg(x,z): return float(hgt(np.array([x]),np.array([z]))[0])
x0,z0,x1,z1=CUT; REG=(lambda _q:Polygon(_q['area'],_q.get('holes',[])))(json.load(open('/tmp/claude-0/s/512271166213/scratchpad/sam4/out/area.json'))); shapely.prepare(REG); FIT=json.load(open(sys.argv[4])) if len(sys.argv)>4 else {}; FIT=FIT or {}; TMC=(-94.0,281.0); TMF=(.60,-.80); TMR=21.6; TIS=Point(TMC).buffer(TMR,quad_segs=24)      # the island of the statue
sk=[Polygon(f['cut']).buffer(0) if k!='temur' else TIS for k,f in FIT.items()]; GONE={i for f in FIT.values() for i in f['gone']}; sk+=[Polygon(b[0],b[1:]).buffer(0) if isinstance(b[0][0],list) else Polygon(b).buffer(0) for f in FIT.values() for b in f.get('block',[])]; SK=unary_union(sk) if sk else Polygon()
skg=[Polygon(f['cut']).buffer(0) for k,f in FIT.items() if k!='temur']; SKG=unary_union(skg) if skg else Polygon()      # the statue stands on the city's own ground
LOTS=json.load(open(sys.argv[1].replace('layout2','lots'))); LP=[Polygon(l['p']) for l in LOTS]; GONE|={i for l in LOTS for i in l['gone']}; sk+=[q.buffer(1.2,join_style=2) for q in LP]; SK=unary_union([SK]+LP); SKG=unary_union([SKG]+LP)
cells=[]
for i in range(int((x0-GX)//ST),int((x1-GX)//ST)+1):
    for j in range(int((z0-GZ)//ST),int((z1-GZ)//ST)+1):
        a,b=GX+i*ST,GZ+j*ST; cells+=[Polygon([(a,b),(a+ST,b),(a,b+ST)]),Polygon([(a+ST,b+ST),(a,b+ST),(a+ST,b)])]
CT=STRtree(cells)
NOW=[-1]
class Mesh:
    def __init__(s): s.v=[];s.uv=[];s.f=[];s.n=0;s.b=[]
    def add(s,v,uv,f): s.b.append(np.full(len(v),NOW[0],np.int32)); s.v.append(np.asarray(v,np.float32)); s.uv.append(np.asarray(uv,np.float32)); s.f.append(np.asarray(f,np.int32)+s.n); s.n+=len(v)
M=collections.defaultdict(Mesh)
def polys(g):
    if g.is_empty: return []
    if g.geom_type=='Polygon': return [g]
    return [p for q in getattr(g,'geoms',[]) for p in polys(q)]
def tri(p):
    r=[np.array(p.exterior.coords[:-1])]+[np.array(h.coords[:-1]) for h in p.interiors]; v=np.concatenate(r); e=np.cumsum([len(a) for a in r]).astype(np.uint32)
    return v,earcut.triangulate_float64(v,e).reshape(-1,3)
def flat(name,p,y,uvs=1.0,up=True):
    v,f=tri(p)
    if len(f)==0: return
    a,b,c=v[f[0,0]],v[f[0,1]],v[f[0,2]]; s=sum((v[t[1]]-v[t[0]])[0]*(v[t[2]]-v[t[0]])[1]-(v[t[1]]-v[t[0]])[1]*(v[t[2]]-v[t[0]])[0] for t in f)
    if (s>0)==up: f=f[:,::-1]                      # x east, z south: facing up
    h=hgt(v[:,0],v[:,1])+y if not callable(y) else y(v)
    M[name].add(np.stack([v[:,0],h,v[:,1]],1),v*uvs,f)
def rings(d): return [q for r in d for q in polys((lambda p:p.difference(SKG) if p.intersects(SKG) else p)(Polygon(r[0],r[1:]).buffer(0)))]
def layer(name,ps,y):
    for p in ps:
        if not p.intersects(REG): continue
        for c in CT.query(p,predicate='intersects'):
            q=cells[int(c)].intersection(p)
            for r in polys(q):
                if r.area>0.02: flat(name,r,y)
KERB=0.14
BIGL=unary_union([LineString(r['p']).buffer(r['w']/2) for r in L['roads'] if r['kind'] in('primary','secondary','tertiary')]); shapely.prepare(BIGL)
def KH(x,z): return .05+(KERB-.05)*np.clip((34-shapely.distance(shapely.points(x,z),BIGL))/14,0,1)
def layerk(name,far,ps,add):
    for p in ps:
        if not p.intersects(REG): continue
        for c in CT.query(p,predicate='intersects'):
            for r in polys(cells[int(c)].intersection(p)):
                if r.area>0.02: q=r.centroid; flat(far if far and BIGL.distance(q)>34 else name,r,lambda v:hgt(v[:,0],v[:,1])+KH(v[:,0],v[:,1])+add)
layerk('asphalt','asphalt2',rings(L['carriage']),None) if False else None
# ---- Registon ko'chasi, from the statue down to the lights: lawns with great trees behind a high kerb, a path, the fountains
UA=math.radians(66)
def RPT(d,b): return (TMC[0]+math.sin(UA)*d+math.cos(UA)*b,TMC[1]-math.cos(UA)*d+math.sin(UA)*b)
def rab(x,z): dx,dz=x-TMC[0],z-TMC[1]; return dx*math.sin(UA)-dz*math.cos(UA),dx*math.cos(UA)+dz*math.sin(UA)
RGR=next((r for r in L['roads'] if r['name'].startswith('Registon') and not r['one'] and rab(*r['p'][0])[0]<200),None); RGL=LineString(RGR['p']) if RGR else LineString([(-9e4,-9e4),(-9e4,-8.99e4)]); RGW=RGR['w']/2 if RGR else 5; RGC=1.6      # the middle line lies a little to the south
def gl(g): return [[list(map(list,q.exterior.coords[:-1]))]+[list(map(list,h.coords[:-1])) for h in q.interiors] for q in polys(g) if q.area>.05]
def cutout(k,g):
    out=[]
    for a in L[k]:
        q=Polygon(a[0],a[1:]).buffer(0); out+=gl(q.difference(g)) if q.intersects(g) else [a]
    L[k]=out
ISL=[]; HATCH=[]; BAS=[]; RGO=Polygon(); ESP=Polygon(); RUH=None
if REG.contains(Point(TMC)):
    # the islands round the statue are only painted on the asphalt
    for a in L['carriage']:
        for h in a[1:]:
            q=Polygon(h).buffer(0)
            if q.area<900 and q.distance(Point(TMC))<80 and not q.contains(Point(TMC)): ISL.append(q)
        a[1:]=[h for h in a[1:] if not any(Polygon(h).buffer(0).equals(q) for q in ISL)]
    IU=unary_union(ISL).buffer(.35)
    for k_ in('walk','green','ped'): cutout(k_,IU)
    L['trees']=[t for t in L['trees'] if not IU.contains(Point(t[0],t[1]))]
    CF=unary_union([Polygon(a[0],a[1:]).buffer(0) for a in L['carriage'] if Polygon(a[0]).distance(Point(TMC))<120]).intersection(Point(TMC).buffer(118))
    HATCH=[q for q in polys(CF.difference(unary_union([LineString(r['p']).buffer(r['w']/2-.4,cap_style=2) for r in L['roads'] if r['kind']!='service'])).buffer(-1.3).buffer(1.1)) if q.area>26]; print('hatched',[round(q.area) for q in HATCH])
    RGS=RGL.buffer(RGW+4.6,cap_style=2).difference(RGL.buffer(RGW-.1,cap_style=2)); CU=unary_union([Polygon(a[0],a[1:]).buffer(0) for k_ in('carriage','service','parking') for a in L[k_] if Polygon(a[0]).distance(RGL)<60]); RGO=unary_union([Point(c).buffer(2.3) for c in L['crossings'] if Point(c).distance(RGL)<RGW+3]+[q.buffer(.3) for k_ in('service','parking','ped') for a in L[k_] for q in[Polygon(a[0],a[1:]).buffer(0)] if q.distance(RGL)<RGW+1.2])
    ESP=Polygon([RPT(167,21.2),RPT(328,20.4),RPT(326,41.2),RPT(167,41.8)]).difference(CU.buffer(1.0)); SPA=RGL.offset_curve(RGW+5.8).buffer(1.3,cap_style=2).difference(CU.buffer(.6))
    cutout('walk',RGS.difference(RGO)); cutout('green',RGS); L['green']+=gl(RGS.difference(CU.buffer(.02)).difference(RGO))
    cutout('green',unary_union([ESP,SPA])); cutout('ped',ESP); cutout('walk',SPA); PNOW=unary_union([Polygon(a[0],a[1:]).buffer(0) for k_ in('ped','walk') for a in L[k_] if Polygon(a[0]).distance(RGL)<60]); L['ped']+=gl(SPA.difference(PNOW).difference(ESP))+gl(ESP)
    # the mausoleum of Ruhobod on its paved square
    RUH=next((b for b in L['buildings'] if (b.get('name') or '').startswith('Ruhobod maq')),None)
    if RUH: GONE.add(RUH['id']); rq_=Polygon(RUH['p'][0]); RSQ=rq_.minimum_rotated_rectangle.buffer(11.5,join_style=2).difference(CU.buffer(2.5)).difference(ESP); cutout('green',RSQ); cutout('ped',RSQ); L['ped']+=gl(RSQ); L['trees']=[t for t in L['trees'] if not RSQ.contains(Point(t[0],t[1]))]
    # the waters: every pool level between walls of its own, one below the other down the slope
    keep=[]
    for a in L['water']:
        q=Polygon(a[0],a[1:]).buffer(0); d_,b_=rab(q.centroid.x,q.centroid.y)
        if not(60<d_<470 and abs(b_)<130): keep.append(a); continue
        sq=lambda d,b,h: Polygon([RPT(d+h,b),RPT(d,b+h),RPT(d-h,b),RPT(d,b-h)])
        if q.area>1500:
            for e0,e1 in((-90,161),(161,194.5),(194.5,400)): BAS+=[(g,'pond',0) for g in polys(q.intersection(Polygon([RPT(e0,-130),RPT(e1,-130),RPT(e1,20),RPT(e0,20)]))) if g.area>30]
        elif ESP.buffer(1).contains(q.centroid):
            ds=[rab(*c)[0] for c in a[0]]; d0,d1=min(ds),max(ds)
            if d1-d0>30:
                dm=[(d0+4.4,4.6),(d0+25,4.6),(d0+38.5,3.7)]; BAS+=[(sq(d,b_,h),'dia',h) for d,h in dm]; U_=unary_union([sq(d,b_,h+.02) for d,h in dm])
                for e0,e1 in((d0+4.4,d0+15),(d0+15,d0+25),(d0+25,d0+38.5),(d0+38.5,d1)): BAS+=[(g,'bar',0) for g in polys(Polygon([RPT(e0+.02,b_-2.7),RPT(e1,b_-2.7),RPT(e1,b_+2.7),RPT(e0+.02,b_+2.7)]).difference(U_)) if g.area>2]
            elif d1-d0>12.5: BAS+=[(sq((d0+d1)/2,b_,3.9),'dia',3.9)]+[(g,'bar',0) for g in polys(Polygon([RPT(d0,b_-2.6),RPT(d1,b_-2.6),RPT(d1,b_+2.6),RPT(d0,b_+2.6)]).difference(sq((d0+d1)/2,b_,3.92)))]
            else: BAS.append((Polygon([RPT(277+5.6*math.cos(math.pi*(i+.5)/4),b_+5.6*math.sin(math.pi*(i+.5)/4)) for i in range(8)]),'oct',5.6))
        else: R_=math.sqrt(q.area/math.pi); n_=8 if b_<0 else 48; BAS.append((Polygon([(q.centroid.x+R_*math.cos(2*math.pi*(i+.5)/n_),q.centroid.y+R_*math.sin(2*math.pi*(i+.5)/n_)) for i in range(n_)]),'oct' if n_==8 else 'round',R_)) if R_>1.5 else None
    L['water']=keep; BU_=unary_union([q for q,_,_ in BAS])
    for k_ in('ped','green'): cutout(k_,BU_.buffer(-.1))
    print('pools',collections.Counter(k for _,k,_ in BAS))
for p_ in rings(L['carriage']):
    if p_.intersects(REG):
        for c in CT.query(p_,predicate='intersects'):
            for r in polys(cells[int(c)].intersection(p_)):
                if r.area>.02: flat('asphalt2' if BIGL.distance(r.centroid)>9 else 'asphalt',r,0.0)
layer('parking',rings(L.get('trambed',[])),0.02); layer('service',rings(L['service']),0.02); layer('parking',rings(L['parking']),0.03)
TOP_R=7.6; NST=11; RISE=.155; TREAD=.36; RS=[TOP_R+k*TREAD+(2.7 if k>=5 else 0) for k in range(NST)]; BOT_R=RS[-1]+TREAD      # two flights of steps, a wide landing between them
for k_ in('walk','ped','green','service'): L[k_]=[[list(map(list,q.exterior.coords[:-1]))]+[list(map(list,h.coords[:-1])) for h in q.interiors] for a in rings(L[k_]) for q in polys(a.difference(TIS) if a.intersects(TIS) else a)]
BSN=[]; STARS=[]; A00=math.atan2(TMF[1],TMF[0]); BA0,BA1,BR0=math.radians(11.5),math.radians(98),17.3
def bro(t): t=abs(t); return BR0+3.3*min(1,((BA1-t)/.42) if t>BA1-.42 else 1)**.7 if t<BA1 else BR0      # the two crescents run out to a point
for sg in(-1,1): t_=np.linspace(BA0,BA1,40); BSN.append(Polygon([(TMC[0]+math.cos(A00+sg*t)*BR0,TMC[1]+math.sin(A00+sg*t)*BR0) for t in t_]+[(TMC[0]+math.cos(A00+sg*t)*(bro(t)+.01),TMC[1]+math.sin(A00+sg*t)*(bro(t)+.01)) for t in t_[::-1]]).buffer(0))
IS_=unary_union([Polygon(a[0]).buffer(0) for k_ in('green','walk','ped') for a in L[k_] if Polygon(a[0]).distance(Point(TMC))<45]).buffer(.05).intersection(Point(TMC).buffer(46)).difference(C_:=unary_union([Polygon(a[0],a[1:]).buffer(0) for a in L['carriage']])) if REG.contains(Point(TMC)) else Polygon()
AX=LineString([(TMC[0]+math.cos(A00)*q,TMC[1]+math.sin(A00)*q) for q in(TMR-1,46)]).buffer(3.0,cap_style=2).intersection(IS_)      # the patterned way to the street
if not AX.is_empty: AX=max(polys(AX),key=lambda q:q.area)
def star(x,z,r_,a_): return Polygon([(x+math.cos(a_+math.pi*i/8)*(r_ if i%2==0 else r_*.80),z+math.sin(a_+math.pi*i/8)*(r_ if i%2==0 else r_*.80)) for i in range(16)])
GRN=unary_union([Polygon(a[0],a[1:]).buffer(0) for a in L['green']]) if REG.contains(Point(TMC)) else Polygon()
for a_ in(-62,-31,21,50,80,109):
    t=A00+math.radians(a_); q_=star(TMC[0]+math.cos(t)*28.2,TMC[1]+math.sin(t)*29.0,4.1,t)
    if GRN.contains(q_.buffer(.2)): STARS.append(q_)
CUTS=unary_union(STARS+[AX])
def toL(g): return [[list(map(list,q.exterior.coords[:-1]))]+[list(map(list,h.coords[:-1])) for h in q.interiors] for q in polys(g) if q.area>.05]
if REG.contains(Point(TMC)):
    for k_ in('walk','ped','green'): L[k_]=[b_ for a in L[k_] for b_ in (toL(Polygon(a[0],a[1:]).buffer(0).difference(CUTS)) if Polygon(a[0]).distance(Point(TMC))<50 else [a])]
    L['ped']+=toL(TIS.difference(Point(TMC).buffer(BOT_R-.2,quad_segs=24)).difference(unary_union(BSN)))+toL(AX)
# ---- the ditches between road and pavement, cut out of the ground, with slabs to walk over
C=unary_union(rings(L['carriage'])); W_=unary_union(rings(L['walk'])+rings(L['green'])+rings(L['ped'])).buffer(0.3); edge=C.boundary.intersection(W_).intersection(REG)
BIG=shapely.prepared.prep(unary_union([LineString(r['p']).buffer(r['w']/2+3) for r in L['roads'] if r['kind'] in('primary','secondary','tertiary')])); edge=shapely.ops.linemerge(edge) if edge.geom_type!='LineString' else edge
ZB_=RGL.buffer(RGW+3.5,cap_style=2) if REG.contains(Point(TMC)) else Polygon(); CXB=unary_union([Point(c).buffer(5.2) for c in L['crossings']]+[LineString(r['p']).buffer(r['w']/2+1.2) for r in L['roads'] if 'stonsaroy' in r['name'] or 'Ulug' in r['name']]+[Point(TMC).buffer(50),SKG.buffer(1.5)]); shapely.prepare(CXB); SRV=unary_union([Polygon(a[0],a[1:]).buffer(.5) for k_ in('service','parking') for a in L[k_]]+LP); shapely.prepare(SRV)
ALLP=unary_union([Polygon(a[0],a[1:]).buffer(.03) for k_ in('walk','ped','green') for a in L[k_]]); shapely.prepare(ALLP); DIT=[]; DCUT=[]; RA=random.Random(5); BUF_=[Polygon(b['p'][0]) for b in L['buildings']]; BUT_=STRtree(BUF_)
def _pl(g): return [g] if g.geom_type=='LineString' and not g.is_empty else [h for q in getattr(g,'geoms',[]) for h in _pl(q)]
for l in [g for e_ in _pl(edge) for g in _pl(e_.difference(ZB_))]:
    if l.length<14: continue
    l=shapely.segmentize(l.simplify(.04),4.0); q=l.interpolate(l.length/2); r=l.interpolate(min(l.length,l.length/2+.3)); s=1 if C.contains(Point(q.x-(r.y-q.y)*.5,q.y+(r.x-q.x)*.5)) else -1
    if not BIG.contains(q): continue
    m=l.offset_curve(-s*1.10)
    for m in _pl(m.difference(CXB) if not m.is_empty else m):
        m=m.simplify(.03); q0=RA.uniform(.4,2)
        while q0<m.length-2.2:
            q1=min(q0+RA.uniform(7,15),m.length-.4); pc=shapely.segmentize(shapely.ops.substring(m,q0,q1),4.0); q0=q1+1.35; pg=pc.buffer(.20,cap_style=2)
            if pc.length>1.6 and pc.is_simple and pg.geom_type=='Polygon' and not len(pg.interiors) and ALLP.contains(pg) and not SRV.intersects(pg) and not len(BUT_.query(pg,predicate='intersects')): DIT.append(pc); DCUT.append(pg)
DCT=STRtree(DCUT); print('ditch',len(DIT),round(sum(d.length for d in DIT)),'m')
def undug(ps):
    for p in ps:
        ii=DCT.query(p,predicate='intersects')
        if len(ii): yield from polys(p.difference(unary_union([DCUT[int(i)] for i in ii])))
        else: yield p
layerk('walk','lane',undug(rings(L['walk'])),0.0); layerk('ped',None,undug(rings(L['ped'])),-.02); layerk('green',None,undug(rings(L['green'])),-.04); layer('water',rings(L['water']),0.02)
# the bare ground of yards and lots, under everything
COV=[q.buffer(-(1.0 if k_ in('carriage','service','parking') else .3)).simplify(.25) for k_ in('carriage','service','parking','walk','ped','green','water','trambed') for q in rings(L.get(k_,[])) if q.intersects(REG)]+[q.buffer(-.1) for q,_,_ in BAS]; COV=[g for q in COV for g in polys(q)]; CVT=STRtree(COV)
for c in cells:
    if c.intersects(REG):
        q_=c.difference(SKG) if c.intersects(SKG) else c; ii=CVT.query(c,predicate='intersects')
        if len(ii): q_=q_.difference(unary_union([COV[int(i)].intersection(c) for i in ii]))
        for q in polys(q_):
            if q.area>.03: flat('yard',q,-0.05)
def strip(name,line,ya,yb,wa,wb,uv=1.0,flip=False):
    """a band along a line: from height ya / offset wa to yb / wb"""
    p=np.array(line.coords); 
    if len(p)<2: return
    d=np.diff(p,axis=0); l=np.hypot(*d.T); k=l>1e-4; 
    if not k.any(): return
    t=np.zeros_like(p); dn=d/np.maximum(l,1e-9)[:,None]; t[:-1]+=dn; t[1:]+=dn; t/=np.maximum(np.hypot(*t.T),1e-6)[:,None]; n=np.stack([-t[:,1],t[:,0]],1); s=np.concatenate([[0],np.cumsum(l)])
    A=p+n*wa; B=p+n*wb; hA=hgt(A[:,0],A[:,1]); hB=hgt(B[:,0],B[:,1]); m=len(p)
    if name in('paint','yellow','track'): ya+=.007; yb+=.007
    if abs(ya-yb)<1e-6 and abs(wa-wb)>1e-6: flip=wb>wa      # a level band always looks up
    v=np.concatenate([np.stack([A[:,0],hA+ya,A[:,1]],1),np.stack([B[:,0],hB+yb,B[:,1]],1)]); u=np.concatenate([np.stack([s,np.zeros(m)],1),np.stack([s,np.full(m,max(abs(yb-ya),abs(wb-wa)))],1)])
    i=np.arange(m-1); f=np.concatenate([np.stack([i,i+1,i+m+1],1),np.stack([i,i+m+1,i+m],1)]); M[name].add(v,u,f[:,::-1] if flip else f)
for l_ in L.get('tram',[]):      # the rails of the tram
    for u_ in(-.76,.76):
        o_=LineString(l_).simplify(.02).offset_curve(u_)
        for q_ in (o_.geoms if hasattr(o_,'geoms') else [o_]):
            if q_.length>2: strip('gdark',shapely.segmentize(q_,4.0),.045,.045,-.05,.05)
grid=unary_union([LineString([(GX+i*ST,z0-ST),(GX+i*ST,z1+ST)]) for i in range(int((x0-GX)//ST),int((x1-GX)//ST)+2)]+[LineString([(x0-ST,GZ+j*ST),(x1+ST,GZ+j*ST)]) for j in range(int((z0-GZ)//ST),int((z1-GZ)//ST)+2)])
def polylines(g): return [g] if g.geom_type=='LineString' and not g.is_empty else [h for q in getattr(g,'geoms',[]) for h in polylines(q)]
def dens(line,step=5.0): return shapely.segmentize(line,step)
C=unary_union(rings(L['carriage'])); W_=unary_union(rings(L['walk'])+rings(L['green'])+rings(L['ped'])).buffer(0.3)
edge=C.boundary.intersection(W_).intersection(REG)
from shapely.ops import linemerge
BIG=shapely.prepared.prep(unary_union([LineString(r['p']).buffer(r['w']/2+3) for r in L['roads'] if r['kind'] in('primary','secondary','tertiary')])); edge=linemerge(edge) if edge.geom_type!='LineString' else edge
ZB_=RGL.buffer(RGW+3.5,cap_style=2) if REG.contains(Point(TMC)) else Polygon()
for l in [g for e_ in polylines(edge) for g in polylines(e_.intersection(ZB_))+polylines(e_.difference(ZB_))]:
    if l.geom_type!='LineString' or l.length<0.4: continue
    l=dens(l.simplify(.04),4.0); q=l.interpolate(l.length/2); r=l.interpolate(min(l.length,l.length/2+.3)); s=1 if C.contains(Point(q.x-(r.y-q.y)*.5,q.y+(r.x-q.x)*.5)) else -1     # which side the street is on
    rgz=RGL.distance(q)<RGW+3 and REG.contains(Point(TMC))
    if rgz:      # great blocks of stone, a foot high, and the pale channel along them
        strip('stone',l,.010,.010,s*.72,0,flip=s>0)
        for l2 in polylines(l.difference(RGO)):
            q0=0.0
            while q0<l2.length-.5:
                pc=shapely.ops.substring(l2,q0,min(l2.length,q0+1.57)); q0+=1.6; strip('kerb',pc,.10,.37,0,0,flip=s>0); strip('kerb',pc,.37,.37,0,-s*.36,flip=s>0); strip('kerb',pc,.37,.04,-s*.36,-s*.36,flip=s>0)
    kq=float(KH(np.array([q.x]),np.array([q.y]))[0]); kk='kerb'; strip(kk,l,-0.02,kq+.01,0,0,flip=s>0); strip(kk,l,kq+.01,kq+.01,0,-s*0.16,flip=s>0)
for pc in DIT:      # its lips, its walls, the wet bottom; where it runs under a slab there is a dark mouth
    q=pc.interpolate(pc.length/2); kq=float(KH(np.array([q.x]),np.array([q.y]))[0]); t_=kq+.035
    for sd in(-1,1):
        strip('stone',pc,t_,t_,*sorted((sd*.20,sd*.34))); strip('stone',pc,t_,-.27,sd*.20,sd*.20,flip=sd>0); strip('stone',pc,kq-.03,t_,sd*.34,sd*.34,flip=sd>0)
    strip('ariq',pc,-.25,-.25,-.20,.20); strip('cap',pc,kq+.02,kq+.02,-.20,.20)
    c_=np.array(pc.coords)
    for a_,b_,fl_ in((c_[0],c_[1],True),(c_[-1],c_[-2],True)): d_=(b_-a_)/max(np.hypot(*(b_-a_)),1e-6); n_=np.array([-d_[1],d_[0]]); strip('ariq',LineString([a_-n_*.2,a_+n_*.2]),-.27,t_-.10,0,0,flip=not fl_); strip('stone',LineString([a_-n_*.2,a_+n_*.2]),t_-.10,t_,0,0,flip=not fl_)
# the edge of everything that lies higher than the bare ground
RU=unary_union(rings(L['walk'])+rings(L['ped'])+rings(L['green'])); shapely.prepare(RU); ub=RU.boundary.difference(C.buffer(.35)).intersection(REG); ub=shapely.ops.linemerge(ub) if ub.geom_type=='MultiLineString' else ub
for l in getattr(ub,'geoms',[ub]):
    if l.geom_type!='LineString' or l.length<.15: continue
    l=shapely.segmentize(l.simplify(.02),4.0); q=l.interpolate(l.length/2); q2=l.interpolate(min(l.length,l.length/2+.2)); s=1 if RU.contains(Point(q.x-(q2.y-q.y)*.4,q.y+(q2.x-q.x)*.4)) else -1; kq=float(KH(np.array([q.x]),np.array([q.y]))[0]); strip('stone',l,-.10,kq,0,0,flip=s>0)
GU=unary_union(rings(L['green'])).buffer(.45); PW=unary_union(rings(L['ped'])+rings(L['walk'])); bl=PW.boundary.intersection(GU).difference(C.buffer(.5)).intersection(REG)
bl=shapely.ops.linemerge(bl) if bl.geom_type!='LineString' else bl
for l in getattr(bl,'geoms',[bl]):
    if l.geom_type!='LineString' or l.length<.6: continue
    l=shapely.segmentize(l.simplify(.03),4.0); q=l.interpolate(l.length/2); kq=float(KH(np.array([q.x]),np.array([q.y]))[0])+.10; strip('stone',l,.0,kq,-.13,-.13); strip('stone',l,kq,kq,-.13,.13,flip=True); strip('stone',l,kq,.0,.13,.13)
# ---- the plots of the game's own houses: level paving, a gentle rise from the pavement, an edge of stone round it
def KHg(x,z):
    g_=float(KH(np.array([x]),np.array([z]))[0]); return hg(x,z)+g_
LOTY=[]
for l_,q_ in zip(LOTS,LP):
    fx,fz=math.sin(l_['yaw']),math.cos(l_['yaw']); dx,dz=fz,-fx; w_=lambda a,b:(l_['x']+dx*a+fx*b,l_['z']+dz*a+fz*b); hw,df,db=l_['hw'],l_['df'],l_['db']; Y=KHg(*w_(0,df)); 
    lo_,hi_=min(hg(*w_(a,b)) for a in(-hw,0,hw) for b in(-db,0,df)),max(hg(*w_(a,b)) for a in(-hw,0,hw) for b in(-db,0,df)); Y=max(Y,(lo_+hi_)/2+.05); LOTY.append(Y); l_['y']=round(Y,3)
    if not REG.intersects(q_): continue
    n=max(2,int(hw)); A_=np.linspace(-hw,hw,n+1); rf=3.0
    def sheet(v,uv,name='ped'):
        k=np.arange(n); f=np.concatenate([np.stack([k,k+1,k+n+2],1),np.stack([k,k+n+2,k+n+1],1)]); v=np.array(v,np.float32); nn=np.cross(v[f[0,1]]-v[f[0,0]],v[f[0,2]]-v[f[0,0]]); M[name].add(v,uv,f if nn[1]>0 else f[:,::-1])
    fr=[w_(a,df) for a in A_]; md=[w_(a,df-rf) for a in A_]; bk=[w_(a,-db) for a in A_]
    sheet([(x,KHg(x,z)+.005,z) for x,z in fr]+[(x,Y,z) for x,z in md],[(a,df) for a in A_]+[(a,df-rf) for a in A_]); sheet([(x,Y,z) for x,z in md]+[(x,Y,z) for x,z in bk],[(a,df-rf) for a in A_]+[(a,-db) for a in A_])
    c_=[w_(-hw,-db),w_(hw,-db),w_(hw,df-rf),w_(hw,df),w_(-hw,df),w_(-hw,df-rf)]; yy=[Y,Y,Y,None,None,Y]
    for i in range(6):
        a_,b_=c_[i],c_[(i+1)%6]; m_=max(1,int(math.dist(a_,b_)/4)); P=[(a_[0]+(b_[0]-a_[0])*t/m_,a_[1]+(b_[1]-a_[1])*t/m_,t/m_) for t in range(m_+1)]; ya,yb=[KHg(*q)+.005 if y is None else y for q,y in((a_,yy[i]),(b_,yy[(i+1)%6]))]
        v=[(x,ya+(yb-ya)*t,z) for x,z,t in P]+[(x,hg(x,z)-.08,z) for x,z,t in P]; L_=math.dist(a_,b_); uv=[(t*L_,0) for _,_,t in P]+[(t*L_,.5) for _,_,t in P]; k=np.arange(m_); f=np.concatenate([np.stack([k,k+1,k+m_+2],1),np.stack([k,k+m_+2,k+m_+1],1)]); M['stone'].add(v,uv,f); M['stone'].add(v,uv,f[:,::-1])
# ---- where Amir Temur sits: a round stand of dark granite steps, a basin with jets and a bed of flowers before it
JETS=[]; FLOW=[]; STAND=0
if REG.contains(Point(TMC)):
    cx_,cz_=TMC; G0=float(np.mean(hgt(cx_+BOT_R*np.cos(np.arange(0,6.28,.3)),cz_+BOT_R*np.sin(np.arange(0,6.28,.3)))))+.03; A0=math.atan2(TMF[1],TMF[0]); STAND=G0+NST*RISE
    def arc(name,r0,y0,r1,y1,a0,a1,rel=False):
        n=max(2,int(abs(a1-a0)*max(r0,r1)/.55)); t=np.linspace(a0,a1,n+1)+A0; c,s_=np.cos(t),np.sin(t); P0=np.stack([cx_+c*r0,np.full(n+1,y0),cz_+s_*r0],1); P1=np.stack([cx_+c*r1,np.full(n+1,y1),cz_+s_*r1],1)
        if rel: P0[:,1]+=hgt(P0[:,0],P0[:,2])-G0; P1[:,1]+=hgt(P1[:,0],P1[:,2])-G0
        rm=(r0+r1)/2; w_=math.hypot(r1-r0,y1-y0); u=(t-A0)*rm; v=np.concatenate([P0,P1]); uv=np.concatenate([np.stack([u,np.zeros(n+1)],1),np.stack([u,np.full(n+1,w_)],1)]); i=np.arange(n); f=np.concatenate([np.stack([i,i+1,i+n+2],1),np.stack([i,i+n+2,i+n+1],1)])
        # front side: up, or away from the middle for upright faces (r0==r1: outward when y1>y0)
        q=v[f[0]]; nn=np.cross(q[1]-q[0],q[2]-q[0]); out=np.array([c[0],0,s_[0]]); want=nn[1]>0 if abs(r1-r0)>1e-6 else (nn@out>0)==(y1>y0); M[name].add(v,uv,f if want else f[:,::-1])
    def cheek(name,a,r0,r1,y0,y1,th):
        t=A0+a; d=np.array([math.cos(t),math.sin(t)]); n=np.array([-d[1],d[0]])*th/2; q=[np.array([cx_,cz_])+d*r+n*k for r,k in((r0,-1),(r1,-1),(r1,1),(r0,1))]
        for i in range(4):
            a_,b_=q[i],q[(i+1)%4]; l=float(np.hypot(*(b_-a_))); v=np.array([(a_[0],y0,a_[1]),(b_[0],y0,b_[1]),(b_[0],y1,b_[1]),(a_[0],y1,a_[1])]); mid=(a_+b_)/2-sum(q)/4; f=np.array([[0,1,2],[0,2,3]]); nn=np.cross(v[1]-v[0],v[2]-v[0]); M[name].add(v,[(0,0),(l,0),(l,y1-y0),(0,y1-y0)],f if nn[0]*mid[0]+nn[2]*mid[1]>0 else f[:,::-1])
        v=np.array([(a_[0],y1,a_[1]) for a_ in q]); f=np.array([[0,1,2],[0,2,3]]); nn=np.cross(v[1]-v[0],v[2]-v[0]); M[name].add(v,v[:,[0,2]],f if nn[1]>0 else f[:,::-1])
    AS=math.radians(118)
    arc('granite',0.01,STAND,TOP_R,STAND,-math.pi,math.pi)
    for k in range(NST):
        ra=RS[k]; yt=STAND-k*RISE; arc('gdark',ra,yt-RISE,ra,yt,-AS,AS)
        if k<NST-1: arc('granite' if k==4 else 'gdark',ra,yt-RISE,RS[k+1],yt-RISE,-AS,AS)
    arc('gdark',RS[-1],G0-.5,RS[-1],STAND-(NST-1)*RISE,-AS,AS); YL=STAND-5*RISE
    for sg in(-1,1): cheek('gred',sg*(AS+.02),TOP_R-1.0,RS[4]+.55,G0-.5,STAND+.36,.42); cheek('gred',sg*(AS+.02),RS[4]+.55,BOT_R+.1,G0-.5,YL+.30,.42)
    arc('gdark',TOP_R+.1,G0-.5,TOP_R+.1,STAND+.42,AS,2*math.pi-AS); arc('gred',TOP_R-.32,STAND+.42,TOP_R+.16,STAND+.42,AS,2*math.pi-AS); arc('gred',TOP_R-.32,STAND+.42,TOP_R-.32,STAND,AS,2*math.pi-AS)
    def sheet2(name,A,ya,B,yb,up=True):      # a band between two lines of points
        A,B=np.asarray(A),np.asarray(B); m=len(A); v=np.concatenate([np.stack([A[:,0],np.full(m,ya),A[:,1]],1),np.stack([B[:,0],np.full(m,yb),B[:,1]],1)]); u_=np.concatenate([[0],np.cumsum(np.hypot(*np.diff(A,axis=0).T))]); w_=max(float(np.hypot(*(B-A).T).mean()),abs(yb-ya)); i=np.arange(m-1); f=np.concatenate([np.stack([i,i+1,i+m+1],1),np.stack([i,i+m+1,i+m],1)]); return name,v,np.concatenate([np.stack([u_,np.zeros(m)],1),np.stack([u_,np.full(m,w_)],1)]),f
    for sg in(-1,1):
        t=np.linspace(BA0,BA1-.02,46); P=lambda rr:np.stack([cx_+np.cos(A0+sg*t)*rr,cz_+np.sin(A0+sg*t)*rr],1); ri=np.full(len(t),BR0); ro=np.array([bro(q) for q in t]); th=.30; YK=G0+.30; YB=G0-.12; mid=(ri+ro)/2
        ii=np.minimum(ri+th,mid); oo=np.maximum(ro-th,mid)
        for nm,ra,ya,rb,yb,want in(('gred',ri,YK,ii,YK,'up'),('gred',oo,YK,ro,YK,'up'),('gred',ri,G0-.4,ri,YK,'in'),('gred',ro,G0-.4,ro,YK,'out'),('gdark',ii,YB,ii,YK,'out'),('gdark',oo,YB,oo,YK,'in'),('water',ii,YB+.16,oo,YB+.16,'up')):
            n_,v,uv,f=sheet2(nm,P(ra),ya,P(rb),yb); q=v[f[0]]; nn=np.cross(q[1]-q[0],q[2]-q[0]); rd=np.array([q[0][0]-cx_,0,q[0][2]-cz_]); ok=nn[1]>0 if want=='up' else (nn@rd>0)==(want=='out'); M[n_].add(v,uv,f if ok else f[:,::-1])
        for a_ in(BA0,):      # the blunt end at the way
            q=A0+sg*a_; e0,e1=[(cx_+math.cos(q)*k,cz_+math.sin(q)*k) for k in(BR0,bro(a_))]; v=np.array([(e0[0],G0-.4,e0[1]),(e1[0],G0-.4,e1[1]),(e1[0],YK,e1[1]),(e0[0],YK,e0[1])]); f=np.array([[0,1,2],[0,2,3]]); nn=np.cross(v[1]-v[0],v[2]-v[0]); tn=np.array([math.sin(q)*sg,0,-math.cos(q)*sg]); M['gred'].add(v,[(0,0),(3.3,0),(3.3,.7),(0,.7)],f if nn@tn>0 else f[:,::-1])
        for k in range(13): q=A0+sg*(BA0+.10+(BA1-.50-BA0)*k/12); JETS.append((cx_+math.cos(q)*(BR0+1.65),G0+.04,cz_+math.sin(q)*(BR0+1.65)))
    # the pattern of the way: two dark bands that cross and part again
    if not AX.is_empty:
        F_=np.array([math.cos(A0),math.sin(A0)]); N_=np.array([-F_[1],F_[0]]); r1=max(float((np.array(c_)-[cx_,cz_])@F_) for c_ in AX.exterior.coords); per=3.4; k_n=int((r1-TMR-.6)//per)
        for sx in(-1.25,1.25):
            for sg in(-1,1):
                pts=[]
                for k in range(k_n+1): b_=TMR+.4+k*per; pts+=[(b_,.28),(b_+per*.22,.28),(b_+per*.40,.95),(b_+per*.82,.95)] if k<k_n else [(b_,.28)]
                l_=LineString([tuple(np.array([cx_,cz_])+F_*q+N_*(sx+sg*o)) for q,o in pts]); strip('gdark',shapely.segmentize(l_,2.0),KERB+.005,KERB+.005,-.09,.09)
    rq=random.Random(5)
    for q_ in STARS:
        flat('soil',q_,KERB+.03); b_=q_.bounds; c_=q_.centroid
        ln=shapely.segmentize(LineString(list(q_.exterior.coords)),1.0); strip('gred',ln,KERB+.09,KERB+.09,-.07,.07); strip('gred',ln,0,KERB+.09,.07,.07); strip('gred',ln,KERB+.09,0,-.07,-.07)
        for _ in range(2300):
            x,z=rq.uniform(b_[0],b_[2]),rq.uniform(b_[1],b_[3])
            if not q_.buffer(-.22).contains(Point(x,z)): continue
            d_=math.hypot(x-c_.x,z-c_.y); kind=1 if 1.05<d_<1.6 else 0 if d_<=1.05 else 3 if d_>2.6 else 2; FLOW.append((x,hg(x,z)+KERB+.03,z,kind,rq.uniform(.85,1.3),rq.uniform(0,6.28)))
# ---- pools
def vring(name,co,y0,y1,out=True):      # an upright face along a closed line of points; out: seen from outside
    P=np.asarray(co,float); P=P[:-1] if np.allclose(P[0],P[-1]) else P; a2=float(np.sum(P[:,0]*np.roll(P[:,1],-1)-np.roll(P[:,0],-1)*P[:,1])); sg=1 if a2>0 else -1; n=len(P); y0=np.broadcast_to(y0,n); y1=np.broadcast_to(y1,n); u=0
    for i in range(n):
        j=(i+1)%n; a_,b_=P[i],P[j]; l=float(np.hypot(*(b_-a_)))
        if l<.01: continue
        v=np.array([(a_[0],y0[i],a_[1]),(b_[0],y0[j],b_[1]),(b_[0],y1[j],b_[1]),(a_[0],y1[i],a_[1])]); f=np.array([[0,1,2],[0,2,3]]); nn=np.cross(v[1]-v[0],v[2]-v[0]); o=np.array([(b_[1]-a_[1])*sg,0,-(b_[0]-a_[0])*sg])*(1 if out else -1); M[name].add(v,[(u,0),(u+l,0),(u+l,y1[j]-y0[j]),(u,y1[i]-y0[i])],f if nn@o>0 else f[:,::-1]); u+=l
def pool(q,rim=.38,th=.36,mat='granite',Y=None,inner=None):
    q=shapely.geometry.polygon.orient(shapely.segmentize(q,6.0),1.0); co=np.array(q.exterior.coords); g=hgt(co[:,0],co[:,1])+.10; Y=float(g.max())+rim if Y is None else Y; iq=q.buffer(-th,join_style=2)
    for p_ in polys(q.difference(iq)): flat(mat,p_,lambda v:np.full(len(v),Y))
    vring(mat,co,(g-.5)[:-1],Y,True)
    for p_ in polys(iq): vring(inner or mat,np.array(p_.exterior.coords),Y-.7,Y,False); flat('water',p_,lambda v:np.full(len(v),Y-.17))
    return Y
for q,k_,R_ in BAS:
    c=q.centroid
    if not REG.contains(c): continue
    if k_=='pond': Y=pool(q,.22,.5); JETS.append((c.x,Y-.2,c.y)); continue
    Y=pool(q,.40 if k_!='bar' else .30)
    if k_ in('dia','oct','round'):
        cs=np.array(q.exterior.coords)
        for m_,dy in((.56,.28),(.26,.58)): pool(Polygon([(c.x+(x-c.x)*m_,c.y+(z-c.y)*m_) for x,z in cs]),0,.24,'gdark' if k_=='round' else 'granite',Y+dy)
        JETS.append((c.x,Y+.45,c.y))
        if k_=='round': JETS+=[(c.x+math.cos(i*math.pi/4)*R_*.76,Y-.2,c.y+math.sin(i*math.pi/4)*R_*.76) for i in range(8)]
    else:
        ds=[rab(x,z)[0] for x,z in q.exterior.coords]; b_=rab(c.x,c.y)[1]; JETS+=[(*(lambda t:(t[0],Y-.2,t[1]))(RPT(min(ds)+1.4+i*2.6,b_)),) for i in range(max(1,int((max(ds)-min(ds)-1.6)/2.6)))]
# ---- the mausoleum of Ruhobod: a cube of pale brick, a drum of eight sides, a great dome
def vpoly(name,o,dr,nrm,poly):      # an upright flat shape: (along, height) from o
    v2,f=tri(poly); v=np.stack([o[0]+dr[0]*v2[:,0],v2[:,1]+o[1],o[2]+dr[1]*v2[:,0]],1); nn=np.cross(v[f[0,1]]-v[f[0,0]],v[f[0,2]]-v[f[0,0]]); M[name].add(v,v2,f if nn[0]*nrm[0]+nn[2]*nrm[1]>0 else f[:,::-1])
def archline(w,h0,h1,n=9): return [(w,0),(w,h0)]+[(w*math.cos(t)**.82,h0+(h1-h0)*math.sin(t)**1.12) for t in np.linspace(0,math.pi/2,n)[1:-1]]+[(0,h1)]+[(-w*math.cos(t)**.82,h0+(h1-h0)*math.sin(t)**1.12) for t in np.linspace(math.pi/2,0,n)[1:-1]]+[(-w,h0),(-w,0)]
if RUH and REG.contains(Point(RUH['p'][0][0])):
    mr=np.array(Polygon(RUH['p'][0]).minimum_rotated_rectangle.exterior.coords)[:4]; c=mr.mean(0); e0=mr[1]-mr[0]; e1=mr[2]-mr[1]; hs=(np.hypot(*e0)+np.hypot(*e1))/4*.86; d0=e0/np.hypot(*e0); d1=np.array([-d0[1],d0[0]]); Y0=float(hgt(c[0]+np.array([-6,6,-6,6]),c[1]+np.array([-6,-6,6,6])).max())+.12; HW_=hs*1.52
    for i in range(4):
        n_=[d0,d1,-d0,-d1][i]; t_=np.array([-n_[1],n_[0]]); a=c+n_*hs; al=archline(hs*.34,HW_*.42,HW_*.66); fr=box(-hs,-1.2,hs,HW_).difference(Polygon(al)); vpoly('rbrick',(a[0],Y0,a[1]),t_,n_,fr); b=a-n_*1.5; vpoly('rbrick',(b[0],Y0,b[1]),t_,n_,Polygon(al).difference(Polygon(archline(hs*.13,HW_*.20,HW_*.29)))); vpoly('gdark',(b[0]-n_[0]*.12,Y0,b[1]-n_[1]*.12),t_,n_,Polygon(archline(hs*.14,HW_*.21,HW_*.30)))
        for (u0,y0),(u1,y1) in zip(al[:-1],al[1:]):      # the depth of the arch
            p0,p1=a+t_*u0,a+t_*u1; q0,q1=b+t_*u0,b+t_*u1; v=np.array([(p0[0],Y0+y0,p0[1]),(p1[0],Y0+y1,p1[1]),(q1[0],Y0+y1,q1[1]),(q0[0],Y0+y0,q0[1])]); f=np.array([[0,1,2],[0,2,3]]); nn=np.cross(v[1]-v[0],v[2]-v[0]); m_=v.mean(0); w_=np.array([a[0],Y0+HW_*.35,a[1]])-m_; M['rbrick'].add(v,[(0,0),(math.hypot(u1-u0,y1-y0),0),(math.hypot(u1-u0,y1-y0),1.5),(0,1.5)],f if nn@w_>0 else f[:,::-1])
    sqr=[c+(d0*a+d1*b)*hs for a,b in((1,1),(-1,1),(-1,-1),(1,-1))]; flat('rbrick',Polygon(sqr),lambda v:np.full(len(v),Y0+HW_)); vring('rbrick',[c+(d0*a+d1*b)*(hs+.18) for a,b in((1,1),(-1,1),(-1,-1),(1,-1))],Y0+HW_-.55,Y0+HW_+.05); 
    oc=[c+(d0*math.cos(math.pi*(i+.5)/4)+d1*math.sin(math.pi*(i+.5)/4))*hs*.98 for i in range(8)]; vring('rbrick',oc,Y0+HW_,Y0+HW_*1.17); flat('rbrick',Polygon(oc),lambda v:np.full(len(v),Y0+HW_*1.17))
    pr=[(hs*.86,HW_*1.17),(hs*.88,HW_*1.24)]+[(hs*.88*math.cos(t)**.9,HW_*1.24+hs*1.18*math.sin(t)) for t in np.linspace(.12,1.5,13)]+[(.05,HW_*1.24+hs*1.2)]
    for (r0,y0),(r1,y1) in zip(pr[:-1],pr[1:]):
        t=np.linspace(0,2*math.pi,41); A_=np.stack([c[0]+np.cos(t)*r0,np.full(41,Y0+y0),c[1]+np.sin(t)*r0],1); B_=np.stack([c[0]+np.cos(t)*r1,np.full(41,Y0+y1),c[1]+np.sin(t)*r1],1); v=np.concatenate([A_,B_]); i=np.arange(40); f=np.concatenate([np.stack([i,i+1,i+42],1),np.stack([i,i+42,i+41],1)]); nn=np.cross(v[f[0,1]]-v[f[0,0]],v[f[0,2]]-v[f[0,0]]); o=np.array([1,.2,0]); M['rbrick'].add(v,np.concatenate([np.stack([t*r0,np.full(41,y0)],1),np.stack([t*r0,np.full(41,y1)],1)]),f if nn@o>0 else f[:,::-1])
    print('Ruhobod',c.round(),'half',round(hs,1),'top',round(HW_*1.24+hs*1.2,1))
for q in HATCH:
    x0_,z0_,x1_,z1_=q.bounds; R0_=math.hypot(x1_-x0_,z1_-z0_); cx1,cz1=(x0_+x1_)/2,(z0_+z1_)/2
    for an in(UA-math.pi/2+math.radians(45),UA-math.pi/2-math.radians(45)):
        dx,dz=math.cos(an),math.sin(an)
        for o in np.arange(-R0_,R0_,2.1):
            for l2 in polylines(LineString([(cx1-dz*o-dx*R0_,cz1+dx*o-dz*R0_),(cx1-dz*o+dx*R0_,cz1+dx*o+dz*R0_)]).intersection(q)):
                if l2.length>.5: strip('paint',shapely.segmentize(l2,4.0),.012,.012,-.13,.13)
    for l2 in polylines(q.boundary): strip('paint',shapely.segmentize(l2,3.0),.013,.013,-.10,.10)
# ---- lines on the streets
isbl=lambda r:'niversitet bulvari' in r['name'] or bool(r.get('blv')); BLR=[r for r in L['roads'] if isbl(r)]; GST=max((q for q in rings(L['green']) if any(o.get('blv') and LineString(o['p']).distance(q)<9 for o in BLR)),key=lambda q:q.area,default=None)
def bside(r):      # on which side of this road the boulevard lies
    l=LineString(r['p']); a=l.interpolate(l.length*.5); b=l.interpolate(l.length*.5+.5); dx,dz=(b.x-a.x)/.5,(b.y-a.y)/.5; d={}
    if r.get('blv') and GST is not None: return min((-1,1),key=lambda sd:GST.distance(Point(a.x-dz*22*sd,a.y+dx*22*sd)))
    for sd in(-1,1): q=Point(a.x-dz*22*sd,a.y+dx*22*sd); d[sd]=min([LineString(o['p']).distance(q) for o in BLR if LineString(o['p']).distance(a)>18] or [99])
    return -1 if d[-1]<d[1] else 1
near=[]
for r in L['roads']:
    if r['kind'] in('service','living_street','residential','unclassified') : continue
    l=LineString(r['p'])
    if not l.intersects(REG) or l.length<6: continue
    l=dens(l,4.0); n=r['lanes']; w=r['w']; lw=w/n
    if r['kind'] in('primary','secondary'):      # where the wheels run the asphalt is smoother and darker
        for m_ in([RGC+2.0,RGC+6.0,RGC-2.0,RGC-5.8,RGC-9.4] if r is RGR else [-w/2+(k+.5)*lw for k in range(n)]):
            for o in(-.78,.78): strip('track',l,.007,.007,m_+o-.36,m_+o+.36)
    if r is RGR:
        for o in(-.17,.17): strip('paint',l,.012,.012,RGC+o-.07,RGC+o+.07)
        for o in(RGC+3.9,RGC-3.9,RGC-7.7):
            q=0.0
            while q+2.8<l.length: strip('paint',shapely.ops.substring(l,q,q+2.8),.012,.012,o-.09,o+.09); q+=6.6
        continue
    def dash(off,on,gap):
        q=0.0
        while q+on<l.length:
            strip('paint',shapely.ops.substring(l,q,q+on),.012,.012,off-.08,off+.08); q+=on+gap
    if isbl(r):
        sd_=bside(r)
        strip('yellow',l,.012,.012,*sorted((sd_*(w/2-1.02),sd_*(w/2-.90))))
    if r['one']:
        for k in range(1,n): dash(-w/2+k*lw,2.5,4.5)
    else:
        if n>=4: strip('paint',l,.012,.012,-.20,-.08); strip('paint',l,.012,.012,.08,.20)
        else: dash(0,2.5,4.5)
        for k in range(1,n):
            if n>=4 and k!=n/2: dash(-w/2+k*lw,2.5,4.5)
RT=[(LineString(r['p']),r) for r in L['roads'] if r['kind']!='service']; RS=STRtree([a for a,_ in RT])
for x,z in L['crossings']:
    if not REG.contains(Point(x,z)): continue
    l,r=RT[int(RS.nearest(Point(x,z)))]; q=l.project(Point(x,z)); a=l.interpolate(max(0,q-.5)); b=l.interpolate(min(l.length,q+.5)); dx,dz=b.x-a.x,b.y-a.y; n=math.hypot(dx,dz) or 1; dx/=n; dz/=n; c=l.interpolate(q); w=r['w']/2-.3; o=-w
    while o+.5<=w:
        s=LineString([(c.x+dx*t-dz*(o+.25),c.y+dz*t+dx*(o+.25)) for t in(-1.9,0,1.9)]); strip('paint',s,.013,.013,-.25,.25); o+=1.0
HEDGE=[]; exec(compile(open(__file__.replace('city.py','streets.py')).read(),'streets.py','exec'))
# ---- houses
for l_,y_ in zip(LOTS,LOTY):
    if l_['kind'] in('police','hospital'):      # these two are town houses like the others, only on their own paving
        hw,z0_,z1_,lv_,fr=(10.5,-10.5,3.0,2,'pub_a') if l_['kind']=='police' else (13.5,-14.0,4.0,3,'pub_b'); fx,fz=math.sin(l_['yaw']),math.cos(l_['yaw']); dx,dz=fz,-fx
        L['buildings'].append({'id':-1 if l_['kind']=='police' else -2,'p':[[[l_['x']+dx*a+fx*b,l_['z']+dz*a+fz*b] for a,b in((-hw,z0_),(hw,z0_),(hw,z1_),(-hw,z1_))]],'st':'public','lv':lv_,'force':fr,'base':y_})
STY={ # style: walls below, walls above, blank wall, storey heights, roof kinds, wall tints
 'mahalla':(['mah_a','mah_b','mah_c','mah_d','mah_e','mah_b','mah_e'],['mah_up'],'mah_plain',(3.6,3.1),['zinc','slate','slate','red','zinc','flat'],['f3e6cf','e9d8bb','eadab8','f1eee6','ece2cd','cfe0dc','efe2c4']),
 'russian':(['rus_a','rus_b'],['rus_a'],'rus_plain',(4.6,4.2),['zinc','zinc','red','slate'],['ffffff','f7ecd6','f2dfb6','e9cfa2','f3e2dc','ffffff']),
 'public':(['pub_a'],['pub_a'],'pub_plain',(3.9,3.7),['flat','zinc','flat','red'],['fbf6ea','f5ecd8','efe2c8','f4f1ec','ead9c2']),
 'shop':(['shop'],['pub_a','mah_up'],'pub_plain',(3.9,3.3),['flat','zinc','flat'],['f7f1e4','efe5d2','e5dfd6']),
 'flats':(['dom_a','dom_a','dom_b'],None,'pub_plain',(2.8,2.8),['flat'],['ffffff','f6eede','efe6d8']),
 'flats2':(['mod_dom'],None,'pub_plain',(2.8,2.8),['flat'],['ffffff','fbf6ec','f3eadb']),
 'hotel':(['pub_a'],['pub_a'],'pub_plain',(3.9,3.7),['flat'],['ffffff']),
 'sacred':(['sac_a'],['sac_a'],'rus_plain',(5.0,4.2),['dome'],['ffffff']),
 'modern':(['mod_a','mod_a','mod_b'],['mod_up'],'pub_plain',(3.7,3.2),['flat','flat','flat','zinc'],['ffffff','fbf4e6','f4ead8','f7f3ec','efe4d0']),
 'shed':(['mah_plain'],['mah_plain'],'mah_plain',(4.5,3.5),['zinc','slate'],['e6e0d4'])}
TILE={**{f'shop{k}':(4.5,3.9) for k in range(9)},'mah_a':(8,3.6),'mah_b':(8,3.6),'mah_c':(8,3.6),'mah_d':(8,3.6),'mah_e':(8,3.6),'mah_f':(8,3.6),'mah_up':(6,3.1),'mah_plain':(6,6),'rus_a':(9,4.6),'rus_b':(9,4.6),'rus_plain':(6,6),'pub_a':(9,3.8),'pub_b':(9,9.0),'pub_plain':(6,6),'shop':(4.5,3.9),'dom_a':(13.2,8.4),'dom_b':(13.2,8.4),'sac_a':(8,5),'mod_a':(9,3.8),'mod_b':(9,3.6),'mod_up':(9,3.2),'mod_dom':(13.2,8.4)}
TILE.update({'gat_a':(4.2,3.3),'gat_b':(4.2,3.3),'gat_c':(4.2,3.4),'grg_a':(8,3.6),'yw_a':(8,3.6),'yw_u':(8,3.1),'hov_a':(8,2.6),'hov_b':(8,2.6),'nbk_u':(9,6.2),'shop9':(4.5,3.9),'kv_a':(9,3.8),'kv_up':(9,3.3),'bb9':(9,9.0),'yb_a':(8,3.6),'yb_up':(8,3.1),'kb_a':(8,3.6),'kb_up':(8,3.1),'so_a':(8,3.6),'rc_a':(9,4.6),'rc_b':(9,4.6),'gl9':(9,9.0),'par_a':(9,1.5),'par_b':(9,1.4),'arc_a':(9,4.4),'arc_u':(9,3.9),'neo_g':(9,4.2),'neo_m':(9,3.6),'neo_t':(9,4.3),'glz_a':(9,3.9),'caf_a':(9,3.9),'khr_u':(9,6.2),'sov_u':(9,7.2),'col_a':(9,9.0),'bnk_a':(9,10.0),'rib_u':(9,7.2),'bay_u':(9,7.2),'mal_a':(9,9.0),'htl_u':(9,3.3),'fen_a':(9,2.8),'twr_u':(13.2,9.0),'dom_2':(13.2,5.6),'dom_k':(13.2,5.6),'mad_a':(9,4.8),'wst_plain':(6,6),'wbr_plain':(6,6),'wpl_plain':(6,6)})
TMED=json.load(open(sys.argv[1].rsplit('/',1)[0]+'/tmed.json')) if '/' in sys.argv[1] else json.load(open('tmed.json'))
REL={'mah_a':[(1.2,3.0,2.62,2.72,.55,'FTBLR'),(5.0,6.4,1.24,1.34,.10,'FTB')],'mah_b':[(4.53,5.37,2.0,2.58,.36,'FTBLR'),(5.6,7.2,1.18,1.3,.12,'FTB')],'mah_c':[(4.45,7.55,2.62,2.74,.38,'FTBLR'),(2.35,3.85,1.28,1.39,.10,'FTB')],'mah_d':[(5.65,7.15,1.18,1.30,.11,'FTB')],'mah_e':[(3.4,7.2,2.93,3.0,.48,'FTBLR')],'mah_f':[(2.2,3.8,2.42,2.50,.42,'FTBLR'),(5.7,6.7,1.66,1.75,.07,'FTB')],
 'mah_up':[(2.58,3.42,.5,1.08,.36,'FTBLR')],'rus_a':[(x-.25 if x else 0,x+.25,.5,3.98,.10,'FLR') for x in(0,3,6)]+[(x-.85,x+.85,1.0,1.14,.15,'FTB') for x in(1.5,4.5,7.5)],'rus_b':[(x-.25 if x else 0,x+.25,.5,3.98,.10,'FLR') for x in(0,3,6)]+[(x-.85,x+.85,1.0,1.14,.15,'FTB') for x in(1.5,7.5)],
 'pub_a':[(x-.21 if x else 0,x+.21,.1,3.72,.13,'FLR') for x in(0,3,6)],
 'pub_b':[(x-.35 if x else 0,x+.35,1.0,6.95,.17,'FLR') for x in(0,3,6)]+[(x-1.02,x+1.02,1.33,1.55,.17,'FTB') for x in(1.5,4.5,7.5)]}
WIDE={'rus_a':[(4.28,4.42,.18),(4.42,4.6,.27)],'rus_b':[(4.28,4.42,.18),(4.42,4.6,.27)],'pub_a':[(3.68,3.8,.18)],'pub_b':[(.0,1.0,.15),(6.95,7.12,.22),(7.42,7.8,.36),(8.74,9.0,.2)],'mah_e':[(3.36,3.6,.07)]}
PIPE={'mah_a':3.05,'mah_b':3.12,'mah_c':2.95,'mah_e':3.02,'mah_f':2.75}
def relief(t,a,b,y,h,n,c,nx,nz,o_=0):
    W,HT=TILE[t]; l=math.hypot(b[0]-a[0],b[1]-a[1]); dx,dz=(b[0]-a[0])/l,(b[1]-a[1])/l; sx=l/(n*W); sy=h/HT
    P=[(k,)+q for k in range(n) for q in REL.get(t,[])]+[(0,0,n*W)+q+('FTBLR',) for q in WIDE.get(t,[])]
    for k,u0,u1,v0,v1,d,sd in P:
        g=lambda u,v,o:(a[0]+dx*(k*W+u)*sx+nx*o,y+v*sy,a[1]+dz*(k*W+u)*sx+nz*o); U=lambda u:k+u/W; V=lambda v:v/HT; e=.02
        A,B_,C_,D_=g(u0,v0,d),g(u1,v0,d),g(u1,v1,d),g(u0,v1,d); a_,b_,c_,d_=g(u0,v0,0),g(u1,v0,0),g(u1,v1,0),g(u0,v1,0); dk=tuple(q*.72 for q in c); X=RELQ[t].append
        X((A,B_,C_,D_,(U(u0),V(v0)),(U(u1),V(v0)),(U(u1),V(v1)),(U(u0),V(v1)),c))
        if 'T' in sd: X((D_,C_,c_,d_,(U(u0),V(v1-e)),(U(u1),V(v1-e)),(U(u1),V(v1-e)),(U(u0),V(v1-e)),c))
        if 'B' in sd: X((a_,b_,B_,A,(U(u0),V(v0+e)),(U(u1),V(v0+e)),(U(u1),V(v0+e)),(U(u0),V(v0+e)),dk))
        if 'L' in sd: X((a_,A,D_,d_,(U(u0+e),V(v0)),(U(u0+e),V(v0)),(U(u0+e),V(v1)),(U(u0+e),V(v1)),c))
        if 'R' in sd: X((B_,b_,c_,C_,(U(u1-e),V(v0)),(U(u1-e),V(v0)),(U(u1-e),V(v1)),(U(u1-e),V(v1)),c))
B=[]; SQ=collections.defaultdict(list); WL=collections.defaultdict(list)   # tile -> list of (4 corners, 4 uv, tint)
def hexc(h): return tuple(int(h[i:i+2],16)/255 for i in(0,2,4))
WALLS=[]; CUR=[0,0]        # wall lines (ax,az,bx,bz,y0,y1) ; the wall now being written, the house
def onwall(a,b,y0,y1): WALLS.append((float(a[0]),float(a[1]),float(b[0]),float(b[1]),float(y0),float(y1))); CUR[0]=len(WALLS)-1
class _Tag(list):
    def append(s,q): list.append(s,q+((CUR[0],CUR[1]),))
WL.default_factory=_Tag; RELQ=collections.defaultdict(_Tag)
SF=[0]; UNITS=[]
PUB=STRtree(PUBL:=[q for k_ in('carriage','walk','ped','service','parking','green') for q in rings(L[k_])]); ABU=[Polygon(b['p'][0]) for b in L['buildings'] if b['id'] not in GONE]; ABT=STRtree(ABU)
def street(a,b,nx,nz):
    """does this wall look at a street, a square or a park?"""
    l=math.hypot(b[0]-a[0],b[1]-a[1])
    for t in((.5,) if l<9 else (.25,.5,.75)):
        x,z=a[0]+(b[0]-a[0])*t+nx*.35,a[1]+(b[1]-a[1])*t+nz*.35; r_=LineString([(x,z),(x+nx*24,z+nz*24)]); o=Point(x,z); hb=min([ABU[int(i)].distance(o) for i in ABT.query(r_,predicate='intersects')],default=99); hp=min([PUBL[int(i)].distance(o) for i in PUB.query(r_,predicate='intersects')],default=99)
        if hp<hb and hp<24: return 1
    return 0
def units(t,e,a,y,h,n,tint,l,names=None):
    dx,dz=(a[0]-e[0])/l,(a[1]-e[1])/l
    for k in range(n): UNITS.append((names[k%len(names)] if names else t,e[0]+(a[0]-e[0])*k/n,y,e[1]+(a[1]-e[1])*k/n,dx,dz,l/n/TILE[t][0],h/TILE[t][1],CUR[0],k/n,(k+1)/n,*tint))
def quad(t,a,b,ya,yb,u0,u1,v0,v1,c): SQ[t].append(SF[0]); WL[t].append(((a[0],ya,a[1]),(b[0],ya,b[1]),(b[0],yb,b[1]),(a[0],yb,a[1]),(u0,v0),(u1,v0),(u1,v1),(u0,v1),c))
# ---- a house as it stands in the street: its own storeys, colour, and a shop just where the map has one
def tf(t,h):
    """the factor that brings a front's own wall to the wanted colour"""
    c=np.array(hexc(h))*.95/np.array(TMED[t]); return tuple(float(v) for v in c/max(1,c.max()))
def lay(l,w,tl,pois):
    """what stands side by side along a wall: (from, to, front)"""
    n=max(1,round(l/w)); pick_=lambda i,n:tl[i%len(tl)] if 'col_a' not in tl else ('col_a' if n<=3 or n/3-.6<i<2*n/3-.4 else 'pub_b')
    if not pois: return [(l*i/n,l*(i+1)/n,pick_(i,n)) for i in range(n)]
    nc=max(1,round(l/4.5)); cw=l/nc; cell=[None]*nc
    for s_,t in sorted(pois):
        for k in sorted(range(nc),key=lambda k:abs((k+.5)*cw-s_)):
            if cell[k] is None: cell[k]=t; break
    run=[]; i=0
    while i<nc:
        j=i
        if cell[i] is None:
            while j<nc and cell[j] is None: j+=1
            run.append([None,j-i]); i=j
        else: run.append([cell[i],1]); i+=1
    def seq(ins):
        o=[]
        for t,k in run:
            if t: o.append((t,TILE[t][0]))
            elif k>1: m_=max(1,round(k*4.5/w)); o+=[(pick_(q,m_),w) for q in range(m_)]
            elif ins: o.append((pick_(0,1),w))
        return o
    best=min((q for q in(seq(0),seq(1)) if q),key=lambda q:abs(math.log(l/sum(b for _,b in q)))); m=l/sum(b for _,b in best); s_=0; o=[]; h_=0
    for t,b in best:
        if t==tl[0] and len(tl)>1: t=tl[h_%len(tl)]; h_+=1
        o.append((s_,s_+b*m,t)); s_+=b*m
    return o
def housewalls(b,lk,p,y0,base,R_):
    st=lk['stack']; sc=R_.uniform(.97,1.04); top=base+sum(q[1] for q in st)*sc; T0=lk['tint']; pl=lk['plain']; ptint=tf(pl,T0[0]); E=[]
    for ring in [p.exterior]+list(p.interiors):
        q=np.array(ring.coords)
        for a,e in zip(q[:-1],q[1:]):
            l=float(np.hypot(*(e-a)))
            if l<.05: continue
            nx,nz=(e[1]-a[1])/l,-(e[0]-a[0])/l; fl_=p.contains(Point((a[0]+e[0])/2+nx*.06,(a[1]+e[1])/2+nz*.06)); E.append((e,a,l,nx,nz,0 if fl_ or l<2 else street(e,a,nx,nz)))
    at=collections.defaultdict(list); fr=[i for i,q in enumerate(E) if q[5] and q[2]>3.4]
    for x,z,t,_ in lk.get('poi',[]):
        if fr:
            k=min(fr,key=lambda i:LineString([E[i][0],E[i][1]]).distance(Point(x,z))-min(E[i][2],12)*.1); e,a,l=E[k][:3]; s_=((x-e[0])*(a[0]-e[0])+(z-e[1])*(a[1]-e[1]))/l; at[k].append((min(max(s_,0),l),t))
    for k,(e,a,l,nx,nz,s_) in enumerate(E):
        onwall(e,a,y0,top); SF[0]=0; quad(pl,e,a,y0,base,0,l/6,(y0-base)/6,0,tuple(v*.78 for v in ptint)); y=base; P=lambda q:(e[0]+(a[0]-e[0])*q/l,e[1]+(a[1]-e[1])*q/l); dx,dz=(a[0]-e[0])/l,(a[1]-e[1])/l
        for j,(t,h,fac,*one) in enumerate(st if s_ else lk['back']):
            h=h*sc; tl=[t] if isinstance(t,str) else t; w=TILE[tl[0]][0]; hx=lambda m:fac or T0[min(len(T0)-1,int(m/l*len(T0)))]
            if tl[0].endswith('plain') or l<w*(.56 if s_ else .7) and not(j==0 and at.get(k) and l>3.4): quad(tl[0] if tl[0].endswith('plain') else pl,e,a,y,y+h,0,l/6,0,h/6,tf(tl[0] if tl[0].endswith('plain') else pl,hx(l/2))); y+=h; continue
            pcs=lay(l,w,tl,at.get(k) if j==0 else None) if s_ else [(0,l,tl[0])]; q=0
            while q<len(pcs):
                c=hx((pcs[q][0]+pcs[q][1])/2); t_=pcs[q][2]; r=q
                while r+1<len(pcs) and pcs[r+1][2]==t_ and hx((pcs[r+1][0]+pcs[r+1][1])/2)==c: r+=1
                n=r-q+1 if s_ else max(1,round(l/w)); nv=1 if one else max(1,round(h/TILE[t_][1])); c=tf(t_,c); SF[0]=s_; s0,s1=pcs[q][0],pcs[r][1]
                for v in range(nv):
                    ya,yb=y+h*v/nv,y+h*(v+1)/nv; quad(t_,P(s0),P(s1),ya,yb,0,n,0,1,c)
                    if s_:
                        for i in range(q,r+1): u0,u1=pcs[i][0],pcs[i][1]; o_=P(u0); UNITS.append((t_,o_[0],ya,o_[1],dx,dz,(u1-u0)/TILE[t_][0],(yb-ya)/TILE[t_][1],CUR[0],u0/l,u1/l,*c))
                SF[0]=0; q=r+1
            y+=h
    return top,[q for q in E if q[5]]
def parts(b,p):
    """a long house on a slope steps down with the street"""
    c=np.array(p.exterior.coords); g=hgt(c[:,0],c[:,1]); r=float(g.max()-g.min()); m=p.minimum_rotated_rectangle
    if r<1.5 or p.area<150 or b['look'].get('src')=='landmark': return [(b,p)]
    q=np.array(m.exterior.coords); e0,e1=q[1]-q[0],q[2]-q[1]; l0,l1=np.hypot(*e0),np.hypot(*e1); u,l=(e0/l0,l0) if l0>=l1 else (e1/l1,l1); n=min(int(l//9),int(math.ceil(r/1.15)),9)
    if n<2 or l<22: return [(b,p)]
    v=np.array([-u[1],u[0]]); s=c@u; s0=s.min(); L_=s.max()-s0; mid=float((c@v).mean()); o=[]
    for k in range(n):
        a_,b_=s0+L_*k/n-(1 if k==0 else 0),s0+L_*(k+1)/n+(1 if k==n-1 else 0); bx=Polygon([tuple(u*x+v*(mid+y)) for x,y in((a_,-200),(b_,-200),(b_,200),(a_,200))])
        for g_ in polys(p.intersection(bx)):
            if g_.area>12: d=dict(b); d['look']=dict(b['look'],poi=[]); o.append([d,g_])
    for x in b['look'].get('poi',[]): min(o,key=lambda q:q[1].distance(Point(x[0],x[1])))[0]['look']['poi'].append(x)
    for d,g_ in o: d['id']=b['id']*10+o.index([d,g_]) if False else b['id']
    return [(d,g_) for d,g_ in o]
MAINR=unary_union([LineString(r['p']).buffer(r['w']/2) for r in L['roads'] if r['kind'] in('primary','secondary','tertiary','unclassified')]); shapely.prepare(MAINR); OLDT=[(839,-253,190),(263,485,130),(1152,-851,200),(960,-520,140)]; nmod=0
RF=collections.defaultdict(Mesh); DOME=[]; nb=0; PIPES=[]; HOUSES=[]; CAPS=[]
for b in L['buildings']:
    p=Polygon(b['p'][0],b['p'][1:]).buffer(0)
    if p.geom_type!='Polygon' or not REG.contains(p.centroid) or b['id'] in GONE: continue
    for b,p in (parts(b,p) if b.get('look') else [(b,p)]): HOUSES.append((b,p))
LOWER=[]
for b,p in HOUSES:
    par=None; pt_=None; lk=b.get('look')
    p=shapely.geometry.polygon.orient(p,1.0); u_=random.Random(b['id']*7+1).random(); dr_=p.distance(MAINR); old_=min(math.hypot(p.centroid.x-a_,p.centroid.y-b_)-c_ for a_,b_,c_ in OLDT)
    if lk: pass
    elif b['st']=='mahalla' and b['lv']<3 and dr_<16 and old_>0 and p.area>55 and u_<.62: b=dict(b,st='modern',lv=max(b['lv'],2) if u_<.30 and p.area>90 else b['lv']); nmod+=1
    elif b['st']=='shed' and dr_<16 and p.area>60 and old_>0: b=dict(b,st='modern',lv=1); nmod+=1
    elif b['st']=='flats' and p.distance(MAINR)<70 and u_<.70: b=dict(b,st='flats2'); nmod+=1
    nb+=1; CUR[1]=nb-1; NOW[0]=nb-1; R_=random.Random(b['id']); low,up,plain,(h1,h2),roofs,tints=STY[b['st']]; lv=b['lv']; hs=[h1]+[h2]*(lv-1); tint=hexc(R_.choice(tints)); lo=R_.choice(low); hi=R_.choice(up) if up else lo; near_t=math.hypot(p.centroid.x-TMC[0],p.centroid.y-TMC[1])<230 or b.get('force')=='pub_b'
    if b['st'] in('public','shop','flats','flats2','hotel') and p.area>160 and b.get('force')!='pub_a' and ((lv in(2,3) and R_.random()<.5) or near_t): lo=hi='pub_b'; hs=[9.0+(2.1 if lv==3 else 0)]; lv=1; plain='pub_plain'; tint=(1,1,1); b=dict(b,st='public')
    c=np.array(p.exterior.coords); g=hgt(c[:,0],c[:,1]); y0=float(g.min())-.6; base=float(g.mean()); 
    if g.max()-g.min()>1.2: base=float(g.max())-.4
    if 'base' in b: base=b['base']+.05
    top=base+sum(hs)*(1 if lo in('dom_a','dom_b','mod_dom') else R_.uniform(.96,1.05)); y=base; roof=R_.choice(roofs)
    mrr=p.minimum_rotated_rectangle; fill=p.area/max(mrr.area,1)
    if roof not in('flat','dome') and (fill<.86 or len(p.interiors) or min(np.hypot(*np.diff(np.array(mrr.exterior.coords),axis=0).T))>26): roof='flat' if b['st'] in('public','shop','hotel','modern') else 'low_'+roof
    if lk:
        if g.max()-g.min()<=1.2: base=float(g.mean())+.35*float(g.max()-g.min())
        if g.max()-g.min()>.7 and 'base' not in b and lk.get('src')!='landmark':      # on a slope the door is where the street is, the back stands in the hill
            sf=[]
            for a_,e_ in zip(c[:-1],c[1:]):
                l_=float(np.hypot(*(e_-a_)))
                if l_>2.2:
                    nx_,nz_=(e_[1]-a_[1])/l_,-(e_[0]-a_[0])/l_; fl_=p.contains(Point((a_[0]+e_[0])/2+nx_*.06,(a_[1]+e_[1])/2+nz_*.06))
                    if not fl_ and street(e_,a_,nx_,nz_): d_=Point((a_+e_)/2).distance(MAINR); sf.append((d_,[float(v) for v in hgt(np.array([a_[0],(a_[0]+e_[0])/2,e_[0]])+nx_*1.2,np.array([a_[1],(a_[1]+e_[1])/2,e_[1]])+nz_*1.2)]))
            if sf: q_=min(sf)[1]; w_=max(q_)-min(q_); base=max(float(g.max())-2.4,(sum(q_)/3+.35*w_ if w_<1.0 else max(q_)-.45)+.06); LOWER.append(float(g.max())-.4-base)
        top,FRO=housewalls(b,lk,p,y0,base,R_); roof=lk['roof']; plain=lk['plain']; CAPS.extend(dict(q,y=top+q['dy']) for q in lk.get('caps',[])); tint=tf(plain,lk['tint'][0]); par=lk['par']; pt_=lk['pt']
        if roof not in('flat','dome','none') and not roof.startswith('low_') and (fill<.86 or len(p.interiors) or min(np.hypot(*np.diff(np.array(mrr.exterior.coords),axis=0).T))>26): roof='low_'+roof
    else:
        for ring in [p.exterior]+list(p.interiors):
            q=np.array(ring.coords)
            for a,e in zip(q[:-1],q[1:]):
                l=float(np.hypot(*(e-a)))
                if l<.05: continue
                if roof!='low': pass
                # below the floor: the plinth down into the ground
                onwall(e,a,y0,top); SF[0]=0; nx,nz=(e[1]-a[1])/l,-(e[0]-a[0])/l; fl_=p.contains(Point((a[0]+e[0])/2+nx*.06,(a[1]+e[1])/2+nz*.06)); st_=0 if fl_ else street(e,a,nx,nz); quad(plain,e,a,y0,base,0,l/6,(y0-base)/6,0,tuple(v*.78 for v in tint)); y=base
                if lo in('dom_a','dom_b','mod_dom'):
                    w,h=TILE[lo]; n=max(1,round(l/w)) if l>w*.55 else l/w; nv=(top-base)/h; SF[0]=st_ if l>w*.55 else 0; quad(lo,e,a,base,top,0,n,0,nv,tint); [units(lo,e,a,base+h*q,h*min(1,nv-q),n,tint,l) for q in range(int(math.ceil(nv-.05))) if SF[0]]; SF[0]=0; continue
                for k,h in enumerate(hs):
                    h=h*(top-base)/sum(hs); t=lo if k==0 else hi; w=TILE[t][0]
                    if l<w*.62: quad(plain,e,a,y,y+h,0,l/6,0,h/6,tint)
                    else:
                        n=max(1,round(l/w)); o=R_.randrange(8); st_=0 if t.endswith('plain') else st_; SF[0]=st_
                        if t=='shop':
                            g_=b['id']%3*3; nm=[f'shop{g_+(o+q)%3}' for q in range(n)]
                            for q in range(n): quad(nm[q],(e[0]+(a[0]-e[0])*q/n,e[1]+(a[1]-e[1])*q/n),(e[0]+(a[0]-e[0])*(q+1)/n,e[1]+(a[1]-e[1])*(q+1)/n),y,y+h,0,1,0,1,tint)
                        else: nm=None; quad(t,e,a,y,y+h,0,n,0,1,tint)
                        if st_: units(t,e,a,y,h,n,tint,l,nm)
                        SF[0]=0
                        if k==0 and t in PIPE and l>5: PIPES.append((e[0]+nx*.10,y+PIPE[t]/3.6*h,e[1]+nz*.10,a[0]+nx*.10,y+PIPE[t]/3.6*h,a[1]+nz*.10))
                    y+=h
    # roof
    rc={'zinc':(.80,.82,.84),'slate':(.62,.62,.61),'red':(.55,.16,.12),'flat':(.62,.60,.57)}
    kind=roof.replace('low_',''); 
    if roof=='flat':
        par=(.7 if b['st'] in('public','hotel','flats','flats2','shop','modern') else .25) if par is None else max(par,.05)
        ip=p.buffer(-.25,join_style=2); 
        for ring in [p.exterior]+list(p.interiors):
            q=np.array(ring.coords)
            for a,e in zip(q[:-1],q[1:]):
                l=float(np.hypot(*(e-a)))
                if l<.05: continue
                onwall(e,a,top,top+par); quad(plain,e,a,top,top+par,0,l/6,0,par/6,tint)
                if pt_ and l>6 and any(abs(q_[0][0]-e[0])+abs(q_[0][1]-e[1])+abs(q_[1][0]-a[0])+abs(q_[1][1]-a[1])<.02 for q_ in FRO):
                    n=max(1,round(l/9)); c_=tf(pt_,lk['tint'][0])
                    for j in range(n): UNITS.append((pt_,float(e[0]+(a[0]-e[0])*j/n),float(top),float(e[1]+(a[1]-e[1])*j/n),float((a[0]-e[0])/l),float((a[1]-e[1])/l),float(l/n/9),1.0,CUR[0],j/n,(j+1)/n,*c_))
        for r in polys(ip): 
            v,f=tri(r); f=f[:,::-1]; RF['flat'].add(np.stack([v[:,0],np.full(len(v),top+.05),v[:,1]],1),v/3,f)
            for ring in [r.exterior]+list(r.interiors):
                q=np.array(ring.coords)
                for a,e in zip(q[:-1],q[1:]): onwall(a,e,top+.05,top+par); quad(plain,a,e,top+.05,top+par,0,float(np.hypot(*(e-a)))/6,0,par/6,tint)
        for r in polys(p.difference(ip)):
            v,f=tri(r); f=f[:,::-1]; RF['cope'].add(np.stack([v[:,0],np.full(len(v),top+par),v[:,1]],1),v/3,f)
    elif roof=='dome':
        for r in polys(p): v,f=tri(r); f=f[:,::-1]; RF['flat'].add(np.stack([v[:,0],np.full(len(v),top),v[:,1]],1),v/3,f)
        q=p.representative_point(); rad=min(6.5,max(1.6,math.sqrt(p.area)*.26)); DOME.append((q.x,top,q.y,rad))
    elif roof.startswith('low_'):
        ov=p.buffer(.35,join_style=2,mitre_limit=2); ov=max(polys(ov),key=lambda a:a.area); 
        step=[(0,0)]; d=0
        while d<9:
            d+=1.6
            q=p.buffer(-d,join_style=2,mitre_limit=2)
            if q.is_empty or q.area<.12*p.area: break
            step.append((d,d*.36))
        v,f=tri(ov); f=f[:,::-1]
        # the slope is read from the distance to the wall: a fine enough net over the plan
        gs=1.5; bx=ov.bounds; pcs=[]
        big=unary_union([ov]); ins=[big]+[p.buffer(-s[0],join_style=2,mitre_limit=2) for s in step[1:]]
        for k,(o,i) in enumerate(zip(ins,ins[1:]+[None])):
            ya=top+(step[k][1]); yb=top+step[k+1][1] if i is not None else ya
            for r in polys(o.difference(i) if i is not None else o):
                v,f=tri(r); f=f[:,::-1]
                if i is not None:
                    dist=shapely.distance(shapely.points(v),o.boundary); yy=np.where(dist<.05,ya-(.10 if k==0 else 0),yb)
                else: yy=np.full(len(v),ya)
                RF[kind].add(np.stack([v[:,0],yy,v[:,1]],1),v/2.0,f)
        for a,e in zip(np.array(ov.exterior.coords)[:-1],np.array(ov.exterior.coords)[1:]): CUR[0]=-1; quad('eave',e,a,top-.26,top-.08,0,float(np.hypot(*(e-a))),0,1,(.9,.9,.88))
    else:
        q=np.array(mrr.exterior.coords)[:4]; e0,e1=q[1]-q[0],q[2]-q[1]
        if np.hypot(*e0)<np.hypot(*e1): q=np.roll(q,-1,0); e0,e1=q[1]-q[0],q[2]-q[1]
        l,w=np.hypot(*e0),np.hypot(*e1); u=e0/l; n=e1/w; o=.45; q=np.array([q[0]-u*o-n*o,q[1]+u*o-n*o,q[2]+u*o+n*o,q[3]-u*o+n*o]); l+=2*o; w+=2*o
        rise=min(w*.5*R_.uniform(.34,.5),3.6); hip=R_.random()<.6; ins=(w*.5 if l>w*1.15 else l*.5-.1) if hip else 0; ra=(q[0]+q[3])/2+u*ins; rb=(q[1]+q[2])/2-u*ins; yb=top-.12; yt=top-.12+rise; sl=math.hypot(w/2,rise)/2
        def P3(a,y): return (a[0],y,a[1])
        def face(vs,us):
            v=np.array(vs); nn=np.cross(v[1]-v[0],v[2]-v[0]); f=[[0,i,i+1] for i in range(1,len(v)-1)]; f=np.array(f); RF[kind].add(v,us,f if nn[1]>0 else f[:,::-1])
        face([P3(q[0],yb),P3(q[1],yb),P3(rb,yt),P3(ra,yt)],[(0,0),(l/2,0),((l-ins)/2,sl),(ins/2,sl)]); face([P3(q[2],yb),P3(q[3],yb),P3(ra,yt),P3(rb,yt)],[(0,0),(l/2,0),((l-ins)/2,sl),(ins/2,sl)])
        for a,e,r in((q[1],q[2],rb),(q[3],q[0],ra)):
            if hip: face([P3(a,yb),P3(e,yb),P3(r,yt)],[(0,0),(w/2,0),(w/4,sl)])
            else:
                m=(a+e)/2; onwall(a,e,yb,yt); WL['gable'].append((P3(a+(m-a)*.06-u*0,yb),P3(e+(m-e)*.06,yb),P3(r,yt),P3(r,yt),(0,0),(w/6,0),(w/12,rise/6),(w/12,rise/6),tint))
        for a,e in zip(q,np.roll(q,-1,0)): CUR[0]=-1; quad('eave',a,e,yb-.16,yb+.02,0,float(np.hypot(*(e-a))),0,1,(.9,.9,.88))
print('units',len(UNITS),collections.Counter(u[0] for u in UNITS)); print('houses',nb,'walls',sum(len(v) for v in WL.values()),'domes',len(DOME))
res={'flat':{k:(np.concatenate(m.v),np.concatenate(m.uv),np.concatenate(m.f)) for k,m in M.items() if m.n},'roof':{k:(np.concatenate(m.v),np.concatenate(m.uv),np.concatenate(m.f)) for k,m in RF.items() if m.n},'roofb':{k:np.concatenate(m.b) for k,m in RF.items() if m.n},'walls':np.array(WALLS,np.float32),'wid':{k:np.array([a[9] for a in q],np.int32) for k,q in WL.items()},'wall':{},'dome':DOME,'tile':TILE}
res['wst']={k:np.array(q,np.int8) for k,q in SQ.items()}; res['units']=UNITS; res['cap']=CAPS; res['rel']={}; res['rwid']={}
for dst,src in((res['wall'],WL),(res['rel'],RELQ)):
    for k,q in src.items():
        n=len(q); v=np.array([p for a in q for p in a[:4]],np.float32); u=np.array([p for a in q for p in a[4:8]],np.float32); c=np.array([a[8] for a in q],np.float32); i=np.arange(n)[:,None]*4; dst[k]=(v,u,np.concatenate([i+[0,1,2],i+[0,2,3]]).astype(np.int32),np.repeat(c,4,0))
GAP={0:8.6,1:6.0,2:4.6,3:2.6,4:3.0}; hs=collections.defaultdict(list); T=[]
for x,z,k,s in sorted(L['trees'],key=lambda t:-t[3]):
    c=(int(x//9),int(z//9))
    if not REG.contains(Point(x,z)) or any(s_.contains(Point(x,z)) for s_ in sk): continue
    if math.hypot(x-TMC[0],z-TMC[1])<44 and ((x-TMC[0])*TMF[0]+(z-TMC[1])*TMF[1])>.42*math.hypot(x-TMC[0],z-TMC[1]): continue      # the view of the statue from the street stays open
    if any((x-a)**2+(z-b)**2<(max(GAP[k],GAP[q])*.98 if k==q else 3.4)**2 for i in(-1,0,1) for j in(-1,0,1) for a,b,q in hs[(c[0]+i,c[1]+j)]): continue
    hs[c].append((x,z,k)); T.append((x,hg(x,z),z,k,s))
if REG.contains(Point(TMC)):
    T=[t for t in T if math.hypot(t[0]-TMC[0],t[2]-TMC[1])>24 and not(math.hypot(t[0]-TMC[0],t[2]-TMC[1])<43 and ((t[0]-TMC[0])*TMF[0]+(t[2]-TMC[1])*TMF[1])>-.42*math.hypot(t[0]-TMC[0],t[2]-TMC[1]))]
    for k,(a_,r_,kd,s_) in enumerate([(128,28,0,1.22),(148,30,0,1.3),(-126,28,0,1.28),(-149,30.5,0,1.2),(112,31,1,1.3),(-110,31,1,1.35),(103,24,4,1.0),(-103,24,4,1.1),(118,24.5,4,.85),(-118,24.5,4,.9)]): t=A0+math.radians(a_); x,z=cx_+math.cos(t)*r_,cz_+math.sin(t)*r_; T.append((x,hg(x,z),z,kd,s_))
# the planes at the edge of the boulevard's two roads: turned so that their long limbs meet over the road
BLV=[(LineString(r['p']),r['w']) for r in L['roads'] if isbl(r)]; TY=[None]*len(T); alr=[LineString(r['p']).buffer(r['w']/2+1.0) for r in L['roads'] if r['kind']!='service']; ALR=STRtree(alr)
def toroad(x,z):
    if not BLV: return 99.0,0.0
    d,l,w=min(((l.distance(Point(x,z)),l,w) for l,w in BLV),key=lambda q:q[0]); q=l.interpolate(l.project(Point(x,z))); return d-w/2,math.atan2(-(q.y-z),q.x-x)
T=[t for t in T if t[3]==4 or toroad(t[0],t[2])[0]>5.4 or math.hypot(t[0]-TMC[0],t[2]-TMC[1])<46]; TY=[None]*len(T); nt_=0; FENCE=[]; BOWL=[]; CRP=[c_ for c_ in L['crossings']]; PDU=unary_union([Polygon(a[0],a[1:]).buffer(.6) for a in L['ped']]); shapely.prepare(PDU); RN=random.Random(19); A5=[]
for r in BLR:
    l,w=LineString(r['p']),r['w']; bs=bside(r)
    if not l.intersects(REG): continue
    for sd in(-1,1):
        q=4.0; k_=0
        while q<l.length-4:
            a=l.interpolate(q); b=l.interpolate(q+.5); dx,dz=(b.x-a.x)/.5,(b.y-a.y)/.5; o=w/2+(2.75 if sd==bs else 2.35)+RN.uniform(-.12,.12); x,z=a.x-dz*o*sd,a.y+dx*o*sd; pt=Point(x,z); q+=1.1
            if not REG.contains(pt) or any(s_.contains(pt) for s_ in sk) or math.hypot(x-TMC[0],z-TMC[1])<46 or len(ALR.query(pt,predicate='intersects')) or any((x-u)**2+(z-v)**2<5.5**2 for u,v in A5) or min(math.hypot(x-u,z-v) for u,v in CRP)<4.2: continue
            T.append((x,hg(x,z),z,5,.95+.014*(nt_*5%9))); TY.append(toroad(x,z)[1]+RN.uniform(-.13,.13)); A5.append((x,z)); nt_+=1; k_+=1; q+=3.6
            if sd!=bs and k_%2: BOWL.append((a.x-dz*(w/2+2.35)*sd+dx*2.8,a.y+dx*(w/2+2.35)*sd+dz*2.8))
    n_=int(l.length/2.0)
    for i in range(n_):
        a=l.interpolate(i*2.0+1); b=l.interpolate(i*2.0+1.5); dx,dz=(b.x-a.x)/.5,(b.y-a.y)/.5; o=w/2+1.62; x,z=a.x-dz*o*bs,a.y+dx*o*bs; pt=Point(x,z)
        if not REG.contains(pt) or math.hypot(x-TMC[0],z-TMC[1])<44 or PDU.contains(pt) or min(math.hypot(x-u,z-v) for u,v in CRP)<4.6 or len(ALR.query(pt,predicate='intersects')): continue
        FENCE.append((x,hg(x,z)+KERB,z,math.atan2(dz,dx),bs))
BOWL=[(x,hg(x,z)+KERB,z) for x,z in BOWL if REG.contains(Point(x,z)) and not len(ALR.query(Point(x,z),predicate='intersects')) and min(math.hypot(x-u,z-v) for u,v in A5)>1.6]
res['fence']=FENCE; res['bowl']=BOWL; print('fence',len(FENCE),'bowls',len(BOWL))
GARCH=[]
if REG.contains(Point(TMC)):
    RZ=RGL.buffer(RGW+9.0,cap_style=2); kp=[i for i,t in enumerate(T) if not RZ.contains(Point(t[0],t[2])) and not ESP.contains(Point(t[0],t[2])) and not BU_.buffer(1.5).contains(Point(t[0],t[2]))]; T=[T[i] for i in kp]; TY=[TY[i] for i in kp]; RJ=random.Random(41)
    def at(q,o): a=RGL.interpolate(q); b=RGL.interpolate(min(RGL.length,q+.5)); a=a if q<RGL.length-.6 else RGL.interpolate(q-.5); dx,dz=b.x-a.x,b.y-a.y; n=math.hypot(dx,dz); return a.x-dz/n*o,a.y+dx/n*o,math.atan2(dz,dx)
    SB=unary_union([RGO.buffer(1.5),CU.buffer(1.0),SPA.buffer(.35)]); shapely.prepare(SB)
    def put_(q,o,k,s_,yw=None):
        x,z,_=at(q,o)
        if REG.contains(Point(x,z)) and not SB.contains(Point(x,z)): T.append((x,hg(x,z),z,k,s_)); TY.append(yw); return True
    for sd in(-1,1):
        q=5.0
        while q<RGL.length-4:
            u_=RJ.random(); k=(6 if u_<(.45 if sd<0 else (.15 if q<230 else .62)) else 0 if u_<.82 else 1); sz={6:RJ.uniform(.8,1.15),0:RJ.uniform(.66,.92),1:RJ.uniform(1.0,1.35)}[k]
            q+=(RJ.uniform(6.5,9.5) if put_(q,sd*(RGW+RJ.uniform(1.7,2.7)),k,sz) else 1.6)
    for o in(21.0,25.2):      # the little round trees of the park, in rows
        for q in np.arange(66,RGL.length-6,5.2):
            x,z,_=at(q,o)
            if not ESP.buffer(.8).contains(Point(x,z)) and not PDU.contains(Point(x,z)): put_(q,o,2,RJ.uniform(.55,.72))
    for q in np.arange(168,326,7.5):
        x,z=RPT(q,43.4); T.append((x,hg(x,z),z,2,RJ.uniform(.55,.7))) if not SB.contains(Point(x,z)) and not PDU.contains(Point(x,z)) else None; TY+=[None]*(len(T)-len(TY))
    for q in np.arange(232,RGL.length-6,.36):      # a red border along the path
        x,z,_=at(q,RGW+4.15+RJ.uniform(-.22,.22))
        if not RGO.buffer(.6).contains(Point(x,z)) and not CU.buffer(.5).contains(Point(x,z)): FLOW.append((x,hg(x,z)+KERB-.02,z,0,RJ.uniform(.9,1.25),RJ.uniform(0,6.28)))
    for q in(34,203,312): x,z,yw=at(q,0); GARCH.append((x,hg(x,z),z,yw,RGW+1.2))
    # the traffic of an ordinary day
    XC=[]
    for o,h_,g0,g1 in((RGC+2.0,1,9,26),(RGC+6.2,1,10,34),(RGC-2.0,-1,8,20),(RGC-5.8,-1,9,30),(RGC-9.4,-1,14,60)):
        q=RJ.uniform(4,16)
        while q<RGL.length-8:
            x,z,yw=at(q,o); XC.append((x,z,yw if h_>0 else yw+math.pi,1)) if q>18 or h_<0 else None; q+=RJ.uniform(g0,g1)
res['garch']=GARCH
print('arch trees',sum(t[3]==5 for t in T),'added',nt_)
NT0=len(T); ATT=STRtree([Point(t[0],t[2]) for t in T]); T+=[(x,hg(x,z)-.05,z,7,s_) for x,z,s_ in HEDGE if not len(ATT.query(Point(x,z).buffer(.45),predicate='intersects'))]; TY+=[None]*(len(T)-len(TY)); res['sign']=SGN; res['board']=BRD; res['rail']=RAIL; res['stops']=STP; res['tyaw']=TY; res['jets']=JETS; res['flow']=FLOW; res['stand']=STAND; res['trees']=T; res['pipes']=PIPES
# ---- lamps, benches, cars: where they stand
from shapely.prepared import prep
Cp=prep(C.buffer(.35)); BU=STRtree([Polygon(b['p'][0]).buffer(.3) for b in L['buildings']]); PED=unary_union(rings(L['ped'])); Pp=prep(PED); wires=[]; lamps=[]; bench=[]; cars=[]; R9=random.Random(77)
def free(x,z): return not SK.contains(Point(x,z)) and REG.contains(Point(x,z)) and not Cp.contains(Point(x,z)) and not len(BU.query(Point(x,z),predicate='intersects'))
def far(x,z,l,d): return all((x-a[0])**2+(z-a[2])**2>d*d for a in l)
for r_ in L['roads']:
    l=LineString(r_['p']); k=r_['kind']
    if not l.intersects(REG) or l.length<12: continue
    big=k in('primary','secondary','tertiary'); st=30 if big else 38; q=st*.4; last=None
    while q<l.length-4 and k not in('service',):
        a=l.interpolate(q); b=l.interpolate(q+.5); dx,dz=(b.x-a.x)/.5,(b.y-a.y)/.5
        for sd in((-1,1) if big else (1,)):
            o=r_['w']/2+.75; x,z=a.x-dz*o*sd,a.y+dx*o*sd
            if free(x,z) and far(x,z,lamps,16): 
                lamps.append((x,hg(x,z)+float(KH(np.array([x]),np.array([z]))[0]),z,math.atan2(a.y-z,a.x-x),'road' if big else 'small'))
                if not big:
                    if last and math.hypot(last[0]-x,last[2]-z)<48: wires.append((last,(x,hg(x,z)+7.2,z)))
                    last=(x,hg(x,z)+7.2,z)
        q+=st
    q=R9.uniform(4,14)
    while q<l.length-5:          # cars standing at the kerb and cars on the move
        a=l.interpolate(q); b=l.interpolate(q+.5); dx,dz=(b.x-a.x)/.5,(b.y-a.y)/.5
        if k in('residential','secondary','tertiary','unclassified','living_street') and R9.random()<(.42 if k=='residential' else .3):
            sd=R9.choice((-1,1)); o=r_['w']/2-1.05; h=1 if sd>0 or r_['one'] else -1; cars.append((a.x-dz*o*sd,a.y+dx*o*sd,math.atan2(dz*h,dx*h),0))
        if big and R9.random()<.34:
            n=r_['lanes']; lw=r_['w']/n
            if r_['one']: o=-r_['w']/2+lw*(R9.randrange(n)+.5); h=1
            else: j=R9.randrange(max(1,n//2)); h=R9.choice((-1,1)); o=h*lw*(j+.5)
            cars.append((a.x-dz*o,a.y+dx*o,math.atan2(dz*h,dx*h),1))
        q+=R9.uniform(9,22)
if len(sys.argv)>5:
    m=json.load(open(sys.argv[5])); N=m['nodes']
    for w,t in m['ways'].values():
        if not t or t.get('highway') not in('footway','pedestrian') or t.get('footway') in('sidewalk','crossing') or t.get('area')=='yes': continue
        p=[N[str(i)] for i in w if str(i) in N]
        if len(p)<2: continue
        l=LineString(p); 
        if l.length<24 or not l.intersects(REG): continue
        q=8.0; n=0
        while q<l.length-4:
            a=l.interpolate(q); b=l.interpolate(q+.5); dx,dz=(b.x-a.x)/.5,(b.y-a.y)/.5; o=0.0
            if Pp.contains(Point(a.x,a.y)):
                sd=1 if (n//2)%2 else -1; o=.6
                while o<9 and Pp.contains(Point(a.x-dz*o*sd,a.y+dx*o*sd)): o+=.3
                x,z=a.x-dz*(o+.35)*sd,a.y+dx*(o+.35)*sd
                if free(x,z) and o<8.8:
                    if n%2==0 and far(x,z,lamps,9): lamps.append((x,hg(x,z)+.10,z,math.atan2(a.y-z,a.x-x),'park'))
                    elif n%2 and far(x,z,bench,6): bench.append((x,hg(x,z)+.10,z,math.atan2(a.y-z,a.x-x)))
            q+=9.5; n+=1
if REG.contains(Point(TMC)):
    for a_,r_ in((40,32),(-40,32),(84,32.5),(-84,32.5)): t=A0+math.radians(a_); x,z=cx_+math.cos(t)*r_,cz_+math.sin(t)*r_; lamps.append((x,hg(x,z)+.08,z,t,'multi'))
res['sig']=SIG; print('signals',len(SIG)); res['lots']=[dict(l_,y=y) for l_,y in zip(LOTS,LOTY)]; res['lamps']=lamps; res['wires']=wires; res['bench']=bench; res['cars']=[(x,hg(x,z),z,y,m_) for x,z,y,m_ in ([c_ for c_ in cars if RGL.distance(Point(c_[0],c_[1]))>RGW]+XC if REG.contains(Point(TMC)) else cars) if REG.contains(Point(x,z))]
print('modern',nmod); print('lamps',collections.Counter(a[4] for a in lamps),'bench',len(bench),'cars',len(res['cars']))
print('houses let down to the street',len(LOWER),'by',np.percentile(LOWER,[10,50,90,100]).round(2) if LOWER else ''); pickle.dump(res,open(OUT,'wb')); print('tris',{k:len(m[2]) for g in('flat','roof','wall') for k,m in res[g].items()},'relief',{k:len(m[2]) for k,m in res['rel'].items()},'trees',len(T))
