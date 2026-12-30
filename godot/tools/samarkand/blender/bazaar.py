# bazaar.py LAYOUT.json FULL.pkl OUT.json picture.png : rows of stalls on the free ground of Siyob bazaar, between its hall, the meat hall and the bread hall
import json,pickle,sys,math,numpy as np,shapely
from shapely.geometry import Polygon,box,LineString
from shapely.ops import unary_union
from shapely import affinity
L=json.load(open(sys.argv[1])); D=pickle.load(open(sys.argv[2],'rb')); Z=box(1148,-968,1312,-903); P=lambda k:[q for q in (Polygon(q[0],q[1:]).buffer(0) for q in L.get(k,[])) if q.intersects(Z)]
W=np.asarray(D['walls'],float); m=(np.minimum(W[:,0],W[:,2])<1320)&(np.maximum(W[:,0],W[:,2])>1140)&(np.minimum(W[:,1],W[:,3])<-895)&(np.maximum(W[:,1],W[:,3])>-975); wl=unary_union([LineString([(a[0],a[1]),(a[2],a[3])]) for a in W[m]])
from shapely.ops import polygonize
hs=unary_union([Polygon(b['p'][0]).buffer(0) for b in L['buildings'] if Polygon(b['p'][0]).intersects(Z)]+[g for g in polygonize(unary_union([LineString([(round(a[0],2),round(a[1],2)),(round(a[2],2),round(a[3],2))]).buffer(.03) for a in W[m]]).boundary) if g.area>4])
road=unary_union(P('carriage')+P('service')+P('parking')).buffer(1.2); ped=unary_union([q for k in('ped','walk') for q in P(k)]); free=Z.difference(hs.buffer(1.8)).difference(wl.buffer(1.3)).difference(road)
tr=[(t[0],t[2]) for t in D['trees'] if Z.contains(shapely.Point(t[0],t[2]))]; free=free.difference(unary_union([shapely.Point(t).buffer(1.2) for t in tr])) if tr else free
hall=max((Polygon(b['p'][0]) for b in L['buildings'] if b['id']==235763894),key=lambda p:p.area); e=max(zip(hall.exterior.coords,hall.exterior.coords[1:]),key=lambda e:math.dist(*e)); th=math.atan2(e[1][1]-e[0][1],e[1][0]-e[0][0])
if math.cos(th)<0: th+=math.pi
u=(math.cos(th),math.sin(th)); v=(-u[1],u[0]); c=(1230,-936); F=D['flat']; gv=np.concatenate([np.asarray(F[k][0]) for k in('yard','ped','walk','lane','service') if k in F]); gv=gv[(gv[:,0]>1140)&(gv[:,0]<1320)&(gv[:,2]>-975)&(gv[:,2]<-895)]; from scipy.interpolate import griddata
hy=lambda x,z:float(griddata(gv[:,[0,2]],gv[:,1],(x,z),'linear'))
o=[]; used=[]
for r in range(-6,8):      # pairs of rows, back to back; a way of three metres between the pairs
    for side in(-1,1):
        q=r*8.6+side*1.35; k=0
        for i in range(-26,27):
            t=i*3.35; x,z=c[0]+u[0]*t+v[0]*q,c[1]+u[1]*t+v[1]*q; b=affinity.translate(affinity.rotate(box(-1.6,-1.25,1.6,1.45),math.degrees(th)+(0 if side>0 else 180),origin=(0,0)),x,z)
            if (i%9)==4 or not free.contains(b) or ped.intersection(b).area>.08*b.area: continue
            y=hy(x,z)
            if not math.isfinite(y): continue
            o.append([round(x,3),round(y,3),round(z,3),round(th+(0 if side>0 else math.pi),4),1.0]); used.append(b)
json.dump(o,open(sys.argv[3],'w')); print('free',round(free.area),'stalls',len(o))
from PIL import Image,ImageDraw
k=6; im=Image.new('RGB',(164*k,65*k),(214,200,150)); d=ImageDraw.Draw(im); T=lambda q:[((x-1148)*k,(z+968)*k) for x,z in q.exterior.coords]
G=lambda g:[p for p in (g.geoms if hasattr(g,'geoms') else [g]) if p.geom_type=='Polygon']
for g,co in((ped,(196,176,196)),(road.buffer(-1.2),(80,80,84)),(hs,(140,80,50)),(unary_union(used),(40,90,160))):
    for p in G(g): d.polygon(T(p),fill=co)
for a in W[m]: d.line([((a[0]-1148)*k,(a[1]+968)*k),((a[2]-1148)*k,(a[3]+968)*k)],fill=(60,30,10),width=2)
for t in tr: d.ellipse([(t[0]-1149)*k,(t[1]+967)*k,(t[0]-1147)*k,(t[1]+969)*k],fill=(20,120,30))
im.save(sys.argv[4])
