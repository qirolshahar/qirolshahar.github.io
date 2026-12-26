# The car dealer's showroom (interiors.gd add_showroom): glass on three sides, the turning podium under a ring of light, wheels on the wall, a sales desk, a lounge
import sys; sys.dont_write_bytecode=True
from stuff import *; import light
common(); F,H=.122,4.86; PI=math.pi; X,Z0,Z1=10.93,-5.32,5.43
D('floor','smooth_concrete_floor','8d8a86',rough=.32,nor=.25); D('ring','marble_01','232326',rough=.25,nor=.3); D('wall','white_stucco','c9c6c0',nor=.3); D('ceiling','white_stucco','d6d4cf',nor=.2); T('slat','black_oak_veneer',rough=.75); T('walnut','walnut_veneer',rough=.7,col=(.85,.78,.72)); D('stone','concrete_wall_008','4a4a4c',rough=.9); D('marble_w','marble_01','dedbd5',rough=.30); D('rugm','wool_boucle','8d8881'); D('leather','fabric_leather_01','8a4a26',rough=.8); D('leather_b','fabric_leather_01','1b1b1d',rough=.8)
M('skirt',col=(.02,.02,.022),rough=.4); M('iron',col=(.020,.020,.022),rough=.38); M('gold',col=(.72,.50,.22),rough=.28,metal=1); M('ledw',col=(1,.93,.84),emit=(8,7.2,6.2),dk=1.); M('ledd',col=(1,.86,.66),emit=(6,4.6,3.0),dk=.9); M('alloy',col=(.70,.71,.73),rough=.22,metal=1); M('alloy_d',col=(.05,.05,.055),rough=.25,metal=1); M('tyre',col=(.018,.018,.019),rough=.75); M('disc_',col=(.42,.42,.43),rough=.35,metal=1); M('red',col=(.45,.02,.02),rough=.35)
zone(-X,X,F,H,Z0,Z1,eye=(-1.5,1.9,2.4))
wall((-X,Z0),(X,Z0),F,H,'wall',res=36)
floor(-X,X,Z0,Z1,F,'floor',64); floor(-X,X,Z0,Z1,H,'ceiling',30,down=True)
# --- the glass sides: slim black posts, a rail at the foot, a dark beam above; the street stays visible
M('clear',col=(1,1,1),veil=(.030,.032,.035),glass=.10,rough=.04)
def gl(P): obj(P,[(0,1,2,3)],'clear',[(0,0),(1,0),(1,1),(0,1)],smooth=False)
for a,c in((-X,-4.2),(-1.8,X)): gl([(c,F,Z1-.005),(a,F,Z1-.005),(a,H,Z1-.005),(c,H,Z1-.005)]); box(a,c,F,F+.07,Z1-.09,Z1-.01,'iron',bev=.004,skip='zY',res=22); box(a,c,H-.16,H,Z1-.10,Z1-.01,'iron',bev=.004,skip='zY',res=22)
box(-4.2,-1.8,H-.16,H,Z1-.10,Z1-.01,'iron',bev=.004,skip='zY',res=22); box(-4.2,-1.8,3.10,3.17,Z1-.09,Z1-.01,'iron',bev=.004,skip='z',res=22); gl([(-1.8,3.17,Z1-.005),(-4.2,3.17,Z1-.005),(-4.2,H,Z1-.005),(-1.8,H,Z1-.005)])
P_=[-11+k*22/6 for k in range(7)]
for x in P_+[-4.2,-1.8]:
    if abs(x)<10.8 and abs(x+3)>1.1: box(x-.035,x+.035,F,H-.16,Z1-.10,Z1-.01,'iron',bev=.004,skip='zYy',res=22)
