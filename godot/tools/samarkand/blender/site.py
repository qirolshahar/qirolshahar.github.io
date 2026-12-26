# the grounds of the monuments drawn into the plan of the city itself: heights, paths, lawns, trees. The new buildings of
# monbuild.py stand on the city's own ground, so there is no seam round them. usage: site.py W IN.json   -> layout2.json, fit.json
import sys,json,math,random,numpy as np
from shapely.geometry import Polygon,Point,box,LineString
from shapely.ops import unary_union
from shapely.prepared import prep
sys.path.insert(0,sys.argv[1]+'/py'); from monkit import Frame
W=sys.argv[1]; L=json.load(open(f'{W}/out/{sys.argv[2]}')); FT=json.load(open(W+'/out/fit.json')); G=L['land']; H=np.array(G['h']); X0,Z0,ST=G['x0'],G['z0'],G['step']; H0=H.copy(); R=random.Random(12)
def pl(g): return [q for q in (g.geoms if hasattr(g,'geoms') else [g]) if q.geom_type=='Polygon' and q.area>.6]
def rg(k): return [Polygon(r[0],r[1:]).buffer(0) for r in L[k]]
def out(g): return [[[round(a,2),round(b,2)] for a,b in q.exterior.coords[:-1]]]+[[[round(a,2),round(b,2)] for a,b in h.coords[:-1]] for h in q.interiors] if False else None
def tol(g): return [[[[round(a,2),round(b,2)] for a,b in q.exterior.coords[:-1]]]+[[[round(a,2),round(b,2)] for a,b in h.coords[:-1]] for h in q.interiors] for q in pl(g)]
A=lambda p:(850+(p[0]-750)/4.808,-252+(p[1]-740)/4.808)      # Registan: points taken off the picture from above
def B(p): u,v=p[0]*1.0127,p[1]*1.0127-950; return (254+(u-500)/7.353,478+(v-470.6)/7.353)      # Gur Emir
PA=lambda *p:Polygon([A(q) for q in p]).buffer(0); PB=lambda *p:Polygon([B(q) for q in p]).buffer(0)
CAR=unary_union(rg('carriage')); HARD=unary_union([CAR]+rg('service')+rg('parking')).buffer(.15); WALK=unary_union(rg('walk'))
SITES=[]
# ---------------- Registan
y=-11.0; reg=PA((100,905),(440,825),(440,812),(330,800),(330,330),(640,132),(738,150),(745,232),(1212,140),(1275,560),(1300,690),(1385,1135),(880,1248),(890,1262),(1395,1160),(1398,1195),(885,1312),(625,1375),(200,1465),(165,1400))
reg=Polygon(reg.exterior).buffer(0)
zones=[(PA((90,905),(440,812),(800,745),(880,1250),(610,1318),(180,1430)),y+1.35),(PA((300,330),(640,120),(740,232),(830,745),(440,812),(330,812)),y+2.2),(PA((740,232),(1212,140),(1290,650),(1120,760),(830,790)),y+2.5),(PA((815,800),(1120,765),(1270,690),(1340,1135),(880,1248)),y+2.75),(PA((1215,140),(1262,110),(1480,1180),(1342,1212),(1290,690)),y+3.7),(PA((610,1385),(880,1320),(890,1400),(620,1460)),y+3.25)]
green=[PA((768,370),(882,347),(910,430),(880,470),(876,525),(915,560),(925,592),(903,596),(898,655),(832,668)),PA((745,240),(866,216),(888,334),(764,358)),PA((887,211),(1058,176),(1080,286),(907,325)),PA((1078,172),(1202,149),(1226,266),(1102,290)),PA((906,342),(1086,306),(1106,362),(1118,436),(985,468),(950,452),(915,420)),
 PA((1110,302),(1229,292),(1249,422),(1134,446)),PA((990,486),(1118,458),(1140,560),(1098,632),(1088,690),(1000,706),(992,600),(948,588),(944,552),(978,528)),PA((1142,456),(1251,432),(1282,612),(1250,604),(1210,584),(1162,578)),PA((832,752),(1093,706),(1103,738),(835,795)),PA((505,250),(640,141),(738,158),(725,212)),
 PA((210,1255),(370,1225),(375,1252),(212,1282)),PA((400,1215),(543,1187),(545,1208),(402,1240)),PA((230,1300),(385,1268),(395,1340),(235,1368)),PA((413,1257),(465,1248),(478,1325),(420,1330)),PA((507,1247),(558,1240),(567,1298),(515,1305)),PA((195,1410),(565,1330),(570,1362),(202,1442)),
 PA((885,1115),(1195,1045),(1198,1068),(887,1138)),PA((875,1160),(1060,1118),(1073,1195),(890,1228)),PA((1087,1110),(1205,1088),(1220,1155),(1100,1180)),PA((1232,1080),(1290,1068),(1305,1130),(1242,1152)),PA((935,1240),(1080,1212),(1085,1240),(938,1268)),PA((1105,1205),(1315,1165),(1322,1192),(1110,1235)),
 PA((1172,800),(1222,793),(1235,850),(1180,862)),PA((1178,905),(1245,885),(1250,945),(1190,955)),PA((1268,700),(1300,694),(1372,1118),(1335,1128)),PA((85,1120),(112,1110),(150,1300),(128,1300)),PA((345,1228-880),(500,305),(505,345),(350,385)).buffer(-1.2),PA((520,300),(714,253),(718,300),(530,342)).buffer(-1.2)]
