# all real buildings of the area: the ones we have, and the ones only the newer open data know. -> hs/bld.json
import json,numpy as np,collections,shapely
from shapely.geometry import shape,Polygon,LineString,Point
from shapely.ops import unary_union
from shapely.strtree import STRtree
S='/tmp/claude-0/s/512271166213/scratchpad/'; L=json.load(open(S+'sam2/out/layout.json')); a=L['area']
B=[dict(id=b['id'],p=b['p'],lv=b['lv'],st=b['st'],n=b['name'],new=0) for b in L['buildings']]
Q=[Polygon(b['p'][0]).buffer(0) for b in B]; T=STRtree(Q); car=unary_union([Polygon(q[0],q[1:]).buffer(0) for q in L['carriage']]).buffer(.6); shapely.prepare(car)
lots=[Polygon(l['p']).buffer(1) for l in []]; MON=[]
O=json.load(open(S+'sam2/hs/ov_buildings.json')); I_={o['id'] for o in O}; O+=[o for o in json.load(open(S+'hs/ov_buildings.json')) if o['id'] not in I_]; n=0; acc=[]
for o in O:
    g=json.loads(o['g']); 
    for r in ([g['coordinates']] if g['type']=='Polygon' else g['coordinates']):
        p=Polygon([((x-66.9660)*85707.86,(39.6530-y)*110990) for x,y in r[0]]).buffer(0)
        if p.is_empty or p.geom_type!='Polygon' or p.area<22: continue
        c=p.centroid
        if not(a[0]+1<c.x<a[2]-1 and a[1]+1<c.y<a[3]-1): continue
        if sum(p.intersection(Q[i]).area for i in T.query(p))>.10*p.area: continue
        if any(p.intersects(l) for l in lots) or any((c.x-x)**2+(c.y-z)**2<d*d for x,z,d in MON): continue
        if p.intersects(car): 
            p=p.difference(car); p=max(p.geoms,key=lambda q:q.area) if p.geom_type=='MultiPolygon' else p
        for i in T.query(p): p=p.difference(Q[i].buffer(.05))
        p=max(p.geoms,key=lambda q:q.area) if p.geom_type=='MultiPolygon' else p
        if p.is_empty or p.area<22 or p.geom_type!='Polygon' or p.buffer(-1.4).is_empty: continue
        p=p.simplify(.35); n+=1; acc.append(p); B.append(dict(id=9100000000+n,p=[[[round(x,2),round(y,2)] for x,y in p.exterior.coords[:-1]]],lv=int(o['num_floors'] or 0) or None,st=None,n=o['n'] or '',new=1))
# among themselves
TA=STRtree(acc); bad=set()
for i,p in enumerate(acc):
    for j in TA.query(p):
        if j>i and i not in bad and j not in bad and acc[j].intersection(p).area>.1*min(p.area,acc[j].area): bad.add(int(j) if acc[j].area<p.area else i)
k=len(Q); B=[b for i,b in enumerate(B) if i<k or i-k not in bad]; print('had',k,'new',len(B)-k)
json.dump(B,open(S+'sam2/hs/bld.json','w'),ensure_ascii=False)
