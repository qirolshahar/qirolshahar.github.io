# The clothes shop (interiors.gd add_clothes): seven lit places for the outfits, racks, a table of folded clothes, a mirror, the till
import sys; sys.dont_write_bytecode=True
from stuff import *; from kit import hung; import light
common(); F,H=.122,4.52; PI=math.pi
T('floor','laminate_floor_03',rough=1.25,col=(.78,.74,.70)); D('wall','white_stucco','b8b0a2',nor=.3); D('back','white_stucco','3b3a38',nor=.3); D('dark','white_stucco','1f1f21',nor=.3); T('walnut','walnut_veneer',rough=.8,col=(.80,.74,.70)); T('oak','oak_veneer_01',rough=.9,col=(.9,.86,.82)); D('marble','marble_01','2b2a2c',rough=.45); D('marble_w','marble_01','dcd8d0',rough=.5); D('slab','concrete_wall_008','5b5a57'); D('rugm','wool_boucle','b7a892'); D('ottom','velour_velvet','7d5a3a')
M('skirt',col=(.03,.03,.032),rough=.45); M('sill',col=(.05,.05,.052),rough=.35); M('iron',col=(.022,.022,.024),rough=.40); M('gold',col=(.72,.50,.22),rough=.28,metal=1); M('ledw',col=(1,.86,.66),emit=(6.5,5.0,3.3),dk=.9); M('wear',pic=ART+'wear.png',rough=.6)
JER={'j_w':'dcd8cf','j_b':'232326','j_n':'26344e','j_g':'5c6b52','j_r':'7a2a2c','j_s':'b9a58a','j_y':'c79a3e','j_bl':'5f86a8'}
for n,c in JER.items(): D(n,'cotton_jersey',c,rough=1.3)
D('den','denim_fabric','34475f'); D('den_l','denim_fabric','7f97ad'); D('den_b','denim_fabric','232326'); D('knit_o','knitted_fleece','a8693f'); D('knit_c','knitted_fleece','cfc3ad'); D('knit_g','knitted_fleece','55625a')
shopbox(F,H,'wall','back','dark','floor','slab',eye=(.8,1.8,2.6))
cornice([(-SX,-SZ),(SX,-SZ),(SX,SZ),(-SX,SZ),(-SX,-SZ)],H,'dark',.06)
for s in(-1,1): box(s*SX,s*(SX-.022),F+.0,F+1.06,-SZ,SZ,'walnut',skip='zZy'+('X' if s<0 else 'x'),res=42,bev=.003); box(s*SX,s*(SX-.05),F+1.06,F+1.10,-SZ,SZ,'iron',skip='zZ',res=20)
# a round place for one outfit, with the card beside it
def place(p,yaw,k):
    with at(*p,yaw):
        lathe((0,0,0),[(.50,0),(.50,.165),(.492,.172)],'marble',44); lathe((0,0,0),[(.503,.172),(.503,.186)],'ledw',44); lathe((0,0,0),[(.497,.186),(.497,.197),(.490,.20)],'marble_w',44); disc((0,.2005,0),.491,M('marble_t2',pic=ART+'marble_t.png',rough=.25),44)
        [lamp((math.cos(a)*.54,.179,math.sin(a)*.54),.3,.02,1.3,(1,.80,.54),(math.cos(a),-.5,math.sin(a)),dk=.9) for a in np.linspace(0,2*PI,7)[:-1]]
        e=(.62,0,.62); tube([e,(e[0],.80,e[2])],.011,'gold',8); lathe(e,[(.10,0),(.10,.010),(.012,.016)],'gold',20)
        P=Matrix.Rotation(-.45,3,'X'); c=Vector((e[0],.88,e[2])); q=[c+P@Vector(v) for v in((-.27,-.135,.012),(.27,-.135,.012),(.27,.135,.012),(-.27,.135,.012))]; u0,v1=(k%2)*.5,1-(k//2)*.25; obj([tuple(v) for v in q],[(0,1,2,3)],'wear',[(u0+.004,v1-.246),(u0+.496,v1-.246),(u0+.496,v1-.004),(u0+.004,v1-.004)],smooth=False)
        o=[c+P@Vector((x,y,z)) for z in(-.012,.011) for x,y in((-.285,-.15),(.285,-.15),(.285,.15),(-.285,.15))]; obj([tuple(v) for v in o],[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],'iron',smooth=False)
PL=[((-6.0+3.0*i,F,-4.5),0) for i in range(5)]+[((-6.5,F,-.5),PI/2),((-6.5,F,2.5),PI/2)]
for k,(p,y) in enumerate(PL): place(p,y,k)
# --- the back wall: fluted walnut fields framed by light, shelves of shoes and bags between them
for i in range(5):
    x=-6.0+3.0*i; w=.86; stripboards(x-w,x+w,F+.10,F+3.3,-SZ,-SZ+.035,'walnut',26,gap=.22); box(x-w-.05,x+w+.05,F+3.3,F+3.36,-SZ,-SZ+.12,'iron',skip='Z'); vboxes([(x+s*(w+.022)-.008,x+s*(w+.022)+.008,F+.10,F+3.3,-SZ+.012,-SZ+.03,'ledw') for s in(-1,1)]); [lamp((x+s*(w+.03),F+1.7,-SZ+.05),.03,3.1,8,(1,.80,.55),(s*.3,0,1),dk=.9) for s in(-1,1)]
def shoe(c,yaw,kind,col=None): model(kind,c,yaw,size=('x' if kind!='shoe3' else 'z',.29),tris=560,tex=256,own={'all':col} if col else None)
for i in range(4):
    x=-4.5+3.0*i
    for a in(-.50,.50): box(x+a-.012,x+a+.012,F+.10,F+3.3,-SZ,-SZ+.32,'iron',skip='Z',res=26)
    for lv in range(7):
        y=F+.32+lv*.45; box(x-.49,x+.49,y-.022,y,-SZ,-SZ+.32,'oak',skip='Z',res=44); vboxes([(x-.47,x+.47,y-.028,y-.0225,-SZ+.27,-SZ+.285,'led')]); lamp((x,y-.032,-SZ+.27),.9,.02,2.6,(1,.80,.55),(0,-1,-.35),dk=.9); r=random.Random(i*9+lv); k=(i*2+lv)%5
        if k in(0,3): [shoe((x-.31+q*.31,y+.001,-SZ+.16),PI/2*0+(.15 if q%2 else -.1)-PI/2*(1),'shoe' if k==0 else 'shoe3',[None,'j_b','j_n','j_s','den'][(q+lv)%5]) for q in range(3)]
        elif k==1: [shoe((x-.24+q*.48,y+.001,-SZ+.16),.3-q*.5,'shoe3') for q in range(2)]
        elif k==2:   # a leather bag
            for q in(-.22,.22): rbox((x+q,y,-SZ+.15),.34,.24,.13,['ottom','iron','j_s'][(lv+int(q*5))%3],r=.03,n=3,mids=1,bulge=.012,yaw=.1*q); tube([(x+q-.09,y+.235,-SZ+.15),(x+q-.08,y+.34,-SZ+.15),(x+q+.08,y+.34,-SZ+.15),(x+q+.09,y+.235,-SZ+.15)],.008,'iron',7,smoothpath=2)
        else: [rbox((x-.30+q*.30,y+.045*l,-SZ+.16),.26,.043,.27,r.choice(list(JER)+['den','knit_o','knit_c']),r=.018,n=2,mids=1,bulge=.004,yaw=r.uniform(-.05,.05)) for q in range(3) for l in range(r.randrange(3,6))]
# --- racks of clothes in front of the right windows
GN=[('tee','j_w'),('jac_leather',None),('polo','j_n'),('jac_denim',None),('tee2','j_r'),('jac_field',None),('tee','j_b'),('jac_wool',None),('polo2',None),('tee2','j_g'),('jac_navy',None),('tee','j_y'),('jac_bomber',None),('polo','j_s'),('tee2','j_bl'),('tee','j_s')]
def hang(x,y,z,yaw,kind,col,h,tris=620):
    n=hung('h_'+kind,kind,tris,256,.46); model('h_'+kind,(x,y-h-.045,z),yaw,size=('y',h),tris=tris,tex=256,own={'all':col} if col else None,rx=0)
    with at(x,y,z,yaw): tube([(0,-.10,0),(0,-.02,0),(0,.012,0),(.018,.026,0),(.030,.010,0)],.0028,'steel',5,smoothpath=1); tube([(-.20,-.155,0),(-.06,-.105,0),(.06,-.105,0),(.20,-.155,0)],.009,'oak',6)
for r_ in range(2):
    with at(7.0,F,-2.8+3.6*r_):
        [box(x-.018,x+.018,0,1.78,z-.018,z+.018,'iron') for x in(-.28,.28) for z in(-1.42,1.42)]; [box(-.29,.29,y,y+.03,z-.018,z+.018,'iron') for z in(-1.42,1.42) for y in(.06,1.75)]; tube([(0,1.70,-1.42),(0,1.70,1.42)],.016,'iron',10); box(-.30,.30,1.78,1.805,-1.45,1.45,'oak',res=44); box(-.28,.28,.09,.115,-1.41,1.41,'oak',res=44)
        for k in range(17):
            z=-1.27+k*.158+.02*math.sin(k*5); kd,cl=GN[(k+r_*5)%len(GN)]; hang(0,1.68,z,PI/2*0+.07*math.sin(k*3.1+r_),kd,cl,.70 if kd[:3]!='jac' else .74)
        [shoe((-.08+.12*(q%2),.116,-1.2+q*.34),PI/2+.1*(q%3) ,['shoe','shoe3','shoe'][q%3],[None,None,'j_n'][q%3]) for q in range(8)]
        for q in range(4): b_=['knit_o','knit_c','knit_g','den'][q]; [rbox((0,1.806+.058*l,-1.05+q*.70),.40,.056,.34,b_ if l%2==0 else 'j_w',r=.022,n=2,mids=1,bulge=.006,yaw=.04*math.sin(q*3+l)) for l in range(4)]
# --- the big table with folded clothes, hats of light above, a rug under it
tb=(.5,F,1.2); box(tb[0]-2.1,tb[0]+2.1,F,F+.014,tb[2]-1.3,tb[2]+1.3,'rugm',bev=.005,skip='Y',res=60)
with at(*tb):
    box(-1.3,1.3,.80,.84,-.6,.6,'oak',res=60,bev=.004); [box(sx*1.22-.03,sx*1.22+.03,0,.80,sz*.54-.03,sz*.54+.03,'iron') for sx in(-1,1) for sz in(-1,1)]; box(-1.24,1.24,.26,.29,-.56,.56,'oak',res=44); r=random.Random(4)
    for q in range(5):
        for s in(-1,1):
            c1=r.choice(['j_w','j_b','j_n','j_g','j_r','j_s','j_bl','den','den_l','knit_o','knit_c','knit_g']); [rbox((-1.03+q*.515+r.uniform(-.006,.006),.841+.040*l,s*.30),.36,.039,.30,c1,r=.017,n=2,mids=1,bulge=.004,yaw=r.uniform(-.04,.04)) for l in range(r.randrange(3,8))]
    for q in range(5): [rbox((-1.0+q*.5,.291+.055*l,0),.38,.053,.42,['den','den_b','den_l','den','knit_c'][q],r=.022,n=2,mids=1,bulge=.005,yaw=r.uniform(-.03,.03)) for l in range(5)]
for k in range(3):
    x=tb[0]-.9+k*.9; railing_lamp(x,tb[2],H,2.55,'iron','gold',22,(1,.80,.56),dk=.7,r=.15)
# --- the mirror, ottomans
with at(-SX+.03,F,4.6,PI/2): box(-.60,.60,.10,2.36,-.02,.03,'gold',skip='Z',bev=.006,res=20); box(-.565,.565,.135,2.325,.0305,.034,'mirror',skip='Z',bev=0); vboxes([(s*.62-.006,s*.62+.006,.12,2.34,-.01,.004,'ledw') for s in(-1,1)]); [lamp((s*.64,1.2,.02),.03,2.0,7,(1,.84,.62),(s*.4,0,1),dk=.9) for s in(-1,1)]
for k in range(2): lathe((-5.3+1.2*k,F,4.7),[(.26,.0),(.265,.03)],'gold',30); rbox((-5.3+1.2*k,F+.03,4.7),.56,.40,.56,'ottom',r=.10,n=6,bulge=.02)
# --- the till
cx,cz=4.6,4.2
box(cx-1.2,cx+1.2,F+.06,F+1.07,cz-.40,cz+.36,'marble',res=60,skip='Yy',bev=.004); box(cx-1.17,cx+1.17,F,F+.06,cz-.36,cz+.34,'black',skip='Y'); box(cx-1.25,cx+1.25,F+1.07,F+1.11,cz-.45,cz+.42,'oak',res=55,bev=.005); vboxes([(cx-1.18,cx+1.18,F+1.055,F+1.063,cz-.425,cz-.41,'ledw')]); lamp((cx,F+1.05,cz-.44),2.3,.02,8,(1,.80,.55),(0,-1,-.3),dk=.9)
top=F+1.111; monitor((cx+.55,top,cz+.05),0,.36,.25,'scr_work',2.0,1.); rbox((cx+.10,top,cz-.18),.085,.05,.16,'iron',r=.012); model('potted_plant_04',(cx-1.02,top,cz-.12),0,1.1,tris=2500,tex=256)
for q,(a,h_) in enumerate(((-.62,.32),(-.36,.26))):   # paper bags with cord handles
    box(cx+a-.13,cx+a+.13,top,top+h_,cz-.08,cz+.04,'iron' if q==0 else 'j_s',bev=.002,skip='Y'); [tube([(cx+a-.05,top+h_-.01,z),(cx+a-.045,top+h_+.09,z),(cx+a+.045,top+h_+.09,z),(cx+a+.05,top+h_-.01,z)],.003,'gold',5,smoothpath=2) for z in(cz-.075,cz+.035)]
with at(2.6,F,4.2): lathe((0,0,0),[(.20,0),(.20,.012),(.02,.03),(.018,.55),(.03,.565)],'iron',24); lathe((0,.565,0),[(.30,0),(.305,.006),(.305,.026),(.001,.028)],'oak',36); [rbox((0,.594+.05*l,0),.32,.048,.27,['j_g','j_s','j_w'][l],r=.02,n=3,bulge=.005,yaw=.1*l) for l in range(3)]
for s in(-1,1): model('potted_plant_02',(s*7.2,F,5.2),s,1.5,tris=4500,tex=512)
box(-1.35,1.35,F,F+.012,4.55,5.60,'rubber',bev=.003,skip='Y')
with at(1.0*0,F+3.72,SZ): M('wsign',pic=ART+'wear_s.png',rough=.5,emit=(1.2,)*3,dk=1.); obj([(1.7,-.265,-.02),(-1.7,-.265,-.02),(-1.7,.265,-.02),(1.7,.265,-.02)],[(0,1,2,3)],'wsign',[(0,0),(1,0),(1,1),(0,1)],smooth=False)
# --- black rails with round spots
for z in(-3.1,2.4,): 
    box(-7.0,7.0,H-.36,H-.325,z-.018,z+.018,'iron'); [tube([(x,H-.33,z),(x,H,z)],.004,'iron',5) for x in(-6.5,0,6.5)]
    for x in np.linspace(-6.0,6.0,5 if z<0 else 5): d=Vector((0,-1,-.55 if z<0 else -.35)).normalized(); c=Vector((x,H-.42,z)); tube([tuple(c-d*.07),tuple(c+d*.09)],.040,'iron',12); tube([tuple(c+d*.088),tuple(c+d*.092)],.033,'bulb',12); lamp(tuple(c+d*.10),.07,.07,24,(1,.86,.68),tuple(d),spread=70,dk=.7)
spots([(-5.6,.3),(-2.2,-.6),(3.6,-.6),(5.6,.9),(5.4,-2.8),(4.6,4.2),(-5.2,4.4)],H,14,(1,.84,.64),dk=.7)
light.finish('clothes',-1.88321,exposure=1.3,atlas=2048)
