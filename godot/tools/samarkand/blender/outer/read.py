# The rest of the real city, from the edge of what is built by hand to Shirin: streets and footprints of the open map
# (OpenStreetMap), and the footprints Microsoft read from pictures from above where the map has none.
# usage: read.py OSMDIR ms_sam.json net.json road.json OUT.pkl
import sys,json,glob,re,pickle,math,collections,numpy as np,shapely,xml.etree.ElementTree as ET
from shapely.geometry import Polygon,LineString,Point,box,MultiPolygon
from shapely.ops import unary_union
from shapely import STRtree
OSM,MS,NET,ROAD,OUT=sys.argv[1:6]; LAT0,LON0,KX,KZ=39.6530,66.9660,85707.86,110990.
N={}; W={}; REL={}
for f in sorted(f for d in OSM.split(',') for f in glob.glob(d+'/*.osm')):
    for ev,e in ET.iterparse(f):
        if e.tag=='node': N[e.get('id')]=((float(e.get('lon'))-LON0)*KX,(LAT0-float(e.get('lat')))*KZ); e.clear()
        elif e.tag=='way': W[e.get('id')]=([q.get('ref') for q in e.findall('nd')],{q.get('k'):q.get('v') for q in e.findall('tag')}); e.clear()
        elif e.tag=='relation':
            t={q.get('k'):q.get('v') for q in e.findall('tag')}
            if 'building' in t or t.get('landuse') or t.get('leisure') or t.get('natural'): REL[e.get('id')]=([(q.get('ref'),q.get('role')) for q in e.findall('member') if q.get('type')=='way'],t)
            e.clear()
net=json.load(open(NET)); ring=[tuple(net['ring'][i:i+2]) for i in range(0,len(net['ring']),2)]
city=unary_union([box(-1200,-980,1340,1800),Polygon(ring).buffer(0)]); city=city.difference(unary_union([Polygon([tuple(p[i:i+2]) for i in range(0,len(p),2)]).buffer(0) for p in net['pockets']] or [Point(0,0)]))
r=json.load(open(ROAD)); spur=LineString([(r['spur']['line'][i],r['spur']['line'][i+2]) for i in range(0,len(r['spur']['line']),15)])
zone=unary_union([city.buffer(760),spur.intersection(box(-3000,-6150,2500,-4180)).buffer(620)]).intersection(box(-4260,-6250,2080,2540))
print('ways',len(W),'city km2',round(city.area/1e6,2),'zone',round(zone.area/1e6,2),'new',round(zone.difference(city).area/1e6,2))
WID={'motorway':14,'trunk':14,'primary':14,'secondary':11,'tertiary':8.4,'unclassified':6.8,'residential':5.6,'living_street':5.0,'service':4.2,'track':3.6,'road':5.6}; LINK={k+'_link':7 for k in('trunk','primary','secondary','tertiary')}; WID.update(LINK)
S=[]; rail=[]; green=[]; water=[]; build={}
def poly(w): p=[N[n] for n in w if n in N]; return Polygon(p).buffer(0) if len(p)>3 else None
for i,(nd,t) in W.items():
    h=t.get('highway'); p=[N[n] for n in nd if n in N]
    if len(p)<2: continue
    if h in WID and t.get('area')!='yes' and not t.get('tunnel'):
        if h=='service' and t.get('service') in('parking_aisle','driveway','drive-through'): continue
        w=WID[h]; m=re.match(r'[0-9.]+',t.get('width','')); la=re.match(r'\d+',t.get('lanes',''))
        if m and 3<=float(m.group())<=30: w=float(m.group())
        elif la: w=max(int(la.group())*3.4,w if int(la.group())<3 else 0)
        S.append(dict(id=i,nd=[n for n in nd if n in N],p=p,w=w,h=h,n=t.get('name',''),o=t.get('oneway') in('yes','1','true') or t.get('junction')=='roundabout',br='bridge' in t))
    if t.get('railway') in('rail','siding'): rail.append(LineString(p))
    if nd[0]==nd[-1] and len(p)>3:
        if 'building' in t and t['building']!='no': build[i]=(poly(nd),t)
        if t.get('leisure') in('park','garden','pitch','stadium') or t.get('landuse') in('grass','cemetery','forest','orchard','farmland','meadow','recreation_ground','village_green') or t.get('natural') in('wood','scrub','grassland'): green.append((poly(nd),t.get('landuse') or t.get('leisure') or t.get('natural')))
        if t.get('natural')=='water' or t.get('waterway')=='riverbank': water.append(poly(nd))
    elif t.get('waterway') in('river','canal','stream','drain','ditch'): water.append(LineString(p).buffer({'river':9,'canal':3.5,'stream':1.6}.get(t['waterway'],1.0)))
for i,(mem,t) in REL.items():
    o=[poly(W[m][0]) for m,ro in mem if ro!='inner' and m in W and W[m][0][0]==W[m][0][-1]]; o=[q for q in o if q is not None and q.area>1]
    if 'building' in t and o: build['-'+i]=(unary_union(o).difference(unary_union([q for q in [poly(W[m][0]) for m,ro in mem if ro=='inner' and m in W] if q is not None] or [Point(0,0)])),t)
print('streets',len(S),collections.Counter(s['h'] for s in S).most_common(12),'buildings',len(build),'green',len(green),'water',len(water))
ms=[]
for h,g in json.load(open(MS)):
    a=np.array(g,float); q=Polygon(np.stack([(a[:,0]-LON0)*KX,(LAT0-a[:,1])*KZ],1)).buffer(0)
    if q.area>12: ms.append(q)
pickle.dump(dict(S=S,rail=rail,green=[g for g in green if g[0] is not None and g[0].area>30],water=[w for w in water if w is not None],build={k:v for k,v in build.items() if v[0] is not None and v[0].area>6},ms=ms,city=city,zone=zone,spur=spur,net=net),open(OUT,'wb')); print('ms',len(ms))
