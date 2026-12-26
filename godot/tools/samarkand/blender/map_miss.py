import json,numpy as np,collections
from shapely.geometry import shape,Polygon,LineString
from shapely.ops import transform,unary_union
from shapely.strtree import STRtree
S='/tmp/claude-0/s/512271166213/scratchpad/'
f=lambda lo,la:((lo-66.9660)*85800,(39.6530-la)*111030)
B=json.load(open(S+'hs/ov_buildings.json')); L=json.load(open(S+'sam/out/layout2.json'))
P=[(b,transform(lambda x,y,z=None:((np.asarray(x)-66.9660)*85800,(39.6530-np.asarray(y))*111030),shape(json.loads(b['g'])))) for b in B]
a=L['area']; ins=lambda p:a[0]<p.centroid.x<a[2] and a[1]<p.centroid.y<a[3]
P=[(b,p) for b,p in P if ins(p)]; print('in area',len(P),collections.Counter(b['ds'] for b,_ in P))
Q=[Polygon(b['p'][0]).buffer(0) for b in L['buildings']]; T=STRtree(Q)
car=unary_union([Polygon(q[0],q[1:]).buffer(0) for q in L['carriage']])
new=[]
for b,p in P:
    p=p.buffer(0); c=sum(p.intersection(Q[i]).area for i in T.query(p)); 
    if c<.12*p.area: new.append((b,p))
print('missing in the game',len(new),collections.Counter(b['ds'] for b,_ in new),'on road',sum(p.intersection(car).area>3 for _,p in new))
R=[(LineString(r['p']),r) for r in L['roads'] if r['kind'] in('primary','secondary','tertiary','residential','trunk','unclassified') and len(r['p'])>1]
RT=STRtree([r for r,_ in R]); M=[k for k in R if k[1]['name'] and k[1]['kind']!='residential']
print('main road length',sum(l.length for l,r in M),collections.Counter(r['kind'] for _,r in R))
near=lambda p,d:any(p.distance(R[i][0])<d+R[i][1]['w']/2 for i in RT.query(p.buffer(d+12)) if R[i][1] in [r for _,r in M])
MT=STRtree([l for l,_ in M]); W=[r['w'] for _,r in M]
def nm(p,d):
    c=[(p.distance(M[i][0])-W[i]/2,M[i][1]['name']) for i in MT.query(p.buffer(d+14))]; c=[q for q in c if q[0]<d]; return min(c) if c else None
fr=[nm(q,28) for q in Q]; print('street-side now',sum(x is not None for x in fr)); mf=[nm(p,28) for _,p in new]; print('missing at main streets',sum(x is not None for x in mf),'areas',np.percentile([p.area for (_,p),x in zip(new,mf) if x],[10,50,90]))
print(collections.Counter(x[1] for x in fr if x).most_common(40)); print(collections.Counter(x[1] for x in mf if x).most_common(12))
