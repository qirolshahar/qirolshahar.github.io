# The food shop (interiors.gd add_shop): 16 x 12 m, open 24 hours
import sys; sys.dont_write_bytecode=True
from goods import *; import light
common(); F,H=.122,4.52; PI=math.pi; X=7.82; ZB,ZF=-5.82,5.82
D('tile','terrazzo_tiles','9c968a',rough=.75); D('wall','white_stucco','bcb5a7',nor=.35); D('wall_g','white_stucco','35523f',nor=.35); D('dark','white_stucco','2b2d30',nor=.3); T('oak','oak_veneer_01',rough=.85); T('oak2','oak_veneer_03',rough=.8); T('ply','plywood'); D('slab','concrete_wall_008','8b8a86'); D('top','granite_tile_03','2a2b2d',rough=.5); T('crate','kitchen_wood')
M('skirt',col=(.05,.05,.055),rough=.5); M('sill',col=(.62,.60,.56),rough=.3); M('rack',col=(.66,.66,.64),rough=.35); M('rack_d',col=(.055,.058,.062),rough=.4); M('frz',col=(.80,.82,.83),rough=.25); M('in_w',col=(.86,.88,.89),rough=.35); M('led_w',col=(1,.97,.92),emit=(9,8.7,8.1),dk=1.); M('led_c',col=(.94,.98,1),emit=(6,6.3,6.6),dk=1.); M('duct',col=(.52,.53,.54),rough=.38,metal=1); M('tags',pic=ART+'tags.png',rough=.6); M('matt',col=(.03,.03,.032),rough=.95); M('green',col=(.045,.20,.10),rough=.4)
zone(-X,X,F,H,ZB,ZF,eye=(1.75,1.9,2.6))
W=[(-5.80,-3.165),(-2.835,-.165),(.165,2.835),(3.165,5.80)]; sw=[(a,c,1.25,3.40) for a,c in W]
room(-X,X,ZB,ZF,F,H,'wall',{'x':sw,'X':sw,'z':[(-8+.18,-2,.5,3.3),(2,8-.18,.5,3.3),(-2,2,F-.1,3.3)]},res=40,mats={'Z':'wall_g','z':'dark'})
floor(-X,X,ZB,ZF,F,'tile',72); floor(-X,X,ZB,ZF,H,'slab',34,down=True)
for s in(-1,1):
    for a,c in W: reveal(a,c,1.25,3.40,s*X,s*7.97,'wall',axis='z'); portal((s*7.98,2.325,(a+c)/2),c-a,2.15,(-s,0,0)); pane(a,c,1.29,3.36,s*7.965,-s,axis='z')
portal((-5,1.9,5.98),6,2.8,(0,0,-1)); portal((5,1.9,5.98),6,2.8,(0,0,-1)); portal((0,1.7,5.98),4,3.2,(0,0,-1))
for a,c in((-7.82,-2),(2,7.82)): pane(a,c,.5,3.3,5.97,-1)
for p in rim(-X,X,ZB,ZF,{'z':[(-2,2)]}): strip(p,[(.012,F),(.012,F+.11),(0,F+.115)],'skirt')
# --- the ceiling: beams, a round air duct, black rails with long lamps
for x in(-5.2,0,5.2): box(x-.09,x+.09,H-.26,H,ZB,ZF,'dark',skip='YzZ',res=22)
tube([(-6.6,H-.42,ZB+.3),(-6.6,H-.42,ZF-.3)],.20,'duct',18); [lathe((-6.6,H-.42,z),[(.21,-.02),(.21,.02)],'duct',18) if 0 else tube([(-6.6,H-.42,z-.02),(-6.6,H-.42,z+.02)],.212,'duct',18) for z in np.linspace(-5,5,9)]; [box(-6.75,-6.45,H-.645,H-.60,z-.3,z+.3,'rack',res=25) for z in(-3.5,-.5,2.5)]
tube([(3.5,H-.32,ZB),(3.5,H-.32,ZF)],.028,'rack_d',8); [tube([(3.5,H-.32,z),(3.5,H-.40,z)],.012,'brass',6) for z in(-4,-1,2,5)]
for x in(-5.25,-1.75,1.75,5.3):
    for z0,z1 in((-4.9,-1.6),(-1.0,2.2),(2.8,5.2)):
        box(x-.035,x+.035,3.62,3.69,z0,z1,'rack_d',skip='y',res=24); vboxes([(x-.028,x+.028,3.612,3.6195,z0+.02,z1-.02,'led_w')]); [tube([(x,3.69,z),(x,H,z)],.0025,'rack_d',4) for z in(z0+.3,z1-.3)]; lamp((x,3.605,(z0+z1)/2),.06,z1-z0,34*(z1-z0),(1,.92,.80),dk=1.,spread=150)
