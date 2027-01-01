# raw.pkl -> plan.pkl: the streets with their widths, the ground's pieces and every house outside what is built by hand
import sys,pickle,math,re,collections,numpy as np,shapely,time
from shapely.geometry import Polygon,LineString,Point,box,MultiPolygon,MultiLineString
from shapely.ops import unary_union,split as cut_by
from shapely import STRtree
T0=time.time(); D=pickle.load(open(sys.argv[1],'rb')); CITY=D['city']; ZONE=D['zone']; net=D['net']; rng=np.random.default_rng(417)
def say(*a): print('%4.0f'%(time.time()-T0),*a,flush=True)
NEW=ZONE.difference(CITY); SPUR=D['spur']
# ---- streets: as wide as the city's own where they come out of it
E=[e for e in net['edges'] if not e['s']]; el=[LineString(np.array(e['p']).reshape(-1,2)) for e in E]; et=STRtree(el)
byname=collections.defaultdict(list)
for e,l in zip(E,el):
    if e['n']: byname[e['n']].append((l.length,e['w']))
med={n:float(np.median(np.repeat([w for _,w in v],[max(1,int(l/20)) for l,_ in v]))) for n,v in byname.items()}
def norm(s): return re.sub(r"[’‘ʻʼ`]","'",s).lower().replace(" street","").replace(" ko'chasi","").strip()
medn={norm(k):v for k,v in med.items()}; names={norm(k):k for k in med}
RANK={'motorway':6,'trunk':6,'primary':5,'secondary':4,'tertiary':3,'unclassified':2,'residential':1,'living_street':1,'road':1,'service':0,'track':0}
ST=[]
for s in D['S']:
    l=LineString(s['p']);
    if not l.intersects(NEW): continue
    k=RANK[s['h'].replace('_link','')]; w=s['w']; lk=s['h'].endswith('_link')
    if s['n'] and norm(s['n']) in medn and not lk: w=medn[norm(s['n'])]
    elif l.intersects(CITY) and not lk:
        q=l.intersection(CITY.buffer(-1)); cand=[]
        if not q.is_empty:
            pt=q.interpolate(0.5,normalized=True) if q.geom_type=='LineString' else q.representative_point(); i=et.nearest(pt)
            if el[i].distance(pt)<3: w=E[i]['w']
    if k==0 and not(s['n']): w=min(w,4.4)
    ST.append(dict(s,l=l,w=float(w),k=k,name=names.get(norm(s['n']),s['n']),lk=lk))
# the way to Shirin is a road of its own (Motrid street): what runs along it is left out
spb=SPUR.buffer(12)
ST=[s for s in ST if s['l'].intersection(spb).length<0.6*s['l'].length]
say('streets',len(ST),'km',round(sum(s['l'].intersection(NEW).length for s in ST)/1000,1))
def out(g): return g.intersection(NEW)
def strip(sel,grow): return unary_union([s['l'].buffer(s['w']/2+grow(s),cap_style='flat' if s['l'].length>12 else 'round',join_style='round',quad_segs=4) for s in sel]+[Point(p).buffer(s['w']/2+grow(s),quad_segs=5) for s in sel for p in (s['p'][0],s['p'][-1])])
MAJ=[s for s in ST if s['k']>=3]; MIN=[s for s in ST if s['k']<3]
A=strip(ST,lambda s:0); A=A.buffer(3.2,quad_segs=3).buffer(-3.2,quad_segs=3)                      # (corners are rounded where streets meet)
# the test ground: an empty lot by the street nearest to the town that has room for it, and the way in from the street
LOT=dict(at=(-1279.62,-296.0),way=(-1.0,-0.03)); lo=np.array(LOT['at']); ln=np.array(LOT['way']); ln=ln/np.hypot(*ln); lt=np.array([-ln[1],ln[0]])
rect=lambda a,b,c: Polygon([lo-lt*a+ln*b,lo+lt*a+ln*b,lo+lt*a+ln*c,lo-lt*a+ln*c])
LOT['yard']=rect(46,-1.5,70); LOT['slab']=rect(42,.1,65.9); LOT['way']=(float(ln[0]),float(ln[1])); A=A.union(rect(6.6,-14,.15))
spw=max(6.2,0)
SPD=SPUR.buffer(12.2,cap_style='flat')                                                              # the road to Shirin with its verges
P=strip(MAJ,lambda s:2.6 if s['w']>=9 else 1.9).buffer(1.5,quad_segs=2).buffer(-1.5,quad_segs=2).difference(A)
K=strip([s for s in MIN if s['k']>=1],lambda s:1.15).difference(A).difference(P)                      # the trodden strip before the walls of a small street
A,P,K=[out(q).difference(SPD) for q in(A,P,K)]
P=MultiPolygon([q for q in getattr(P,'geoms',[P]) if q.geom_type=='Polygon' and q.area>3]); K=MultiPolygon([q for q in getattr(K,'geoms',[K]) if q.geom_type=='Polygon' and q.area>2])
say('asphalt',round(A.area),'pavement',round(P.area),'strip',round(K.area))
RAIL=unary_union([r for r in D['rail']]).intersection(NEW); RB=RAIL.buffer(2.3,cap_style='flat') if not RAIL.is_empty else RAIL
WAT=unary_union([w for w in D['water'] if w.intersects(NEW)]).intersection(NEW)
# ---- houses
road=unary_union([LOT['yard'],strip(MIN,lambda s:0.75 if s['k'] else 0.3),strip(MAJ,lambda s:1.5),SPUR.buffer(14),RB.buffer(3),WAT.buffer(1.0)]); shapely.prepare(road)
pol=[];tag=[]
for i,(g,t) in D['build'].items():
    if g.intersects(NEW): pol.append(g); tag.append(t)