for s in(-1,1):
    q=[(s*(X-.005),F,Z0),(s*(X-.005),F,Z1),(s*(X-.005),H,Z1),(s*(X-.005),H,Z0)]; gl(q if s<0 else [q[1],q[0],q[3],q[2]]); a,c=sorted((s*(X-.09),s*(X-.01))); k='X' if s<0 else 'x'
    box(a,c,F,F+.07,Z0,Z1,'iron',bev=.004,skip=k+'Y',res=22); box(a,c,H-.16,H,Z0,Z1,'iron',bev=.004,skip=k+'Y',res=22); [box(a,c,F,H-.16,z-.035,z+.035,'iron',bev=.004,skip=k+'Yy',res=22) for z in(-2.75,0,2.75)]; portal((s*(X+.02),2.5,0),10.6,4.6,(-s,0,0))
    box(*sorted((s*(X-.20),s*X)),F,H,Z1-.20,Z1,'wall',bev=.004,skip='z'+k+'Yy',res=30)
portal((-3,2.5,Z1+.02),0.01+21.6,4.6,(0,0,-1))
# --- the back wall, left to right: walnut and shelves behind the desk, the lit road photograph, dark slats with the name behind the car
box(-X+.02,-4.55,F,H,Z0,Z0+.05,'walnut',bev=.003,skip='ZYy',res=44); [vboxes([(x-.004,x+.004,F,H,Z0+.050,Z0+.0515,'iron') for x in np.linspace(-X+.02,-4.55,8)[1:-1]])]
for lv,y in enumerate((1.18,1.86,2.54)):
    box(-9.55,-5.25,F+y,F+y+.035,Z0+.05,Z0+.36,'iron',bev=.003,skip='Z',res=44); vboxes([(-9.5,-5.3,F+y-.006,F+y-.0005,Z0+.30,Z0+.315,'ledd')]); lamp((-7.4,F+y-.012,Z0+.30),4.1,.02,9,(1,.80,.56),(0,-1,-.45),dk=.9)
# wheels: a tyre, a rim with ten thin spokes, a brake disc behind it
def alloy(c,yaw=0,r=.335,rim='alloy',n=5,tilt=0):
    with at(*c,yaw):
        k=60; w=.115; prof=[(r*.74,-w),(r*.90,-w*1.02),(r*.985,-w*.80),(r,-w*.5),(r,w*.5),(r*.985,w*.80),(r*.90,w*1.02),(r*.74,w)]; V=[];F_=[]
        def ring(pr,m,sg=40,uv=1):
            V=[];Q=[]; a=np.linspace(0,2*PI,sg+1)
            for q,h in pr: V+=[(math.cos(t)*q,math.sin(t)*q,h) for t in a]
            for j in range(len(pr)-1): Q+=[(j*(sg+1)+i,j*(sg+1)+i+1,(j+1)*(sg+1)+i+1,(j+1)*(sg+1)+i) for i in range(sg)]
            obj(V,Q,m,sharp=35,name='rim')
        ring(prof[::-1] if 0 else prof,'tyre'); ring([(r*.70,-w*.9),(r*.74,-w*1.0)][::1],rim); ring([(r*.70,-w*.9),(r*.66,w*.55),(r*.70,w*.93),(r*.745,w*1.0),(r*.755,w*.97)][::-1],rim); ring([(r*.44,-.012),(.02,-.012)],'disc_',30)
        L=[]
        for i in range(n):
            for s in(-1,1):
                a=i/n*2*PI+s*.13+PI/2; e=Vector((math.cos(a),math.sin(a),0)); p=Vector((-e.y,e.x,0)); a0=e*r*.14+p*s*.012; a1=e*r*.71+p*s*.022; b0,b1=.016,.011; zz=((w*.50,w*.34),(w*.80,w*.56)); V=[]
                for c_,hw,(z1_,z0_) in((a0,b0,zz[0]),(a0.lerp(a1,.5),.012,(w*.62,w*.40)),(a1,b1,zz[1])): V+=[tuple(c_-p*hw+Vector((0,0,z0_))),tuple(c_-p*hw*.72+Vector((0,0,z1_))),tuple(c_+p*hw*.72+Vector((0,0,z1_))),tuple(c_+p*hw+Vector((0,0,z0_)))]
                obj(V,[(4*j+b+4,4*j+b,4*j+b+1,4*j+b+5) if 0 else (4*j+b,4*j+b+1,4*j+b+5,4*j+b+4)[::-1] for j in range(2) for b in range(3)],rim,smooth=False,name='spoke')
        lathe_z=[(r*.20,w*.30),(r*.20,w*.50),(r*.17,w*.56),(r*.09,w*.58),(r*.085,w*.62),(.001,w*.63)]; ring(lathe_z[::-1],rim,24); [ring([(.001,w*.585),(.009,w*.585),(.009,w*.55)] ,'iron',8) if 0 else None for i in range(1)]
