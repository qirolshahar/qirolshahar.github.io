# The player's flat (interiors.gd add_home): living room and kitchen in one, bedroom, study, bathroom, garage
import sys; sys.dont_write_bytecode=True
from stuff import *; import light
common(); F,H=.122,3.25; PI=math.pi
T('parquet','herringbone_parquet',rough=1.1); D('tile','granite_tile_03','bdb6a8',rough=.6); D('plaster','white_stucco','cfc8ba',nor=.35); D('plaster_g','white_stucco','5f6f63',nor=.35); D('plaster_b','white_stucco','56677a',nor=.35); T('oak','oak_veneer_01',rough=.8); T('oak2','oak_veneer_03',rough=.8); T('walnut','walnut_veneer',rough=.7); D('blackoak','black_oak_veneer','2b2724',rough=.8)
D('marble','marble_01','e2dfd8',rough=.6); T('granite','granite_tile_03',rough=.55); T('btile','tiled_floor_001'); D('wtile','interior_tiles','d9d6cf',rough=.6); D('linen','rough_linen','c9bda8'); D('linen_w','rough_linen','e4dfd4'); D('wool','wool_boucle','cfc6b6') if 0 else D('wool','terry_cloth','d2cabb'); D('velvet','velour_velvet','3f6157'); D('teddy','curly_teddy_natural','e6dccb'); D('jersey','cotton_jersey','e8e6e2'); D('knit','knitted_fleece','8b6f55'); D('terry','terry_cloth','e8e2d6'); D('terry_b','terry_cloth','5c7f88'); T('denimc','denim_fabric'); T('gingham','gingham_check'); T('concrete','concrete_floor_02',rough=.9); D('gwall','plastered_wall_04','c4c6c5'); T('ply','plywood'); D('leather_b','brown_leather','5a3a22',rough=.9)
M('skirt',col=(.80,.79,.76),rough=.4); M('sill',col=(.82,.81,.78),rough=.25); M('frame_d',col=(.045,.048,.052),rough=.4); M('kit_g',col=(.33,.39,.34),rough=.42); M('kit_w',col=(.82,.80,.76),rough=.38); M('sheer',col=(.88,.87,.84),rough=1,sheer=.6); D('drape','rough_linen','a3937a'); D('drape2','velour_velvet','4d6277'); M('rug1',pic=ART+'rug1.png',rough=1); M('rug2',pic=ART+'rug2.png',rough=1); M('suz',pic=ART+'suzani.png',rough=1); M('leafpot',col=(.10,.10,.11),rough=.5); M('potw',col=(.78,.76,.72),rough=.6)
M('tv',pic=ART+'tv.png',rough=.15,emit=(1.7,1.7,1.7),dk=.32); M('hob',col=(.006,.006,.007),rough=.06); M('hobring',col=(.10,.10,.10),rough=.3); M('grille',col=(.12,.12,.12),rough=.5)
DW=[(-3.0,-1.8),(1.2,2.4),(6.5,7.7)]; DH=2.5; X=9.80; ZF=6.80; ZB=-6.80; iw=.07
# ================================================================ living room and kitchen
zone(-X,X,F,H,iw,ZF,eye=(-1.2,1.75,3.6)); Z0=0
hz=[(a,c,F-.1,DH) for a,c in DW]; hf=[(-8.4,-2.6,.9,2.8),(2.6,8.4,.9,2.8),(-.7,.7,F-.1,2.4)]
room(-X,X,iw,ZF,F,H,'plaster',{'Z':hz,'z':hf},res=46,mats={'X':'plaster_g'})
floor(-X,.9,iw,ZF,F,'parquet',80); floor(.9,X,iw,ZF,F,'tile',80); box(.885,.915,F,F+.004,iw,ZF,'brass',bev=.001,skip='Y',res=30); floor(-X,X,iw,ZF,H,'ceiling',40,down=True)
for p in rim(-X,X,iw,ZF,{'Z':[(a-.06,c+.06) for a,c in DW],'z':[(-.78,.78)],'x':[(.2,6.35)]}): skirting([(x,z) for x,z in p],'skirt') if 0 else strip(p,[(.014,F),(.014,F+.078),(.008,F+.088),(0,F+.09)],'skirt')
cornice([(-X,iw),(X,iw),(X,ZF),(-X,ZF),(-X,iw)],H,'ceiling',.11)
for a,c in DW: doorway(a,c,DH,-iw,iw,'white',sill=F-.01)
def window(x0,x1,z,zo,n=3,y0=.9,y1=2.8,drape='drape',full=True,seed=0,rad=True):
    reveal(x0,x1,y0,y1,z,zo-.03,'plaster'); sash(x0+.005,x1-.005,y0+.004,y1-.004,zo-.06*(1 if zo>z else -1),'white',n,t=.055,d=.07); s=1 if zo>z else -1; w=x1-x0; y=3.02
    tube([(x0-.42,y,z-.10*s),(x1+.42,y,z-.10*s)],.014,'brass',10); [ball((q,y,z-.10*s),.026,'brass',10) for q in(x0-.43,x1+.43)]
    for i,(a,c) in enumerate(((x0-.40,x0+.32),(x1-.32,x1+.40))): curtain(a,c,z-.105*s,F+.015,y-.01,drape,folds=7,depth=.05,seed=seed+i)
    curtain(x0+.10,x0+w*.40,z-.055*s,F+.03,y-.02,'sheer',folds=13,depth=.022,seed=seed+5,two=True); curtain(x1-w*.40,x1-.10,z-.055*s,F+.03,y-.02,'sheer',folds=13,depth=.022,seed=seed+6,two=True)
    if rad:
        for q in((x0+x1)/2,): radiator((q,F+.12,z-.05*s),1.5,.55,0 if s<0 else PI)
    portal(((x0+x1)/2,(y0+y1)/2,zo+.02*s),w,y1-y0,(0,0,-s)); pane(x0,x1,y0,y1,zo-.045*s,-s)
