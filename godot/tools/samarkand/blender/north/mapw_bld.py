# all real houses of the corridor -> hs/bld.json; the places of the map -> hs/osm_poi.json
import json,numpy as np,shapely
from shapely.geometry import Polygon,Point
from shapely.ops import unary_union
from shapely.strtree import STRtree
S='/tmp/claude-0/s/512271166213/scratchpad/sam4/'; L=json.load(open(S+'out/layout.json')); A=(lambda _q:Polygon(_q['area'],_q.get('holes',[])))(json.load(open(S+'out/area.json'))); I=A.buffer(-1.2); shapely.prepare(I)
B=[dict(id=b['id'],p=b['p'],lv=b['lv'],st=b['st'],n=b['name'],new=0) for b in L['buildings'] if I.contains(Polygon(b['p'][0]).buffer(0))]
Q=[Polygon(b['p'][0]).buffer(0) for b in B]; T=STRtree(Q); car=unary_union([Polygon(q[0],q[1:]).buffer(0) for q in L['carriage']]).buffer(.6); shapely.prepare(car); acc=[]; n=0
for o in json.load(open(S+'hs/ov_buildings.json')):
    g=json.loads(o['g'])
    for r in ([g['coordinates']] if g['type']=='Polygon' else g['coordinates']):
        p=Polygon([((x-66.9660)*85707.86,(39.6530-y)*110990) for x,y in r[0]]).buffer(0)
        if p.is_empty or p.geom_type!='Polygon' or p.area<22 or not I.contains(p) or sum(p.intersection(Q[i]).area for i in T.query(p))>.10*p.area: continue
        if p.intersects(car): p=p.difference(car); p=max(p.geoms,key=lambda q:q.area) if p.geom_type=='MultiPolygon' else p
        for i in T.query(p): p=p.difference(Q[i].buffer(.05))
        p=max(p.geoms,key=lambda q:q.area) if p.geom_type=='MultiPolygon' else p
        if p.is_empty or p.area<22 or p.geom_type!='Polygon' or p.buffer(-1.4).is_empty: continue
        p=p.simplify(.35); n+=1; acc.append(p); B.append(dict(id=9200000000+n,p=[[[round(x,2),round(y,2)] for x,y in p.exterior.coords[:-1]]],lv=int(o['num_floors'] or 0) or None,st=None,n=o['n'] or '',new=1))
TA=STRtree(acc); bad=set()
for i,p in enumerate(acc):
    for j in TA.query(p):
        if j>i and i not in bad and j not in bad and acc[j].intersection(p).area>.1*min(p.area,acc[j].area): bad.add(int(j) if acc[j].area<p.area else i)
k=len(Q); B=[b for i,b in enumerate(B) if i<k or i-k not in bad]; print('from the map',k,'of',len(L['buildings']),'new',len(B)-k); json.dump(B,open(S+'hs/bld.json','w'),ensure_ascii=False)
# places
d=json.load(open(S+'out/map.json')); K=('amenity','shop','tourism','office','healthcare','leisure','craft','historic','government'); R={}
def put(key,t,p):
    v=[(q,t[q]) for q in K if q in t]
    if not p or not v and not('name' in t and 'building' in t): return
    x,z=sum(a for a,_ in p)/len(p),sum(b for _,b in p)/len(p)
    if I.contains(Point(x,z)): R[key]=dict(t=key,k=(v[0][0]+'='+v[0][1]) if v else 'building='+t['building'],n=t.get('name',''),en='',b=t.get('building',''),lv=t.get('building:levels',''),x=round(x,1),z=round(z,1),a='',wd='',web='')
for i,t in d['ntags'].items(): put('n'+i,t,[d['nodes'][i]] if i in d['nodes'] else [])
for i,(w,t) in d['ways'].items(): put('w'+i,t,[d['nodes'][str(q)] for q in w if str(q) in d['nodes']])
R=list(R.values()); print('places of the map',len(R)); C={'hotel':'tourism=hotel','restaurant':'amenity=restaurant','cafe':'amenity=cafe','fast_food_restaurant':'amenity=fast_food','pharmacy':'amenity=pharmacy','bank':'amenity=bank','school':'amenity=school','supermarket':'shop=supermarket','grocery_store':'shop=convenience','clothing_store':'shop=clothes','beauty_salon':'shop=hairdresser','bakery':'shop=bakery','hospital':'amenity=clinic','college_university':'amenity=university','mobile_phone_store':'shop=mobile_phone','electronics_store':'shop=electronics'}
m=0
for o in json.load(open(S+'hs/ov_places.json')):
    x,z=(o['lo']-66.9660)*85707.86,(39.6530-o['la'])*110990; c=C.get(((o.get('cat') or {}).get('primary') or ''))
    if c and I.contains(Point(x,z)) and all((q['x']-x)**2+(q['z']-z)**2>400 for q in R): m+=1; R.append(dict(t='o'+o['id'],k=c,n=o['n'],en='',b='',lv='',x=round(x,1),z=round(z,1),a='',wd='',web=''))
print('more places',m); json.dump(R,open(S+'hs/osm_poi.json','w'),ensure_ascii=False); open(S+'hs/labels.txt','w').write('')
