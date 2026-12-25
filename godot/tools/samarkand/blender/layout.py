# the real map -> the game's own layout: streets, pavements, buildings, greens, trees (metres, x east, z south)
import sys,json,math,random,collections
import numpy as np
from shapely.geometry import Polygon,LineString,Point,box,MultiPolygon
from shapely.ops import unary_union,polygonize,linemerge
from shapely.strtree import STRtree
from shapely import affinity,make_valid
M,DEM,OUT=sys.argv[1:4]
d=json.load(open(M)); N={int(k):v for k,v in d['nodes'].items()}; W={int(k):v for k,v in d['ways'].items()}; R=d['rels']; NT={int(k):v for k,v in d['ntags'].items()}
X0,Z0,X1,Z1=-1200,-980,1340,1200
AREA=box(X0,Z0,X1,Z1)
def pts(w): return [tuple(N[i]) for i in w if i in N]
def polys(g):
    if g.is_empty: return []
    if g.geom_type=='Polygon': return [g]
    return [p for q in getattr(g,'geoms',[]) for p in polys(q)]
def poly(p):
    if len(p)<4: return None
    q=Polygon(p); q=q if q.is_valid else make_valid(q); ps=polys(q)
    return max(ps,key=lambda a:a.area) if ps else None
# ---- areas from ways and multipolygons
areas=[]   # (tags, polygon)
for i,(w,t) in W.items():
    if t and w and w[0]==w[-1]:
        p=poly(pts(w))
        if p is not None and p.intersects(AREA): areas.append((t,p,i))
for i,(m,t) in R.items():
    if t.get('type') not in ('multipolygon','building'): continue
    ls=[LineString(pts(W[r][0])) for ty,r,ro in m if ty=='way' and r in W and ro in ('outer','','outline') and len(pts(W[r][0]))>1]
    inn=[LineString(pts(W[r][0])) for ty,r,ro in m if ty=='way' and r in W and ro=='inner' and len(pts(W[r][0]))>1]
    if not ls: continue
    o=unary_union(list(polygonize(unary_union(ls)))); h=unary_union(list(polygonize(unary_union(inn)))) if inn else Polygon()
    for p in polys(o.difference(h)):
        if p.intersects(AREA): areas.append((t,p,-int(i)))
# ---- streets
WD={'primary':(3.5,3),'secondary':(3.5,2),'tertiary':(3.6,2),'residential':(3.0,2),'unclassified':(3.0,2),'living_street':(2.6,2),'primary_link':(4.0,1),'secondary_link':(4.0,1),'service':(3.6,1)}
WALK={'primary':4.0,'secondary':3.4,'tertiary':2.6,'residential':1.6,'unclassified':1.6,'living_street':1.0,'primary_link':2,'secondary_link':2,'service':0}
roads=[]
for i,(w,t) in W.items():
    h=t.get('highway')
    if h in WD and t.get('area')!='yes' and t.get('tunnel')!='yes':
        p=pts(w)
        if len(p)<2: continue
        l=LineString(p)
        if not l.intersects(AREA): continue
        one=t.get('oneway')=='yes' or t.get('junction')=='roundabout'
        lw,n=WD[h]; n=int(t['lanes']) if t.get('lanes','').isdigit() else (n if not one else {'primary':3,'secondary':2}.get(h,1))
        n=min(n,6)
        if h in('primary',) and not one: n=max(n,4)
        wd=lw*n+(1.0 if h in('primary','secondary') else 0.4)
        if h=='service': wd=3.6
        if h in('residential','unclassified','living_street') and not one: wd=max(5.0,wd) if h!='living_street' else 4.6
        roads.append({'id':i,'kind':h,'name':t.get('name',''),'one':one,'lanes':n,'w':round(wd,2),'line':l,'nodes':w,'bridge':t.get('bridge')=='yes','round':t.get('junction')=='roundabout'})