STF=Frame((848.8,-139.7),258.25,y); stq=lambda a,b,c,d:Polygon([tuple(STF.p(s_,0,t)[[0,2]]) for s_,t in((a,b),(c,b),(c,d),(a,d))])      # the flight of steps: level ground before and below it, the steps lie in a cut of their own
zones=[(stq(-52,24,52,-27),y+1.35)]+zones; STCUT=stq(-27.75,-.95,27.75,-32.95)
circ=Point(A((925,497))).buffer(7.6); green=[g.difference(Point(A((925,497))).buffer(10.8)) for g in green]+[circ]
SITES.append(('registan',reg,zones,green))
# ---------------- Gur Emir
y=-6.9; F=Frame((265,490),251.75,y); fp=lambda *p:Polygon([tuple(F.p(a,0,b)[[0,2]]) for a,b in p]).buffer(0)
gur=Polygon(FT['goramir']['cut'] if len(FT['goramir']['cut'])>5 else json.load(open(W+'/out/fit_v129scan.json'))['goramir']['cut']).buffer(0)
zones=[(gur.intersection(fp((-60,70),(40,70),(40,-60),(-60,-60))),y+.35),(gur.intersection(fp((40.1,70),(90,70),(90,25),(40.1,25))),y+3.0)]
q=lambda a,b,c,d:fp((a,b),(c,b),(c,d),(a,d)); green=[q(1.5+7.4*i,47+7.0*j,7.4+7.4*i,52.4+7.0*j) for i in range(4) for j in(0,1)]+[q(-19-7.4*i,47+7.0*j,-13.1-7.4*i,52.4+7.0*j) for i in range(4) for j in(0,1)]
c=(-5.5,14.2)
for a in(-1,1):
    for b in(-1,1): green.append(q(c[0]+a*2.2,c[1]+b*5.6,c[0]+a*6.2,c[1]+b*4.0).union(q(c[0]+a*4.6,c[1]+b*2.2,c[0]+a*6.2,c[1]+b*5.6)))
