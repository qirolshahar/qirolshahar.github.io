# every house gets the look that stands there in the street: storeys, fronts, colour, shops. Read from photographs (labels.txt), open map data (places) and,
# where nobody took a picture, from the houses beside it in the same street.
# usage: looks.py layout.json land.json bld.json nr.json labels.txt osm_poi.json out.json
import sys,json,math,random,collections
from shapely.geometry import Polygon,LineString,Point
from shapely.strtree import STRtree
from shapely.ops import unary_union
L=json.load(open(sys.argv[1])); L['land']=json.load(open(sys.argv[2])); B=json.load(open(sys.argv[3])); NR={int(v):int(k) for k,v in json.load(open(sys.argv[4])).items()}; LAB={}
for l in open(sys.argv[5]):
    w=l.split()
    if not w or w[0][0]=='#': continue
    if int(w[0]) in NR: LAB[NR[int(w[0])]]=dict(k={'mall':'mal','wood':'htl'}.get(w[1],w[1]),n=int(w[2]),tint=w[3].split('/'),kind=w[4] if len(w)>4 else None)
POI=json.load(open(sys.argv[6])); OLD={b['id']:b for b in L['buildings']}; MAINK=('primary','secondary','tertiary','unclassified')
RD=[(LineString(r['p']),r) for r in L['roads'] if r['kind'] in MAINK]; RT=STRtree([a for a,_ in RD]); MAIN=unary_union([a.buffer(r['w']/2) for a,r in RD])
# what an entry of the map is, in our own words
KIND={'tourism=hotel':'hotel','tourism=guest_house':'hotel','tourism=hostel':'hotel','amenity=restaurant':'restaurant','amenity=fast_food':'fastfood','amenity=cafe':'cafe','amenity=bar':'cafe','shop=convenience':'food','shop=supermarket':'food','shop=clothes':'clothes','shop=tailor':'clothes','shop=fabric':'clothes','shop=shoes':'clothes','shop=boutique':'clothes','amenity=pharmacy':'pharmacy','shop=beauty':'hair','shop=hairdresser':'hair','shop=gift':'gift','shop=carpet':'gift','shop=florist':'flowers','shop=jewelry':'gold','amenity=bank':'bank','shop=mobile_phone':'phone','office=telecommunication':'phone','shop=bakery':'bread','shop=confectionery':'bread','shop=pastry':'bread','shop=stationery':'books','shop=books':'books','shop=copyshop':'copy','office=travel_agent':'travel','shop=travel_agency':'travel','shop=ticket':'travel','office=insurance':'insurance','shop=hardware':'tools','shop=cosmetics':'perfume','shop=perfumery':'perfume','office=notary':'notary','shop=optician':'optics','shop=toys':'toys','amenity=dentist':'dentist','amenity=doctors':'clinic','amenity=clinic':'clinic','amenity=hospital':'clinic','amenity=prep_school':'learning','amenity=language_school':'learning','amenity=school':'school','amenity=kindergarten':'kinder','amenity=university':'university','amenity=college':'university','amenity=post_office':'post','amenity=theatre':'theatre','amenity=library':'library','tourism=museum':'museum','office=government':'office','amenity=townhall':'office','amenity=police':None,'shop=electronics':'phone','shop=computer':'phone','shop=furniture':'furniture','shop=alcohol':'food','amenity=events_venue':'hall','shop=car_parts':'tools','shop=houseware':'furniture'}
CELL={'pharmacy':'shop1','bread':'shop0','hair':'shop2','food':'shop3','flowers':'shop4','phone':'shop5','clothes':'shop7','gift':'shop8'}
INST=('hotel','bank','school','kinder','university','clinic','theatre','library','museum','office','hall')
Q=[Polygon(b['p'][0],b['p'][1:]).buffer(0) for b in B]; T=STRtree(Q); DM=[q.distance(MAIN) for q in Q]
def road(p):      # the great street this house stands at
    i=RT.nearest(p.centroid); c=[int(j) for j in RT.query(p.buffer(45))]; i=min(c,key=lambda j:RD[j][0].distance(p)) if c else int(i); return RD[i][1]['name'] or str(RD[i][1]['id'])
at=collections.defaultdict(list)
for q in POI:
    k=KIND.get(q['k'])
    if not k: continue
    P=Point(q['x'],q['z']); i=int(T.nearest(P)); d=Q[i].distance(P)
    if d<14: at[i].append((k,q['x'],q['z']))
