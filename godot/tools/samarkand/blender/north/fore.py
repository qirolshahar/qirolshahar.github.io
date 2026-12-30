# what the photographs show between the pavement and the houses: open asphalt with cars, paved strips before the shops, no trees, young trees or old ones.
# usage: fore.py layout2a.json pos.txt out.json
import sys,json,math,collections,shapely
from shapely.geometry import Polygon,Point,LineString,MultiPoint
from shapely.ops import unary_union
from shapely.strtree import STRtree
L=json.load(open(sys.argv[1])); pos={l.split()[0]:list(map(float,l.split()[1:])) for l in open(sys.argv[2])}
def rg(p,s):      # "3-9 12" -> names
    o=[]
    for q in s.split(): a,_,b=q.partition('-'); o+=[f'{p}{i:03d}' for i in range(int(a),int(b or a)+1)]
    return o
# n: none stand there; y: young ones, a few; b: grown trees (stay as they are)
CAT={}
for c,l in dict(b=rg('K','2 3 12 14 30 46 48-50 52 53')+rg('S','151 152 154 158-160 164 166-185')+rg('G','107-109 113 114 116-122 124-150')+rg('R','247 248 273 280-283 286 288-291 323 333 348 352-363 365 366 369-376 378-382'),
    y=rg('B','377-380 384 387 388')+rg('B','402-405')+rg('R','249 251-266 269-271 274 279 284 285 287 292-301 303-309 311-313 320 322 324 332 334-339 342-347 350 351')+rg('G','104-106 110-112')+rg('S','187'),
    n=rg('K','0 1 4-11 13 15-29 31-45 47 51')+rg('S','153 155-157 161-163 165 186 188')+rg('G','115')+rg('B','381-383 385 386 389-401 406')+rg('R','250 267 268 272 275-278 302 310 314-319 321 325-331 340 341 349 364 367 368')).items():
    for k in l:
        if k in pos: CAT[k]=c
PT=[]; PC=[]
for k,c in CAT.items():
    la,lo,f,h=pos[k]; x=(lo-66.9660)*85707.86; z=(39.6530-la)*110990; r=math.radians(h); PT.append(Point(x+17*math.sin(r),z-17*math.cos(r))); PC.append((c,k,Point(x,z)))
PTT=STRtree(PT); C=unary_union([Polygon(a[0],a[1:]).buffer(0) for a in L['carriage']]); shapely.prepare(C); print('spots',collections.Counter(c for c,_,_ in PC))
ST=[(LineString(r['p']),r) for r in L['roads'] if r['kind'] in('primary','secondary','tertiary','unclassified') and len(r['p'])>1]; STT=STRtree([a for a,_ in ST])
def near(p,d=42):
    """what the photograph shows on this side of the street"""
    o=[(PT[i].distance(p),i) for i in PTT.query(p.buffer(d),predicate='intersects')]
    for q,i in sorted(o):
        s=LineString([PT[i],p])      # not across the street
        if not (s.length>1 and any(s.crosses(ST[j][0]) for j in STT.query(s))): return PC[i][0],PC[i][1]
    return None,None
T=[]; n=collections.Counter(); kp=0
for t in L['trees']:
    p=Point(t[:2]); d=C.distance(p) if t[1]<-990 else 99
    if d>24: T.append(t); continue
    c,_=near(p); c=c or near(p,120)[0]; n[c]+=1
    if c=='n' and d<20: continue
    if c=='y':
        kp+=1
        if kp%2: continue
        t=[t[0],t[1],t[2],round(t[3]*.55,2)]
    T.append(t)