def shelfrow(y): return F+y+.036
for i,x in enumerate((-9.05,-8.15)): alloy((x,shelfrow(2.54)+.335,Z0+.20),.0,.335,'alloy' if i==0 else 'alloy_d',5+i)
alloy((-5.75,shelfrow(1.18)+.30,Z0+.20),0,.30,'alloy',6)
model('horse_statue_01',(-7.2,shelfrow(2.54),Z0+.2),.7,2.0,tris=5000,tex=256,own={'all':'gold'}); books(-6.55,shelfrow(2.54),Z0+.30,.95,seed=5); model('potted_plant_04',(-5.55,shelfrow(2.54),Z0+.19),1,1.6,tris=2500,tex=256)
books(-9.4,shelfrow(1.86),Z0+.30,1.15,seed=2); model('ceramic_vase_02',(-7.95,shelfrow(1.86),Z0+.2),0,size=('y',.30),tris=1800,tex=256); picture((-7.25,shelfrow(1.86)+.20,Z0+.12),.52,.38,'road','z','frame_dark',.02); model('ceramic_vase_04',(-6.65,shelfrow(1.86),Z0+.2),0,size=('y',.24),tris=1800,tex=256); books(-6.35,shelfrow(1.86),Z0+.30,.8,seed=9)
books(-9.4,shelfrow(1.18),Z0+.30,.55,seed=21); model('brass_vase_03',(-8.55,shelfrow(1.18),Z0+.2),0,size=('y',.32),tris=1800,tex=256); books(-6.9,shelfrow(1.18),Z0+.30,.62,seed=12)
# the photograph: a lit picture in a thin black frame
box(-4.55,1.05,F,H,Z0,Z0+.03,'stone',bev=0,skip='ZYy',res=40)
def litpic(x0,x1,y0,y1,art,e=.95):
    m=M('lit_'+art,pic=ART+art+'.png',rough=.35,emit=(e,)*3,dk=1.); box(x0-.05,x1+.05,y0-.05,y1+.05,Z0+.03,Z0+.12,'iron',bev=.004,skip='Z',res=30); obj([(x0,y0,Z0+.1215),(x1,y0,Z0+.1215),(x1,y1,Z0+.1215),(x0,y1,Z0+.1215)],[(0,1,2,3)],m,[(0,0),(1,0),(1,1),(0,1)],smooth=False)
