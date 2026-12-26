# name boards over the doors of shops, hotels, schools ... (all names invented; the pictures are the owner's: assets/samarkand-signs)
# usage: signs.py W full.pkl LIGHT MODELS SIGNS LOGOS   -> W/game/bin/boards.json/.bin, MODELS/boards.webp; food places get the cafe front (full.pkl is changed)
import sys,json,math,pickle,random,collections,numpy as np
from PIL import Image,ImageDraw,ImageFont
from shapely.geometry import Point,Polygon,LineString,box
from shapely.strtree import STRtree
from shapely import affinity
W,PKL,LT,MOD,ART,LOGO=sys.argv[1:7]; import os; L=json.load(open(W+'/out/layout2.json')); D=pickle.load(open(PKL,'rb')); rnd=random.Random(29)
S=np.load(W+'/out/fronts.npz'); A=np.load(LT+'/walls_uv.npz'); P_,AW,AH=A['P'],int(A['AW']),int(A['AH']); WA=D['walls']; U=D['units']; TW=lambda t:float(S[t+'_size'][0]); TH=lambda t:float(S[t+'_size'][1])
UC=np.array([(u[1]+u[4]*u[6]*TW(u[0])/2,u[3]+u[5]*u[6]*TW(u[0])/2) for u in U]); UY=np.array([u[2] for u in U]); _m={}
for u in U: _m[u[8]]=min(_m.get(u[8],1e9),u[2])
low=np.array([u[2]<_m[u[8]]+.4 and u[2]-WA[u[8]][4]<4.5 for u in U])
# ---- the words
POOL=dict(
 restaurant=['ZARKOKIL','OLTIN QOʻRGʻON','NAQSHIN AYVON','SOHIL BOGʻ','SHIRMON','DASTURXON SHOHI','NILUFAR AYVONI','CHOʻGʻ VA TANDIR','MOVIY GUMBAZ','KARVON OSHXONA','ANORZOR','QIROL TAOMLARI','YETTI ZIRA','BOGʻISHAMOL SOYASI','HOVUZ BOʻYI'],
 cafe=['BODOM QAHVA','SHABADA','PIYOLA','YALPIZ CHOY','NOVVOT','MURABBO','OQSHOM KAFE','DAMLAMA','QOʻSH CHINOR','LOLA KAFE','IKKI STUL','GILOSCHA'],
 fastfood=['QARSILDOQ','ISSIQ LAVASH','TEZ TOMOQ','QOʻSH KOTLET','PISHLOQLI','OLOV BURGER','TANDIR SOMSA','CHAQQON DONER','SARIQ TOVUQ'],
 travel=['KARVON YOʻLI','OQ YELKAN SAYOHAT','YETTI IQLIM','UFQ TUR'],learning=['BILIMDON','ZAKO OʻQUV MARKAZI','ILM CHASHMASI','TIL VA DUNYO'],perfume=['IFORI ATIR','GUL NAFASI','ANBAR','RAYHON HIDI'],gold=['TILLA UZUK','JAVOHIR SAROYI','DURDONA','OLTIN BALDOQ'],books=['VARAQ','KITOB JAVONI','QALAM VA KITOB'],dentist=['OPPOQ TISH','MARVARID STOMATOLOGIYA','DURTISH'],copy=['NUSXA MARKAZI','TEZKOR BOSMA'],insurance=['ISHONCH SUGʻURTA','SOYABON SUGʻURTA'],tools=['USTA QOʻLI','ASBOB OLAMI'],notary=['NOTARIUS'],optics=['TINIQ NIGOH','OYNAK UYI'],toys=['OʻYINCHOQ SAROYI','AYIQCHA'],post=['POCHTA'],furniture=['SHINAM UY MEBEL'],
 any_=['YANGI BOʻSTON','ORZU DOʻKONI','SARISHTA','BARAKALI SAVAT','GILAM SAROYI','ADRAS UYI','UY-ROʻZGʻOR','SOVGʻALAR','CHINNI OLAMI','YORUGʻ CHIROQ','PARDA VA GILAM','NOZIK DID','SAMO TEXNIKA','ATLAS ZAMON','SERHOSIL SUPERMARKET','TOʻKIN SAVAT','KIYIM-KECHAK','POYABZAL','MAISHIY TEXNIKA','BOLALAR KIYIMI','MILLIY LIBOSLAR','GILAMLAR','KANSELYARIYA','ISSIQ NON','SHIRINLIKLAR','SUT VA QATIQ','GOʻSHT DOʻKONI','EHTIYOT QISMLAR','GULLAR','SARTAROSHXONA','ZIRAVORLAR','CHOY VA QAHVA','IDISH-TOVOQ','SUMKALAR','SOATLAR','MEBEL SALONI','ELEKTR MOLLARI','BOʻYOQLAR','SANTEXNIKA','TIKUV ATELYESI','GOʻZALLIK SALONI','FOTO STUDIYA','KOMPYUTERLAR','VELOSIPEDLAR','SPORT MOLLARI','XALATLAR','PAYPOQ OLAMI','QURUQ MEVALAR','ASAL UYI','BALIQ DOʻKONI','MUZQAYMOQ','DAZMOL-KIR YUVISH','KALIT YASASH','CHARM BUYUMLAR','DOʻPPILAR'],
 hotel=['QIROL PLAZA','MOVIY OSMON','KARVON YULDUZI','IPAK TUN','ANOR SHABISTONI','OLTIN KALIT','SAMO REZIDENS','CHINOR SOYASI','NAQSHBAND SAROY','YETTI QAVAT','OQ LAYLAK','TONGGI SHABADA','SHOHRUX SAROYI','FAYZLI HOVLI','ZAR GUMBAZ','SOKIN BOGʻ','OY NURI','LOJUVARD','KOʻHNA KOʻCHA','SARVINOZ','MEHR UYI','AFSONA','GULISTON HOVLI','XONATLAS','NURLI AYVON','OLTIN VODIY','KUMUSH TOGʻ','SHARQ OQSHOMI','TURNA','BOGʻI BEHISHT'],
 bank=['QIROL BANK','OLTIN TANGA BANK','ZAR SARMOYA BANK','ISHONCH OMONAT BANK'],hall=['SHODIYONA','BAXT SAROYI','OQ OQQUSH','ZARRIN KECHA'],office=['BIZNES MARKAZ','ISHBILARMONLAR UYI','ZAMON OFIS MARKAZI'],mall=['YULDUZ SAVDO MARKAZI','QIROL SAVDO MARKAZI','KATTA BOZORCHA'])
