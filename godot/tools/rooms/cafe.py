# The coffee house (interiors.gd add_eatery "cafe")
import sys; sys.dont_write_bytecode=True
from goods import *; import light
common(); F,H=.122,4.52; PI=math.pi
T('floor','herringbone_parquet',rough=1.45,col=(.74,.72,.70)); T('brick','red_brick_03',col=(.92,.88,.84),rough=1); D('wall','white_stucco','b7ab97',nor=.35); D('green','white_stucco','2e4338',nor=.3); D('dark','white_stucco','232423',nor=.3); T('oak','oak_veneer_01',rough=.85); T('walnut','walnut_veneer',rough=.75); D('marble','marble_01','e4e1da',rough=.55); D('leather','brown_leather','6a3c20',rough=.85); D('gleather','brown_leather','2f4a3c',rough=.85); T('planks','plank_flooring_02',rough=.9,col=(.62,.50,.46)); D('slab','concrete_wall_008','77736c'); D('rugm','dirty_carpet','3a332b')
M('skirt',col=(.045,.040,.036),rough=.5); M('sill',col=(.30,.19,.10),rough=.35); M('iron',col=(.03,.03,.032),rough=.42); M('coffee_l',col=(.085,.030,.010),rough=.12); M('crema',col=(.62,.36,.16),rough=.3); M('cakeglass',col=(.80,.90,.92),rough=.02,glass=.08); M('white_g',col=(.86,.86,.84),rough=.12); M('red_g',col=(.45,.03,.03),rough=.15); M('sheer2',col=(.8,.78,.72),rough=1,sheer=.5)
shopbox(F,H,'wall','brick','dark','floor','slab',eye=(1.0,1.8,2.4),mats={'x':'green'})
cornice([(-SX,-SZ),(SX,-SZ),(SX,SZ),(-SX,SZ),(-SX,-SZ)],H,'dark',.06)
for z in(-4.0,-1.35,1.3,3.95): box(-SX,SX,H-.24,H,z-.10,z+.10,'walnut',skip='XxY',res=26)
# a panelled dado along the side walls, below the windows
for s in(-1,1):
    x=s*SX; box(x,x-s*.03,F,F+.98,-SZ,SZ,'walnut',skip='zZy'+('x' if s>0 else 'X'),res=40); box(x,x-s*.055,F+.98,F+1.03,-SZ,SZ,'walnut',skip='zZ',res=30)
    for i in range(12): z=-5.6+i*.95; [box(x-s*.03,x-s*.042,a,b_,c,d,'walnut',bev=.003,skip='x' if s>0 else 'X',res=26) for a,b_,c,d in((F+.18,F+.205,z,z+.75),(F+.86,F+.885,z,z+.75),(F+.18,F+.885,z,z+.025),(F+.18,F+.885,z+.725,z+.75))]
# --- the counter: slatted oak below, marble above
cx,cz=-3.0,-4.6; y1=F+1.10
box(cx-3.0,cx+3.0,F+.08,y1-.03,cz-.40,cz+.40,'dark',skip='Yy',res=40); box(cx-2.97,cx+2.97,F,F+.08,cz-.37,cz+.35,'black',skip='Y'); stripboards(cx-3.0,cx+3.0,F+.09,y1-.035,cz+.40,cz+.428,'oak',64); box(cx-3.10,cx+3.10,y1-.03,y1+.012,cz-.50,cz+.50,'marble',res=62); vboxes([(cx-2.95,cx+2.95,y1-.042,y1-.034,cz+.44,cz+.455,'led')]); lamp((cx,y1-.05,cz+.462),5.8,.02,16,(1,.72,.40),(0,-1,.25),dk=.8)
tube([(cx-3.0,F+.20,cz+.56),(cx+3.0,F+.20,cz+.56)],.019,'brass',10); [tube([(x,F+.20,cz+.56),(x,F+.20,cz+.42)],.011,'brass',8) for x in np.linspace(cx-2.8,cx+2.8,5)]
top=y1+.0125; box(cx-3.0,cx+3.0,F,F+.90,-5.80,-5.32,'dark',skip='Z',res=36); box(cx-3.02,cx+3.02,F+.90,F+.935,-5.81,-5.28,'marble',res=50); [box(cx-3.0+i*.75+.01,cx-3.0+(i+1)*.75-.01,F+.12,F+.88,-5.32,-5.302,'walnut',bev=.003,skip='Z',res=36) for i in range(8)]
model('espresso',(cx-2.0,top,cz-.08),PI,size=('x',.86),tris=9000,tex=512); model('espresso2',(cx-1.55,F+.936,-5.52),0,size=('x',.42),tris=4500,tex=512)
with at(cx-1.22,top,cz-.12): rbox((0,0,0),.20,.34,.30,'iron',r=.02); lathe((0,.34,.0),[(.05,0),(.10,.16),(.10,.17)],'cakeglass',18); lathe((0,.34,0),[(.045,.002),(.085,.12),(.001,.125)],'coffee_l',16); lathe((0,.505,0),[(.104,0),(.104,.016),(.001,.02)],'iron',18); tube([(.0,.12,.15),(.0,.10,.21)],.02,'chrome',10)
for i in range(3):
    for j in range(4): cup((cx-2.28+i*.10,top+.36+.0 if 0 else F+.936+j*.052,-5.44+.0*i),.042,.062,'white_g')