litpic(-4.25,.75,1.0,3.81,'drift'); lamp((-1.75,2.4,Z0+.2),4.8,2.6,14,(.95,.86,.78),(0,0,1),dk=1.); vboxes([(-4.25,.75,.93,.94,Z0+.031,Z0+.045,'ledd'),(-4.25,.75,3.87,3.88,Z0+.031,Z0+.045,'ledd')]); [lamp((-1.75,y,Z0+.06),4.8,.03,14,(1,.80,.56),(0,s,.15),dk=.9) for y,s in((.92,-1),(3.89,1))]
# dark slats with the name
box(1.05,X-.02,F,H,Z0,Z0+.02,'iron',bev=0,skip='ZYy',res=24); stripboards(1.05,X-.02,F+.10,H-.02,Z0+.02,Z0+.065,'slat',76,gap=.36)
M('motors',pic=ART+'motors.png',rough=.6,emit=(5.5,)*3,dk=1.); box(2.35,9.65,3.02,4.10,Z0+.065,Z0+.105,'iron',bev=.004,skip='Z',res=30); obj([(2.42,3.045,Z0+.1065),(9.58,3.045,Z0+.1065),(9.58,4.075,Z0+.1065),(2.42,4.075,Z0+.1065)],[(0,1,2,3)],'motors',[(0,.02),(1,.02),(1,.98),(0,.98)],smooth=False)
vboxes([(2.35,9.65,3.0,3.012,Z0+.07,Z0+.085,'ledd'),(2.35,9.65,4.108,4.12,Z0+.07,Z0+.085,'ledd')]); [lamp((6,y,Z0+.10),7.1,.03,26,(1,.80,.56),(0,s,.10),dk=.9) for y,s in((2.98,-1),(4.13,1))]
# --- the podium: polished stone, a band of light at its foot, a dark ring let into the floor
pc=(4.0,-.3); lathe((pc[0],0,pc[1]),[(3.42,F+.0015),(3.06,F+.0018)],'ring',72); lathe((pc[0],0,pc[1]),[(2.93,F),(2.93,F+.035)],'iron',72); lathe((pc[0],0,pc[1]),[(2.95,F+.035),(2.95,F+.060)],'ledw',72); lathe((pc[0],0,pc[1]),[(3.0,F+.060),(3.0,.288),(2.988,.3005)],'iron',72); disc((pc[0],.3006,pc[1]),2.99,'marble_w',72); lathe((pc[0],0,pc[1]),[(2.80,.3012),(2.76,.3013)],'iron',72)
for a in np.linspace(0,2*PI,13)[:-1]: l=lamp((pc[0]+math.cos(a)*3.04,F+.05,pc[1]+math.sin(a)*3.04),1.5,.02,5,(1,.93,.84),(math.cos(a),-.35,math.sin(a)),dk=1.); l.visible_glossy=False
# rings of light hung over the car
def halo(c,R,w=.05,h=.06,pw=30):
    t=np.linspace(0,2*PI,73); 
    def rg(pr,m): V=[];Q=[]; [V.extend([(c[0]+math.cos(a)*q,c[1]+y,c[2]+math.sin(a)*q) for a in t]) for q,y in pr]; [Q.extend([(j*73+i,(j+1)*73+i,(j+1)*73+i+1,j*73+i+1) for i in range(72)]) for j in range(len(pr)-1)]; obj(V,Q,m,sharp=30,name='halo')
    rg([(R-w,0),(R-w,h),(R+w,h),(R+w,0)],'iron'); rg([(R+w,0),(R+w*.86,0)],'iron'); rg([(R+w*.86,0),(R-w*.86,0)],'ledw'); rg([(R-w*.86,0),(R-w,0)],'iron')
    for i in range(4): a=i*PI/2+.6; tube([(c[0]+math.cos(a)*R,c[1]+h,c[2]+math.sin(a)*R),(c[0]+math.cos(a)*R*.6,H,c[2]+math.sin(a)*R*.6)],.003,'iron',5)
    for a in np.linspace(0,2*PI,13)[:-1]: l=lamp((c[0]+math.cos(a)*R,c[1]-.012,c[2]+math.sin(a)*R),2*PI*R/12,w*1.7,pw,(1,.94,.86),(0,-1,0),dk=1.); l.rotation_euler=(0,0,-a+PI/2 if 0 else -(a)-PI/2)
