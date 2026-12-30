# trees where they really stand: tops found in the measured map of canopy heights (Meta / WRI, CC BY 4.0). The boulevard keeps its planes.
# also: the open ground inside parks becomes lawn, and parks and schools get an iron fence on a low wall
# usage: treesat.py OUTDIR parks.json infill.json picture.jpg "x0,z0,x1,z1"
import sys,json,math,pickle,os,random,collections,numpy as np,shapely
from shapely.geometry import Polygon,LineString,Point
from shapely.ops import unary_union
from shapely.strtree import STRtree
from scipy import ndimage as nd
S='/tmp/claude-0/s/512271166213/scratchpad/'; D_=sys.argv[1]; PK=json.load(open(sys.argv[2])); INF=json.load(open(sys.argv[3])); L=json.load(open(D_+'/layout2.json')); D=pickle.load(open(D_+'/full.pkl','rb')); X0,Z0,X1,Z1=L['area']; RN=random.Random(5)
if 'trees_v138' not in D: D['trees_v138']=D['trees']; D['tyaw_v138']=D['tyaw']
OLD=D['trees_v138']; OY=D['tyaw_v138']; G=L['land']; H=np.array(G['h']); ST=G['step']
def hg(x,z): u=(x-G['x0'])/ST; v=(z-G['z0'])/ST; i=min(max(int(u),0),H.shape[1]-2); j=min(max(int(v),0),H.shape[0]-2); a,b=u-i,v-j; return float(H[j,i]+(H[j,i+1]-H[j,i])*a+(H[j+1,i]-H[j,i])*b if a+b<1 else H[j+1,i+1]+(H[j+1,i]-H[j+1,i+1])*(1-a)+(H[j,i+1]-H[j+1,i+1])*(1-b))
# ---- the measured canopy on a metre grid of the town
q=np.load(S+'chm/chm.npz'); h=q['h'].astype(np.float32); t=q['t']; a_=6378137.; nx,nz=int(X1-X0),int(Z1-Z0); xs=X0+np.arange(nx)+.5; zs=Z0+np.arange(nz)+.5
ci=(np.radians(66.9660+xs/85707.86)*a_-t[2])/t[0]-.5; ri=(np.log(np.tan(np.pi/4+np.radians(39.6530-zs/110990)/2))*a_-t[5])/t[4]-.5
C=nd.map_coordinates(h,np.stack(np.broadcast_arrays(ri[:,None],ci[None])),order=1,mode='constant'); Cs=nd.gaussian_filter(C,.8)
def P(r): return Polygon(r[0],r[1:]).buffer(0)
road=unary_union([P(r) for k in('carriage','trambed') for r in L.get(k,[])]); serv=unary_union([P(r) for k in('service','parking') for r in L[k]]); foot=unary_union([P(r) for k in('walk','ped') for r in L[k]]); [shapely.prepare(g) for g in(road,serv,foot)]
BU=[P(b['p']) for b in L['buildings']]+[Polygon(b['p'][0]) for b in INF]; BT=STRtree(BU); LOT=[Polygon(l['p']) for l in json.load(open(D_+'/lots.json'))]; FIT=json.load(open(D_+'/fit.json')) if os.path.exists(D_+'/fit.json') else {}; CUT=[Polygon(f['cut']).buffer(0) for f in (FIT or {}).values() if f.get('cut')]; NO=unary_union([g.buffer(1.5) for g in LOT+CUT]) if LOT+CUT else Polygon(); shapely.prepare(NO); BND=box_=shapely.box(X0,Z0,X1,Z1)
AR=json.load(open(D_+'/area.json')) if os.path.exists(D_+'/area.json') else None; REG=Polygon(AR['area'],AR.get('holes',[])) if AR else BND; shapely.prepare(REG)
BLV=[r for r in L['roads'] if 'niversitet bulvari' in r['name'] or r.get('blv')]; BL=unary_union([LineString(r['p']).buffer(r['w']/2+16) for r in BLV]) if BLV else Polygon()
if BLV:      # the promenade between the two roads belongs to it
    ls=[LineString(r['p']) for r in BLV]; BL=BL.union(BL.buffer(14).buffer(-14))
