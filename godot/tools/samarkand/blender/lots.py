# where the game's own buildings (bank, shops, home, dealer ...) stand in the real town: a free or cheap place at a street
# usage: lots.py layout2.json lots.json
import json,sys,math,shapely,numpy as np
from shapely.geometry import Polygon,LineString,Point,box
from shapely.strtree import STRtree
from shapely.ops import unary_union
L=json.load(open(sys.argv[1])); G=L['land']; H=np.array(G['h']); ST=G['step']
def h(x,z):
    u=(x-G['x0'])/ST; v=(z-G['z0'])/ST; i,j=int(u),int(v); a,b=u-i,v-j; return H[j,i]*(1-a)*(1-b)+H[j,i+1]*a*(1-b)+H[j+1,i]*(1-a)*b+H[j+1,i+1]*a*b
def P(r): return Polygon(r[0],r[1:]).buffer(0)
def U(k): return unary_union([P(r) for r in L[k]])
car=U('carriage'); srv=U('service'); water=U('water'); ped=U('ped'); walk=U('walk'); green=U('green')
for g in(car,srv,water,ped,walk,green): shapely.prepare(g)
B=[P([b['p'][0]]) for b in L['buildings']]; BT=STRtree(B); X0,Z0,X1,Z1=L['area']
F=json.load(open(sys.argv[1].replace('layout2','fit'))); MONU=unary_union([Polygon(f['cut']).buffer(30) for f in F.values()]).union(Point(-94,281).buffer(75)); shapely.prepare(MONU)
VAL={'mahalla':1.0,'shed':.4,'shop':.7,'russian':1.1,'flats':3.0,'public':4.0,'hotel':6.0,'sacred':99}
# kind: half width, depth in front of the middle, depth behind, wanted place
W=[('bank',13.6,14,12,(-330,60)),('dealer',16,16,16,(120,-60)),('police',12,14,12,(-60,-90)),('hospital',16,18,16,(-560,120)),('home',15.5,11.5,8,(-420,300)),('podyezd',11.5,11.5,8.5,(-420,330)),('shop',8.8,9,7,(-250,350)),('cafe',8.8,9,7,(150,330)),('restaurant',8.8,9,7,(560,-170)),('clothes',8.8,9,7,(300,-20)),('gas',15,13,13,(-760,420)),('gas2',15,13,13,(900,250))]
edges=[]
for r in L['roads']:
    if r['kind'] not in('primary','secondary','tertiary','residential','unclassified'): continue
    l=LineString(r['p']); q=4.0
    while q<l.length-4:
        a=l.interpolate(q-2); b=l.interpolate(q+2); d=math.hypot(b.x-a.x,b.y-a.y)
        if d>3.9: edges.append(((a.x+b.x)/2,(a.y+b.y)/2,(b.x-a.x)/d,(b.y-a.y)/d,r['w'],r['kind'],r['id']))
        q+=4
print(len(edges),'places'); taken=[]; out=[]
KO={'bank':('primary','secondary'),'dealer':('primary','secondary','tertiary'),'gas':('primary','secondary','tertiary'),'gas2':('primary','secondary','tertiary')}
for n,hw,df,db,(wx,wz) in W:
    best=None; R=420
    for ex,ez,dx,dz,w,kind,rid in edges:
        D=math.hypot(ex-wx,ez-wz)
        if D>R or n in KO and kind not in KO[n]: continue
        for s in(-1,1):
            fx,fz=-dz*s,dx*s                      # from the street into the lot
            for off in(2.2,3.4,5.0):
                o=w/2+off; cx,cz=ex+fx*(o+df),ez+fz*(o+df); q=Polygon([(cx+dx*a+fx*b,cz+dz*a+fz*b) for a,b in((-hw,-df),(hw,-df),(hw,db),(-hw,db))])
                if not(X0+30<cx<X1-30 and Z0+30<cz<Z1-30): continue
                if car.intersects(q) or MONU.intersects(q) or any(q.distance(t)<6 for t in taken): continue
                cost=D/60+q.intersection(water).area*.5+q.intersection(ped).area*.03+q.intersection(srv).area*.02+q.intersection(walk).area*.004+q.intersection(green).area*.004
                if cost>(best[0] if best else 1e9): continue
                for i in BT.query(q,predicate='intersects'): cost+=VAL[L['buildings'][int(i)]['st']]*(.8+B[int(i)].area/220)*L['buildings'][int(i)]['lv']
                hh=[h(cx+dx*a+fx*b,cz+dz*a+fz*b) for a in(-hw,0,hw) for b in(-df,db)]; cost+=max(0,max(hh)-min(hh)-.5)*2.5+(o-w/2)*.15
                if best is None or cost<best[0]: best=(cost,cx,cz,math.atan2(-fx,-fz),q,rid,max(hh)-min(hh),len(BT.query(q,predicate='intersects')),(ex+dx*0,ez+dz*0),(ex+fx*w/4,ez+fz*w/4),kind)
    if not best: print('NO PLACE',n); continue
    c,cx,cz,yaw,q,rid,dh,nb,mid,lane,kind=best; taken.append(q); out.append({'kind':n,'x':round(cx,2),'z':round(cz,2),'yaw':round(yaw,5),'p':[[round(a,2),round(b,2)] for a,b in q.exterior.coords[:-1]],'df':df,'db':db,'hw':hw,'road':rid,'lane':[round(v,2) for v in lane],'gone':[L['buildings'][int(i)]['id'] for i in BT.query(q.buffer(.4),predicate='intersects')]})
    print(n,'cost',round(c,1),'at',round(cx),round(cz),'yaw',round(math.degrees(yaw)),'slope',round(dh,2),'houses out',nb,kind)
json.dump(out,open(sys.argv[2],'w'))