halo((pc[0],4.05,pc[1]),2.55,pw=30); halo((pc[0],4.45,pc[1]),1.35,pw=17)
# --- the sales desk with its two chairs
dk=(-7.2,F,-3.0)
with at(*dk):
    box(-1.0,1.0,.735,.785,-.475,.475,'marble_w',bev=.005,res=60); box(-.99,.99,.05,.735,.385,.425,'walnut',bev=.003,res=50); [box(s*.97-.02,s*.97+.02,.0,.735,-.45,.385,'walnut',bev=.003,skip='y',res=44) for s in(-1,1)]; box(-.96,.96,.0,.05,.36,.40,'iron',skip='yY'); vboxes([(-.97,.97,.722,.731,.43,.442,'ledd')]); lamp((0,.72,.44),1.9,.02,4,(1,.80,.56),(0,-1,.3),dk=.9); box(.42,.93,.08,.70,-.44,.30,'iron',bev=.004,res=30)
    top=.786; monitor((.42,top,-.12),PI,.60,.34,'scr_work',2.0,1.); keyboard((.42,top,-.32),PI); model('office_notepads',(-.42,top,.06),.1,scale=(.42,1,.42),tris=600,tex=256); model('desk_lamp_arm_01',(-.80,top,-.22),.6,1.0,tris=3000,tex=256); cup((-.12,top,-.22),.037,.085); [box(a-.105,a+.105,top,top+.010,z-.148,z+.148,m,bev=.001,skip='Y') for a,z,m in((-.05,.22,'red'),(.12,.25,'iron'))]
