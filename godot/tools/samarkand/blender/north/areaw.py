# the corridor to the station: which land it takes, and the few links that let traffic turn round where the map goes on
# areaw.py map_w.json -> out/area.json, out/map.json
import json,math,numpy as np,sys
from shapely.geometry import LineString,Polygon,Point,box,mapping
from shapely.ops import unary_union,linemerge
S='/tmp/claude-0/s/512271166213/scratchpad/sam4/'; d=json.load(open(S+'out/map_w.json')); N=d['nodes']; W=d['ways']
P=lambda k:[tuple(N[str(i)]) for i in W[k][0] if str(i) in N]
rud=unary_union([LineString(P(k)) for k,(r,t) in W.items() if t.get('name','').startswith('Rudakiy') and t.get('highway')=='primary' and max(q[0] for q in P(k))<-120])
A=[box(-318,-1960,-58,-980)]                                            # Bo'stonsaroy, from the city's border north
A.append(rud.intersection(box(-3190,-3400,-120,-1700)).buffer(112,quad_segs=6))
A.append(box(-330,-2010,12,-1740))                                      # the crossing with Rudakiy
A.append(Point(-2228,-2866).buffer(205,quad_segs=10))                   # the crossing with Gagarin
A.append(Polygon([(-3330,-3180),(-3000,-3130),(-2900,-3380),(-2925,-3720),(-3330,-3720)]))      # the square and the station
a=unary_union(A).buffer(-14,quad_segs=4).buffer(28,quad_segs=4).buffer(-14,quad_segs=4)
a=a.difference(box(-4000,-980,1000,1000)).difference(box(12,-3000,900,0)).simplify(2.0); a=max(a.geoms,key=lambda g:g.area) if a.geom_type!='Polygon' else a
OLD=Polygon(a.exterior)                                                 # (the way to the station as it was: not a corner of it moves)
# the streets that join it: Kurchatov street from the town, Alisher Navoiy, Gagarin, Shota Rustaveli, Laxutiy
def st(*ks): return unary_union([LineString(P(k)) for k in ks])
NEW=[st('110296394','110296438','110296359','120498546','120498544','120498545').buffer(84,quad_segs=6),
     st('309163180','309163182','67551126','665441323').buffer(80,quad_segs=6),
     st('136894990','143605478').intersection(box(-2700,-2900,-2000,-1690)).buffer(80,cap_style=2),
     st('199960184').buffer(66,quad_segs=6),st('146849105','1320461657','1320461656','1320461655').buffer(66,quad_segs=6)]
n=unary_union(NEW).intersection(box(-4000,-4000,-600,-980)); n=n.difference(box(-1201,-1080,-600,-900)).union(box(-1200,-1100,-1062,-980)) if False else n
u=OLD.union(n.buffer(14,quad_segs=4).buffer(-14,quad_segs=4)).buffer(12,join_style=2).buffer(-12,join_style=2).difference(box(-4000,-980,1000,1000))
u=u.union(OLD); u=max(u.geoms,key=lambda g:g.area) if u.geom_type!='Polygon' else u
H=[h for h in u.interiors if Polygon(h).area>26000]; u=Polygon(u.exterior,H)
add=u.difference(OLD).simplify(1.5); a=unary_union([OLD,add.buffer(.05)]); a=max(a.geoms,key=lambda g:g.area) if a.geom_type!='Polygon' else a
a=Polygon(a.exterior,[h for h in a.interiors if Polygon(h).area>20000]).difference(box(-4000,-980,1000,1000)); a=max(a.geoms,key=lambda g:g.area) if a.geom_type!='Polygon' else a
a=a.difference(box(-1500,-1045,-1199,-900)); a=max(a.geoms,key=lambda g:g.area) if a.geom_type!='Polygon' else a
import shapely
a=shapely.set_precision(a.buffer(.02).buffer(-.02),.01); a=max(a.geoms,key=lambda g:g.area) if a.geom_type!='Polygon' else a; print('valid',a.is_valid,'lost of the old',round(OLD.difference(a).area,1))
print('area km2',round(OLD.area/1e6,3),'->',round(a.area/1e6,3),'bounds',[round(v) for v in a.bounds],len(a.exterior.coords),'pockets',[(round(Polygon(h).area/1e4,1),round(Polygon(h).centroid.x),round(Polygon(h).centroid.y)) for h in a.interiors])
# links that turn traffic round at the closed ends: from the end of one carriageway to the start of the other
nid=9900000001; wid=9900000001
def cut(k,inside,keep_first):
    """a way shortened to what lies inside; -> the id of its new end"""
    global nid
    r,t=W[k]; ids=[i for i in r if str(i) in N]; p=[Point(N[str(i)]) for i in ids]
    q=[inside(*N[str(i)]) for i in ids]; seq=range(len(ids)) if keep_first else range(len(ids)-1,-1,-1); out=[]; last=None
    for i in seq:
        if not q[i]:
            a0=np.array(N[str(ids[last])]); b0=np.array(N[str(ids[i])]); lo,hi=0,1
            for _ in range(24):
                m=(lo+hi)/2; lo,hi=(m,hi) if inside(*(a0+(b0-a0)*m)) else (lo,m)
            c=a0+(b0-a0)*lo; N[str(nid)]=[float(c[0]),float(c[1])]; out.append(nid); nid+=1; break
        out.append(ids[i]); last=i
    W[k][0]=out if keep_first else out[::-1]; return W[k][0][-1 if keep_first else 0]