[cup((cx-1.0+i*.105,top+(.0 if j==0 else .052),cz+.12),.04,.06,'white_g') for i in range(4) for j in range(2)]
# the glass case with cakes
with at(cx+1.40,top,cz):
    box(-.80,.80,0,.03,-.36,.36,'iron'); [box(x-.008,x+.008,.03,.50,z-.008,z+.008,'steel') for x in(-.79,.79) for z in(-.35,.35)]; box(-.80,.80,.50,.515,-.36,.36,'iron'); vboxes([(-.74,.74,.493,.4995,.28,.30,'led')]); lamp((0,.488,.28),1.4,.03,6,(1,.82,.58),(0,-1,-.3),dk=1.)
    P=lambda q:obj(q,[(0,1,2,3)],'cakeglass',[(0,0),(1,0),(1,1),(0,1)],smooth=False)
    P([(-.79,.03,.352),(.79,.03,.352),(.79,.50,.352),(-.79,.50,.352)]); [P([(x,.03,.35),(x,.03,-.35),(x,.50,-.35),(x,.50,.35)]) for x in(-.792,.792)]; obj([(-.78,.265,-.30),(.78,.265,-.30),(.78,.265,.24),(-.78,.265,.24)],[(3,2,1,0)],'cakeglass',[(0,0),(1,0),(1,1),(0,1)],smooth=False)
    for x,n_ in((-.50,'carrot_cake'),(.02,'strawberry_chocolate_cake')): lathe((x,.03,.02),[(.06,0),(.06,.03),(.16,.034),(.165,.04),(.001,.042)],'white_g',26); model(n_,(x,.072,.02),.4 if x<0 else 1.1,1.0,tris=2600,tex=512)
    model('wooden_cutting_board',(.52,.03,.02),PI/2,.9,rx=0,tris=500,tex=256); [model('croissant',(.36+.15*i,.055,-.05+.13*j),.3*i+j,1.0,tris=900,tex=256) for i in range(3) for j in range(2)]
    [model('croissant',(-.62+.16*i,.268,-.10+.14*j),.5*i+j*.7,.9,tris=600,tex=256) for i in range(4) for j in range(2)]; [lathe((.22+.13*i,.268,-.12+.14*j),[(.028,0),(.040,.035),(.036,.05),(.018,.066),(.001,.068)],['coffee_l','crema','white_g'][(i+j)%3],14) for i in range(4) for j in range(2)]