green+=[PB((822,1492),(868,1490),(872,1530),(845,1562)),PB((240,1500),(275,1490),(290,1545),(262,1555)),PB((150,1365),(210,1345),(262,1450),(232,1480)),PB((120,1100),(235,1065),(440,1035),(440,1052),(240,1108))]
SITES.append(('goramir',gur,zones,green))
# ---------------- Bibi-Khanym
y=-2.37; O=Polygon([(1250.6,-912.1),(1129.1,-897.0),(1139.6,-795.2),(1265.0,-810.0)]); zones=[(O.buffer(5),y-12.0)]; fr=Frame((1215,-857),-6.6,y); q=lambda a,b,c,d:Polygon([tuple(fr.p(s,0,t)[[0,2]]) for s,t in((a,b),(c,b),(c,d),(a,d))])
green=[q(6,-24,21,-6),q(-21,-24,-6,-6),q(6,3,21,23),q(-21,3,-6,23),q(36,-18,44,18),q(-44,-22,-36,14),q(34,-52,43,-26),q(-43,-56,-34,-30)]; SITES.append(('bibixonim',O.buffer(-1.9,join_style=2).union(O.buffer(3.0,join_style=2)),zones,green))
# ---------------- Ruhobod: the tomb, the school with its two gates, the mosque; Oqsaroy
RF=Frame((194.1,285.6),76.3); rq=lambda f,a,b,c,d:Polygon([tuple(f.p(x_,0,z_)[[0,2]]) for x_,z_ in((a,b),(c,b),(c,d),(a,d))])
ruh=unary_union([rq(RF,-31,-26,31,26),rq(RF,-14,-60,14,-25),rq(RF,-6,25,6,40),rq(Frame((172.8,332.7),92),-13,-11,14,20)]); ogr=[rq(RF,-17,-12,-3,-3),rq(RF,3,-12,17,-3),rq(RF,-17,3,-3,12),rq(RF,3,3,17,12)]
SITES.append(('ruhobod',ruh,[(rq(RF,-33,-57,31,28).union(rq(Frame((172.8,332.7),92),-16,-13,16,16)),-9.6)],ogr))
OF=Frame((342.2,558.9),98.7); SITES.append(('oqsaroy',rq(OF,-13,-14,13,17),[(rq(OF,-22,-22,22,26),-4.95)],[]))
# ---------------- into the plan
res={}
for n,site,zones,green in SITES:
    site=site.difference(HARD).difference(WALK); site=unary_union(pl(site)); GR=unary_union(green).intersection(site.buffer(-.4)).buffer(0)
    for k in('walk','green','ped','water'):
        a=[]
        for q_,raw in zip(rg(k),L[k]): a+=[raw] if not q_.intersects(site) else tol(q_.difference(site))
        L[k]=a
    L['green']+=tol(GR); L['ped']+=tol(site.difference(GR))
    # heights: flat pieces, the land around goes back to its own in 50 m
    m=np.zeros(H.shape,bool); T=np.zeros(H.shape)
    for j in range(H.shape[0]):
        for i in range(H.shape[1]):
            p=Point(X0+i*ST,Z0+j*ST)
            for z,h in zones:
                if z.contains(p) and not m[j,i]: m[j,i]=True; T[j,i]=h
    jj,ii=np.nonzero(m); dl=T[m]-H[m]; print(n,'nodes',m.sum(),'lift',dl.min().round(2),dl.max().round(2),'mean',dl.mean().round(2))
    for j in range(max(0,jj.min()-4),jj.max()+5):
        for i in range(max(0,ii.min()-4),ii.max()+5):
            if m[j,i]: H[j,i]=T[j,i]; continue
            d=np.hypot(ii-i,jj-j)*ST; w=1/(d**2+30)**1.5; t=max(0,1-(d.min()-ST*.6)/58); t=t*t*(3-2*t); H[j,i]+=t*(w*dl).sum()/w.sum()
    # trees: none on paths; on the lawns pines, junipers and shade trees, in rows along the edges and loosely within
    keep=[t for t in L['trees'] if not site.buffer(.5).contains(Point(t[0],t[1]))]; N=[]
    def put(x,z,k,s,gap):
        if all((x-a[0])**2+(z-a[1])**2>gap*gap for a in N): N.append([round(x,2),round(z,2),k,round(s,2)])
    for g in green:
        g=g.intersection(site); 
        for a in pl(g):
            small=a.area<90; ring=a.buffer(-1.5)
            if n=='bibixonim': 
                for b_ in pl(a.buffer(-2.2)):
                    e=b_.exterior
                    for u in np.arange(2,e.length,9.5): p=e.interpolate(u); put(p.x,p.y,2,R.uniform(.8,1.05),7.5)
                continue
            if n=='goramir':
                if a.area<45: c_=a.centroid; put(c_.x,c_.y,4,R.uniform(.6,.85),3) if R.random()<.8 else None
                else: [put(p.x,p.y,1,R.uniform(.85,1.1),7) for b_ in pl(ring) for p in[b_.exterior.interpolate(u) for u in np.arange(1,b_.exterior.length,9)]]
                continue
            for b_ in pl(ring):
                e=b_.exterior; cx,cz=a.centroid.x,a.centroid.y; north=cz<-228 and cx>850
                for u in np.arange(1.5,e.length,4.2 if north else 5.4):
                    p=e.interpolate(u); f_=R.random()
                    if north: put(p.x,p.y,3 if f_<.10 else 1 if f_<.45 else 4,R.uniform(.85,1.15),4.0)
                    elif a.area<330 or cx<840: put(p.x,p.y,4,R.uniform(.5,.75),3.6)
                    elif f_<.5: put(p.x,p.y,4,R.uniform(.55,.8),4.5)
                if cx>948 and a.area>300:
                    for u in np.arange(2,e.length,7.5): p=e.interpolate(u); put(p.x,p.y,1,R.uniform(.95,1.2),6.5)
            if a.area>400 and a.centroid.y<-228:
                x0,z0,x1,z1=a.bounds; P_=prep(a.buffer(-5))
                for _ in range(int(a.area/28)):
                    x,z=R.uniform(x0,x1),R.uniform(z0,z1)
                    if P_.contains(Point(x,z)): put(x,z,R.choice([1,4,4,2,4]),R.uniform(.6,1.1),8.5)
    if n=='goramir':
        e=site.buffer(-3.2); e=max(pl(e),key=lambda a:a.area).exterior
        for u in np.arange(3,e.length,9.5):
            p=e.interpolate(u); s_=F.r@(np.array((p.x,p.y))-F.o); d_=F.n@(np.array((p.x,p.y))-F.o)
            if d_<30 or abs(s_)>45: put(p.x,p.y,1 if R.random()<.7 else 2,R.uniform(.95,1.2),8)
    if n=='registan':      # the old mulberries in the yards of the schools
        for f_,q_ in(((806,-186,-12.4),((-2,-31,1.0),(12,-30,.9),(15,-45,.95),(0,-46,.8))),((816,-239,78.25),((17,-46,1.15),(19,-52,1.0),(8,-42,.7),(9,-52,.7)))):
            ff=Frame(f_[:2],f_[2]); [N.append([round(float(p[0]),2),round(float(p[2]),2),2,s_]) for a_,b_,s_ in q_ for p in[ff.p(a_,0,b_)]]
    L['trees']=keep+N; print(n,'ground',round(site.area),'lawn',round(GR.area),'trees',len(N))
