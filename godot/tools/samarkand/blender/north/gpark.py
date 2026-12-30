# more cars at the kerb, where Samarkand's streets have them: rows along the busy streets, some in the lanes between houses, the car parks filled.
# Only where no lane of the traffic, crossing, stop, tree, lamp or gate is in the way. usage: gpark.py layout2.json full.pkl net.json(in) net.json(out)
import sys,json,math,random,pickle,collections,numpy as np,shapely
from shapely.geometry import Polygon,LineString,Point
from shapely.ops import unary_union
from shapely.strtree import STRtree
L=json.load(open(sys.argv[1])); D=pickle.load(open(sys.argv[2],'rb')); N=json.load(open(sys.argv[3])); R=random.Random(12)
base=N.get('park0') or N['park']; N['park0']=base
def lanes(e):
    p=np.array(e['p'],float).reshape(-1,2); t=np.gradient(p,axis=0) if len(p)>1 else np.zeros_like(p); t/=np.maximum(np.linalg.norm(t,axis=1,keepdims=True),1e-6); return [LineString(p+np.stack([-t[:,1],t[:,0]],1)*o) for o in e['lo']]
LN=[l for e in N['edges'] if len(e['p'])>=4 for l in lanes(e)]; LNT=STRtree(LN); LSV=[l for e in N['edges'] if e['s'] and len(e['p'])>=4 for l in lanes(e)]
BP=[Polygon(b['p'][0]).buffer(0) for b in L['buildings']]; BT=STRtree(BP); TR=STRtree([Point(t[0],t[2]) for t in D['trees'] if t[3]!=7]); LA=STRtree([Point(a[0],a[2]) for k in('lamps','sign','sig','board') for a in D[k]]); CX=STRtree([Point(c) for c in L['crossings']]+[Point((z[0]+z[2])/2,(z[1]+z[3])/2) for z in N['zebras']]); ST=STRtree([Point(s[0],s[2]) for s in N['stops']]); JC=[(Point(c[0],c[1]),c[2]) for c in N['cross'] if c[3]>2]; JT=STRtree([p for p,_ in JC]); LOT=unary_union([Polygon(l['p']).buffer(9) for l in D['lots']]); shapely.prepare(LOT)
C=unary_union([Polygon(a[0],a[1:]).buffer(0) for a in L['carriage']]); shapely.prepare(C); RD=[(LineString(r['p']),r) for r in L['roads'] if r['kind'] not in('service','living_street') and len(r['p'])>1]; RDT=STRtree([a for a,_ in RD])
def carbox(x,z,y,g=0.0,hl=2.35,hw=.92): fx,fz=math.sin(y),math.cos(y); hl+=g; hw+=g; return Polygon([(x+fx*u+fz*v,z+fz*u-fx*v) for u,v in((-hl,-hw),(hl,-hw),(hl,hw),(-hl,hw))])
OUT=[tuple(p[:3]) for p in base]; GR=collections.defaultdict(list)
def put(p): GR[(int(p[0]//8),int(p[1]//8))].append(p)
for p in OUT: put(p)
def clash(x,z,y):
    b=carbox(x,z,y,.30)
    return any(b.intersects(carbox(*q)) for i in(-1,0,1) for j in(-1,0,1) for q in GR[(int(x//8)+i,int(z//8)+j)])
def ok(x,z,y,road=True):
    p=Point(x,z)
    if clash(x,z,y): return False
    b=carbox(x,z,y)
    if len(BT.query(b.buffer(.25),predicate='intersects')) or len(TR.query(b.buffer(.25),predicate='intersects')) or len(LA.query(b.buffer(.2),predicate='intersects')) or LOT.intersects(b): return False
    if len(LNT.query(b.buffer(1.12 if road else 1.0),predicate='intersects')): return False
    if road and (len(CX.query(p.buffer(7.5),predicate='intersects')) or len(ST.query(p.buffer(17),predicate='intersects'))): return False
    if road and any(p.distance(JC[int(k)][0])<(25 if JC[int(k)][1] else 13) for k in JT.query(p.buffer(25),predicate='intersects')): return False
    return True
BUSY={'Amir Temur':.80,'Jomiy':.75,'Qoshg':.72,'zbekiston':.72,'Orzu Maxmudov':.70,'Bobur':.55,'Firdavsiy':.72,'Shohruh':.55,'Navoiy':.6,'Mironshox':.5,'Boyqaro':.45,'Buxoriy':.40,'Registon':.42,'Suzangaron':.4,'zangaron':.4,'Bibi':.35,'Panjakent':.30,'Daxbet':.25,'Ulug':.12,'stonsaroy':.10,'Universitet':0.0}
import os; STRIP=os.environ.get('STRIP'); BUSY.update({'Kurchatov':.62,'Gagarin':.45,'Shota':.35,'Laxutiy':.35,'Alisher Navoiy':.40,'Ekskavator':.25,'Ogaxiy':.25}) if STRIP else None
stat=collections.Counter()
for l,r in RD:
    d=next((v for k,v in BUSY.items() if k in r['name']),.30 if r['kind'] in('secondary','tertiary','primary') else .20)
    if d<=0 or l.length<30: continue
    if STRIP and (r['kind']=='primary' and any(q in r['name'] for q in('Rudakiy','Ibn Sino','stonsaroy')) or r['name'] in('',None)): continue      # the station road keeps its own
    w=r['w']; o=w/2+(.18 if w<7.5 else -.50 if w<8.5 else -.90)
    for sd in((1,-1) if not r['one'] else (1,)):
        q=R.uniform(3,9); run=0
        while q<l.length-3:
            if run<=0:      # rows of a few cars, then a gap
                if R.random()>d: q+=R.uniform(6,16); continue
                run=R.randint(1,3+int(9*d))
            a=l.interpolate(max(0,q-1)); b=l.interpolate(min(l.length,q+1)); n=math.hypot(b.x-a.x,b.y-a.y) or 1; ux,uz=(b.x-a.x)/n,(b.y-a.y)/n; c=l.interpolate(q); x,z=c.x-uz*o*sd,c.y+ux*o*sd; y=math.atan2(ux*sd,uz*sd)+R.gauss(0,.018)+(math.pi if R.random()<.10 else 0); x+=R.gauss(0,.05); z+=R.gauss(0,.05)
            if ok(x,z,y): OUT.append((round(x,2),round(z,2),round(math.atan2(math.sin(y),math.cos(y)),3))); put(OUT[-1]); stat[r['name'] or r['kind']]+=1; run-=1; q+=5.75+abs(R.gauss(0,.45))
            else: run-=.5; q+=2.0
# the car parks: rows of stalls across the longer side
for pk in L['parking']:
    P=Polygon(pk[0],pk[1:]).buffer(0)
    if P.geom_type!='Polygon' or P.area<(34 if STRIP else 120) or P.area>20000: continue
    m=np.array(P.minimum_rotated_rectangle.exterior.coords)[:4]; e0,e1=m[1]-m[0],m[2]-m[1]
    if np.hypot(*e0)<np.hypot(*e1): m=np.roll(m,-1,0); e0,e1=m[1]-m[0],m[2]-m[1]
    a,b=np.hypot(*e0),np.hypot(*e1); u,v=e0/a,e1/b; rows=[]; q=2.7
    while q<b-2.2: rows.append(q); q+=5.2 if len(rows)%2==0 else 11.2
    I=P.buffer(-.3); shapely.prepare(I); fill=R.uniform(.5,.85) if STRIP else R.uniform(.35,.7)
    for k,q in enumerate(rows):
        s=1.5
        while s<a-1.4:
            if R.random()<fill:
                p=m[0]+u*s+v*q; y=math.atan2(v[0],v[1])+(0 if k%2==0 else math.pi)+(math.pi if R.random()<.3 else 0)+R.gauss(0,.02)
                if I.contains(carbox(p[0],p[1],y)) and ok(p[0],p[1],y,False): OUT.append((round(float(p[0]),2),round(float(p[1]),2),round(math.atan2(math.sin(y),math.cos(y)),3))); put(OUT[-1]); stat['parking']+=1
            s+=2.65
a=N['area']; OUT=[p for p in OUT if a[0]+4<p[0]<a[2]-4 and a[1]+4<p[1]<a[3]-4]      # not beyond the closed streets: there is no ground for the player
N['park']=[list(p) for p in OUT]; json.dump(N,open(sys.argv[4],'w')); print(len(base),'->',len(OUT)); print(stat.most_common(24))