monitor((cx+2.62,top,cz-.10),PI,.34,.24,'scr_work',2.0,1.); rbox((cx+2.45,top,cz+.18),.08,.045,.15,'iron',r=.012); lathe((cx+.32,top,cz+.14),[(.05,0),(.055,.14),(.052,.15)],'cakeglass',16); [tube([(cx+.32+.02*math.cos(a),top+.01,cz+.14+.02*math.sin(a)),(cx+.32+.045*math.cos(a),top+.21,cz+.14+.045*math.sin(a))],.0035,['white_g','red_g'][i%2],5) for i,a in enumerate(np.linspace(0,6,9))]; model('potted_plant_04',(cx-2.80,top,cz+.22),0,1.1,tris=2500,tex=256); model('brass_vase_01',(cx+2.88,top,cz+.25),0,.55,tris=900,tex=128)
# shelves on the brick wall between brass rails, menus above
for lv in range(3):
    y=F+1.58+lv*.42; box(cx-2.75,cx+2.75,y,y+.035,-SZ,-SZ+.30,'oak',skip='Z',res=45); [box(x-.012,x+.012,y-.16,y,-SZ,-SZ+.02,'brass',bev=.002,skip='Z') or tube([(x,y-.15,-SZ+.01),(x,y-.005,-SZ+.27)],.007,'brass',6) for x in(cx-2.4,cx,cx+2.4)]; r=random.Random(lv+3); vboxes([(cx-2.7,cx+2.7,y-.007,y-.0005,-SZ+.03,-SZ+.045,'led')]); lamp((cx,y-.01,-SZ+.05),5.3,.02,11,(1,.74,.42),(0,-1,.12),dk=.7); x=cx-2.62
    while x<cx+2.5:
        k=r.random(); z=-SZ+.15
        if k<.32: n_=r.randrange(3,6); [cup((x+i*.095,y+.036+j*.058,z),.042,.066,r.choice(['white_g','white_g','porcelain'])) for i in range(n_) for j in range(2 if r.random()<.6 else 1)]; x+=n_*.095+.05
        elif k<.55: n_=r.randrange(3,6); [bottle((x+i*.085,y+.036,z),.27,.032,r.choice(['fr_plum0','coffee_l','iron','red_g']) if 0 else r.choice(['coffee_l','iron','red_g']),'brass',12) for i in range(n_)]; x+=n_*.085+.05
        elif k<.78: n_=r.randrange(2,5); [(lathe((x+i*.14,y+.036,z),[(.055,0),(.058,.02),(.058,.17),(.045,.19)],'cakeglass',16),lathe((x+i*.14,y+.036,z),[(.052,.004),(.053,.13),(.001,.135)],['coffee_l','crema','iron'][i%3],16),lathe((x+i*.14,y+.036,z),[(.05,.19),(.05,.215),(.001,.217)],'oak',16)) for i in range(n_)]; x+=n_*.14+.05
        elif k<.9: model(['ceramic_vase_01','ceramic_vase_03','jug_01'][r.randrange(3)],(x+.09,y+.036,z),r.random()*6,.72,tris=800,tex=128); x+=.25
        else: model('potted_plant_04',(x+.12,y+.036,z),r.random()*6,.85,tris=2500,tex=256); x+=.28
[board((cx+q,F+3.50,-SZ),1.42,1.42,a,'z','walnut') for q,a in((-1.45,'menu_c1'),(1.45,'menu_c2'))]; [ (tube([(cx+q,F+4.33,-SZ),(cx+q,F+4.33,-SZ+.32)],.008,'brass',7),lathe((cx+q,F+4.24,-SZ+.34),[(.055,0),(.03,.09),(.012,.11)],'brass',14),lamp((cx+q,F+4.23,-SZ+.34),.07,.07,9,(1,.80,.55),(0,-1,-.55),spread=110,dk=.9)) for q in(-1.45,1.45)]
# --- tables
for i in range(3):
    for j in range(2):
        t=(-2.5+i*3.6,F,-.4+j*3.0); k=i*2+j
        with at(*t,0):
            lathe((0,0,0),[(.27,0),(.27,.012),(.10,.03),(.035,.06),(.030,.66),(.10,.725),(.12,.735)],'iron',22); lathe((0,.735,0),[(.462,0),(.47,.006),(.47,.024),(.464,.030)],'iron',34); disc((0,.7655,0),.464,'marble_d' if 0 else M('marble_t',pic=ART+'marble_t.png',rough=.18),34)
            for s in(-1,1):
                a=.05*s; cafechair((s*.72,0,0),-s*PI/2+.09*math.sin(k*3+s),'walnut' if j else 'oak','iron','gleather' if (i+j)%2 else 'leather')
                if (k+s)%3!=0: lathe((s*.22,.766,-.05*s),[(.03,0),(.075,.010),(.074,.013),(.001,.006)],'white_g',22); cup((s*.22,.774,-.05*s),.040,.062,'white_g'); lathe((s*.22,.774,-.05*s),[(.0365,.050),(.001,.0505)],'crema',14)
            if k%2==0: lathe((0,.766,.20),[(.09,0),(.11,.010),(.001,.006)],'white_g',22); model('croissant',(0,.773,.20),k,.95,tris=900,tex=256)
            else: lathe((.02,.766,.18),[(.028,0),(.036,.05),(.028,.10),(.020,.12)],'cakeglass',14); [tube([(.02,.77,.18),(.02+.03*math.cos(q*2.1),.95+.02*q,.18+.03*math.sin(q*2.1))],.0025,'fr_green0' if 0 else 'grn',5) or ball((.02+.03*math.cos(q*2.1),.965+.02*q,.18+.03*math.sin(q*2.1)),.017,['red_g','crema','white_g'][q],8) for q in range(3)] if 'grn' in MATS or M('grn',col=(.05,.16,.03),rough=.5) else None
            books(.18,.766,-.22,.0,'x') if 0 else None
        railing_lamp(t[0],t[2],H,2.12,'iron','brass',26,dk=.75)