window(-8.4,-2.6,ZF,7.0,3,seed=1); window(2.6,8.4,ZF,7.0,3,drape='linen_w',seed=11)
# the front door's casing (the door itself moves, so the game makes it), a mat, a coat rail and a mirror
doorway(-.7,.7,2.4,ZF,7.0,'white',sill=F-.01); box(-.62,.62,F,F+.014,5.75,6.60,'knit',bev=.005,skip='Y')
# --- the television wall: oak slats with light behind, a low cabinet
tz=3.6; n=40; V=[];Fc=[];U=[]; zs=[tz-1.95+3.9*i/n for i in range(n)]; ys=np.linspace(F,H-.10,9)
for i,z in enumerate(zs):
    o=len(V); w=3.9/n*.62
    for y in ys:
        for a,c in((0,0),(.03,0),(.03,w),(0,w)): V.append((-X+.012+a,y,z+c)); U.append((((i*.37)%1)+ (a+c)*1.0,y))
    for j in range(8):
        for k in range(3): q=o+j*4+k; Fc.append((q,q+4,q+5,q+1))
obj(V,Fc,'oak2',[(u/MATS['oak2']['size'],v/MATS['oak2']['size']) for u,v in U],smooth=False); box(-X,-X+.012,F,H-.1,tz-1.97,tz+1.97,'blackoak',bev=.002,skip='X',res=40)
box(-X+.004,-X+.02,F,H-.1,tz-2.0,tz-1.985,'led',bev=0) if 0 else None
vboxes([(-X+.005,-X+.018,F+.02,H-.12,tz+s*2.0-.006,tz+s*2.0+.006,'led') for s in(-1,1)]); lamp((-X+.05,1.7,tz-2.05),.05,2.8,16,(1,.72,.42),(.5,0,-1)); lamp((-X+.05,1.7,tz+2.05),.05,2.8,16,(1,.72,.42),(.5,0,1))
box(-X+.045,-X+.085,F+.98,F+1.98,tz-.90,tz+.90,'black',bev=.006,res=40); rect((-X+.0865,F+.995,tz+.888),(0,0,-1.776),(0,.97,0),'black',10) if 0 else obj([(-X+.0865,F+.992,tz+.89),(-X+.0865,F+.992,tz-.89),(-X+.0865,F+1.968,tz-.89),(-X+.0865,F+1.968,tz+.89)],[(0,1,2,3)],'tv',[(0,0),(1,0),(1,1),(0,1)]); lamp((-X+.14,F+1.48,tz),1.7,.95,13,(.55,.72,1),(1,0,0))
with at(-X+.30,F,tz):
    box(-.23,.23,.16,.52,-1.3,1.3,'walnut',res=55); [box(.23,.244,.175,.505,-1.29+i*.65,-.65+i*.65-.008,'walnut',bev=.002,skip='X') for i in range(4)]; [box(-.2,-.17,0,.16,z,z+.03,'brass') or box(.15,.18,0,.16,z,z+.03,'brass') for z in(-1.2,1.17)]
model('gaming_console',(-X+.32,F+.52,tz-.55),PI/2,tris=1400,tex=256); model('ceramic_vase_01',(-X+.30,F+.52,tz+.95),scale=.85,tris=1200,tex=128); model('ceramic_vase_03',(-X+.33,F+.52,tz+1.13),scale=.7,tris=700,tex=128); books(-X+.40,F+.52,tz-1.22,.30,'z',h=.22,seed=4)
# --- the bookcase
with at(-X+.02,F,.10):
    D=.34; W=1.62; hh=2.32
    box(0,D,0,hh,0,.025,'oak'); box(0,D,0,hh,W-.025,W,'oak'); box(0,.012,.06,hh,.02,W-.02,'oak',res=30,skip='XyYzZ'); box(0,D,hh-.025,hh,.025,W-.025,'oak',skip='zZ'); box(.0,D-.02,0,.07,.025,W-.025,'oak',skip='zZ'); box(0,D,0,hh,W/2-.012,W/2+.012,'oak')
    for j in range(6): box(0,D-.004,.07+j*.375,.09+j*.375,.025,W-.025,'oak',skip='zZ')
    r=random.Random(3)
    for j in range(6):
        for i in range(2):
            z=.035+i*(W/2-.01); y=.09+j*.375
            if (i+j*2)%5==1: model('ceramic_vase_04' if j%2 else 'brass_vase_01',(.18,y,z+.34),scale=.62,tris=900,tex=128); books(.29,y,z+.5,.22,'z',seed=j*7+i)
            elif (i+j*2)%5==3: model('standing_picture_frame_01',(.20,y,z+.55),PI/2,scale=.9,tris=500,tex=128); books(.29,y,z,.36,'z',seed=j*7+i)
            else: books(.29,y,z,.73 if r.random()<.6 else .52,'z',seed=j*7+i)