def link(a,b,bulge,w=1):
    """a round from node a (arriving) to node b (leaving), bulging away"""
    global nid,wid
    A_=np.array(N[str(a)]); B_=np.array(N[str(b)]); m=(A_+B_)/2; r=np.linalg.norm(A_-B_)/2; o=np.array(bulge,float); o/=np.linalg.norm(o); ids=[a]
    for i in range(1,8):
        t=math.pi*i/8; q=m+(A_-m)*math.cos(t)+o*max(r,6.5)*math.sin(t); N[str(nid)]=[float(q[0]),float(q[1])]; ids.append(nid); nid+=1
    ids.append(b); W[str(wid)]=[ids,{'highway':'primary_link','oneway':'yes','lanes':'1','turnback':'yes'}]; wid+=1
# Rudakiy's east arm: it ends in front of the mountain
e=cut('1019644091',lambda x,z:x<-14,True); f=cut('1019644090',lambda x,z:x<-14,False); link(e,f,(1,0))
for k in('1204801859','1204801857'):                                     # the side lanes: only as far as the turn
    r,t=W[k]
cut('1204801859',lambda x,z:x<-8,True); cut('1204801857',lambda x,z:x<-8,False)
# Ibn Sino's north arm
g=lambda x,z:z>-1948
e=cut('1293683460',g,True); f=cut('684258241',g,False); link(e,f,(0,-1))
# Gagarin, south arm and north arm
def far(x,z,s): return True
c0=(-2228,-2866)
s=lambda x,z:math.hypot(x-c0[0],z-c0[1])<178
def part(k,inside,keep_first):
    """a way cut in two where it leaves: near the underpass it stays what it was, further on it is a way of its own; -> its id"""
    global wid
    r,t=list(W[k][0]),W[k][1]; e=cut(k,inside,keep_first); W[k][1]=dict(t); q=[n for n in W[k][0] if n!=e]; i=r.index(q[-1] if keep_first else q[0]); W[str(wid)]=[[e]+r[i+1:] if keep_first else r[:i]+[e],dict(t,lanes='2')]; wid+=1; return str(wid-1)
so=lambda x,z:z<-1712; g1=part('136894990',s,True); g2=part('143605478',s,False)
e=cut(g1,so,True); f=cut(g2,so,False); link(e,f,(0,1))      # Gagarin street goes on to Alisher Navoiy's
e=cut('110296433',s,False); h=cut('110296374',s,True); link(h,e,(.47,-.88))
sn=lambda x,z:z>-2860 or s(x,z)                                        # its side lanes: to the closed end in the north, their whole way in the south
for k in('1112465957','1502179020'): cut(k,sn,True)
for k in('1112465958','1502179021'): cut(k,sn,False)
json.dump(d,open(S+'out/map.json','w')); json.dump({'area':[[round(x,2),round(z,2)] for x,z in a.exterior.coords[:-1]],'holes':[[[round(x,2),round(z,2)] for x,z in h.coords[:-1]] for h in a.interiors],'bounds':[round(v) for v in a.bounds]},open(S+'out/area.json','w'))