# --- stools at the counter
for k in range(3): model('bar_chair_round_01',(cx-2.2+1.1*k,F,cz+1.05),PI,1.0,tris=2600,tex=512)
# --- the corner by the right window: a leather sofa, a low table, bookshelf, lamp
with at(6.75,F,-3.55): model('sofa_02',(.28,0,0),-PI/2,.92,tris=6000,tex=512); cushion((.12,.62,.62),.42,.42,.15,'ikat1' if 0 else 'gleather',-PI/2,-.3,.1,seed=1); model('coffee_table_round_01',(-.95,0,0),0,.85,tris=1500,tex=512)
box(5.1,7.5,F,F+.012,-4.75,-2.35,'rugm',bev=.004,skip='Y',res=55)
with at(5.35,F,-5.80):
    box(-.95,.95,0,2.35,0,.02,'walnut',skip='Z'); [box(x-.015,x+.015,0,2.35,0,.32,'walnut') for x in(-.95,-.32,.32,.95)]
    for j in range(7):
        y=.05+j*.375; box(-.95,.95,y-.022,y,.02,.31,'walnut',res=40)
        if j<6: [books(-.92+i*.635,y,.25,[.52,.30,.44,.55][(i*2+j)%4],'x',h=.27,seed=j*5+i) if (i+j)%4!=3 else model(['ceramic_vase_02','brass_vase_03','horse_statue_01'][j%3],(-.62+i*.635,y,.16),.5,[.8,.55,.7][j%3],tris=1000,tex=128) for i in range(3)]
picture((-SX,2.35,-1.5) if 0 else (3.0,2.3,-SZ),1.25,.9,'art1','z','frame_oak'); picture((1.55,2.35,-SZ),.75,1.05,'art2','z','frame_oak'); 
# plants, the chalk board, mats
for s in(-1,1): model('potted_plant_02',(s*7.2,F,5.3),s,1.55,tris=6500,tex=512)
with at(-2.6,F,4.9,.25):
    [box(x-.02,x+.02,0,1.18,-.02,.02,'oak') for x in(-.36,.36)]; box(-.38,.38,1.14,1.19,-.022,.022,'oak'); box(-.36,.36,.30,.34,-.02,.02,'oak'); tube([(-.34,1.1,-.02),(-.34,0,-.42)],.014,'oak',6); tube([(.34,1.1,-.02),(.34,0,-.42)],.014,'oak',6); board((0,.74,-.014),.68,.80,'bugun','z','oak',f=.0); board((0,.74,.014),.68,.80,'bugun','Z','oak',f=.0)
box(-1.35,1.35,F,F+.012,4.35,5.60,'rubber',bev=.003,skip='Y'); model('CoffeeCart_01',(-7.0,F,.5),PI/2,.9,tris=5500,tex=512) if 0 else None
for z in(-1.5,1.9): pass
with at(-7.42,F,1.5):   # a narrow bar along the left windows
    box(-.38,.12,1.02,1.06,-3.6,3.0,'oak',res=50); [tube([(.05,0,z),(.05,1.02,z)],.018,'iron',8) for z in(-3.3,-1.1,.9,2.8)]; [model('potted_plant_04',(-.22,1.06,z),z,1.0,tris=2500,tex=256) for z in(-2.9,2.4)]; books(-.10,1.06,-.9,.32,'z',seed=8,h=.22); cup((-.10,1.06,.6),.04,.062,'white_g'); model('classic_laptop',(-.12,1.06,1.35),PI/2+.1,.62,tris=2200,tex=256)
spots([(-5.6,-2.7),(-2.2,-2.7),(1.4,-2.7),(5.0,-2.7),(-5.6,2.6),(5.9,2.6),(-6.6,0),(6.6,0)],H,16,(1,.80,.56),dk=.7)
light.finish('cafe',-1.38601,exposure=1.6,atlas=2048)