slug=lambda t:t.lower().translate({ord(c):None for c in "ʻ‘’'"}).replace(' ','_')
EXT={d+f.rsplit('.',1)[0]:f'{d}/{f}' for d in(ART,LOGO) for f in os.listdir(d) if f.endswith(('.png','.webp'))}; HAVE={k[len(ART):] for k,v in EXT.items() if v.startswith(ART+'/')}; LOGOS={k[len(LOGO):] for k,v in EXT.items() if v.startswith(LOGO+'/')}
POOL.update(pharmacy=['YASHIL BARG'],phone=['SAMO TELEKOM','SAMO TELEKOM','SAMO TEXNIKA'],hair=['SARTAROSHXONA','GOʻZALLIK SALONI','NOZIK DID'],flowers=['GULLAR'],bread=['ISSIQ NON'],gift=['SOVGʻALAR','CHINNI OLAMI'],furniture=['MEBEL SALONI'],insurance=['ISHONCH SUGʻURTA'],
 clothes=['KIYIM-KECHAK','ADRAS UYI','ATLAS ZAMON','MILLIY LIBOSLAR','XALATLAR','PAYPOQ OLAMI','DOʻPPILAR','POYABZAL','CHARM BUYUMLAR','TIKUV ATELYESI','YANGI BOʻSTON','ORZU DOʻKONI'],food=['SOFIY SUPERMARKET','TOʻKIN SAVAT','BARAKALI SAVAT','GOʻSHT DOʻKONI','BALIQ DOʻKONI','SUT VA QATIQ','QURUQ MEVALAR','ZIRAVORLAR','SHIRINLIKLAR','CHOY VA QAHVA','MUZQAYMOQ','ASAL UYI','BULOQ'],mall=['SOFIY SUPERMARKET','TOʻKIN SAVAT','BARAKALI SAVAT'])
