# the new district's own places: the boulevard goes on along Namozgoh street (planes, promenade), the wide square with its round halls,
# the mosque of Namozgoh. usage: site2.py W   (out/layout2a.json, out/map.json -> out/layout2.json, out/map2.json, out/fit.json, out/lots.json)
import sys,json,math,random,numpy as np,shapely
from shapely.geometry import Polygon,Point,LineString,box
from shapely.ops import unary_union
W=sys.argv[1]; L=json.load(open(W+'/out/layout2a.json')); M=json.load(open(W+'/out/map.json')); R=random.Random(7)
pl=lambda g:[q for q in (g.geoms if hasattr(g,'geoms') else [g]) if q.geom_type=='Polygon' and q.area>.6]
rg=lambda k:[Polygon(r[0],r[1:]).buffer(0) for r in L[k]]
tol=lambda g:[[[[round(a,2),round(b,2)] for a,b in r.coords[:-1]] for r in [q.exterior]+list(q.interiors)] for q in pl(g)]
def cut(k,g): L[k]=[b for q,raw in zip(rg(k),L[k]) for b in (tol(q.difference(g)) if q.intersects(g) else [raw])]
T=L['trees']
def clear(g): T[:]=[t for t in T if not g.contains(Point(t[0],t[1]))]
def put(x,z,k,s,gap):
    if all((x-a[0])**2+(z-a[1])**2>gap*gap for a in T if abs(x-a[0])<gap): T.append([round(x,2),round(z,2),k,round(s,2)])
HARD=unary_union(rg('carriage')+rg('service')+rg('parking')); BU=unary_union([Polygon(b['p'][0]).buffer(0) for b in L['buildings']])
# ---- the boulevard's street as far as the crossroads with Muqimiy: a piece of its own
RO=[]
for r in L['roads']:
    if r['id'] in(201086829,617493094): r['blv']=1
    if r['id'] in(378155040,612017634) and r['name'].startswith('Namozgoh'):
        i=min(range(1,len(r['p'])-1),key=lambda i:abs(r['p'][i][0]+296)); a,b=dict(r),dict(r); a['p'],b['p']=r['p'][:i+1],r['p'][i:]; a['nodes'],b['nodes']=r['nodes'][:i+1],r['nodes'][i:]; b['id']=r['id']*10+1
        (a if a['p'][0][0]<-400 or a['p'][-1][0]<-400 else b)['blv']=1; RO+=[a,b]; print('split',r['id'],r['p'][i]); continue
    RO.append(r)
L['roads']=RO
# ---- the green strip beside it: a promenade between two rows of planes
gi=max((i for i,q in enumerate(rg('green')) if q.centroid.x<-300 and q.centroid.y<1450),key=lambda i:rg('green')[i].area); G=rg('green')[gi]; m=np.array(G.minimum_rotated_rectangle.exterior.coords)[:4]; e=[m[1]-m[0],m[2]-m[1]]; k=0 if np.hypot(*e[0])>np.hypot(*e[1]) else 1; u=e[k]/np.hypot(*e[k]); u=u if u[0]>0 else -u; v=np.array([-u[1],u[0]]); c=np.array(G.centroid.coords[0]); hl=np.hypot(*e[k])/2; print('strip',round(G.area),c.round(),'long',round(2*hl),'wide',round(np.hypot(*e[1-k]),1))
ax=LineString([tuple(c-u*(hl+3)),tuple(c+u*(hl+3))]); P=lambda s,o:tuple(c+u*s+v*o)
places=[-hl*.66,0,hl*.66]; way=unary_union([ax.buffer(2.7,cap_style=2)]+[Point(P(s,0)).buffer(8.2,quad_segs=10) for s in places]+[LineString([P(s,-16),P(s,16)]).buffer(1.6) for s in places]).intersection(G.buffer(.6)); beds=unary_union([Point(P(s,0)).buffer(3.4,quad_segs=10) for s in places])
cut('green',way); L['ped']+=tol(way.difference(beds)); L['green']+=tol(beds); clear(G.buffer(.5))
GI=G.buffer(-1.6)
for s in np.arange(-hl+4,hl-3,8.6):
    for o in(-6.2,6.2):
        q=Point(P(s+R.uniform(-.4,.4),o))
        if GI.contains(q) and way.distance(q)>1.2: put(q.x,q.y,0,R.uniform(.92,1.12),5.5)