G=Goods(7)
# --- three gondolas
def tagstrip(p,rt,L):
    """price tags along a shelf's edge"""
    p,rt=np.array(p,float),np.array(rt,float); n=max(1,round(L/.8)); V=[];Fc=[];U=[]
    for i in range(n): o=len(V); a,c=p+rt*L*i/n,p+rt*L*(i+1)/n; up=np.array([0,.042,0]); V+=[a,c,c+up,a+up]; U+=[(0,.04),(1,.04),(1,.96),(0,.96)]; Fc.append((o,o+1,o+2,o+3))
    obj(V,Fc,'tags',U,smooth=False)
KIN=[[4,8,9,14,19,21,22,3,10,5],[0,1,6,12,13,15,8,16,18],[7,17,20,23]]; TIN=[(21,22,19),(16,17,18,19,20,21,23),()]; TAL=[range(8),(16,28,29),(24,25,26,27)]
for gi in range(3):
    gx=-3.5+gi*3.5; z0,z1=-3.6,2.0
    box(gx-.51,gx+.51,F,F+.14,z0,z1,'rack_d',skip='Y',res=40); box(gx-.02,gx+.02,F+.14,F+1.72,z0,z1,'rack',res=40,skip='y'); [box(gx-.035,gx+.035,F,F+1.76,z-.02,z+.02,'rack_d',res=30) for z in(z0,z0+1.4,z0+2.8,z0+4.2,z1)]
    for lv in range(4):
        y=F+.16+lv*.42; hm=.385 if lv<3 else .34
        for s in(-1,1):
            d=.49 if lv<2 else .43; box(gx+s*.02,gx+s*d,y-.018,y,z0,z1,'rack',skip='x' if s<0 else 'X',res=42,bev=.002); box(gx+s*d,gx+s*(d+.008),y-.034,y+.012,z0,z1,'rack',bev=.002,res=25,skip='y'); rt=(0,0,-1) if s>0 else (0,0,1); tagstrip((gx+s*(d+.0085),y-.032,z1 if s>0 else z0),rt,z1-z0)
            G.shelf((gx+s*(d-.015),y+.001,z1-.01 if s>0 else z0+.01),rt,(s,0,0),z1-z0-.02,hm,.32,KIN[gi],(.12,.34,.50)[gi] if lv<3 else (.2,.6,.6)[gi],tins=TIN[gi],talls=TAL[gi])
    # the end nearest the door: a stand of its own with one drink; the far end: a plain panel
    box(gx-.51,gx+.51,F+.14,F+1.74,z0-.03,z0-.001,'oak',skip='z',res=45)
    box(gx-.50,gx+.50,F,F+.14,z1,z1+.44,'rack_d',skip='Y',res=40); box(gx-.50,gx+.50,F+.14,F+1.76,z1+.001,z1+.03,'oak',skip='Z',res=45)
    for lv in range(4):
        y=F+.16+lv*.40; box(gx-.49,gx+.49,y-.018,y,z1+.03,z1+.42,'rack',skip='Z',res=42,bev=.002); tagstrip((gx-.49,y-.032,z1+.4285),(1,0,0),.98); box(gx-.49,gx+.49,y-.034,y+.012,z1+.42,z1+.428,'rack',bev=.002,skip='Z',res=20)
        k=[(0,'drink_d','lid_r'),(3,'drink_w','lid_b'),(2,'drink_o','lid_b')][gi]
        if lv in(0,1,2) and gi==0: [G.bott((gx-.43+i*.0862,y+.001,z1+.37-j*.09),.040,.33,k[0],k[1],k[2],9 if j==0 else 5,j>0) for i in range(11) for j in range(2) if not(lv==2 and j==0 and i in(3,4,9))]
        else: G.shelf((gx-.48,y+.001,z1+.41),(1,0,0),(0,0,1),.96,.37,.34,[[4,14],[1,15,0],[7,17]][gi],.0,fill=1)
    sign((gx,F+2.02,z1+.30),1.05,[1,2,3][gi],'z',.20,both=True); [tube([(gx+q,F+1.76,z1+.27),(gx+q,F+1.92,z1+.27)],.008,'rack_d',6) for q in(-.4,.4)]