POOL['any_']+=['SAMO TELEKOM','CHINOR','BULOQ']; POOL['optics']+=['OPTIK NIGOH']
POOL={k:[t for t in v if slug(t) in HAVE] for k,v in POOL.items()}; assert all(POOL.values()),[k for k,v in POOL.items() if not v]
SUB=dict(restaurant='RESTORAN',cafe='KAFE',fastfood='TEZ TAYYOR TAOMLAR',travel='SAYOHAT AGENTLIGI',learning='',perfume='ATIRLAR',gold='ZARGARLIK',books='KITOBLAR',dentist='',copy='',insurance='',tools='QURILISH MOLLARI',notary='',optics='OPTIKA',toys='',post='',furniture='',any_='',hotel='MEHMONXONA',bank='',hall='TOʻYXONA',office='',mall='')
FIX=dict(school='MAKTAB',kinder='BOLALAR BOGʻCHASI',clinic='OILAVIY POLIKLINIKA',museum='MUZEY',library='KUTUBXONA',theatre='TEATR',university='UNIVERSITET',youth='YOSHLAR MARKAZI',post='POCHTA')
#   style: ground, letters, letters shine (else: the whole box does), font
F='/usr/share/fonts/'; import subprocess; fc=lambda q:subprocess.run(['fc-match','-f','%{file}',q],capture_output=True,text=True).stdout
FN=dict(sans=fc('Inter Display:style=Bold'),black=fc('Inter Display:style=Black'),serif=fc('Caladea:style=Bold'),light=fc('Inter Display:style=Medium'),round=fc('Carlito:style=Bold'))
STY=dict(restaurant=[('4a1a1c','e6c98f',1,'serif'),('26231f','e2c188',1,'serif'),('1f3a33','ecdcb4',1,'round'),('5b3a22','f3e3c2',1,'round')],cafe=[('2b2622','f0e4d2',1,'round'),('3b4a3a','f1ead8',1,'round'),('6a4630','f5e8d4',1,'serif'),('e9e2d4','3a2a20',0,'round')],fastfood=[('a5241c','f7ead0',0,'black'),('d79a1e','2a1a12',0,'black'),('23211f','e9a53a',1,'black')],
 hotel=[('1d2a44','e7cf9a',1,'serif'),('2a2725','ead3a4',1,'serif'),('3f2a1d','ecd8b0',1,'serif'),('e8e3d8','40352a',0,'serif')],bank=[('12463c','eef2ee',1,'sans'),('1a3563','eef1f6',1,'sans')],hall=[('e9e4da','8a6a2c',0,'serif'),('3a1730','ecd09a',1,'serif')],gold=[('221d1a','e6c065',1,'serif')],perfume=[('2b2030','e9cfe0',1,'serif')],
 inst=[('23456e','f2f4f6',0,'sans'),('2f4a3f','f2f2ec',0,'sans'),('e6e6e2','24406a',0,'sans')],any_=[('2a3f5a','f0f2f4',0,'sans'),('7a2430','f6eee2',0,'sans'),('2f5a48','f4f2e6',0,'sans'),('e6e3dc','2c2c2e',0,'sans'),('34363a','f0f0ee',1,'sans'),('b7772a','fdf6e8',0,'sans'),('52406e','f3eef8',0,'round')])
hx=lambda s:tuple(int(s[i:i+2],16) for i in(0,2,4))
HP=112; WP=560; ATL=4096; ATH=int(os.environ.get('BOARDH','4096')); atlas=np.zeros((ATH,ATL,4),np.uint8); cur=[0,0]; CELLS={}; count=collections.Counter()
def art(name,folder,w,h):
    im=Image.open(EXT[folder+name]).convert('RGB'); q=np.asarray(im.resize((w,h),Image.LANCZOS)).astype(float)
    if folder==LOGO: return np.dstack([q,np.full((h,w),118.)]).clip(0,255).astype(np.uint8)
    # after dark: the letters and the star shine, the board itself is lit by the lamps above it
    l=q@[.3,.59,.11]; m=np.clip((l-np.median(l,1,keepdims=True)-46)/60,0,1); return np.dstack([q,52+m*203]).clip(0,255).astype(np.uint8)
row=[HP]
def cell(text,sub='',st=None,logo=False):
    k=(slug(text),logo)
    if k in CELLS: return CELLS[k]
    w,h=(564,220) if logo else (WP,HP); a=art(k[0],LOGO if logo else ART,w,h); g=4
    if cur[0]+w+2*g>ATL or h!=row[0]: cur[0]=0; cur[1]+=(row[0]+2*g if cur[1]+cur[0]+len(CELLS) else 0); row[0]=h
    assert cur[1]+h+2*g<=ATH,'the sheet of boards is full'
    x,y=cur; atlas[y:y+h+2*g,x:x+w+2*g]=np.pad(a,((g,g),(g,g),(0,0)),'edge'); cur[0]+=w+2*g; CELLS[k]=(x+g,y+g,w,h); return CELLS[k]