for s in places: put(*P(s,0),1,1.05,3)
nid=99000000000; wy=[]
for s in np.arange(-hl+2,hl-1,6.0): nid+=1; x,z=P(s,0); M['nodes'][str(nid)]=[float(x),float(z)]; wy.append(nid)
M['ways']['99000000001']=[wy,{'highway':'pedestrian'}]
# ---- the square: lawns between paths that run with the street, evergreens round them
S=max(rg('ped'),key=lambda q:q.area if q.centroid.x<-300 else 0); an=math.radians(28.4); u2=np.array([math.cos(an),math.sin(an)]); v2=np.array([-u2[1],u2[0]]); c2=np.array(Polygon(S.exterior).centroid.coords[0]); Q=lambda a,b:tuple(c2+u2*a+v2*b)
lines=unary_union([LineString([Q(a,-260),Q(a,260)]).buffer(4.2 if i%2 else 2.6,cap_style=2) for i,a in enumerate(np.arange(-220,221,44))]+[LineString([Q(-260,b),Q(260,b)]).buffer(4.2 if i%2 else 2.6,cap_style=2) for i,b in enumerate(np.arange(-220,221,44))])
LW=S.buffer(-9).difference(BU.buffer(12)).difference(lines).buffer(-3).buffer(3,quad_segs=5); LW=unary_union([q for q in pl(LW) if q.area>170]); clear(S); cut('ped',LW); L['green']+=tol(LW); print('square',round(S.area),'lawn',round(LW.area),len(pl(LW)))
for a in pl(LW):
    e=a.buffer(-2.2); e=max(pl(e),key=lambda q:q.area).exterior if pl(e) else None
    if e is None: continue
    n=0
    for q in np.arange(1,e.length,6.2): p=e.interpolate(q); n+=1; put(p.x,p.y,4 if n%3 else 1,R.uniform(.6,.85) if n%3 else R.uniform(.95,1.2),4.4)
    x0,z0,x1,z1=a.bounds; I=a.buffer(-7)
    for _ in range(int(a.area/60)):
        x,z=R.uniform(x0,x1),R.uniform(z0,z1)
        if I.contains(Point(x,z)): put(x,z,R.choice([1,2,1,3]),R.uniform(.85,1.2),8)
for s in np.arange(4,S.exterior.length,7.6):      # great trees round the square
    p=S.exterior.interpolate(s); q=S.buffer(-4.2).exterior; p=q.interpolate(q.project(p))
    if not LW.buffer(.4).contains(p) and HARD.distance(p)>3 and BU.distance(p)>4: put(p.x,p.y,0,R.uniform(.9,1.1),7)
for b_,o_ in((-1,0),(1,0)):
    wy=[]
    for t in np.arange(-150,151,6.0):
        x,z=Q(b_*22,t)
        if S.buffer(-6).contains(Point(x,z)): nid+=1; M['nodes'][str(nid)]=[float(x),float(z)]; wy.append(nid)
    if len(wy)>4: M['ways'][str(99000000010+b_)]=[wy,{'highway':'pedestrian'}]
# ---- houses known by their shape
B=L['buildings']; IDX={b['id']:b for b in B}; NID=[8100000000]
def look(k,st,tint,plain,**kw): d=dict(k=k,stack=st,back=st,tint=tint,plain=plain,roof='flat',kind=None,src='landmark',poi=[],inst=None,par=.5,pt=None); d.update(kw); return d
def frame(p,tx,tz):
    q=np.array(p.minimum_rotated_rectangle.exterior.coords)[:4]; c=q.mean(0); best=None
    for i in range(4):
        a,b=q[i],q[(i+1)%4]; m=(a+b)/2; n=(m-c)/np.hypot(*(m-c)); s=n[0]*tx+n[1]*tz
        if best is None or s>best[0]: best=(s,m,(b-a)/np.hypot(*(b-a)),n,np.hypot(*(b-a)),2*np.hypot(*(m-c)))
    return best[1:]
def rect(f,a,w,din,dout): o,u,n,_,_=f; return Polygon([tuple(o+u*(a+s*w/2)+n*t) for s,t in((-1,-din),(1,-din),(1,dout),(-1,dout))])
def piece(p,lk,name=''): NID[0]+=1; B.append(dict(id=NID[0],p=[[[round(x,3),round(z,3)] for x,z in p.exterior.coords[:-1]]],lv=2,st='public',name=name,a=p.area,h=None,look=lk))
def cutout(b,p):
    q=Polygon(b['p'][0],b['p'][1:]).buffer(0).difference(p.buffer(.01,join_style=2)); q=max(pl(q),key=lambda a:a.area); b['p']=[[[round(x,3),round(z,3)] for x,z in r.coords[:-1]] for r in [q.exterior]+list(q.interiors)]