OLDG=FT; far=[[-2590.,-1590.],[-2589.,-1590.],[-2589.,-1589.]]
gone=dict(registan=[-2437665,-2437664,-2437666,183108084,1297179543,1328735966,9000001353],goramir=[-17849587,615779862],bibixonim=[-17797143],ruhobod=[417531739,172108142,211098189,9000000347],oqsaroy=[615780496])
for n,y0 in(('registan',-11.0),('goramir',-6.9),('bibixonim',-2.37),('ruhobod',-9.6),('oqsaroy',-4.95)): res[n]=dict(y0=y0,cut=far if n!='registan' else [[round(a,2),round(b,2)] for a,b in STCUT.exterior.coords[:-1]],gone=gone[n])
rc=lambda f,a,b,c,d:Polygon([tuple(f.p(x,0,y)[[0,2]]) for x,y in((a,b),(c,b),(c,d),(a,d))])
U=Frame((806,-186),-12.4); SH=Frame((868,-207),168.1); TL=Frame((816,-239),78.25); ST_=Frame((848.8,-139.7),258.25); SP=Frame((745,-225),78.25); CH=Point(938.4,-265.6).buffer(17.8)
BL=dict(registan=[rc(U,-26,-82,37,4.8).difference(rc(U,-9,-53,20.5,-24)),rc(SH,-30,-71.5,33.7,10).difference(rc(SH,-15.5,-56,18.5,-23)),rc(TL,-31,-80,47,3.2).difference(rc(TL,-8.5,-68,33.5,-25.5)),rc(ST_,-28.5,-33.4,28.5,.4),rc(SP,-30.5,-4,30.5,4),CH])
gf=Frame((265,490),251.75); BL['goramir']=[rc(gf,-24.8,-32,16,-2),rc(gf,-14,31,2,37.4),rc(gf,-24.4,-2.8,-22.8,31.5),rc(gf,11.8,-2.8,13.4,31.5),rc(gf,-24,30,-13,31.6),rc(gf,1,30,13,31.6),rc(gf,-47,7,-24,31),rc(gf,13,5,35,29)]
bf=Frame((1175,-850),-3.75); gt=Frame((1254.6,-860.6),-9.0); O=Polygon([(1250.6,-912.1),(1129.1,-897.0),(1139.6,-795.2),(1265.0,-810.0)]); BL['bibixonim']=[rc(bf,-20.6,-40,21,-1),O.difference(O.buffer(-2.2,join_style=2)),rc(gt,-18,-8.5,18,9),rc(Frame((1198.6,-888.3),83.1),-7.6,-17,7.6,.4),rc(Frame((1211.0,-821.2),-97),-7.6,-17,7.6,.4),rc(Frame((1212,-856.5),-6.6),-2.8,-3.6,2.8,5)]
BL['ruhobod']=[rq(RF,-29.5,-24.5,29.5,24.5).difference(rq(RF,-19.5,-22,19.5,15)),rq(Frame((187.7,239.1),77.7),-11,-11.5,11,11.5),rq(Frame((172.8,332.7),92),-11.6,-9.6,11.6,9.6),Point(188.5,322).buffer(2)]; BL['oqsaroy']=[rq(OF,-9,-11,9,12)]
for n in BL: res[n]['block']=[[[round(a,2),round(b,2)] for a,b in q.exterior.coords[:-1]] if not q.interiors else [[[round(a,2),round(b,2)] for a,b in r_.coords[:-1]] for r_ in [q.exterior]+list(q.interiors)] for g_ in BL[n] for q in pl(g_)]
g_=rc(gt,-14,-8,14,16).difference(HARD); L['ped']+=tol(g_.difference(unary_union(rg('ped')+rg('walk')+rg('green'))))
res['temur']=FT['temur']; G['h']=np.round(H,3).tolist(); json.dump(L,open(W+'/out/layout2.json','w')); json.dump(res,open(W+'/out/fit.json','w')); print('changed nodes',int((np.abs(H-H0)>.01).sum()),'largest',np.abs(H-H0).max().round(2))