for f in sorted(LOGOS): cell(f,logo=True)
SHOPS=dict(shop1='pharmacy',shop0='bread',shop2='hair',shop3='food',shop4='flowers',shop5='phone',shop7='clothes',shop8='gift'); PAIR=('glz_a','neo_g','mal_a')      # wide windows: two shops side by side
# ---- where on each front a board belongs: middle height, height, how far out, how much of the width (0: as long as its words)
BAND=dict(glz_a=(3.26,.76,.15,0),caf_a=(3.26,.80,.15,0),neo_g=(3.52,.70,.28,0),arc_a=(3.76,.60,.30,0),mal_a=(3.87,.80,.14,0),rc_a=(3.82,.70,.32,0),kv_a=(3.46,.62,.28,0),sov_u=(3.62,.80,.47,0),htl_u=(3.26,.68,.36,0),pub_a=(3.52,.56,.32,0),pub_b=(8.38,.80,.34,0),col_a=(7.72,.80,.85,0),bnk_a=(4.62,1.0,.30,0),khr_u=(2.94,.52,.24,0),yb_a=(3.30,.50,.22,0),so_a=(3.24,.48,.22,0),kb_a=(3.30,.50,.22,0),gl9=(3.4,.8,.2,0),arc_u=(3.6,.60,.24,0))
BAND.update({t:(3.13,.67,.19,.925) for t in SHOPS})
Q=[]; used=set()
LOOK={}; BIG=[]
def board(j,text,sub,st,shift=0):
    st=LOOK.setdefault((text,sub),st)
    u=U[j]; t=u[0]; yc,h,out,full=BAND[t]; x,y,w,hp=cell(text); Wd=u[6]*TW(t)*(.5 if t in PAIR else 1); sy=u[7]; wl=h*w/hp; yc=min(yc*sy,WA[u[8]][5]-u[2]-h/2+.12)
    if wl>Wd*.94: h*=Wd*.94/wl; wl=Wd*.94
    fl=max(wl,Wd*full); Q.append((j,yc,h,out,wl,fl,(x,y,w,hp),slug(text),shift)); used.add(j)
def pair(j,x,z,text): # the named shop on the side its place is known for, a neighbour beside it
    if U[j][0] not in PAIR: board(j,text,'',None); return
    a=U[j][6]*TW(U[j][0])/4; n=np.array([-U[j][5],0,U[j][4]]); r=np.cross([0,1.,0],n); s_=1 if (x-UC[j][0])*r[0]+(z-UC[j][1])*r[2]>0 else -1; board(j,text,'',None,s_*a)
    if rnd.random()<.8: board(j,pick('any_',*UC[j]),'',None,-s_*a)
def near(x,z,R,kinds,own=None):
    d=np.hypot(UC[:,0]-x,UC[:,1]-z); best=None
    for j in np.argsort(d)[:60]:
        if d[j]>R: break
        if low[j] and U[j][0] in kinds and j not in used and (own is None or own.distance(Point(UC[j]))<1.6): return int(j)
last={}
def pick(kind,x,z):
    p=POOL.get(kind,POOL['any_']); q=last.setdefault(kind,[]); c=sorted(range(len(p)),key=lambda i:(sum(1 for a,b,k in q if k==i and math.hypot(a-x,b-z)<900)*10+sum(1 for a,b,k in q if k==i)+rnd.random()*.9)); q.append((x,z,c[0])); return p[c[0]]
RD=[(LineString(r['p']),{'primary':1.,'trunk':1.,'secondary':1.1,'tertiary':1.4}.get(r['kind'],2.2)) for r in L['roads'] if r['kind'] in('primary','trunk','secondary','tertiary','residential','unclassified','living_street')]; RT=STRtree([r[0] for r in RD])
def toroad(j):
    p=Point(UC[j]); u=U[j]; nx,nz=-u[5],u[4]; b=99.
    for i in RT.query(p.buffer(60)): q=RD[i][0].interpolate(RD[i][0].project(p)); d=math.hypot(q.x-p.x,q.y-p.y); f=((q.x-p.x)*nx+(q.y-p.y)*nz)/max(d,.1); b=min(b,(d+(0 if f>.35 else 40))*RD[i][1])
    return b