# --- the cold cabinets along the back wall
bx0,bx1=-7.0,3.0; zb=ZB+.02; zf=-4.92
box(bx0,bx1,F,F+.20,zb,zf-.05,'rack_d',skip='yZ',res=30); box(bx0,bx1,F+2.0,F+2.22,zb,zf,'rack_d',skip='Z',res=35); [box(x-.03,x+.03,F+.20,F+2.0,zb,zf-.06,'rack_d',skip='yYZ',res=30) for x in(bx0+.03,bx1-.03)]; box(bx0,bx1,F+.2,F+2.0,zb,zb+.02,'in_w',skip='Z',res=35); box(bx0+.06,bx1-.06,F+.2,F+.215,zb,zf-.1,'in_w',skip='Zy',res=35)
for i in range(10):
    x0=bx0+.03+i*.994; x1=x0+.994
    [box(a-.018,a+.018,F+.2,F+2.0,zf-.045,zf-.01,'rack_d',res=25) for a in(x0+.018,)]; vboxes([(x0+.045,x0+.058,F+.25,F+1.95,zf-.085,zf-.07,'led_c')]); lamp((x0+.06,F+1.1,zf-.10),.03,1.6,11,(.93,.97,1),(.25,0,-1),dk=1.,spread=170)
    for y0,y1 in((F+.205,F+.25),(F+1.955,F+2.0)): box(x0+.036,x1,y0,y1,zf-.04,zf-.012,'rack_d',res=25)
    obj([(x0+.036,F+.25,zf-.022),(x1,F+.25,zf-.022),(x1,F+1.955,zf-.022),(x0+.036,F+1.955,zf-.022)],[(0,1,2,3)],'glasspane',[(0,0),(1,0),(1,1),(0,1)],smooth=False); tube([(x1-.07 if i%2==0 else x0+.09,F+y,zf+.012) for y in(.80,1.45)],.010,'steel',8); [tube([(x1-.07 if i%2==0 else x0+.09,F+y,zf-.02),(x1-.07 if i%2==0 else x0+.09,F+y,zf+.012)],.007,'steel',6) for y in(.83,1.42)]
    for lv in range(5):
        y=F+.225+lv*.345; 
        if lv: box(x0+.01,x1-.01,y-.012,y,zb+.02,zf-.13,'frz',skip='xXZ',res=30,bev=.001)
        tagstrip((x0+.05,y-.034 if lv else y-.0,zf-.128),(1,0,0),.90) if lv else None
        dairy=i>=7; k0=[8,9,10,14][lv%4] if dairy else [0,1,2,3,4,5,6,7,11,12,13,15,3][(i*5+lv*3)%13]
        for q in range(2):
            k=k0 if q==0 else ([9,8,10,8][(lv+i)%4] if dairy else [3,13,0,7,2,1,4,15][(i*3+lv*5)%8]); fi,ca={0:('drink_d','lid_r'),1:('drink_g','lid_w'),2:('drink_o','lid_b'),3:('drink_w','lid_b'),4:('drink_g','lid_w'),5:('drink_d','lid_r'),6:('drink_d','lid_w'),7:('drink_d','lid_b'),11:('drink_o','lid_w'),12:('drink_d','lid_w'),13:('drink_w','lid_b'),15:('drink_d','lid_r')}.get(k,('milk','lid_b')); can=(lv==2 and not dairy) or k==7
            for j in range(6):
                x=x0+.075+q*.455+j*.0745
                for row in range(2):
                    if row==0 and G.r.random()<.05: continue
                    if can: [G.can((x,y+.001+l*.124,zf-.17-row*.08),.033,.122,k,8,row>0) for l in range(2)]
                    elif row==0 or lv>1: G.bott((x,y+.001,zf-.17-row*.08),.033,.285 if not dairy else .25,k,fi,ca,7,row>0)