# --- the sofa group on the carpet
box(-7.75,-3.35,F,F+.012,2.05,5.15,'rug1',bev=.004,skip='Y',res=70,fit='y')
model('sofa_g',(-3.98,F,3.6),-PI/2,scale=(1.03,1.06,.93),tris=11000,tex=128,own={'2767':'wool','2769':'wool','2770':'wool','2768':'blackoak','2791':'velvet'},drop=('Object_2.001','Object_3.001'))
cushion((-4.02,F+.62,4.42),.44,.44,.16,'denimc',-PI/2-.25,-.35,.1,seed=3); cushion((-4.0,F+.62,2.78),.44,.44,.16,'suz',-PI/2+.2,-.32,-.08,seed=4)
def thr(u,v): z=4.05+(v-.5)*.62+.02*math.sin(u*9); k=u*1.25; x=-3.56-.0; return (-4.36+.10*k/.3 if k<.3 else -4.26+min(.62,k-.3) if k<.92 else -3.62-.012,F+(.80+.02*math.sin(v*20) if k<.12 else .80-(k-.12)*1.6 if k<.3 else .50+.012*math.sin(v*17+u*6) if k<.92 else .50-(k-.92)*1.0),z)
model('modern_coffee_table_01',(-5.7,F+.012,3.6),0,1.15,tris=1800,tex=512); model('wooden_bowl_01',(-5.7,F+.46,3.35),.4,.9,tris=1200,tex=256); [fruit((-5.7+a,F+.52+q,3.35+c),.037,k) for a,c,q,k in((.04,.03,0,'apple'),(-.05,.02,0,'orange'),(0,-.05,.005,'pear'),(.0,.0,.055,'apple'))]; model('tea_set_01',(-5.72,F+.46,3.86),PI/2,.72,tris=2600,tex=256); books(-5.9,F+.462,3.98,.0,'x') if 0 else vboxes([(-5.83,-5.60,F+.460,F+.478,3.98,4.14,'walnut')])
model('modern_arm_chair_01',(-6.3,F,1.05),.25,tris=3000,tex=512); model('arm_grey',(-6.5,F,6.0),PI-.35,size=('y',.92),tris=2792,tex=512); model('Ottoman_01',(-5.0,F,5.75),.3,.72,tris=1500,tex=256)
lathe((-3.75,F,5.72),[(.16,0),(.16,.018),(.012,.03),(.011,1.45)],'brass',18); lathe((-3.75,F+1.36,5.72),[(.21,0),(.15,.30)],'shade',22); lathe((-3.75,F+1.36,5.72),[(.147,.298),(.207,.002)],'shade',22); lamp((-3.75,F+1.48,5.72),.05,0,34,(1,.72,.42),kind='POINT')
model('potted_plant_02',(-9.25,F,6.15),.4,1.5,tris=6500,tex=512); model('potted_plant_01',(-2.35,F,.42),1.3,.95,tris=5000,tex=512)
picture((-6.35,1.85,iw),1.5,1.0,'art1','z','frame_oak'); picture((-4.55,1.85,iw),.72,1.0,'art3','z','frame_oak'); picture((-.55,1.75,iw),.9,.9,'suzani','z','frame_dark',mount=.03)
# a shoe bench and coats by the door
with at(-1.55,F,6.52): box(-.55,.45,.42,.46,-.18,.2,'oak'); [box(x,x+.03,0,.42,-.17,.19,'darkmetal') for x in(-.53,.40)]; box(-.5,.4,.14,.16,-.16,.18,'oak'); model('shoe3',(-.3,.16,0),PI,size=('z',.29),tris=1100,tex=256); model('shoe3',(-.18,.16,.0),PI,size=('z',.29),tris=1100,tex=256); model('shoe3',(.1,.16,.0),PI,size=('z',.27),tris=900,tex=128,own={'all':'white'}); model('shoe3',(.24,.16,.0),PI,size=('z',.27),tris=900,tex=128,own={'all':'white'}); model('wicker_basket_01',(.0,.46,0),0,.8,tris=2200,tex=256)
box(-2.1,-1.1,1.86,1.94,ZF-.025,ZF,'oak'); [tube([(x,1.9,ZF-.02),(x,1.88,ZF-.08),(x,1.93,ZF-.095)],.007,'brass',6) for x in(-1.95,-1.7,-1.45,-1.22)]
model(hung('jac_hook','jac_wool',2400,512),(-1.72,1.02,ZF-.13),PI,size=('y',.84),tris=2400,tex=512); 
spots([(x,z) for x in(-8.6,-6.9,-5.2,-3.4) for z in(1.3,5.9)]+[(-1.0,3.4),(0,5.9)],H,13)
# --- the kitchen along the right wall (z 1.25..6.35)
kx=X; kz0,kz1=1.28,6.33
box(kx-.56,kx,F,F+.10,kz0,kz1,'black',skip='xY',res=30); box(kx-.60,kx,F+.10,F+.875,kz0,kz1,'kit_g',skip='xy',res=40)
fr=[kz0+.0,kz0+.62,kz0+1.22,kz0+1.82,kz0+2.42,kz0+3.02,kz0+3.62,kz0+4.22,kz1]
for i in range(8):
    a,c=fr[i]+.003,fr[i+1]-.003; 
    if i==3: continue
    if i in(0,4): 
        for y0,y1 in((F+.105,F+.40),(F+.406,F+.64),(F+.646,F+.87)): box(kx-.622,kx-.60,y0,y1,a,c,'kit_g',bev=.003,skip='x',res=45); tube([(kx-.645,y1-.05,(a+c)/2-.09),(kx-.645,y1-.05,(a+c)/2+.09)],.006,'brass',8)
    else: box(kx-.622,kx-.60,F+.105,F+.87,a,c,'kit_g',bev=.003,skip='x',res=45); tube([(kx-.645,F+.62,c-.06),(kx-.645,F+.80,c-.06)],.006,'brass',8)