import re
# the town hall, the lyceum, the institutes are known by their places
NAMED=json.load(open(W+'/out/named.json')); BL=[(b,Polygon(b['p'][0]).buffer(0)) for b in L['buildings']]
NB=set()
for x,z,text in NAMED:
    c=sorted(((g.distance(Point(x,z))-(3 if g.area>400 else 0),i) for i,(b,g) in enumerate(BL) if abs(g.centroid.x-x)<130 and abs(g.centroid.y-z)<130))[:3]; j=None
    for d,i in c:
        if d>30: break
        g=BL[i][1]; ids=[j for j in np.where(np.hypot(UC[:,0]-g.centroid.x,UC[:,1]-g.centroid.y)<110)[0] if low[j] and U[j][0] in BAND and g.exterior.distance(Point(UC[j]))<1.6]
        if ids: j=min(ids,key=toroad); break
    # large letters on the edge of the roof, in the middle of the side towards the street
    if j is not None:
        g=BL[i][1]; ws=[]
        for w_ in {U[k][8] for k in np.where(np.hypot(UC[:,0]-g.centroid.x,UC[:,1]-g.centroid.y)<130)[0] if g.exterior.distance(Point(UC[k]))<1.6}:
            a=WA[w_]; l=math.hypot(a[2]-a[0],a[3]-a[1])
            if l>11: k=min((k for k in range(len(U)) if U[k][8]==w_),key=lambda k:math.hypot(UC[k][0]-(a[0]+a[2])/2,UC[k][1]-(a[1]+a[3])/2)); ws.append((toroad(k)-min(l,40)*.5-(a[5]-a[4])*.8,k,w_,l))
        look=BL[i][0].get('look') or {}; print(text,'roof',look.get('roof'),'walls',len(ws),end=' ')
        if ws and look.get('roof','flat')=='flat':
            _,k,w_,l=min(ws); st=LOOK.setdefault((text,''),STY['inst'][0]); x_,y_,wd,hp=cell(text); h=2.1; logo_=slug(text) in LOGOS
            if logo_: x_,y_,wd,hp=cell(text,logo=True); h=3.1
            wl=h*wd/hp
            if wl>l*.86: h*=l*.86/wl; wl=l*.86
            a=WA[w_]; BIG.append((k,w_,(a[0]+a[2])/2,a[5]+.85+h/2,(a[1]+a[3])/2,h,wl,(x_,y_,wd,hp))); board(j,text,'',None); print('on the roof, letters',round(h,2),'long',round(wl,1)); count['big']+=1; globals().setdefault('NB',set()).add(BL[i][0]['id']); continue
        print('on the wall')
    if j is None: print('no wall for',text,[(round(d,1),BL[i][0]['id'],(BL[i][0].get('look') or {}).get('stack',[[0]])[0][0],round(BL[i][1].area)) for d,i in c]); continue
    board(j,text,'',STY['inst'][0]); count['named']+=1; NB=globals().setdefault('NB',set()); NB.add(BL[i][0]['id'])
for b in L['buildings']:
    k=b.get('look') or {}; inst=k.get('inst')
    if not inst and k.get('src')!='landmark': continue
    what=inst[2] if inst else None
    if b['id']==8000000001 or what is None or b['id'] in NB: continue
    pg=Polygon(b['p'][0]).buffer(0); ids=[j for j in np.where(np.hypot(UC[:,0]-pg.centroid.x,UC[:,1]-pg.centroid.y)<90)[0] if low[j] and U[j][0] in BAND and pg.exterior.distance(Point(UC[j]))<1.6 and j not in used]
    if not ids: continue
    m=re.search(r'(\d+)',b['name'] or ''); n=m.group(1) if m else ''
    if what in FIX: text,sub=FIX[what],''; text=(n+'-'+text if what=='school' and n and n+'-maktab' in HAVE else text); st=rnd.choice(STY['inst'])
    else: text,sub=pick(what,*pg.centroid.coords[0]),SUB[what]; st=rnd.choice(STY.get(what,STY['any_']))
    if slug(text) not in HAVE: print('no picture for',text); continue
    j=min(ids,key=lambda j:toroad(j)+(0 if U[j][0] in('glz_a','bnk_a','neo_g') else 6)); board(j,text,sub,st); count[what]+=1
FOOD=('restaurant','cafe','fastfood')
for b in L['buildings']:
    for x,z,t,kind in ((b.get('look') or {}).get('poi') or []):
        if t in SHOPS:
            j=near(x,z,14,(t,))
            if j is not None: board(j,pick(kind,x,z),'',None); count[kind]+=1
            continue
        if t!='glz_a': continue
        j=near(x,z,14,('glz_a','caf_a','neo_g','mal_a','arc_a'))
        if j is None: continue
        if kind in FOOD and U[j][0]=='glz_a': U[j]=('caf_a',)+tuple(U[j][1:]); D.setdefault('refront',[]).append(j)
        pair(j,x,z,pick(kind,x,z)); count[kind]+=1