tr=STRtree(pol); ms=[g for g in D['ms'] if g.intersects(NEW)]
q=tr.query(ms,predicate='intersects'); ov=np.zeros(len(ms))
if q.shape[1]: np.add.at(ov,q[0],shapely.area(shapely.intersection(np.array(ms,object)[q[0]],np.array(pol,object)[q[1]])))
keep=[g for g,o in zip(ms,ov) if o<0.25*g.area]; pol+=keep; tag+=[{} for _ in keep]
say('footprints: map',len(tag)-len(keep),'pictures from above',len(keep))
cb=CITY.buffer(0.4); arr=np.array(pol,object); ok=~shapely.within(arr,cb); arr=arr[ok]; tag=[t for t,o in zip(tag,ok) if o]
NB=road.union(cb) if False else None
a2=shapely.difference(arr,cb); rt=STRtree(list(getattr(road,'geoms',[road]))); rp=np.array(list(getattr(road,'geoms',[road])),object)
q=rt.query(a2,predicate='intersects')
for i,j in q.T: a2[i]=a2[i].difference(rp[j])
# the new blocks of flats which no map has yet (towers.py); what stood on their ground is gone
from towers import TOWERS
TW=[(n,Polygon(c)) for n,c in TOWERS if Polygon(c).intersection(NEW).area>.9*Polygon(c).area]; near=unary_union([g.buffer(14) for _,g in TW]); site=unary_union([g.buffer(5) for _,g in TW])
for i,g in enumerate(a2):
    if g is not None and g.intersects(site): a2[i]=Polygon() if g.intersection(near).area>.25*g.area else g.difference(site)
H=[]
def box_of(g):
    m=g.minimum_rotated_rectangle
    if m.geom_type!='Polygon': return None
    c=np.array(m.exterior.coords)[:4]; e=[c[1]-c[0],c[2]-c[1]]; n=[np.hypot(*v) for v in e]
    if min(n)<.1: return None
    i=int(n[1]>n[0]); u=e[i]/n[i]; return c.mean(0),u,n[i],n[1-i],g.area/(n[0]*n[1])
def pieces(g,want,out,depth=0):
    b=box_of(g)
    if b is None or g.area<12: return
    c,u,L,W,f=b
    if depth>6 or (g.area<want and (f>0.80 or g.area<45)): out.append(g); return
    best=None; n=np.array([-u[1],u[0]])
    for d,ln,ot in((u,L,n),(n,W,u)):
        if ln<11: continue
        for t in((.5,.38,.62,.28,.72) if f<0.85 else (.5,)):
            m=c+d*ln*(t-.5); s=cut_by(g,LineString([m-ot*200,m+ot*200])) if True else None
            gs=[q for q in s.geoms if q.area>10]
            if len(gs)<2: continue
            v=sum(q.area*min(1,(box_of(q) or [0]*5)[4]) for q in gs)/g.area-(0.06 if d is n else 0)-abs(t-.5)*.1
            if best is None or v>best[0]: best=(v,gs)
    if best is None: out.append(g); return
    for q in best[1]: pieces(q,want,out,depth+1)
PUB={'school','kindergarten','hospital','university','college','public','civic','government','mosque','church','hotel','commercial','retail','office','industrial','warehouse','train_station','dormitory','apartments','supermarket','stadium','sports_hall','hangar','manufacture','clinic'}
for g,t in zip(a2,tag):
    for g1 in getattr(g,'geoms',[g]):
        if g1.geom_type!='Polygon' or g1.area<14: continue
        g1=Polygon(g1.exterior,[h for h in g1.interiors if Polygon(h).area>25]).simplify(0.45)
        b=box_of(g1)
        if b is None or b[3]<2.4: continue
        kind=t.get('building','yes'); lv=0
        try: lv=int(float(t.get('building:levels','0').split(';')[0].split('-')[0]))
        except ValueError: pass
        big=kind in PUB or lv>=3 or (g1.area>330 and b[4]>0.88) or (g1.area>700 and b[4]>0.75)
        if big or g1.area<165: H.append(dict(g=g1,lv=lv,kind=kind,name=t.get('name',''),big=big,lot=len(H)))
        else:
            o=[]; pieces(g1,float(rng.uniform(110,190)),o); lot=len(H)
            for q in o:
                q=q.simplify(0.3)
                if q.geom_type=='Polygon' and q.area>14: H.append(dict(g=q,lv=lv,kind=kind,name='',big=False,lot=lot))
for n,g in TW: H.append(dict(g=g.difference(cb),lv=n,kind='apartments',name='',big=True,lot=len(H)))
say('houses',len(H),'big',sum(h['big'] for h in H),'with storeys',sum(h['lv']>0 for h in H)); ar=np.array([h['g'].area for h in H]); print(np.percentile(ar,[5,25,50,75,95,99]).round(), 'corners',np.mean([len(h['g'].exterior.coords)-1 for h in H]).round(1))
pickle.dump(dict(ST=ST,A=A,P=P,K=K,RAIL=RAIL,RB=RB,WAT=WAT,GREEN=[(g.intersection(NEW),k) for g,k in D['green'] if g.intersects(NEW)],H=H,NEW=NEW,CITY=CITY,ZONE=ZONE,SPUR=SPUR,SPD=SPD,net=net,LOT=LOT),open(sys.argv[2],'wb')); say('done')