box(kx-.64,kx,F+.875,F+.905,kz0-.01,kz1+.01,'marble',bev=.004,res=70,uvo=(.1,.2)); box(kx-.012,kx,F+.905,F+1.50,kz0,kz1,'marble',bev=0,skip='xzZyY',res=60,uvo=(.4,.6))
oz=(fr[3]+fr[4])/2; model('oven',(kx-.30,F+.24,oz),-PI/2,size=('y',.60),tris=5000,tex=64,turn=-PI/2,drop=('Hard Shiny',)); box(kx-.60,kx-.30,F+.10,F+.24,fr[3],fr[4],'kit_g',skip='xYzZ')
box(kx-.56,kx-.06,F+.905,F+.911,oz-.29,oz+.29,'hob',bev=.002,skip='Y')
for a,c,r_ in((-.16,-.14,.09),(-.16,.14,.075),(-.42,-.14,.075),(-.42,.14,.09)): lathe((kx-.02+a,F+.9112,oz+c),[(r_,0),(r_-.004,.0006)],'hobring',24)
model('brass_pot_01',(kx-.18,F+.912,oz-.14),.5,1.0,tris=1500,tex=256); model('pot_enamel_01',(kx-.42,F+.912,oz+.14),1.8,.95,tris=1800,tex=256)
sz=(fr[5]+fr[6])/2; box(kx-.52,kx-.12,F+.9055,F+.909,sz-.36,sz+.30,'steel',bev=.001,skip='Y',res=40); model('ksink',(kx-.32,F+.73,sz-.02),PI/2,size=('x',.54),tris=3500,tex=64,turn=0,own={'all':'steel'})
model('micro2',(kx-.34,F+.905,kz0+.36),-PI/2,.88,tris=1142,tex=512); model('vintage_electric_kettle',(kx-.30,F+.905,kz0+.95),-PI/2,.95,tris=2200,tex=256); model('wooden_cutting_board',(kx-.05,F+1.10,kz0+2.75),-PI/2,.85,rx=PI/2-.12,sit=False,tris=600,tex=256) ; model('wine_bottles_01',(kx-.16,F+.905,kz1-.42),-PI/2,.95,tris=3400,tex=128); model('jug_01',(kx-.3,F+.905,kz1-.95),2.4,1.0,tris=1400,tex=256); model('potted_plant_04',(kx-.30,F+.905,kz1-.14),0,1.0,tris=2500,tex=256)
model('coffee',(kx-.28,F+.905,kz0+3.95),-PI/2,size=('y',.36),tris=3500,tex=512)
# wall cupboards with light under them, the hood
for i in range(8):
    a,c=fr[i]+.003,fr[i+1]-.003
    if i==3: continue
    box(kx-.34,kx,F+1.50,F+2.25,a-.003,c+.003,'kit_w',skip='xzZ' if 0<i<7 and i not in(2,4) else 'x',res=35); box(kx-.36,kx-.34,F+1.49,F+2.25,a,c,'kit_w',bev=.003,skip='x',res=45)
    vboxes([(kx-.20,kx-.17,F+1.494,F+1.4995,a+.03,c-.03,'led')])
for a,c in((fr[0],fr[3]),(fr[4],fr[8])): lamp((kx-.185,F+1.485,(a+c)/2),.03,abs(c-a)-.1,11*(c-a),(1,.80,.56))
box(kx-.34,kx,F+2.25,H,kz0,kz1,'plaster',bev=0,skip='xyY',res=30)
box(kx-.50,kx,F+1.52,F+1.58,oz-.30,oz+.30,'steel',res=40); box(kx-.30,kx,F+1.58,F+2.25,oz-.17,oz+.17,'steel',res=40); lamp((kx-.3,F+1.515,oz),.3,.3,7,(1,.86,.66)); box(kx-.33,kx,F+1.98,F+1.995,oz-.295,oz+.295,'kit_w') if 0 else None
# the fridge
model('fridge2',(X-.40,F,.66),-PI/2,scale=(.82,1.02,.72),tris=722,tex=512,turn=-PI/2,own={'all':'steel'})
# the dining table: a thick oak top on black legs, six things laid out for tea, four chairs, three lamps
tc=(5.6,F,4.2)
with at(*tc):
    rbox((0,.715,0),1.76,.042,1.0,'oak',r=.014,n=3); 
    for sx in(-1,1): tube([(sx*.72,.0,-.40),(sx*.60,.715,-.30)],.017,'darkmetal',8); tube([(sx*.72,.0,.40),(sx*.60,.715,.30)],.017,'darkmetal',8); tube([(sx*.60,.70,-.30),(sx*.60,.70,.30)],.014,'darkmetal',8)
    def rn(u,v): return ((u-.5)*1.25,.7605+.0015*math.sin(u*30)*math.sin(v*9),(v-.5)*.34)
    sheet(rn,30,6,'gingham',(1.25,.34)); bowl((0,.762,0),.15,.075); [fruit((a,.815+q,c),r_,k) for a,c,q,r_,k in((.05,.03,0,.040,'orange'),(-.05,.03,0,.040,'apple'),(0,-.055,0,.042,'orange'),(0,.0,.055,.040,'apple'))]; model('ceramic_vase_02',(.42,.762,.0),scale=.7,tris=1000,tex=128)
    for sx in(-.42,.42):
        for sz_ in(-1,1): lathe((sx,.7605,sz_*.33),[(.001,.002),(.07,0),(.125,.016),(.122,.018),(.07,.006),(.001,.005)],'porcelain',24); cup((sx+.17,.7605,sz_*.28),.036,.07); vboxes([(sx-.165,sx-.15,.7605,.7635,sz_*.33-.10,sz_*.33+.10,'steel')])
    model('hamburger_buns',(-.45,.765,.02),.3,.85,tris=1200,tex=256)