for j,u in enumerate(U):      # shop windows without a known tenant: most have some name all the same
    if u[0] in SHOPS and j not in used: board(j,pick(SHOPS[u[0]],*UC[j]),'',None); count[SHOPS[u[0]]]+=1
    if u[0] in PAIR and j not in used and low[j] and rnd.random()<.66: pair(j,*UC[j],pick('any_',*UC[j])); count['other']+=1
# the far pictures of those walls follow
if D.get('refront'):
    if 'caf_a' not in D['wall']: D['wall']['caf_a']=tuple(q[:0] for q in D['wall']['glz_a']); D['wid']['caf_a']=D['wid']['glz_a'][:0]      # (no cafe so far)
    v,uv,f,c=D['wall']['glz_a']; v2,uv2,f2,c2=D['wall']['caf_a']; wid,wid2=D['wid']['glz_a'],D['wid']['caf_a']; qc=v.reshape(-1,4,3).mean(1); mv=np.zeros(len(qc),bool)
    for j in D['refront']: i=np.where((np.hypot(qc[:,0]-UC[j][0],qc[:,2]-UC[j][1])<1.0)&(wid[:,0]==U[j][8]))[0]; mv[i]=True
    r=np.repeat(mv,4); n2=len(v2); sv,suv,sc,sw=v[r],uv[r],c[r],wid[mv]; ren=lambda n:np.array([[0,1,2],[0,2,3]]) if n else None; loc=lambda f:f-(f[:,:1]//4)*4
    ft=np.repeat(mv,1); fq=f[:,0]//4; nf=np.cumsum(mv)-1; no=np.cumsum(~mv)-1; g=lambda s,m:loc(f[s])+(m[fq[s]]*4)[:,None]
    D['wall']['caf_a']=(np.concatenate([v2,sv]),np.concatenate([uv2,suv]),np.concatenate([f2,g(mv[fq],nf)+n2]),np.concatenate([c2,sc])); D['wall']['glz_a']=(v[~r],uv[~r],g(~mv[fq],no),c[~r]); D['wid']['caf_a']=np.concatenate([wid2,sw]); D['wid']['glz_a']=wid[~mv]
    if 'glz_a' in D['wst'] or 'caf_a' in D['wst']: a_=D['wst'].get('glz_a',np.zeros(len(mv),np.int8)); b_=D['wst'].get('caf_a',np.zeros(n2//4,np.int8)); D['wst']['caf_a']=np.concatenate([b_,a_[mv]]); D['wst']['glz_a']=a_[~mv]
    print('cafes',len(D['refront']),'far pictures',int(mv.sum())); del D['refront']; pickle.dump(D,open(PKL,'wb'))
# ---- shapes
ROOF={}; _bw=[(b,Polygon(b['p'][0]).buffer(0)) for b in L['buildings'] if b.get('p')]; _bt=STRtree([g for _,g in _bw])
for q_ in Q:
    if q_[7] in LOGOS: p_=Point(UC[q_[0]]); k_=min(_bt.query(p_.buffer(2)),key=lambda k:_bw[k][1].distance(p_),default=None); ROOF[U[q_[0]][8]]=str((_bw[k_][0].get('look') or {}).get('roof','flat')) if k_ is not None else 'flat'
json.dump([[q[7],U[q[0]][0],float(UC[q[0]][0]),float(U[q[0]][2]+q[1]),float(UC[q[0]][1]),float(-U[q[0]][5]),float(U[q[0]][4]),float(toroad(q[0]))] for q in Q],open(W+'/out/boardpos.json','w'))
X0,Z0,X1,Z1=L['area']; CE=120.
def light_uv(p,w): a=WA[w]; d=a[2:4]-a[0:2]; t=((p[:,[0,2]]-a[0:2])@d)/max(d@d,1e-9); h=(p[:,1]-a[4])/max(a[5]-a[4],1e-6); q=P_[w]; return np.stack([(q[0]+.5+np.clip(t,0,1)*(q[2]-1))/AW,(q[1]+q[3]-.5-np.clip(h,0,1)*(q[3]-1))/AH],1)
CL=collections.defaultdict(lambda:[[],[],[],[],[]])
for j,yc,h,out,wl,fl,(x,y,w,hp),st,sh in Q:
    u=U[j]; d=np.array([u[4],0,u[5]]); n=np.array([-u[5],0,u[4]]); up=np.array([0,1.,0]); o=np.array([UC[j][0],u[2]+yc,UC[j][1]]); c=CL[(int((o[0]-X0)//CE),int((o[2]-Z0)//CE))]
    # looked at from the street, right is -d or d, whichever keeps the words readable
    r=np.cross(up,n); o=o+r*sh; e=out+.0; uv=lambda a,b:((x+a*w)/ATL,(y+b*hp)/ATH); px=1.5/w; ed=(px,.5)
    def quad(p,nn,t): b=len(c[0]); c[0]+=[q for q in p]; c[1]+=[nn]*4; c[2]+=t; c[3]+=[u[8]]*4; c[4]+=[(b,b+1,b+2),(b,b+2,b+3)]
    hw,hh=fl/2,h/2; P=lambda a,b,k:o+r*a+up*b+n*k; a=wl/2
    quad([P(-a,-hh,e),P(a,-hh,e),P(a,hh,e),P(-a,hh,e)],n,[uv(0,1),uv(1,1),uv(1,0),uv(0,0)])
    if fl>wl+.02:
        for s0,s1,q in((-hw,-a,px),(a,hw,1-px)): quad([P(s0,-hh,e),P(s1,-hh,e),P(s1,hh,e),P(s0,hh,e)],n,[uv(q,1),uv(q,1),uv(q,0),uv(q,0)])
    E_=[uv(px,.03)]*4; k0=.0
    quad([P(-hw,hh,e),P(hw,hh,e),P(hw,hh,k0),P(-hw,hh,k0)],up,E_); quad([P(-hw,-hh,k0),P(hw,-hh,k0),P(hw,-hh,e),P(-hw,-hh,e)],-up,E_); quad([P(hw,-hh,e),P(hw,-hh,k0),P(hw,hh,k0),P(hw,hh,e)],r,E_); quad([P(-hw,-hh,k0),P(-hw,-hh,e),P(-hw,hh,e),P(-hw,hh,k0)],-r,E_)
for k_,w_,X,Y,Z,h,wl,(x,y,w,hp) in BIG:
    u=U[k_]; n=np.array([-u[5],0,u[4]]); up=np.array([0,1.,0]); o=np.array([X,Y,Z]); c=CL[(int((o[0]-X0)//CE),int((o[2]-Z0)//CE))]; r=np.cross(up,n); uv=lambda a,b:((x+a*w)/ATL,(y+b*hp)/ATH); hw,hh=wl/2,h/2; P=lambda a,b,k:o+r*a+up*b+n*k; e,k0=.22,-.06; E_=[uv(1.5/w,.03)]*4
    def quad(p,nn,t): b=len(c[0]); c[0]+=[q for q in p]; c[1]+=[nn]*4; c[2]+=t; c[3]+=[w_]*4; c[4]+=[(b,b+1,b+2),(b,b+2,b+3)]
    quad([P(-hw,-hh,e),P(hw,-hh,e),P(hw,hh,e),P(-hw,hh,e)],n,[uv(0,1),uv(1,1),uv(1,0),uv(0,0)]); quad([P(hw,-hh,k0),P(-hw,-hh,k0),P(-hw,hh,k0),P(hw,hh,k0)],-n,E_)
    quad([P(-hw,hh,e),P(hw,hh,e),P(hw,hh,k0),P(-hw,hh,k0)],up,E_); quad([P(hw,-hh,e),P(hw,-hh,k0),P(hw,hh,k0),P(hw,hh,e)],r,E_); quad([P(-hw,-hh,k0),P(-hw,-hh,e),P(-hw,hh,e),P(-hw,hh,k0)],-r,E_); quad([P(-hw,-hh,k0),P(hw,-hh,k0),P(hw,-hh,e),P(-hw,-hh,e)],-up,E_)
    for q in np.linspace(-hw*.85,hw*.85,max(2,round(wl/2.4))):      # its feet
        for a0,a1,kk,nn in((-.05,.05,.12,n),(.05,-.05,.0,-n)): quad([P(q+a0,-hh-1.0,kk),P(q+a1,-hh-1.0,kk),P(q+a1,-hh,kk),P(q+a0,-hh,kk)],nn,E_)
for j,yc,h,out,wl,fl,_,st,sh in Q:
    if st not in LOGOS: continue
    u=U[j]; w_=u[8]; a=WA[w_]; x,y,w,hp=cell(st,logo=True); n=np.array([-u[5],0,u[4]]); up=np.array([0,1.,0]); r=np.cross(up,n); uv=lambda a,b:((x+a*w)/ATL,(y+b*hp)/ATH); E_=[uv(.02,.5)]*4; c=CL[(int((UC[j][0]-X0)//CE),int((UC[j][1]-Z0)//CE))]
    def quad(p,nn,t): b=len(c[0]); c[0]+=[q for q in p]; c[1]+=[nn]*4; c[2]+=t; c[3]+=[w_]*4; c[4]+=[(b,b+1,b+2),(b,b+2,b+3)]
    def box6(o,ex,ey,ez,front,back): # half sizes as vectors; ez looks out of the picture
        F=[uv(0,1),uv(1,1),uv(1,0),uv(0,0)]; N_=lambda v:v/np.linalg.norm(v)
        quad([o-ex-ey+ez,o+ex-ey+ez,o+ex+ey+ez,o-ex+ey+ez],N_(ez),F if front else E_); quad([o+ex-ey-ez,o-ex-ey-ez,o-ex+ey-ez,o+ex+ey-ez],-N_(ez),F if back else E_)
        quad([o-ex+ey+ez,o+ex+ey+ez,o+ex+ey-ez,o-ex+ey-ez],N_(ey),E_); quad([o-ex-ey-ez,o+ex-ey-ez,o+ex-ey+ez,o-ex-ey+ez],-N_(ey),E_); quad([o+ex-ey+ez,o+ex-ey-ez,o+ex+ey-ez,o+ex+ey+ez],N_(ex),E_); quad([o-ex-ey-ez,o-ex-ey+ez,o-ex+ey+ez,o-ex+ey-ez],-N_(ex),E_)
    roof=(ROOF.get(w_) or 'flat'); H=a[5]-u[2]; base=np.array([UC[j][0],0,UC[j][1]])
    if H<5.4 and roof=='flat':
        h=1.5; o=base+up*(a[5]+.75+h/2)+n*.12; box6(o,r*h*w/hp/2,up*h/2,n*.07,1,0)
        for q in(-1.3,1.3): box6(base+up*(a[5]+.35)+r*q+n*.05,r*.05,up*.45,n*.05,0,0)
        count['logo on the roof']+=1
    elif H>=5.4:
        h=.86; wl_=h*w/hp; Wd=u[6]*TW(u[0]); o=base+up*(u[2]+yc+BAND[u[0]][1]/2+.22+h/2)+n*(.28+wl_/2)-r*(Wd*.5-.35); box6(o,n*wl_/2,up*h/2,-r*.08 if np.cross(n,up)@r<0 else r*.08,1,1)
        for q in(-.3,.3): box6(o-n*(wl_/2+.14)+up*q,n*.15,up*.03,r*.03,0,0)
        count['logo over the pavement']+=1
json.dump([[float(v) for v in(X+(-U[k_][5])*32,Z+U[k_][4]*32,X,Y,Z)] for k_,w_,X,Y,Z,h,wl,_ in BIG],open(W+'/out/bigsigns.json','w'))
B=open(W+'/game/bin/boards.bin','wb'); T=[]
def put(a): a=np.ascontiguousarray(a); o=B.tell(); B.write(a.tobytes()); return [o,a.nbytes]
nt=0
for (cx,cz),(p,n,t,w,f) in CL.items():
    p=np.array(p); w=np.array(w); lu=np.concatenate([light_uv(p[i:i+4],w[i]) for i in range(0,len(p),4)]); o=np.array([X0+(cx+.5)*CE,0,Z0+(cz+.5)*CE]); f=np.array(f); nt+=len(f)
    T.append(dict(kind='mon',o=o.tolist(),p=put((p-o).astype('<f4')),n=put(np.array(n).astype('<f4')),uv=put(np.array(t).astype('<f4')),uv2=put(lu.astype('<f4')),i=put(f.astype('<i4')),nv=len(p),nt=len(f)))
B.close(); json.dump(dict(parts=T),open(W+'/game/bin/boards.json','w'))
hh=cur[1]+HP+8; hh=(hh+63)//64*64; print(dict(count),'boards',len(Q),'different',len(CELLS),'sheet used to',cur,'triangles',nt)
Image.fromarray(atlas).save(MOD+'/boards.webp',quality=90,method=4,exact=True); Image.fromarray(atlas[...,:3]).save(W+'/../tst/_boards.jpg',quality=85)