for k in range(2): cafechair((dk[0]-.5+k,F,dk[2]+1.15),PI+.12*(1-2*k),'walnut','iron','leather_b',.468)
with at(dk[0],F,dk[2]-.95): lathe((0,0,0),[(.30,.0),(.30,.02),(.05,.05),(.028,.08),(.028,.40),(.07,.42)],'iron',24); rbox((0,.42,0),.50,.09,.50,'leather_b',r=.04,n=5,bulge=.012); rbox((0,.60,-.24),.46,.56,.075,'leather_b',r=.034,n=5,bulge=.012); tube([(0,.42,-.2),(0,.50,-.29),(0,.70,-.285)],.014,'iron',7)
# --- the lounge at the glass
box(-10.72,-6.45,F,F+.016,1.05,4.15,'rugm',bev=.006,skip='Y',res=52)
sf=(-10.2,F+.0,2.6); model('Sofa_01',(sf[0],F+.012,sf[2]),PI/2,(1.0,1.0,1.0),tris=6500,tex=512); model('modern_arm_chair_01',(sf[0]+3.0,F+.012,sf[2]),-PI/2,1.0,tris=7000,tex=512)
with at(sf[0]+1.5,F+.014,sf[2]): lathe((0,0,0),[(.30,0),(.30,.02),(.26,.03)],'iron',36); lathe((0,.03,0),[(.055,0),(.055,.30)],'iron',20); lathe((0,.33,0),[(.44,0),(.455,.008),(.455,.024),(.448,.030)],'marble_w',44); disc((0,.3602,0),.449,'marble_w',44); [box(a-.105,a+.105,.361+.009*i,.370+.009*i,z-.15,z+.15,m,bev=.001,skip='Y') for i,(a,z,m) in enumerate(((.12,.10,'iron'),(.13,.09,'red'),(.115,.105,'plastic_w')))]; cup((-.16,.361,.12),.036,.065); cup((-.06,.361,-.20),.036,.065); model('potted_plant_04',(-.12,.36,-.04),0,.8,tris=2000,tex=256)
with at(-10.45,F,4.35): lathe((0,0,0),[(.15,0),(.15,.018),(.012,.03),(.012,1.45)],'gold',24); lathe((0,1.42,0),[(.20,0),(.14,.26)],'shade',26); lathe((0,1.42,0),[(.139,.259),(.199,.001)],'shade',26); lamp((0,1.52,0),.05,.05,12,(1,.74,.44),kind='POINT',dk=.8)
# --- the right side: colours to choose from, coffee
with at(9.7,F,-Z1+.62): box(-.92,.92,.08,.88,-.24,.24,'walnut',bev=.004,res=50); box(-.90,.90,0,.08,-.20,.22,'iron',skip='yY'); box(-.95,.95,.88,.91,-.26,.26,'marble_w',bev=.004,res=60); vboxes([(x-.002,x+.002,.10,.86,.2401,.2412,'iron') for x in(-.31,.31)]); model('espresso',(-.45,.911,0),0,size=('x',.50),tris=9000,tex=512); [cup((.05+.11*i,.911,.08*(-1)**i),.036,.065) for i in range(5)]; [cup((.05+.11*i,.976,.08*(-1)**i),.036,.065) for i in range(0,5,2)]; model('potted_plant_04',(.74,.911,0),2,1.3,tris=2500,tex=256)
with at(9.9,F,2.1,-PI/2): box(-.75,.75,.62,1.74,-.03,.0,'iron',bev=.004,res=30); M('cols',pic=ART+'colours.png',rough=.12); rect((-.72,.64,.0015),(1.44,0,0),(0,1.07,0),'cols',70,uv=[[0,0],[1,0],[1,1],[0,1]]); [box(s*.66-.02,s*.66+.02,0,.62,-.03,.0,'iron') for s in(-1,1)]; [box(s*.66-.025,s*.66+.025,0,.02,-.26,.26,'iron') for s in(-1,1)]
with at(.42,F,1.75,-.5): lathe((0,0,0),[(.19,0),(.19,.014),(.016,.03),(.016,1.02)],'iron',28); P=Matrix.Rotation(-.75,3,'X'); c=Vector((0,1.08,0)); M('spec',pic=ART+'spec.png',rough=.4); q=[c+P@Vector(v) for v in((-.15,-.212,.008),(.15,-.212,.008),(.15,.212,.008),(-.15,.212,.008))]; obj([tuple(v) for v in q],[(0,1,2,3)],'spec',[(0,0),(1,0),(1,1),(0,1)],smooth=False); o=[c+P@Vector((x,y,z)) for z in(-.010,.0065) for x,y in((-.162,-.224),(.162,-.224),(.162,.224),(-.162,.224))]; obj([tuple(v) for v in o],[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],'iron',smooth=False)
# --- plants in tall black pots
for x,z,sd in((-10.3,-4.7,0),(10.3,4.6,1),(-10.3,4.9,2),(10.35,-3.6,3)):
    if sd==2: continue
    tallpot((x,F,z),'potted_plant_01',sd)
box(-4.35,-1.65,F,F+.012,4.15,5.35,'rubber',bev=.003,skip='Y')
# --- ceiling: black tracks with spots, a frame of light over the lounge and the desk
for x0,x1,z in((-10.2,.4,.6),(-10.2,.4,-3.6),(-10.2,.4,4.0)):
    box(x0,x1,H-.045,H-.002,z-.018,z+.018,'iron',skip='Y',res=20)
    for x in np.linspace(x0+.7,x1-.7,5): d=Vector((0,-1,-.45 if z<0 else .12)).normalized(); c=Vector((x,H-.14,z)); tube([tuple(c-d*.07),tuple(c+d*.09)],.040,'iron',12); tube([tuple(c+d*.088),tuple(c+d*.092)],.033,'bulb',12); lamp(tuple(c+d*.10),.07,.07,30,(1,.88,.72),tuple(d),spread=80,dk=.9)
for a in np.linspace(0,2*PI,9)[:-1]: x,z=pc[0]+math.cos(a)*4.1,pc[1]+math.sin(a)*4.1; (spots([(x,z)],H,22,(1,.90,.76),dk=.9) if abs(x)<10.5 and -4.9<z<5.0 else None)
light.finish('showroom',1.29701,exposure=0.5,atlas=2048)