for cx in(-.42,.42):
    for s in(-1,1): model('dining_chair_02',(tc[0]+cx,F,tc[2]+s*.80),0 if s<0 else PI,(1.02,.97,.95),tris=2600,tex=256,own={'all':'velvet'})
for i in(-1,0,1):
    q=(tc[0]+i*.52,H-1.18,tc[2]); tube([(q[0],q[1]+.23,q[2]),(q[0],H,q[2])],.003,'black',5); lathe(q,[(.13,0),(.125,.05),(.06,.15),(.022,.19),(.018,.235)],'black',22); lathe(q,[(.019,.20),(.056,.147),(.12,.05),(.126,.002)],'brass',22); ball((q[0],q[1]+.055,q[2]),.032,'bulb',12); lamp((q[0],q[1]+.03,q[2]),.12,.12,17,(1,.76,.48),spread=140)
lathe((tc[0],H-.02,tc[2]),[(.001,0),(.35,0),(.35,.02)],'black',26) if 0 else box(tc[0]-.62,tc[0]+.62,H-.025,H,tc[2]-.04,tc[2]+.04,'black')
model('wall_clock',(5.6,2.05,iw+.03),0,1.3,tris=1500,tex=256,sit=True); picture((4.2,1.8,iw),1.05,.75,'art4','z','frame_oak')
with at(4.15,F,.30): box(-.75,.75,.72,.75,-.2,.18,'walnut'); [box(x,x+.03,0,.72,z,z+.03,'brass') for x in(-.72,.69) for z in(-.18,.13)]; model('ceramic_vase_02',(-.5,.75,0),scale=.9,tris=1000,tex=128); books(-.1,.75,.08,.3,seed=9); model('marble_bust_01',(.5,.75,-.02),-.3,.7,tris=1800,tex=256); box(-.72,.72,.22,.24,-.18,.16,'walnut'); model('wicker_basket_02',(-.35,.24,0),.4,1.0,tris=2200,tex=256); model('wicker_basket_01',(.35,.24,0),0,.95,tris=2200,tex=256)
spots([(2.2,1.6),(2.2,4.9),(4.0,1.4),(6.2,1.4),(8.2,1.4),(8.2,3.6),(8.2,5.8),(3.9,6.0)],H,13)
# ================================================================ bedroom
zone(-X,-iw,F,H,ZB,-iw,eye=(-4.6,1.8,-3.0)); BX0,BX1=-X,-iw
room(BX0,BX1,ZB,-iw,F,H,'plaster',{'z':[(-3.0,-1.8,F-.1,DH)],'Z':[(-9.15,-7.45,1.05,2.55)]},res=46,mats={'Z':'plaster_b'})
floor(BX0,BX1,ZB,-iw,F,'parquet',70); floor(BX0,BX1,ZB,-iw,H,'ceiling',36,down=True); cornice([(BX0,ZB),(BX1,ZB),(BX1,-iw),(BX0,-iw),(BX0,ZB)],H,'ceiling',.10)
for p in rim(BX0,BX1,ZB,-iw,{'z':[(-3.06,-1.74)]}): strip(p,[(.014,F),(.014,F+.078),(.008,F+.088),(0,F+.09)],'skirt')
window(-9.15,-7.45,ZB,-7.0,2,1.05,2.55,'drape2',seed=21,rad=False); radiator((-8.3,F+.12,ZB+.05),1.1,.6,0)
# a padded wall behind the bed
for i in range(8):
    for j in range(2): rbox((-7.0+.25+i*.5,F+.16+j*.62,ZB+.045),.49,.61,.075,'linen',r=.03,n=3,bulge=.012)
model('bed',(-5.0,F,-5.62),0,(.99,.98,1.0),fine=.4,tris=13000,tex=128,own={'whiteCloth':'jersey','Wood':'walnut','Cloth':'linen'},drop=())
def blanket(u,v): x=-6.02+2.04*u; e=abs(u-.5)*2; dr=max(0,(e-.93)/.07); z=-5.15+.72*v; return (x+(.03*(1 if u>.5 else -1) if dr>0 else 0),F+.665+.012*math.sin(u*23+v*3)*(1-dr)+.01*math.sin(v*19)-.30*dr,z+.015*math.sin(u*11))
sheet(blanket,44,10,'knit',(2.5,.75),two=True)
for x,m_,a in((-5.45,'velvet',.1),(-4.55,'velvet',-.12),(-5.0,'suz',.0)): cushion((x,F+.83,-6.18 if m_=='velvet' else -6.02),.48 if m_=='velvet' else .42,.44 if m_=='velvet' else .36,.17,m_,a,-.42,seed=int(x*-10))
for sx in(-1,1):
    n_=(-5.0+sx*1.42,F,-6.52); 
    with at(*n_): box(-.26,.26,.18,.52,-.20,.22,'walnut'); box(-.245,.245,.36,.505,.22,.236,'walnut',bev=.002,skip='Z'); box(-.245,.245,.195,.35,.22,.236,'walnut',bev=.002,skip='Z'); [box(a,a+.025,0,.18,c,c+.025,'brass') for a in(-.24,.215) for c in(-.18,.18)]; lathe((0,.52,0),[(.075,0),(.08,.02),(.05,.10),(.018,.17),(.012,.24)],'potw',20); lathe((0,.74,0),[(.15,0),(.11,.21)],'shade',22); lathe((0,.74,0),[(.108,.208),(.148,.002)],'shade',22)
    lamp((n_[0],F+.84,n_[2]),.04,0,17,(1,.70,.40),dk=.7,kind='POINT')