print('roads',len(roads))
main=[r for r in roads if r['kind']!='service']
carr=unary_union([r['line'].buffer(r['w']/2,join_style=1,cap_style=1,quad_segs=4) for r in main])
carr=carr.buffer(3.0,quad_segs=3).buffer(-3.0,quad_segs=3)          # round the corners of the crossings
serv=unary_union([r['line'].buffer(r['w']/2,join_style=1,cap_style=1,quad_segs=3) for r in roads if r['kind']=='service'])
# ---- buildings
bl=[]
for t,p,i in areas:
    b=t.get('building') or ('yes' if t.get('building:part') and False else None)
    if not b or b in('no','construction','roof'): continue
    p=p.simplify(0.35)
    if p.geom_type!='Polygon' or p.area<9: continue
    c=p.centroid
    if not AREA.contains(c): continue
    bl.append((t,p,i))
# a relation and its own outline way can both say "building": keep the one with the larger area
bl.sort(key=lambda a:-a[1].area); keep=[]; tree=None
geo=[b[1] for b in bl]; tr=STRtree(geo); drop=set()
for a,(t,p,i) in enumerate(bl):
    if a in drop: continue
    for b in tr.query(p):
        b=int(b)
        if b>a and b not in drop and geo[b].intersection(p).area>0.6*geo[b].area: drop.add(b)
bl=[b for a,b in enumerate(bl) if a not in drop]
road_all=carr
out=[]; cut=0
for t,p,i in bl:
    q=p.difference(road_all.buffer(0.6)) if p.intersects(road_all) else p
    ps=polys(q)
    if not ps: cut+=1; continue
    q=max(ps,key=lambda a:a.area)
    if q.area<9 or q.area<0.35*p.area: cut+=1; continue
    out.append((t,q,i))
bl=out; print('buildings',len(bl),'dropped on streets',cut)
bu=unary_union([b[1] for b in bl])
walk=unary_union([r['line'].buffer(r['w']/2+WALK[r['kind']],join_style=1,cap_style=1,quad_segs=3) for r in main if WALK[r['kind']]>0]).buffer(1.5,quad_segs=2).buffer(-1.5,quad_segs=2)
walk=walk.difference(carr).difference(bu.buffer(0.05)).intersection(AREA)
ped=[]
for t,p,i in areas:
    if t.get('highway') in('pedestrian','footway') or t.get('place')=='square' or t.get('area:highway'): ped.append(p)
foot=[]
for i,(w,t) in W.items():
    h=t.get('highway')
    if h in('pedestrian','footway','path','steps') and not(w and w[0]==w[-1] and t.get('area')=='yes') and t.get('footway') not in('crossing',):
        p=pts(w)
        if len(p)>1:
            l=LineString(p)
            if l.intersects(AREA): foot.append(l.buffer({'pedestrian':4.5,'footway':1.5,'steps':1.8}.get(h,1.0),join_style=1,cap_style=1,quad_segs=2))
ped=unary_union(ped+foot).difference(carr).difference(bu).difference(walk).intersection(AREA)
green=unary_union([p for t,p,i in areas if t.get('leisure') in('park','garden','pitch') or t.get('landuse') in('grass','forest','cemetery','flowerbed') or t.get('natural') in('wood','grassland','scrub')])
water=unary_union([p for t,p,i in areas if t.get('natural')=='water' or t.get('amenity')=='fountain' or t.get('leisure')=='swimming_pool']).intersection(AREA)
paved=unary_union([carr,walk,ped,serv,bu])
green=green.difference(paved).difference(water).intersection(AREA)
serv=serv.difference(carr).difference(walk).difference(bu).intersection(AREA)
ped=ped.difference(serv).difference(water)
park=unary_union([p for t,p,i in areas if t.get('amenity')=='parking']).difference(unary_union([carr,walk,bu,serv])).intersection(AREA)
carr=carr.intersection(AREA)
def ex(g,s=0.12,mn=1.5):
    r=[]
    for p in polys(g):
        p=p.simplify(s)
        for p in polys(p if p.is_valid else make_valid(p)):
            if p.area<mn: continue
            r.append([[[round(a,2),round(b,2)] for a,b in p.exterior.coords[:-1]]]+[[[round(a,2),round(b,2)] for a,b in h.coords[:-1]] for h in p.interiors if Polygon(h).area>0.8])
    return r