print('street trees by photograph',dict(n),'kept',len(T),'of',len(L['trees'])); L['trees']=T
# the ground before the shops
B=[(Polygon(b['p'][0],b['p'][1:]).buffer(0),b) for b in L['buildings']]; BU=unary_union([p.buffer(.05) for p,_ in B]); rings=lambda k:[Polygon(a[0],a[1:]).buffer(0) for a in L[k]]
HARD=unary_union([C]+rings('walk')+rings('service')+rings('parking')+rings('water')+rings('ped')).buffer(0); SHOPS=('glz','neo','doms','twr','mal','gls','cafe','rc','arc','khr','htl','bay','sov','yb'); PK=[]; PV=[]; cnt=collections.Counter()
KU=unary_union([a for a,r in ST if r['name'].startswith('Kurchatov')]).buffer(45); shapely.prepare(KU)
for p,b in B:
    lk=b.get('look')
    if not lk or lk['k'] not in SHOPS or p.centroid.y>-990 or p.centroid.x>40: continue
    j=min(STT.query(p.buffer(42)),key=lambda i:ST[i][0].distance(p),default=None)
    if j is None: continue
    a,r=ST[j]; dc=a.distance(p)-r['w']/2
    if dc>34 or dc<1.5: continue
    asph=KU.intersects(p.centroid); c,_=near(p.boundary.interpolate(p.boundary.project(a.interpolate(a.project(p.centroid)))),48)
    if not asph and lk['src']!='photo' and lk['k'] not in('doms','twr','khr'): continue
    if asph and c=='b' and lk['src']!='photo': continue
    q=list(p.exterior.coords); F=[]
    for u,v in zip(q[:-1],q[1:]):      # every side that sees the street, drawn out to it
        l=math.dist(u,v)
        if l<1.2: continue
        m=Point((u[0]+v[0])/2,(u[1]+v[1])/2); f=a.interpolate(a.project(m)); s=LineString([m,f])
        if s.intersection(p).length>.6 or abs((v[0]-u[0])*(f.x-m.x)+(v[1]-u[1])*(f.y-m.y))/(l*s.length)>.75: continue
        g=lambda w:a.interpolate(a.project(Point(w))); g0,g1=g(u),g(v); F.append(MultiPoint([u,v,(g0.x,g0.y),(g1.x,g1.y)]).convex_hull)
    if not F: continue
    F=unary_union(F).buffer(.01); (PK if asph else PV).append(F if asph else F.intersection(p.buffer(7.5 if r['kind']!='primary' else 8.5,join_style=2))); cnt['asphalt' if asph else 'paved']+=1
def clean(q,open_,least):
    q=unary_union(q).buffer(1.6).buffer(-1.6).difference(HARD.buffer(.02)).difference(BU).buffer(-open_).buffer(open_-.02,join_style=2).simplify(.12); return [g for g in (q.geoms if hasattr(q,'geoms') else [q]) if g.geom_type=='Polygon' and g.area>least]
A=clean(PK,.9,14); HARD=unary_union([HARD]+A); V=clean(PV,.7,10); ex=lambda g:[[ [round(x,2),round(z,2)] for x,z in r.coords[:-1]] for r in [g.exterior]+list(g.interiors)]
AV=unary_union(A+V); shapely.prepare(AV); L['parking']+=[ex(g) for g in A]; L['ped']+=[ex(g) for g in V]
def cut(k):
    o=[]
    for g in rings(k):
        g=g.difference(AV) if g.intersects(AV) else g
        o+=[ex(h) for h in (g.geoms if hasattr(g,'geoms') else [g]) if h.geom_type=='Polygon' and h.area>1.5]
    L[k]=o
cut('green'); m=len(L['trees']); L['trees']=[t for t in L['trees'] if not (t[1]<-990 and AV.contains(Point(t[:2])) and (t[3]>=.8 or AV.boundary.distance(Point(t[:2]))>1.2))]
print(dict(cnt),'asphalt m2',round(sum(g.area for g in A)),'in',len(A),'paved m2',round(sum(g.area for g in V)),'in',len(V),'trees in the way',m-len(L['trees'])); json.dump(L,open(sys.argv[3],'w'),ensure_ascii=False)