model('alarm_clock_01',(-3.45,F+.52,-6.42),-.3,1.0,tris=900,tex=128); books(-6.60,F+.52,-6.38,.10,seed=2,h=.2)
box(-6.7,-3.3,F,F+.012,-5.2,-2.75,'rug2',bev=.004,skip='Y',res=60,fit='y')
# the wardrobe: three sliding fronts, one of them a mirror
with at(BX0,F,-3.2):
    box(0,.62,0,2.42,-1.2,1.2,'oak',skip='XY',res=40); 
    for i in range(3): z=-1.18+i*.79; box(.62,.642,.06,2.38,z,z+.785,'oak' if i!=1 else 'mirror',bev=.003,skip='X',res=40); box(.642,.655,.06,2.38,z,z+.022,'brass',bev=.002); box(.642,.655,.06,2.38,z+.763,z+.785,'brass',bev=.002)
model('dresser',(-.36,F,-4.6),-PI/2,size=('x',1.55),tris=1388,tex=512); model('ornate_mirror_01',(-.11,F+.95,-4.6),-PI/2,1.35,tris=3000,tex=512); model('ceramic_vase_01',(-.36,F+.82,-5.15),scale=.8,tris=900,tex=128); model('jug_01',(-.33,F+.82,-4.05),1,.8,tris=900,tex=128); [bottle((-.40+a,F+.82,-4.35+c),h_,.018,m_,'brass',10) for a,c,h_,m_ in((0,0,.12,'brass'),(.06,.05,.10,'porcelain'),(-.03,.09,.14,'glasspane'))]
model('arm_tan',(-1.35,F,-1.15),-2.35,size=('y',1.0),tris=1264,tex=512); model('potted_plant_02',(-9.3,F,-.65),2,1.25,tris=5000,tex=512); picture((-6.1,1.75,-iw),1.1,.75,'art4','Z','frame_oak'); picture((-4.75,1.75,-iw),.6,.85,'art2','Z','frame_oak')
box(-1.95,-.75,F,F+.03,-1.9,-.6,'teddy',bev=.012,skip='Y') if 0 else None
spots([(-7.6,-2.0),(-7.6,-4.6),(-5.0,-1.6),(-2.4,-2.0),(-2.4,-4.6)],H,12,dk=.5)
# ================================================================ study
zone(iw,5-iw,F,H,ZB,-iw,eye=(2.5,1.7,-3.2)); room(iw,5-iw,ZB,-iw,F,H,'plaster',{'z':[(1.2,2.4,F-.1,DH)]},res=46,mats={'Z':'plaster_g'}); floor(iw,5-iw,ZB,-iw,F,'parquet',70); floor(iw,5-iw,ZB,-iw,H,'ceiling',36,down=True); cornice([(iw,ZB),(5-iw,ZB),(5-iw,-iw),(iw,-iw),(iw,ZB)],H,'ceiling',.10)
for p in rim(iw,5-iw,ZB,-iw,{'z':[(1.14,2.46)]}): strip(p,[(.014,F),(.014,F+.078),(.008,F+.088),(0,F+.09)],'skirt')
with at(2.5,F,-6.28):
    rbox((0,.735,0),1.9,.035,.82,'walnut',r=.01,n=2); [tube([(sx*.86,0,-.34),(sx*.86,.735,-.34)],.018,'darkmetal',8) or tube([(sx*.86,0,.34),(sx*.86,.735,.34)],.018,'darkmetal',8) or tube([(sx*.86,.03,-.34),(sx*.86,.03,.34)],.012,'darkmetal',8) for sx in(-1,1)]
    box(.42,.80,.10,.72,-.33,.30,'white'); [box(.425,.795,.11+i*.203,.11+i*.203+.197,.30,.316,'white',bev=.003,skip='Z') for i in range(3)]
    monitor((-.33,.77,-.16),.12); monitor((.36,.77,-.16),-.14,pic='scr_chart'); keyboard((-.05,.77,.17)); model('desk_lamp_arm_01',(-.80,.77,-.12),.7,.75,tris=2600,tex=256); cup((.62,.77,.18),.04,.095); model('stationery_supplies',(.80,.77,-.05),-.4,.9,tris=1500,tex=256); model('office_notepads',(-.55,.77,.2),.2,.9,tris=600,tex=256)
lamp((1.75,F+1.38,-6.2),.12,.12,15,(1,.76,.48),spread=130); lamp((2.4,F+1.0,-6.35),1.2,.3,5,(.6,.75,1),(0,0,1))
# an office chair
with at(2.5,F,-5.36,PI-.25):
    for i in range(5): a=i*2*PI/5; tube([(0,.10,0),(math.sin(a)*.18,.095,math.cos(a)*.18),(math.sin(a)*.31,.065,math.cos(a)*.31)],[.03,.022,.014],'chrome',8); lathe((math.sin(a)*.31,0,math.cos(a)*.31),[(.001,0),(.02,.002),(.028,.028),(.02,.054),(.001,.056)],'black',10)
    tube([(0,.08,0),(0,.46,0)],.026,'chrome',12); rbox((0,.45,.0),.52,.10,.50,'leather_b',r=.045,bulge=.02,n=4); rbox((0,.66,-.24),.48,.62,.09,'leather_b',r=.04,bulge=.02,n=4,tilt=-.12)
    for sx in(-1,1): tube([(sx*.25,.47,.02),(sx*.31,.50,.02),(sx*.31,.68,.02)],.013,'chrome',8); rbox((sx*.31,.68,.0),.06,.035,.28,'black',r=.015,n=3); tube([(sx*.12,.48,-.22),(sx*.12,.72,-.27)],.014,'chrome',8)