# ---- buildings: what each one is
TH={}   # monuments that come as scans
OLD=Polygon([(330,-720),(1340,-720),(1340,1200),(430,1200),(380,700),(420,330),(560,20),(480,-250)])   # the old town
RUS=Polygon([(-1200,-450),(-480,-450),(-330,250),(-120,330),(-620,1200),(-1200,1200)])                 # the 19th century quarter
rng=random.Random(5); B=[]; cnt=collections.Counter()
arter=unary_union([r['line'] for r in main if r['kind'] in('primary','secondary','tertiary')])
for t,p,i in bl:
    c=p.centroid; a=p.area; k=t['building']; lv=None
    try: lv=int(float(t.get('building:levels','')))
    except ValueError: pass
    near=p.distance(arter)
    mos=k in('mosque','cathedral','church','chapel') or t.get('amenity')=='place_of_worship' or t.get('historic') in('tomb','mausoleum') or 'maqbara' in t.get('name','').lower() or 'madrasa' in t.get('name','').lower()
    if mos: st='sacred'; lv=lv or (2 if a>250 else 1)
    elif k in('apartments','dormitory'): st='flats'; lv=lv or 4
    elif k in('hotel',) or t.get('tourism')=='hotel': st='hotel'; lv=lv or 3
    elif k in('university','school','college','public','civic','hospital','government','office','kindergarten','train_station') or t.get('amenity') in('school','university','theatre','hospital','bank','townhall'): st='public'; lv=lv or (3 if a>900 else 2)
    elif k in('industrial','warehouse','barn','garage','garages'): st='shed'; lv=1
    elif k in('retail','commercial') or t.get('shop'): st='shop'; lv=lv or (2 if a>300 else 1)
    else:
        long=max(p.minimum_rotated_rectangle.exterior.length/2,1); thin=a/long
        if lv and lv>=3: st='flats' if a>250 else 'shop'
        elif RUS.contains(c): 
            st='russian' if a<900 else 'public'; lv=lv or (2 if a>1200 else (2 if near<14 and rng.random()<.35 else 1))
        elif OLD.contains(c):
            st='mahalla' if a<700 else 'public'; lv=lv or (2 if a>1500 or(near<12 and rng.random()<.45) or rng.random()<.12 else 1)
        else:
            st='mahalla' if a<420 else ('flats' if a<1500 and near<60 else 'public'); lv=lv or (1 if a<420 and rng.random()<.8 else 2 if a<420 else 4 if st=='flats' else 2)
        if near<13 and st in('mahalla','russian') and a>70 and rng.random()<.4: st='shop'
    cnt[st]+=1
    e=ex(p,0.05,1)
    if e: B.append({'id':i,'p':e[0],'st':st,'lv':max(1,min(lv,12)),'a':round(a),'name':t.get('name',''),'h':t.get('height','')})