ring=lambda c,r,k,t0=0:Polygon([(c[0]+r*math.cos(t0+2*math.pi*i/k),c[1]+r*math.sin(t0+2*math.pi*i/k)) for i in range(k)])
cap=lambda c,dy,prof,col,n=8,rot=0:dict(x=float(c[0]),z=float(c[1]),dy=dy,prof=prof,col=col,n=n,rot=rot)
dome=lambda r,h,k=12:[(r*math.cos(t),h*math.sin(t)) for t in np.linspace(0,math.pi/2,k)]
onion=lambda r,h:[(r*.55,0),(r*.62,h*.06),(r*.95,h*.22),(r,h*.34),(r*.9,h*.48),(r*.62,h*.64),(r*.30,h*.78),(r*.10,h*.92),(.0,h)]
TURQ=(.10,.40,.44); GOLD=(.80,.58,.18)
for i,k,tint in((200544246,'gls','f2ede2'),(200544247,'col','f3ecdc'),(200543489,'col','f3ecdc')):
    b=IDX[i]; p=Polygon(b['p'][0]); mc=shapely.maximum_inscribed_circle(p,.5); c=np.array(mc.coords[0]); r=mc.length; b['st']='public'; b['lv']=3
    b['look']=look(k,[['gl9',9.6,None]] if k=='gls' else [[['pub_b','col_a','pub_b'] if i!=200544247 else 'col_a',9.9,None]],[tint],'wst_plain',par=1.2,pt='par_b',src='forum')
    if i==200544246: b['p']=[[[round(x,3),round(z,3)] for x,z in ring(c,r*1.0,23).exterior.coords[:-1]]]; w=ring(c,r*.72,36); cutout(b,w); piece(w,look('neo',[['wst_plain',9.6,None,1],['neo_m',3.8,None,1]],[tint],'wst_plain',par=.7,caps=[cap(c,.1,dome(r*.66,8.5,14),TURQ,40)]))
    else: w=ring(c,r*.70,36); cutout(b,w); piece(w,look('neo',[['wst_plain',9.9,None,1],['neo_m',4.0,None,1]],[tint],'wst_plain',par=.8,caps=[cap(c,.1,dome(r*.62,r*.40,14),TURQ,40)]))
    print('hall',i,c.round(),'r',round(r,1))
b=IDX[444562298]; b['look']=look('neo',[['neo_g',4.2,None],['neo_m',3.5,None],['neo_t',4.2,None]],['f1e6d0'],'wst_plain',par=1.0,pt='par_b'); b['lv']=3; b['st']='public'
b=IDX[974532345]; p=Polygon(b['p'][0]); f=frame(p,1,-.1); BR='dcb98a'; print('mosque width',round(f[3],1),'depth',round(f[4],1),'faces',f[2].round(2)); t=rect(f,0,14.0,min(f[4]-.5,14),1.6); c=np.array(rect(f,0,11,12.5,-1.0).centroid.coords[0]); cutout(b,t); ang=math.atan2(f[1][1],f[1][0]); b['st']='public'
b['look']=look('mad',[['mad_a',5.4,None,1]],[BR],'wbr_plain',par=.6)
sd=[cap(f[0]+f[1]*a*(f[3]/2-5.5-7.4*j)-f[2]*6.0,.1,[(3.0,0)]+[(3.0*x/1.0,y*2.0) for x,y in [(math.cos(q),math.sin(q)) for q in np.linspace(.05,math.pi/2,8)]],(.80,.66,.48),20) for a in(-1,1) for j in range(max(1,int((f[3]/2-9)//7.4)))]
b['look']['caps']=sd
piece(t,look('mad',[['arc_a',10.6,None,1]],[BR],'wbr_plain',par=1.2,pt='par_a',caps=[cap(c,-.4,[(5.0,0),(5.0,3.4),(5.25,3.6),(5.35,4.4)]+[(5.35*math.cos(q)**.92,4.4+5.6*math.sin(q)) for q in np.linspace(.12,1.5,11)]+[(0,10.1)],TURQ,32),cap(c,9.6,onion(.35,1.6),GOLD,10)]+[cap(f[0]+f[1]*a*6.4+f[2]*.6,.0,[(.95,-1.0),(.95,2.4),(1.15,2.5),(1.15,2.8),(.8,3.4),(0,4.6)],(.80,.66,.48),12) for a in(-1,1)]))
yard=p.buffer(16,join_style=2).difference(BU.buffer(.1)).difference(HARD.buffer(.1)).difference(unary_union(rg('walk'))); yard=max(pl(yard),key=lambda q:q.area) if pl(yard) else Polygon(); cut('ped',yard); cut('green',yard); L['ped']+=tol(yard); clear(yard); e=yard.buffer(-2.5)
for q_ in pl(e):
    for s in np.arange(2,q_.exterior.length,8.5):
        a=q_.exterior.interpolate(s)
        if p.distance(a)>6: put(a.x,a.y,R.choice([1,2,4]),R.uniform(.8,1.1),6)
b=next((b for b in B if b['id']%1000000==634086 or b['name'].startswith('Zarmed')),None)
if b: print('university',b['id'],b['a'],b['look']['k'])
json.dump(L,open(W+'/out/layout2.json','w'),ensure_ascii=False); json.dump(M,open(W+'/out/map2.json','w')); json.dump({},open(W+'/out/fit.json','w')); json.dump([],open(W+'/out/lots.json','w')); print('trees',len(T))