with at(.07,F,-3.3):
    D,W,hh=.34,1.9,2.1
    for z in(0,W/2-.012,W-.024): box(0,D,0,hh,z,z+.024,'walnut')
    for j in range(6): box(0,D-.004,.06+j*.40,.082+j*.40,.02,W-.02,'walnut',skip='')
    for j in range(5):
        for i in range(2):
            z=.035+i*(W/2-.005); y=.082+j*.40
            if (i+j)%3==1: model(['ceramic_vase_02','brass_vase_03','horse_statue_01'][j%3],(.18,y,z+.2),PI/2 if j%3==2 else 0,[.75,.6,.8][j%3],tris=1100,tex=128); books(.29,y,z+.42,.42,'z',seed=50+j*3+i)
            else: books(.29,y,z,.86 if (i*j)%2 else .6,'z',seed=50+j*3+i)
model('mid_century_lounge_chair',(4.05,F,-1.35),-2.3,.95,tris=3600,tex=512); model('side_table_01',(4.45,F,-2.35),0,.9,tris=1200,tex=256); cup((4.45,F+.9*size_of('side_table_01',1200,256)[1]+.002,-2.35)); picture((5-iw,1.7,-3.9),.8,1.15,'art2','X','frame_oak'); model('potted_plant_01',(4.5,F,-6.3),.7,1.1,tris=5000,tex=512); box(2.7,4.7,F,F+.02,-3.1,-.9,'teddy',bev=.01,skip='Y',res=50); picture((3.75,1.7,-iw),1.0,.7,'art1','Z','frame_dark')
spots([(1.3,-1.6),(3.7,-1.6),(1.3,-4.4),(3.7,-4.4)],H,12,dk=.55)
# ================================================================ bathroom (no window: its lamps burn by day too)
zone(5+iw,X,F,H,ZB,-iw,eye=(7.4,1.7,-3.4)); bx0,bx1=5+iw,X; M('tilew',col=(.80,.80,.78),rough=.12)
room(bx0,bx1,ZB,-iw,F,H,'wtile',{'z':[(6.5,7.7,F-.1,DH)]},res=46,mats={'Z':'granite'}); floor(bx0,bx1,ZB,-iw,F,'btile',70); floor(bx0,bx1,ZB,-iw,H,'ceiling',36,down=True)
model('tub',(8.55,F,-5.9),0,size=('x',1.75),tris=3028,tex=64,own={'Ceramic':'porcelain','Chrome':'chrome'}); tube([(8.55,F,-6.62),(8.55,F+.95,-6.62),(8.55,F+1.02,-6.56),(8.55,F+1.0,-6.36),(8.55,F+.93,-6.35)],.014,'chrome',10,smoothpath=2); [tube([(8.55+s*.05,F+.8,-6.62),(8.55+s*.12,F+.8,-6.62)],.012,'chrome',8) for s in(-1,1)]
model('vanity2',(X-.27,F+.25,-1.75),-PI/2,size=('z',1.15),tris=6000,tex=512,turn=-PI/2,own={'farba':'brass','chrom':'chrome','keramika':'porcelain'}) if 0 else model('vanity',(X-.24,F+.22,-1.75),-PI/2,size=('x',1.10),tris=6000,tex=512,turn=-PI/2,own={'farba':'brass','chrom':'chrome','keramika':'porcelain','biela':'oak','ierna':'black','material':'steel'})
box(X-.025,X-.01,F+1.28,F+2.18,-2.35,-1.15,'mirror',bev=.003,skip='x',res=30); vboxes([(X-.012,X-.006,F+1.255,F+2.205,-2.375,-1.125,'led')]) if 0 else vboxes([(X-.02,X-.008,y0,y1,z0,z1,M('led_d',col=(1,.95,.88),emit=(6,5.4,4.6),dk=.7)) for y0,y1,z0,z1 in((F+1.255,F+1.275,-2.37,-1.13),(F+2.185,F+2.205,-2.37,-1.13))]); lamp((X-.05,F+2.23,-1.75),.06,1.2,12,(1,.86,.70),(-.6,-.5,0),dk=.7); lamp((X-.05,F+1.24,-1.75),.06,1.2,7,(1,.86,.70),(-.6,-.5,0),dk=.7)
model('toilet',(6.05,F,-6.32),0,.92,tris=4500,tex=64,own={'002':'porcelain','.001':'chrome'}); lathe((5.55,F+.72,ZB+.09),[(.02,-.055),(.055,-.055),(.055,.055),(.02,.055)],'jersey',18) if 0 else None
tube([(5.35,F+.72,ZB),(5.35,F+.72,ZB+.09),(5.5,F+.72,ZB+.09)],.006,'chrome',8)
model('washer2',(5.42,F,-4.75),PI/2,(.95,1,.95),tris=770,tex=512); box(bx0,5.80,F+.87,F+.905,-5.15,-3.30,'oak',skip='X'); box(bx0,5.76,F,F+.87,-3.36,-3.32,'oak',skip='X'); [vboxes([(bx0+.06,5.68,F+.12+j*.30,F+.135+j*.30,-4.36,-3.38,'oak')]) for j in range(3)]
for j,(m1,m2) in enumerate((('terry','terry_b'),('terry_b','terry'),('terry','terry'))):
    for k,m_ in enumerate((m1,m2)): [rbox((5.40,F+.14+j*.30+q*.055,-4.1+k*.44),.46,.052,.36,m_,r=.022,n=3) for q in range(3 if (j+k)%2 else 2)]