print('places on houses',sum(map(len,at.values())),'in',len(at),'houses')
# ---- the storeys of a look: (front, height, factor on the house's colour)
VAR=[0]
def stack(k,n,kind=None):
    n=max(1,n); RED='a85c46'; FLT={1:[2],2:[2],3:[3],4:[2,2],5:[3,2],6:[3,3],7:[3,2,2],8:[3,3,2]}
    fl=lambda n,v:[[('dom_k' if v else 'dom_2') if q==2 else 'mod_dom',2.8*q,None] for q in ([2]*(n//2) if v and n%2==0 else FLT.get(n) or [3]*(n//3)+[2]*((n%3+1)//2))]
    if k=='rc': return [[['rc_a','rc_b','rc_a'],4.6 if n==1 else 4.3,None]]+[['rc_a',4.1,None]]*(n-1)
    if k=='yb': return [['yb_a',3.6,None]]+[['yb_up',3.1,None]]*(n-1)
    if k=='arc': return [['arc_a',4.4,None]]+[['arc_u',3.8,None]]*(n-1)
    if k=='neo' and n==2 and kind in('restaurant','cafe'): return [['bb9',9.0,None]]
    if k=='neo': return [['neo_g',4.2,None]]+[['neo_m',3.5,None]]*(n-2)+([['neo_t',4.2,None]] if n>1 else [])
    BRN='8c6a5c'; ground=[['neo_g',4.2,BRN],['neo_g',4.2,None],['glz_a',3.9,None],['neo_g',4.2,BRN],['kv_a',3.9,BRN]][int(VAR[0]*4.999)]      # brown granite, stone or glass under the flats
    new=lambda n:[['nbk_u',6.2,None]]*(n//2)+([['htl_u',3.3,None]] if n%2 else [])
    if k=='glz': return [[['glz_a','glz_a','neo_g','kv_a','glz_a'][int(VAR[0]*4.999)],3.9,None]]+[['htl_u',3.3,None]]*(n-1)
    if k=='cafe': return [['caf_a',3.9,None]]+[['kv_up',3.3,None]]*(n-1)
    if k=='htl': return [['kv_a',3.9,None]]+[['htl_u',3.3,None]]*(n-1)
    if k=='sov': return ([['kv_a',3.9,None]] if n%2 else [])+[['sov_u',7.2 if n>1 else 3.8,None]]*max(n//2,0) or [['kv_a',4.2,None]]
    if k=='khr': return ([['glz_a' if kind in('shop','brand','cafe','food') else 'kv_a',3.9,None]] if n%2 else [])+[['khr_u',6.2,None]]*(n//2) or [['kv_a',3.9,None]]
    if k=='dom' and n in(4,5) and VAR[0]<.55: return ([['kv_up',3.2,None]] if n==5 else [])+[['khr_u',6.0,None]]*2
    if k=='dom': return fl(n,n%2==0 and kind!='shop' and n==4 and VAR[0]<.45)
    if k=='doms': return [ground]+new(n-1)
    if k=='twr': return [ground]+[['twr_u',3.05*(n-1),None]]
    if k=='col': return [[['pub_b','col_a','pub_b'],9.2 if n<3 else 9.9,None]]+([['neo_m',3.4,None]] if n>3 else [])
    if k=='bnk': return [['bnk_a',10.4,None]]+[['neo_m',3.4,None]]*max(0,n-3)
    if k=='rib': return [['kv_a',4.0,RED],['htl_u',3.4,RED],['rib_u',3.5*(n-2),None]]
    if k=='bay': return [['kv_a',4.0,None],['bay_u',7.2,None]]
    if k=='gls': return [['gl9',9.0,None]]
    if k=='mal': return [['mal_a',9.0 if n<4 else 10.5,None]]+([['rib_u',3.4*(n-2),'6a625c']] if n>3 else [])
    if k=='fence': return [['fen_a',2.9,None]]
    if k in('so_a','kb_a','mah_a','mah_c','mah_b','mah_e'): return [[k,3.6,None]]+[[{'kb_a':'kb_up'}.get(k,'htl_u' if k!='mah_e' else 'kb_up'),3.1,None]]*(n-1)
    raise KeyError(k)
BACK={'glz_a':'wpl_plain','caf_a':'wpl_plain','neo_g':'neo_m','mal_a':'wst_plain','arc_a':'arc_u','bnk_a':'neo_m','col_a':'pub_b','rc_b':'rc_a','fen_a':'fen_a','gl9':'gl9'}
PLAINT={'rc':'wpl_plain','yb':'rus_plain','arc':'wbr_plain','neo':'wst_plain','glz':'wpl_plain','cafe':'wpl_plain','htl':'wpl_plain','sov':'wst_plain','khr':'wpl_plain','dom':'pub_plain','doms':'wpl_plain','twr':'wst_plain','col':'wst_plain','bnk':'wst_plain','rib':'wst_plain','bay':'wbr_plain','gls':'wst_plain','mal':'wst_plain','fence':'wpl_plain','kb_a':'rus_plain','so_a':'wpl_plain','mah_e':'rus_plain','mah_b':'rus_plain'}
ROOF={'rc':['zinc','zinc','red'],'yb':['zinc','slate','red'],'arc':['zinc','red','flat'],'neo':['flat'],'glz':['flat','flat','zinc'],'cafe':['flat','zinc'],'htl':['red','flat'],'sov':['flat','low_zinc'],'khr':['low_zinc','flat'],'fence':['zinc'],'bay':['flat']}
PAINT=['f4f0e6','f3e6cc','f0dcb8','ecd4a4','e4ece2','dfe8e6','f0dcd2','e9e7e0','f2e2d4']; BRK=['e2c49c','d8b88c','cfae86','e6d0ac','c9a27a']; WORN=['efe6d4','e6d6bc','e2d2b4','e0e6de','ead8c8','e6e4dc']
def jit(h,r,a=9): d=r.randint(-a,a); return ''.join('%02x'%max(0,min(255,int(h[i:i+2],16)+d+r.randint(-3,3))) for i in(0,2,4))
def make(b,i,k,n,tint,kind,src,r):
    VAR[0]=random.Random(b['id']*3+1).random(); q=stack(k,n,kind); lk=dict(k=k,stack=q,back=[[BACK.get(t[0] if isinstance(t[0],str) else t[0][0],t[0] if isinstance(t[0],str) else t[0][0]),t[1],t[2]] for t in q],tint=tint,plain=PLAINT.get(k,'wpl_plain'),roof=r.choice(ROOF.get(k,['flat'])) if k in ROOF else 'flat' if k not in('so_a','kb_a','mah_a','mah_b','mah_c','mah_e') else r.choice(['zinc','slate','zinc','red']),kind=kind,src=src,poi=[[x,z,CELL.get(kk,'glz_a'),kk] for kk,x,z in at.get(i,[]) if kk not in INST],inst=next(([x,z,kk] for kk,x,z in at.get(i,[]) if kk in INST),None))
    lk['par']={'neo':1.0,'col':1.1,'bnk':1.0,'sov':.7,'fence':.0}.get(k,.55); lk['pt']='par_b' if k in('neo','col','bnk') else 'par_a' if k in('rc','arc') and lk['roof']=='flat' else None
    b['look']=lk
stat=collections.Counter(); LI=[]
for i,b in enumerate(B):
    o=OLD.get(b['id']); b['name']=b.pop('n',''); b['a']=round(Q[i].area,1); b['h']=o['h'] if o else None; b.setdefault('lv',1)
    if b['id'] in LAB:
        a=LAB[b['id']]; r=random.Random(b['id']); b['lv']=a['n']; b['st']=b['st'] or 'shop'
        if b['st']=='sacred': continue
        make(b,i,a['k'],a['n'],a['tint'],a['kind'],'photo',r); LI.append(i); stat['photo '+a['k']]+=1
    elif b['st']=='sacred': stat['stays sacred']+=1
CT=STRtree([Q[i].centroid for i in LI]); RN={i:road(Q[i]) for i in LI}
SMALL=('rc','arc','neo','glz','cafe','yb','htl')
for i,b in enumerate(B):
    if b.get('look') or b['st']=='sacred': continue
    r=random.Random(b['id']*31+5); p=Q[i]; c=p.centroid; near=DM[i]<26; st=b['st']; ks=[k for k,_,_ in at.get(i,[])]; ins=next((k for k in ks if k in INST),None); lv=b['lv'] or 1; A=p.area
    if (c.x+94)**2+(c.y-281)**2<230**2 and A>160 and st in('public','shop','flats','hotel') and near: make(b,i,'col' if A>700 else 'neo',2 if A<=700 else max(2,min(3,lv)),['f0e4cc'],ins or 'office','statue',r); stat['statue']+=1; continue
    if ins=='hotel' and A>90: make(b,i,r.choice(['htl','neo','rc','arc']),max(2,min(lv,4)),[jit(r.choice(PAINT),r)],'hotel','place',r); stat['place hotel']+=1; continue
    if ins=='bank' and A>150: make(b,i,'bnk' if A>350 and r.random()<.5 else 'neo',max(2,lv),[jit('f0e6d0',r)],'bank','place',r); stat['place bank']+=1; continue
    if ins in('school','university','clinic') and A>260: make(b,i,'sov',max(2,min(lv,4)),[jit(r.choice(['f2e8d2','ece6d8','f0ead8','e8dcc4']),r)],ins,'place',r); stat['place '+ins]+=1; continue
    if ins in('theatre','library','museum','hall','office') and A>420: make(b,i,'col',max(2,min(lv,3)),[jit('efe4cc',r)],ins,'place',r); stat['place '+ins]+=1; continue
    if st=='flats' or lv>=4 and st!='public':
        if near: k=r.choice(['khr','khr','doms','dom']) if lv<=5 else 'twr' if lv>=7 else 'doms'
        else: k='dom' if lv<=5 else 'twr'
        make(b,i,k,lv if lv>1 else 4,[jit(r.choice(['f0e6d0','f2dcc0','eae4d8','f0d8b0','e6ddd0','dfe6e4']),r)],'shop' if near else None,'flats',r); stat['flats '+k]+=1; continue
    if near:
        rn=road(p); nb=sorted((int(j) for j in CT.query(c.buffer(140))),key=lambda j:Q[LI[j]].distance(p)+(0 if RN[LI[j]]==rn else 60)); nb=[LI[j] for j in nb if B[LI[j]]['look']['k'] in SMALL][:4]
        if nb:
            w=[1/(1+j) for j in range(len(nb))]; o=B[r.choices(nb,w)[0]]['look']; k=o['k']; n=len(o['stack'])
            if A<110: n=min(n,1+(r.random()<.35))
            elif A<240: n=min(n,2)
            if k in('neo',) and A<120: k='rc' if r.random()<.5 else 'glz'
            if k=='cafe' and not any(q in('cafe','restaurant','fastfood') for q in ks): k=r.choice(['glz','rc','arc'])
            if any(q in('cafe','restaurant') for q in ks) and r.random()<.6: k='cafe'
            t=[jit(r.choice(o['tint']),r,12)]
            if k in('rc','glz','htl') and int(t[0][:2],16)<150: t=[jit(r.choice(PAINT),r)]
            make(b,i,k,n,t,None,'neighbour',r); stat['neighbour '+k]+=1; continue
        k=r.choices(['rc','yb','arc','glz','htl'],[.36,.2,.16,.2,.08])[0]; n=min(lv,3) if lv>1 else 1+(r.random()<.25 and A>100); make(b,i,k,n,[jit(r.choice(BRK if k in('yb','arc') else PAINT),r)],None,'street',r); stat['street '+k]+=1; continue
    if st=='public' and A>300: make(b,i,'sov',max(2,min(lv,4)),[jit('ece2cc',r)],None,'yard',r); stat['yard sov']+=1; continue
    if st is None and A>450 or st=='shed': make(b,i,'fence',1,[jit('dcd6ca',r)],None,'yard',r); b['look']['stack']=[['wpl_plain',4.6,None]]; b['look']['back']=b['look']['stack']; stat['yard shed']+=1; continue
    if st=='russian': k=r.choices(['rc','yb','arc','kb_a'],[.45,.25,.15,.15])[0]
    else: k=r.choices(['so_a','kb_a','yb','mah_a','mah_b','mah_c','mah_e','rc'],[.24,.17,.17,.08,.08,.08,.10,.08])[0]
    make(b,i,k,min(lv,3),[jit(r.choice(BRK if k in('yb','arc','kb_a','mah_b','mah_e') else WORN if k!='rc' else PAINT),r)],None,'yard',r); stat['yard '+k]+=1
# ---- houses that are known by their shape: towers, spires, domes, porticoes
import numpy as np
def frame(p,tx,tz):
    """the face of a house that looks towards a direction: its middle, along it, out of it, width, depth"""
    q=np.array(p.minimum_rotated_rectangle.exterior.coords)[:4]; c=q.mean(0); best=None
    for i in range(4):
        a,b=q[i],q[(i+1)%4]; m=(a+b)/2; n=(m-c)/np.hypot(*(m-c)); s=n[0]*tx+n[1]*tz
        if best is None or s>best[0]: best=(s,m,(b-a)/np.hypot(*(b-a)),n,np.hypot(*(b-a)),2*np.hypot(*(m-c)))
    return best[1:]
def rect(f,a,w,din,dout): o,u,n,_,_=f; return Polygon([tuple(o+u*(a+s*w/2)+n*t) for s,t in((-1,-din),(1,-din),(1,dout),(-1,dout))])
def octa(c,r,k=8): return Polygon([(c[0]+r*math.cos(math.pi*(2*i+1)/k),c[1]+r*math.sin(math.pi*(2*i+1)/k)) for i in range(k)])
NB=[]; IDX={b['id']:i for i,b in enumerate(B)}; NID=[8000000000]
def look(k,st,tint,plain,**kw): d=dict(k=k,stack=st,back=st,tint=tint,plain=plain,roof='flat',kind=None,src='landmark',poi=[],inst=None,par=.5,pt=None); d.update(kw); return d
def piece(p,lk,name=''):
    NID[0]+=1; b=dict(id=NID[0],p=[[[round(x,3),round(z,3)] for x,z in p.exterior.coords[:-1]]],lv=2,st='public',name=name,a=p.area,h=None,look=lk); NB.append(b); return b
def cutout(b,p):
    q=Polygon(b['p'][0],b['p'][1:]).buffer(0).difference(p.buffer(.01,join_style=2)); q=max(q.geoms,key=lambda a:a.area) if q.geom_type=='MultiPolygon' else q; b['p']=[[[round(x,3),round(z,3)] for x,z in r.coords[:-1]] for r in [q.exterior]+list(q.interiors)]
def onion(r,h): return [(r*.55,0),(r*.62,h*.06),(r*.95,h*.22),(r,h*.34),(r*.9,h*.48),(r*.62,h*.64),(r*.30,h*.78),(r*.10,h*.92),(.0,h)]
def cap(c,dy,prof,col,n=8,rot=0): return dict(x=float(c[0]),z=float(c[1]),dy=dy,prof=prof,col=col,n=n,rot=rot)
GOLD=(.80,.58,.18); TURQ=(.09,.42,.40); GRN=(.12,.30,.24)
def by(i): return B[IDX[i]] if i in IDX else None
b=by(201223989)      # the Catholic church: brown brick, one tall tower over the door
if b:
    p=Polygon(b['p'][0]); f=frame(p,.75,-.65); T='b08e66'; t=rect(f,0,5.8,4.6,1.3); ang=math.atan2(f[1][1],f[1][0]); c=np.array(t.centroid.coords[0]); cutout(b,t); b['look']=look('church',[['arc_u',9.0,None,1]],[T],'wbr_plain',roof='red',par=.4); b['st']='public'
    piece(t,look('church',[['arc_a',6.4,None,1],['arc_u',5.4,None,1],['arc_u',5.0,None,1]],[T],'wbr_plain',par=.9,caps=[cap(c,.0,[(4.0,0),(3.4,.6),(0,6.4)],(.30,.27,.22),4,ang+math.pi/4)]+[cap(c+f[1]*a*2.5+f[2]*d*2.5,.4,[(.55,0),(.55,1.5),(0,3.2)],(.62,.48,.33),4,ang+math.pi/4) for a in(-1,1) for d in(-1,1)]))
    for a in(-1,1): q=rect(f,a*(f[3]/2-.9),1.8,1.4,.5); cutout(b,q); piece(q,look('church',[['wbr_plain',10.6,None,1]],[T],'wbr_plain',par=.3,caps=[cap(q.centroid.coords[0],.2,[(1.2,0),(0,2.2)],(.62,.48,.33),4,ang+math.pi/4)]))
b=by(201223897)      # the cathedral of St Alexius: warm brick, a bell tower with a green tent, small onion domes
if b:
    p=Polygon(b['p'][0]); f=frame(p,-.78,.62); T='c8906e'; ang=math.atan2(f[1][1],f[1][0]); t=rect(f,0,7.6,8.5,-.9).intersection(p.buffer(1.5)); t=rect(f,0,7.6,8.5,-.9); c=np.array(t.centroid.coords[0]); cutout(b,t); m=np.array(p.centroid.coords[0])-f[2]*3
    b['look']=look('church',[['arc_u',9.5,None,1]],[T],'wbr_plain',roof='low_zinc',par=.5,caps=[cap(m,2.0,[(4.6,-1.5),(4.6,4.2),(5.0,4.4),(4.4,5.2),(2.6,8.0),(1.0,9.6)],TURQ,16),cap(m,11.4,onion(1.5,3.6),GOLD,16)]+[cap(m+f[1]*a*7.5+f[2]*d*7.5,1.2,[(1.5,-1),(1.5,2.6)]+[(x,2.6+y) for x,y in onion(1.75,3.4)],TURQ,12) for a in(-1,1) for d in(-1,1)]); b['st']='public'
    piece(t,look('church',[['arc_a',7.0,None,1],['arc_u',6.0,None,1],['arc_u',5.6,None,1]],[T,'cf9a78'],'wbr_plain',par=.8,caps=[cap(c,0,[(3.5,0),(3.5,4.6),(3.9,4.8),(2.9,6.2),(1.1,11.5),(.7,12.2)],TURQ,8,math.pi/8+ang),cap(c,12.0,onion(1.1,2.8),GOLD,14)]+[cap(c+f[1]*a*3.1+f[2]*d*3.1,.2,[(.7,0),(.7,1.5)]+[(x,1.5+y) for x,y in onion(.8,1.9)],TURQ,8) for a in(-1,1) for d in(-1,1)]))
b=by(211095433)      # Pokrov church
if b:
    p=Polygon(b['p'][0]); f=frame(p,-.3,.95); T='efe8da'; ang=math.atan2(f[1][1],f[1][0]); m=np.array(p.centroid.coords[0])-f[2]*3; BL_=(.10,.26,.46); b['look']=look('church',[['arc_u',7.6,None,1]],[T],'wpl_plain',roof='low_zinc',par=.5,caps=[cap(m,1.6,[(3.6,-1.4),(3.6,3.8),(3.9,4.0),(2.4,5.6),(1.0,8.6)],BL_,8),cap(m,10.1,onion(1.2,3.0),GOLD,14)]+[cap(m+f[1]*a*5.5+f[2]*d*5.5,1.0,[(1.1,-1),(1.1,1.9)]+[(x,1.9+y) for x,y in onion(1.3,2.7)],BL_,10) for a in(-1,1) for d in(-1,1)]); b['st']='public'
b=by(450921348)      # the Armenian church: peach walls, a little open belfry
if b:
    p=Polygon(b['p'][0]); f=frame(p,-.6,.8); T='f3cd92'; ang=math.atan2(f[1][1],f[1][0]); t=rect(f,0,9.0,15,1.2); c=np.array(rect(f,0,3.2,2.6,.9).centroid.coords[0]); cutout(b,t); b['look']=look('rc',[[['rc_a','rc_b','rc_a'],4.6,None]],['f3e2c0'],'wpl_plain',roof='low_red'); b['st']='public'
    piece(t,look('church',[['arc_a',7.4,None,1]],[T],'wpl_plain',roof='red',par=.4,caps=[cap(c,.9,[(1.6,-.9),(1.6,1.0),(1.9,1.1),(1.9,1.3),(1.25,1.3),(1.25,3.4),(1.7,3.5),(1.5,4.0),(.9,4.7),(0,5.0)],(.86,.70,.46),12)]))
b=by(203574021)      # the library: brown brick, two round towers with white spires either side of the door
if b:
    p=Polygon(b['p'][0]); f=frame(p,.95,-.3); T='94694c'; ang=math.atan2(f[1][1],f[1][0]); o=f[0]
    e=max((LineString([p.exterior.coords[i],p.exterior.coords[i+1]]) for i in range(len(p.exterior.coords)-1)),key=lambda l:l.length*(1 if (np.array(l.centroid.coords[0])-np.array(p.centroid.coords[0]))@f[2]>4 else 0)); o=np.array(e.centroid.coords[0]); f=(o,f[1],f[2],f[3],f[4]); t=rect(f,0,13.0,7.0,.7); cutout(b,t); b['look']=look('church',[['arc_a',5.4,None,1]],[T],'wbr_plain',roof='flat',par=.9,pt='par_b'); b['st']='public'
    q=t
    for a in(-1,1): w=octa(o+f[1]*a*7.6+f[2]*.4,2.0); q=q.difference(w.buffer(.01)); cutout(b,w); piece(w,look('church',[['wbr_plain',10.4,None,1]],[T],'wbr_plain',par=.5,caps=[cap(w.centroid.coords[0],.0,[(2.35,-1.2),(2.35,.4),(1.75,.5),(1.35,1.2),(.0,9.4)],(.84,.85,.84),10)]))
    q=max(q.geoms,key=lambda a:a.area) if q.geom_type=='MultiPolygon' else q; piece(q,look('church',[['arc_a',5.6,None,1],['arc_u',3.4,None,1]],[T],'wbr_plain',par=1.2,pt='par_a',inst=[float(o[0]),float(o[1]),'library']))
b=next((b for b in B if b['id']%1000000==548067 and b['a']>800),None)      # the youth centre: a colonnade and a blue glass dome over the round hall
if b:
    p=Polygon(b['p'][0]); f=frame(p,-.6,.75); c=np.array(p.representative_point().coords[0]); c=np.array(min(p.exterior.coords,key=lambda q:math.hypot(q[0]+760,q[1]-471))); c=c-(c-np.array(p.centroid.coords[0]))/math.hypot(*(c-np.array(p.centroid.coords[0])))*13; w=octa(c,11.5,20); cutout(b,w); b['look']=look('col',[['col_a',9.2,None]],['ecdcc6'],'wst_plain',par=1.0,pt='par_b'); b['st']='public'
    piece(w,look('col',[['sov_u',10.4,None,1]],['ecdcc6'],'wst_plain',par=1.0,caps=[cap(c,.2,[(9.6*math.cos(t),3.6*math.sin(t)) for t in [k*math.pi/16 for k in range(9)]],(.07,.27,.55),24)],inst=[-760,471,'youth']))
b=by(1113108992)      # the post office: white stucco, a gabled entrance
if b:
    p=Polygon(b['p'][0]); f=frame(p,-1,.1); t=rect(f,6,9.2,3,1.4); cutout(b,t); b['look']=look('rc',[['rc_a',5.0,None,1]],['f6f6f2'],'wpl_plain',roof='low_zinc'); b['st']='public'; o=f[0]+f[1]*6; piece(t,look('rc',[['arc_a',6.6,None,1]],['f8f8f5'],'wpl_plain',par=1.5,pt='par_a',inst=[float(o[0]),float(o[1]),'post']))
for i,k,n,t in((213410727,'rc',1,'86bcc6'),(283411214,'arc',2,'cba877'),(281512104,'arc',2,'d2ae82'),(210907842,'rc',1,'efe0c2'),(304600245,'arc',2,'dcbc90')):
    b=by(i)
    if b and b['id'] not in LAB: make(b,IDX[i],k,n,[t],None,'landmark',random.Random(i)); b['st']='public'; b['lv']=n
b=by(412915335)      # the caravanserai by the bazaar
if b: b['look']=look('mad',[['mad_a',5.2,None,1]],['f2dcae'],'wpl_plain',par=.5); b['st']='public'
def portico(i,tx,tz,w,n,tint,din=4,dout=2.4,off=0):      # columns before the middle of a government house
    b=by(i)
    if not b: print('no',i); return
    p=Polygon(b['p'][0],b['p'][1:]); f=frame(p,tx,tz); t=rect(f,off,w,din,dout); cutout(b,t); lk=b['look']; o=f[0]+f[1]*off; piece(t,look('col',[['col_a',9.9,None,1]]+([['neo_m',3.4,None]] if n>3 else []),[tint],'wst_plain',par=1.5,pt='par_a',inst=lk.get('inst') and [float(o[0]),float(o[1]),lk['inst'][2]] or [float(o[0]),float(o[1]),lk.get('kind') or 'office'])); lk['inst']=None; lk['kind']=None
portico(201254090,.85,-.5,27,3,'f4f1ea')
B+=NB; print('landmark pieces',len(NB))
for b in B: b['st']=b['st'] or 'mahalla'; b['lv']=b['lv'] or 1
L['buildings']=B; json.dump(L,open(sys.argv[7],'w'),ensure_ascii=False); print(len(B)); [print('  ',k,v) for k,v in sorted(stat.items())]