sign((-2.0,F+2.47,zb+.09),4.4,0,'z',.34,lit=1.5); sign((-5.6,F+2.47,zb+.09),2.0,6,'z',.24) if 0 else None
# --- frozen food along the left wall, glass lids
with at(-X+.42,F,-1.6):
    box(-.40,.40,.0,.10,-2.3,2.3,'rack_d',skip='Y'); box(-.40,.40,.10,.80,-2.3,2.3,'frz',skip='yX',res=45); box(.401,.406,.52,.60,-2.3,2.3,'green',bev=0,skip='xzZyY',res=20); [box(-.40,.40,.80,.86,z-.03,z+.03,'rack_d') for z in(-2.27,-.76,.76,2.27)]; [box(x-.03,x+.03,.80,.86,-2.24,2.24,'rack_d',skip='zZ') for x in(-.37,.37)]
    box(-.36,.36,.44,.45,-2.26,2.26,'in_w',skip='yxXzZ',res=35)
    for s in(-1.5,0,1.5): 
        obj([(-.34,.852,s+.72),(.34,.852,s+.72),(.34,.852,s-.72),(-.34,.852,s-.72)],[(0,1,2,3)],'glasspane',[(0,0),(1,0),(1,1),(0,1)],smooth=False)
        for i in range(6):
            for j in range(3): G.box((-.22+j*.235,.46+.0,s-.62+i*.245+.10),(0,0,-1),(1,0,0),.215,.30,.10,[11,20,2,23,17,18][(i+int(s*2))%6]) if 0 else G.V.extend([]) 
    zz=-2.2
    while zz<2.1:
        k=G.r.choice([11,20,2,23,18,21]); w=G.r.uniform(.17,.24)
        for j in range(3):
            o=len(G.V); x0=-.34+j*.228; k_=k%12; u0,v1=(k_%4)/4+.004,1-(k_//4)/3-.004; y=.60+G.r.uniform(-.02,.03); G.V+=[(x0,y,zz+w),(x0+.215,y+.01,zz+w),(x0+.215,y+.01,zz),(x0,y,zz)]; G.U+=[(u0+.242,v1-.325),(u0+.242,v1),(u0,v1),(u0,v1-.325)][0:4]; G.F.append((o,o+1,o+2,o+3)); G.M.append('goods1' if k<12 else 'goods2')
        zz+=w+.01
# --- bread: an oak stand in the back corner
with at(5.4,F,-5.32):
    box(-1.55,1.55,0,2.30,-.48,-.44,'oak',skip='Z',res=45); [box(x-.02,x+.02,0,2.3,-.44,.42,'oak',res=40) for x in(-1.53,1.53)]; box(-1.51,1.51,0,.12,-.44,.38,'rack_d',skip='Y'); box(-1.55,1.55,2.26,2.30,-.44,.42,'oak'); vboxes([(-1.45,1.45,2.252,2.259,.30,.32,'led')]); lamp((0,2.24,.30),2.8,.05,30,(1,.80,.55),(0,-1,-.35),dk=1.)
    r=random.Random(4)
    for j,y in enumerate((.42,.92,1.42)):
        box(-1.51,1.51,y-.025,y,-.44,.40,'oak2',skip='xX',res=50); tagstrip((-1.5,y-.04,.4015),(1,0,0),3.0); lamp((0,y+.42,.34),2.7,.03,7,(1,.80,.55),(0,-1,-.6),dk=1.); vboxes([(-1.4,1.4,y+.468,y+.4745,.36,.375,'led')]) if j<2 else None
        if j==1: 
            for i in range(9): loaf((-1.32+i*.33,y+.17,.02),.155,(1.12,0),r.uniform(0,6))
            for i in range(8): loaf((-1.16+i*.33,y+.17,.20),.150,(1.05,0),r.uniform(0,6))
        elif j==2:
            for i in range(5): loaf((-1.3+i*.34,y+.004,-.10),.15,(0,0),r.uniform(0,6)); loaf((-1.3+i*.34,y+.065,-.10),.15,(0,0),r.uniform(0,6)); loaf((-1.3+i*.34,y+.004,.22),.15,(0,0),r.uniform(0,6))
            model('wicker_basket_01',(.72,y,.08),0,1.15,tris=2200,tex=256); [model('croissant',(.62+.10*(i%3),y+.10+.05*(i//3),.02+.10*(i%2)),i*1.1,1.0,tris=700,tex=256) for i in range(6)]; model('carrot_cake',(1.2,y,.10),.3,1.0,tris=1800,tex=512)
        else:
            for i in range(3): model('wicker_basket_02',(-1.05+i*1.0,y,.05),0,1.55,tris=2200,tex=256); [loaf((-1.05+i*1.0+.05*math.cos(q*2.1),y+.10+q*.055,.05+.05*math.sin(q*2.1)),.15,(.15*math.cos(q),.15*math.sin(q)),q) for q in range(4)]
sign((5.4,F+2.60,ZB+.12),2.6,7,'z',.32,lit=1.4)
# --- fruit and vegetables by the window: three stands of two steps
for ci in range(3):
    cx,cz=-6.35+ci*1.03,4.70
    with at(cx,F,cz):
        [box(x-.02,x+.02,0,.78,z-.02,z+.02,'crate',res=25) for x in(-.44,.44) for z in(-.33,.33)]
        for st,(y,z0,z1) in enumerate(((.62,-.02,.40),(.36,-.44,-.04))):      # the front (towards the room) is the lower step
            pass
        for st,(y,z0,z1,kinds) in enumerate(((.36,-.42,-.02,(['apple','orange'],['tomato','aubergine'],['potato','onion'])[ci]),(.62,.0,.40,(['green','anor'],['lemon','pear'],['orange','plum'])[ci]))):
            for h in range(2):
                a,c=-.45+h*.455,-.45+h*.455+.445; box(a,c,y,y+.012,z0,z1,'crate',res=30); [box(a,c,y+.012+q*.065,y+.065+q*.065,z-.007,z+.007,'crate',res=30,bev=.002) for z in(z0+.007,z1-.007) for q in range(2)]; [box(x-.007,x+.007,y+.012+q*.065,y+.065+q*.065,z0+.014,z1-.014,'crate',res=30,bev=.002) for x in(a+.007,c-.007) for q in range(2)]
                k=kinds[h]; r_={'lemon':.034,'plum':.028,'potato':.042,'onion':.038,'tomato':.036,'anor':.047,'aubergine':.040}.get(k,.040); heap(a+.02,c-.02,y+.045,z0+.02,z1-.02,k,r_,0,2,ci*9+st*3+h,8,1.45 if k=='aubergine' else 1.25 if k in('pear','lemon') else 1.0)
            tagstrip((.45,y+.02,z0-.0085),(-1,0,0),.9)
        [box(x-.44,x+.44,.30,.33,-.40,.40,'crate',res=30) for x in(0,)]
sign((-5.32,2.72,4.70),2.6,4,'Z',.30,both=True); [tube([(-5.32+q,2.88,4.73),(-5.32+q,H,4.73)],.003,'rack_d',5) for q in(-1.1,1.1)]
model('plastic_crate_01',(-3.55,F,5.35),.1,1.0,tris=2400,tex=256); model('plastic_crate_01',(-3.55,F+.27,5.35),.02,1.0,tris=2400,tex=256)
# --- the till
with at(5.6,F,3.0):
    box(-.50,.50,.06,.90,-1.6,1.6,'rack_d',skip='Y',res=45); box(-.47,.47,0,.06,-1.57,1.57,'black',skip='Y'); n=46
    vboxes([(-.525,-.50,.09,.88,-1.6+3.2*i/n,-1.6+3.2*i/n+.042,'oak') for i in range(n)]); box(-.56,.54,.90,.94,-1.64,1.64,'top',res=60); box(-.44,.02,.94,.948,-1.5,.35,'rubber',bev=.002,skip='Y',res=40); [box(x-.012,x+.012,.94,.965,-1.52,.37,'steel') for x in(-.455,.035)]; box(-.44,.02,.945,.95,.36,.72,'glasspane' if 0 else 'black',bev=.001,skip='Y'); box(-.40,-.02,.951,.952,.42,.66,'steel',bev=0,skip='Y')
    monitor((.22,.94,-.35),PI/2+.25,.40,.28,'scr_chart',2.0,1.); monitor((.05,.94,.95),-PI/2,.26,.18,'scr_work',2.0,1.); rbox((.28,.94,.05),.34,.09,.36,'black',r=.012); keyboard((.33,.94,-.62),PI/2); rbox((-.32,.94,.98),.085,.05,.16,'rack_d',r=.012,tilt=0); rbox((-.32,.985,.94),.07,.006,.06,'screen',r=.003); tube([(-.30,.94,1.08),(-.30,1.05,1.08)],.012,'steel',8)
    # sweets in front of the till
    for lv in range(4): y=.16+lv*.19; box(-.76,-.53,y-.012,y,.15,1.55,'rack',res=35,bev=.002); tagstrip((-.7605,y-.03,.15),(0,0,1),1.4); G.shelf((-.745,y+.001,.16),(0,0,1),(-1,0,0),1.38,.175,.16,[4,14,9,14,4,21],.0)
    [box(-.77,-.52,.02,.94,z-.012,z+.012,'rack_d',res=30) for z in(.14,1.56)]
    [G.can((-.30+.07*(i%3),.941,1.28+.07*(i//3)),.032,.115,7,9) for i in range(6)]
sign((5.6,2.62,3.0),1.7,5,'X',.24,both=True); [tube([(5.62,2.75,3.0+q),(5.62,H,3.0+q)],.003,'rack_d',5) for q in(-.7,.7)]
# --- shelves behind the till
with at(X-.33,F,.5):
    box(.28,.32,0,2.2,-1.5,1.5,'oak',res=40); [box(-.30,.30,0,2.2,z-.018,z+.018,'oak',res=40) for z in(-1.5,-.5,.5,1.5)]; box(-.30,.30,2.18,2.215,-1.5,1.5,'oak'); box(-.28,.28,0,.10,-1.48,1.48,'rack_d',skip='Y')
    for lv in range(5): y=.12+lv*.41; box(-.28,.28,y-.02,y,-1.48,1.48,'oak2',res=42,skip='zZ'); vboxes([(-.27,-.255,y+.375,y+.383,-1.45,1.45,'led')]) if lv<4 else None; lamp((-.24,y+.37,0),.02,2.8,5,(1,.82,.60),(.4,-1,0),dk=1.); [G.shelf((-.265,y+.001,-1.47+q*1.0),(0,0,1),(-1,0,0),.94,.36,.30,[[14,10,22,3],[4,9,14],[19,21,3],[10,22,18]][(q+lv)%4],.25,tins=(21,22),talls=(4,5,15)) for q in range(3)]
# --- odds and ends
box(-1.35,1.35,F,F+.012,4.35,5.60,'matt',bev=.003,skip='Y'); model('cart2',(3.05,F,5.15),PI/2,size=('y',1.02),tris=5200,tex=128); model('metal_trash_can',(-2.35,F,5.45),0,1.0,tris=1500,tex=256); model('WetFloorSign_01',(4.0,F,-3.9),.5,1.0,tris=900,tex=256); model('security_camera_01',(-7.5,3.95,-5.4),.8,1.0,sit=False,tris=1200,tex=256); model('security_camera_01',(7.5,3.95,5.4),PI+.8,1.0,sit=False,tris=1200,tex=256)
model('potted_plant_01',(7.3,F,5.3),.7,1.15,tris=5000,tex=512); model('cardboard_box_01',(4.05,F,-5.35),.2,.95,tris=700,tex=256) if 0 else None
G.done(); print('ROOM goods',len(G.F),len(G.f))
light.finish('shop',2.57291,exposure=0.45,atlas=2048)