[bottle((5.35+.07*i,F+.905,-3.55-.03*(i%2)),.17+.03*(i%3),.027,['porcelain','brass','kit_g','plastic_w'][i%4],'black',12) for i in range(4)]; model('wicker_basket_01',(5.42,F+.905,-4.2),PI/2,.85,tris=2200,tex=256)
tube([(6.75,F+1.25,ZB),(6.75,F+1.25,ZB+.07),(7.45,F+1.25,ZB+.07),(7.45,F+1.25,ZB)],.009,'chrome',8); towel(6.82,7.38,F+1.262,ZB+.07,.62,'terry_b')
box(7.75,9.0,F,F+.018,-4.95,-4.25,'teddy',bev=.008,skip='Y'); model('potted_plant_04',(X-.22,F,-6.45),0,2.2,tris=2500,tex=256); model('wicker_basket_02',(5.5,F,-2.7),1.2,1.5,tris=2400,tex=256); model('rubber_duck_toy',(9.2,F+.585,-5.72),.6,.8,tris=900,tex=128)
spots([(6.0,-1.6),(8.4,-1.4),(6.0,-3.6),(8.4,-3.6),(6.0,-5.7),(8.5,-5.9)],H,9,(1,.88,.72),dk=1.0)
# ================================================================ garage
GF=.062; GX0,GX1,GZ0,GZ1,GH=10.215,14.615,-.965,6.84,2.93; zone(GX0,GX1,GF,GH,GZ0,GZ1,eye=(12.4,1.9,2.6)); M('gband',col=(.62,.42,.03),rough=.5)
room(GX0,GX1,GZ0,GZ1,GF,GH,'gwall',{'z':[(10.3,14.5,GF-.1,2.55)]},res=40,band=None); floor(GX0,GX1,GZ0,GZ1,GF,'concrete',60); floor(GX0,GX1,GZ0,GZ1,GH,'ceiling',36,down=True); strip([(GX0,GZ0),(GX1,GZ0),(GX1,GZ1)],[(.004,GF+.9),(.004,GF+1.0)],'gband'); strip([(GX0,GZ1),(GX0,GZ0)],[(.004,GF+.9),(.004,GF+1.0)],'gband'); portal((12.45,1.3,6.95),4.2,2.4,(0,0,-1))
with at(11.35,GF,-.62):
    box(-1.0,1.0,.84,.90,-.30,.30,'ply',bev=.006,res=60); [box(x,x+.07,0,.84,z,z+.07,'darkmetal') for x in(-.97,.90) for z in(-.27,.20)]; box(-.95,.95,.18,.21,-.27,.27,'ply'); model('metal_toolbox',(-.6,.90,.0),.1,1.0,tris=2200,tex=256); model('bench_vice_01',(.75,.90,.08),0,1.0,tris=2600,tex=256); model('screwdrivers_02',(.1,.90,.05),.3,1.0,tris=1500,tex=256); model('metal_jerrycan',(-.55,.21,0),.3,1.0,tris=1500,tex=256); model('plastic_crate_01',(.0,.21,0),1.5,1.0,tris=2600,tex=256); model('cleaner_tin_01',(.45,.21,0),.2,1,tris=700,tex=128); model('cleaner_tin_01',(.62,.21,.08),1.2,1,tris=700,tex=128)
box(10.4,12.3,1.25,2.25,GZ0,GZ0+.02,'ply',bev=.002,skip='Z'); [model(n_,(x,y,GZ0+.04),0,s_,rx=PI/2,sit=False,tris=700,tex=256,rz=q) for n_,x,y,s_,q in(('combination_wrench',10.65,1.75,1.3,0),('combination_wrench',10.85,1.75,1.1,0),('ratchet_wrench',11.1,1.8,1.2,0),('pliers',11.4,1.8,1.3,0),('combination_wrench',11.65,1.75,.95,0),('measuring_tape_01',11.95,1.8,1.2,0))]
model('steel_frame_shelves_03',(14.30,GF,4.4),-PI/2,(.85,.88,.72),tris=1800,tex=256); model('cardboard_box_01',(14.30,GF+.55,3.9),.2,.8,tris=700,tex=256); model('cardboard_box_01',(14.3,GF+1.98,4.9),1.4,.9,tris=700,tex=256); model('plastic_crate_02',(14.3,GF+1.98,4.0),PI/2,.9,tris=2200,tex=256)
for i in range(4): model('old_tyre',(14.18+.03*(i%2),GF+.0+i*.195,1.55),0,.95,rx=PI/2 if size_of('old_tyre',1500,256)[1]>.45 else 0,tris=1500,tex=256)
model('barrel_03',(14.2,GF,-.45),0,.95,tris=1600,tex=256); model('tool_cart',(13.25,GF,-.55),0,.95,tris=2600,tex=256); model('metal_tool_chest',(13.25,GF+.92,-.55),0,.9,tris=2200,tex=256); model('fire_extinguisher' if os.path.exists(PH+'m/fire_extinguisher') else 'korean_fire_extinguisher_01',(10.36,GF,6.3),PI/2,1.0,tris=1500,tex=256); model('ladder_sectioned_01',(10.33,GF,.6),PI/2,.8,rz=.0,tris=1200,tex=256)
M('tube_l',col=(.95,1,1),emit=(9,9.6,10),dk=.55)
for z in(.9,3.0,5.2): box(12.35-.09,12.35+.09,GH-.05,GH,z-.65,z+.65,'white',skip='y'); vboxes([(12.35-.05,12.35-.02,GH-.075,GH-.05,z-.6,z+.6,'tube_l'),(12.35+.02,12.35+.05,GH-.075,GH-.05,z-.6,z+.6,'tube_l')]); lamp((12.35,GH-.085,z),.14,1.2,26,(.90,.97,1),dk=.5)
CUR['zone']=0
light.finish('home',2.25031,exposure=2.5,atlas=2048,net=.24)