RG=[r for r in L['roads'] if r['name'].startswith('Registon')]; TMC=(-94.0,281.0); KEEP=BL.union(Point(TMC).buffer(70)); RGK=unary_union([LineString(r['p']).buffer(r['w']/2+30) for r in RG]) if RG and Z0<0 and X0>-1300 else Polygon(); RGK=RGK.intersection(Point(TMC).buffer(420)); KEEP=KEEP.union(RGK); shapely.prepare(KEEP)
T=[];TY=[]; kept=collections.Counter()
MAIN=unary_union([LineString(r['p']).buffer(r['w']/2) for r in L['roads'] if r['kind'] in('primary','secondary','tertiary')]); shapely.prepare(MAIN)
green=unary_union([P(r) for r in L['green']]); shapely.prepare(green); LAWN=unary_union([Polygon(p).buffer(0) for p in PK['lawn'].values()]) if PK['lawn'] else Polygon(); shapely.prepare(LAWN)
hit=collections.Counter()
for tr,yw in zip(OLD,list(OY)+[None]*(len(OLD)-len(OY))):
    p=Point(tr[0],tr[2])
    if KEEP.contains(p) and not len(BT.query(p,predicate='within')): T.append(tr); TY.append(yw); kept[tr[3]]+=1
print('kept by the boulevard and the statue',dict(kept)); n0=len(T); OT=STRtree([Point(a[0],a[2]) for a in OLD if a[3]!=7]); OK_=[a[3] for a in OLD if a[3]!=7]
# ---- tops: local maxima, the taller the wider apart
mx=nd.maximum_filter(Cs,size=5); pk=np.argwhere((Cs==mx)&(Cs>=3.6)); pk=pk[np.argsort(-Cs[pk[:,0],pk[:,1]])]; cell=collections.defaultdict(list); found=0; drop=collections.Counter()
def near(x,z,r):
    i,j=int(x//8),int(z//8); return any((x-u)**2+(z-v)**2<(r+w)**2*.25*1.0 for a in(-1,0,1) for b in(-1,0,1) for u,v,w in cell[(i+a,j+b)])
for tr in T:
    if tr[3]!=7: cell[(int(tr[0]//8),int(tr[2]//8))].append((tr[0],tr[2],8.0))
for j,i in pk:
    x,z=X0+i+.5,Z0+j+.5; ht=float(Cs[j,i])*1.06; p=Point(x,z)
    if not REG.contains(p) or KEEP.contains(p) or NO.contains(p): continue
    found+=1
    # width of the crown: how far the canopy stays above half its height
    r=1.0
    while r<6.0:
        w=[Cs[min(nz-1,max(0,int(j+r*math.sin(k*.785)))),min(nx-1,max(0,int(i+r*math.cos(k*.785))))] for k in range(8)]
        if np.mean(np.array(w)>ht*.5)<.6: break
        r+=.75
    # the trunk stands beside the road, never in it, and never in a wall
    for _ in range(3):
        for g,d in((road,1.0),(serv,.7)):
            if g.distance(p)<d:
                bd=g.boundary; e=bd.interpolate(bd.project(p)); v=np.array([p.x-e.x,p.y-e.y]); n=np.hypot(*v)
                if g.contains(p): v=-v
                if n<1e-3: v=np.array([1.,0.]); n=1.
                p=Point(e.x+v[0]/n*(d+.15),e.y+v[1]/n*(d+.15))
        c=[int(k) for k in BT.query(p.buffer(1.0),predicate='intersects')]
        if c:
            b=BU[min(c,key=lambda k:BU[k].distance(p))]; e=b.exterior.interpolate(b.exterior.project(p)); v=np.array([e.x-p.x,e.y-p.y]) if b.contains(p) else np.array([p.x-e.x,p.y-e.y]); n=max(np.hypot(*v),1e-3); p=Point(e.x+v[0]/n*1.2,e.y+v[1]/n*1.2)
    if p.distance(Point(x,z))>4.5 or road.distance(p)<.9 or serv.distance(p)<.6 or len(BT.query(p.buffer(.8),predicate='intersects')) or KEEP.contains(p): drop['no room']+=1; continue
    fr=[int(k) for k in BT.query(p.buffer(3.2),predicate='intersects')]; dm=MAIN.distance(p)
    # a great crown right before a house front on a street keeps its place only where the map really shows it, and then slim
    sp=max(3.4,min(r*1.75,9.0))
    if near(p.x,p.y,sp): drop['same crown']+=1; continue
    if fr and dm<22 and ht<6.5: drop['before a front']+=1; continue
    cell[(int(p.x//8),int(p.y//8))].append((p.x,p.y,sp)); o=[int(k) for k in OT.query(p.buffer(9))]; k_=OK_[min(o,key=lambda a:OT.geometries[a].distance(p))] if o else None
    slim=ht/max(r*2,1)
    if ht>15: kd=0 if r>3.5 else 3
    elif ht>10: kd=3 if slim>3.0 else 0 if RN.random()<.35 else 1
    elif ht>6.5: kd=1 if RN.random()<.62 else 2
    else: kd=2 if RN.random()<.70 else 1 if RN.random()<.6 else 4
    if k_ in(4,6) and 4<ht<13: kd=k_
    base={0:17,1:11,2:8,3:17,4:3.5,6:14}[kd]; s=min(max(ht/base,.55),1.45); T.append((p.x,hg(p.x,p.y),p.y,kd,s)); TY.append(None)
print('tops',found,'planted',len(T)-n0,'left out',dict(drop),collections.Counter(a[3] for a in T[n0:]),'old',len([a for a in OLD if a[3]!=7]))
# low clipped hedges only where there is a park or a boulevard
nh=0
for tr,yw in zip(OLD,list(OY)+[None]*(len(OLD)-len(OY))):
    if tr[3]==7:
        p=Point(tr[0],tr[2])
        if not KEEP.contains(p) and (LAWN.contains(p) or green.contains(p)) and MAIN.distance(p)<40 and serv.distance(p)>.5 and not len(BT.query(p.buffer(.5),predicate='intersects')): T.append(tr); TY.append(yw); nh+=1
print('hedge',nh)
# the signals must be seen from afar: no trunk or low crown within reach of the post before each lit crossing
net=json.load(open(S+'sam4/gameD/bin/net.json')); POST=[]
for e in net['edges']:
    if e['ph']<0: continue
    c=np.array(e['p']).reshape(-1,2); l=LineString(c); st=l.length-.3
    for z in e['zb']:
        z0_=z[0] if isinstance(z,(list,tuple)) else z
        if l.length-14<z0_ and z0_>8: st=min(st,z0_-2.8)
    a=l.interpolate(st); b=l.interpolate(max(0,st-1)); u=np.array([a.x-b.x,a.y-b.y]); u/=max(np.hypot(*u),1e-6); r=np.array([-u[1],u[0]]); w=e['w']/2+.6; lo=(e.get('lo') or [0]); POST+=[(a.x+r[0]*w,a.y+r[1]*w,4.0)]+[(a.x+r[0]*w-u[0]*d,a.y+r[1]*w-u[1]*d,2.6) for d in(5,9,13)]
PT=STRtree([Point(x,z).buffer(r_) for x,z,r_ in POST]); k0=len(T); ok=[t[3]==7 or not len(PT.query(Point(t[0],t[2]),predicate='intersects')) for t in T]; T=[t for t,o in zip(T,ok) if o]; TY=[t for t,o in zip(TY,ok) if o]; print('taken away before signals',k0-len(T))
D['trees']=T; D['tyaw']=TY
# ---- parks: bare ground to lawn
if 'flat_v138' not in D: D['flat_v138']={k:D['flat'][k] for k in('yard','green') if k in D['flat']}
fy=D['flat_v138'].get('yard'); fg=D['flat_v138'].get('green')
if fy is not None and not LAWN.is_empty:
    v,uv,f=fy; m=v[f].mean(1); inn=shapely.contains_xy(LAWN,m[:,0],m[:,2]); print('lawn triangles',int(inn.sum()),'of',len(f)); D['flat']['yard']=(v,uv,f[~inn]); g=f[inn]; u,ix=np.unique(g,return_inverse=True)
    D['flat']['green']=(np.concatenate([fg[0],v[u]]),np.concatenate([fg[1],uv[u]]),np.concatenate([fg[2],ix.reshape(-1,3)+len(fg[0])])) if fg is not None else (v[u],uv[u],ix.reshape(-1,3))
# ---- the fence of a park: along its edge, open where a path or a road goes in
FEN=[]; old=D.get('fence_v138',D.get('fence') or []); D['fence_v138']=old
OPEN=unary_union([road.buffer(.6),serv.buffer(.5),foot.buffer(-.2)]); shapely.prepare(OPEN)
for k,p in PK['lawn'].items():
    if k in('tri','hill','uni','regn','reg','rege','reg_hotel','camp1','flats','inst'): pass
    g=Polygon(p).buffer(0).difference(unary_union([road.buffer(2.0),foot.buffer(.3),serv.buffer(.4)])); 
    for a in sorted(getattr(g,'geoms',[g]),key=lambda a:-a.area)[:3]:
        if a.area<900: continue
        e=a.simplify(1.2).exterior; n=int(e.length/2.0); run=[]
        for i in range(n+1):
            u=e.interpolate(((i%n)+.5)*2.0); w=e.interpolate(((i%n)+.5)*2.0+.2)
            bad=i==n or road.distance(u)>7.5 or OPEN.distance(u)<.15 or len(BT.query(u.buffer(1.3),predicate='intersects')) or KEEP.contains(u)
            if not bad: run.append((u.x,hg(u.x,u.y)-.02,u.y,math.atan2(w.y-u.y,w.x-u.x),1)); continue
            if len(run)>=9: FEN+=run      # a fence is a fence only when it goes on for a while
            run=[]
D['pfence']=FEN; print('park fence',len(FEN)*2,'m'); pickle.dump(D,open(D_+'/full.pkl','wb'))
from PIL import Image,ImageDraw
x0,z0,x1,z1=[float(v) for v in sys.argv[5].split(',')]; K=min(1900/(x1-x0),1500/(z1-z0)); im=Image.new('RGB',(int((x1-x0)*K),int((z1-z0)*K)),(214,196,150)); d=ImageDraw.Draw(im); X=lambda r:[((x-x0)*K,(z-z0)*K) for x,z in r]
for rs,c in((L['green'],(140,180,90)),([[p] for p in PK['lawn'].values()],(150,200,110)),(L['ped'],(200,170,190)),(L['walk'],(170,150,150)),(L['service'],(150,150,150)),(L['parking'],(130,130,140)),(L['carriage'],(70,70,75))):
    for r in rs: d.polygon(X(r[0]),fill=c); [d.polygon(X(w),fill=(214,196,150)) for w in r[1:]]
for b in L['buildings']: d.polygon(X(b['p'][0]),fill=(150,90,60))
for b in INF: d.polygon(X(b['p'][0]),fill=(230,150,90))
CO={0:(20,110,20),1:(40,140,30),2:(90,170,50),3:(0,90,60),4:(0,120,110),5:(10,80,10),6:(0,70,70),7:(120,220,60)}
for a in T: r=(.6 if a[3]==7 else {0:5,1:3.6,2:2.6,3:1.6,4:1,5:5,6:3}[a[3]]*a[4])*K; x,z=(a[0]-x0)*K,(a[2]-z0)*K; d.ellipse((x-r,z-r,x+r,z+r),fill=CO[a[3]])
for a in FEN: x,z=(a[0]-x0)*K,(a[2]-z0)*K; d.rectangle((x-1,z-1,x+1,z+1),fill=(255,0,0))
im.save(sys.argv[4],quality=88)