print(cnt)
# ---- trees: rows along the streets, the boulevard's planes, the parks
allb=bu.buffer(1.7); hard=unary_union([carr.buffer(0.8),serv.buffer(0.4),allb,water])
from shapely.prepared import prep
Ph=prep(hard); T=[]; cell=collections.defaultdict(list)
def tree(x,z,k,gap):
    if not(X0+3<x<X1-3 and Z0+3<z<Z1-3): return
    q=Point(x,z)
    if Ph.contains(q): return
    g=(int(x//8),int(z//8))
    for dx in(-1,0,1):
        for dz in(-1,0,1):
            for a,b in cell[(g[0]+dx,g[1]+dz)]:
                if (a-x)**2+(b-z)**2<gap*gap: return
    cell[g].append((x,z)); T.append([round(x,2),round(z,2),k,round(rng.uniform(.82,1.18),2)])
bulv=[r for r in main if 'Universitet bulvari' in r['name']]
BZ=unary_union([r['line'] for r in bulv]).buffer(34) if bulv else Polygon()
for r in sorted(main,key=lambda r:-r['w']):
    if r['kind'] in('living_street',) or r['round']: continue
    isb=r in bulv; step=7.5 if isb else 8.5 if r['kind'] in('primary','secondary') else 10; old=OLD.contains(r['line'].centroid)
    if r['kind']=='residential' and old: continue
    offs=[1.2,8.5,15.5] if isb else [1.3]
    L=r['line'].length
    for s in(-1,1):
        for o in offs:
            for j in range(int(L/step)):
                q=(j+.5)*step+rng.uniform(-.5,.5); a=r['line'].interpolate(q); b=r['line'].interpolate(min(L,q+.5)); dx,dz=b.x-a.x,b.y-a.y; n=math.hypot(dx,dz)
                if n<1e-6: continue
                e=r['w']/2+o; tree(a.x-dz/n*e*s,a.y+dx/n*e*s,0 if isb else (1 if RUS.contains(a) else 2),5.0 if isb else 5.5)
Pg=prep(ped.buffer(.8)); 
for p in polys(green):
    x0,z0,x1,z1=p.bounds; n=int(p.area/62)
    pp=prep(p.buffer(-1.0))
    for _ in range(n*2):
        x,z=rng.uniform(x0,x1),rng.uniform(z0,z1)
        if pp.contains(Point(x,z)): tree(x,z,rng.choice([0,1,1,2,3]),6.5)
# courtyards of the mahallas
for _ in range(9000):
    x,z=rng.uniform(X0,X1),rng.uniform(Z0,Z1)
    if rng.random()<.5 and not Pg.contains(Point(x,z)): tree(x,z,rng.choice([2,2,3]),13)
print('trees',len(T))
# ---- crossings and traffic lights
deg=collections.Counter(); 
for r in main:
    if r['kind'] in('primary','secondary','tertiary'):
        for j,n in enumerate(r['nodes']): deg[n]+=1 if j in(0,len(r['nodes'])-1) else 2
cross=[[round(N[i][0],2),round(N[i][1],2)] for i,t in NT.items() if t.get('highway')=='crossing' and AREA.contains(Point(N[i]))]
light=[[round(N[i][0],2),round(N[i][1],2)] for i,t in NT.items() if t.get('highway')=='traffic_signals' and AREA.contains(Point(N[i]))]
RR=[{'id':r['id'],'kind':r['kind'],'name':r['name'],'one':r['one'],'lanes':r['lanes'],'w':r['w'],'round':r['round'],'nodes':[n for n in r['nodes'] if n in N],'p':[[round(a,2),round(b,2)] for a,b in r['line'].coords]} for r in roads]
g=json.load(open(DEM)); H=np.array(g['h'])
from math import exp
def blur(A,s):
    r=int(3*s); k=np.exp(-np.arange(-r,r+1)**2/(2*s*s)); k/=k.sum()
    P=np.pad(A,r,mode='edge'); P=np.apply_along_axis(lambda v:np.convolve(v,k,'valid'),0,P); return np.apply_along_axis(lambda v:np.convolve(v,k,'valid'),1,P)
S=blur(H,6.0)       # 120 m: the lie of the land without the houses and trees the satellite saw
S=S-S[int((280+1600)/20),int((-90+2600)/20)]+0.0
print('land',S.min().round(1),S.max().round(1),'steepest',round(float(np.abs(np.gradient(S,20)).max())*100,1),'%')
names=[[round(p.centroid.x,1),round(p.centroid.y,1),t.get('name'),t.get('historic') or t.get('tourism') or t.get('amenity') or t.get('leisure') or t.get('building','')] for t,p,i in areas if t.get('name') and AREA.contains(p.centroid)]
json.dump({'area':[X0,Z0,X1,Z1],'carriage':ex(carr),'walk':ex(walk),'ped':ex(ped),'service':ex(serv),'parking':ex(park),'green':ex(green,.25,4),'water':ex(water),'buildings':B,'trees':T,'roads':RR,'crossings':cross,'lights':light,'names':names,
 'land':{'x0':g['x0'],'z0':g['z0'],'step':g['step'],'h':[[round(float(v),2) for v in r] for r in S]}},open(OUT,'w'))
import os; print('layout MB',round(os.path.getsize(OUT)/1e6,1),'crossings',len(cross),'lights',len(light))
