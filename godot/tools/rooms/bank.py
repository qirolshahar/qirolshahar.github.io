# The bank (interiors.gd add_bank): cash hall with the vault, business floor, VIP floor with the cafe, round an open middle with a glass lift
import sys; sys.dont_write_bytecode=True
from stuff import *; import light
common(); PI=math.pi; F1,F2,F3=.152,5.152,10.152; C1,C2,C3=4.82,9.82,14.82; X,ZB,ZF=12.68,-10.68,10.84
ATR,ST1,ST2=(-6,6,-1,7),(9.4,12.75,-3.75,6.25),(-12.75,-9.4,-3.75,6.25)
D('marb','marble_01','cbbfa9',rough=.30,nor=.3); D('green','marble_01','12392f',rough=.28,nor=.3); D('dkmarb','marble_01','2a2a2d',rough=.28,nor=.3); D('lime','beige_wall_001','c2b69f',nor=.5); D('wall','white_stucco','c8c1b3',nor=.3); D('wallg','white_stucco','66756b',nor=.3); D('walld','white_stucco','3a3733',nor=.3); D('ceiling','white_stucco','dad8d2',nor=.2); T('walnut','walnut_veneer',rough=.7,col=(.82,.74,.68)); T('oak','oak_veneer_01',rough=.8,col=(.92,.86,.80)); D('floor2','laminate_floor_03','94816c',rough=1.1); D('carpet','wool_boucle','6e6a62'); D('carpg','wool_boucle','2f4a40'); D('carpo','wool_boucle','a9764a'); D('leather_b','fabric_leather_01','1b1b1d',rough=.8); D('leather_t','fabric_leather_01','7d4a2a',rough=.8); D('felt','poly_wool_herringbone','5d6661')
M('steelp',col=(.30,.31,.33),rough=.36)
M('skirt',col=(.16,.12,.085),rough=.4); M('iron',col=(.022,.022,.024),rough=.36); M('gold',col=(.72,.50,.22),rough=.26,metal=1); M('goldb',col=(.83,.56,.16),rough=.22,metal=1); M('ledw',col=(1,.90,.76),emit=(6.5,5.7,4.6),dk=1.); M('ledd',col=(1,.84,.60),emit=(6,4.5,2.8),dk=.95); M('sky',col=(1,1,1),emit=(3.6,3.9,4.2),dk=1.6); M('note',col=(.10,.22,.09),rough=.8); M('band',col=(.75,.70,.55),rough=.8); M('atm_w',col=(.70,.70,.68),rough=.32); M('cream',col=(.74,.70,.62),rough=.42); M('clear',col=(1,1,1),veil=(.030,.032,.035),glass=.10,rough=.04)
def led(x0,x1,y0,y1,z0,z1,m='ledd'): vboxes([(x0,x1,y0,y1,z0,z1,m)])
def frontglass(y0,y1,gap=None):
    for k in range(10):
        a,c=max(-13+2.6*k,-X),min(-13+2.6*(k+1),X); lo=y0
        if gap and k in(4,5): lo=3.75; a,c=(max(a,-1.7),min(c,1.7)); glassp([(c,lo,ZF),(a,lo,ZF),(a,y1,ZF),(c,y1,ZF)],'clear',False); a0,c0=(-2.6,-1.7) if k==4 else (1.7,2.6); glassp([(c0,y0,ZF),(a0,y0,ZF),(a0,y1,ZF),(c0,y1,ZF)],'clear',False)
        else: glassp([(c,lo,ZF),(a,lo,ZF),(a,y1,ZF),(c,y1,ZF)],'clear',False)
    for k in range(11):
        x=-13+2.6*k
        if abs(x)<12.6: box(x-.04,x+.04,3.75 if gap and k==5 else y0,y1,ZF-.14,ZF-.005,'iron',bev=.004,skip='zYy',res=20)
    if gap: [box(x-.05,x+.05,y0,3.75,ZF-.14,ZF-.005,'iron',bev=.004,skip='zY',res=20) for x in(-1.7,1.7)]; box(-1.75,1.75,3.75,3.85,ZF-.14,ZF-.005,'iron',bev=.004,skip='z',res=20)
    [box(a,c,y0,y0+.09,ZF-.12,ZF-.005,'iron',bev=.004,skip='zY',res=20) for a,c in(((-X,-1.75),(1.75,X)) if gap else ((-X,X),))]; box(-X,X,y1-.14,y1,ZF-.12,ZF-.005,'iron',bev=.004,skip='zy',res=20); portal((0,(y0+y1)/2,ZF+.03),25.2,y1-y0,(0,0,-1))
def edge(y,H,z,side):   # the rim of a hole in the floor above: pale stone, a brass line and a line of light
    x0,x1,z0,z1=H; cs=[((x0,z0),(x1,z0)),((x1,z0),(x1,z1)),((x1,z1),(x0,z1)),((x0,z1),(x0,z0))]
    for i,(a,c) in enumerate(cs):
        if str(i) in side: continue
        wall(a,c,y-.335,y+.0,'cream',res=24) ; d=np.array([c[0]-a[0],c[1]-a[1]],float); d/=np.linalg.norm(d); n=np.array([-d[1],d[0]]) ; s=.012
        P=[a[0]+n[0]*s,a[1]+n[1]*s,c[0]+n[0]*s,c[1]+n[1]*s]; V=[(P[0],y-.215,P[1]),(P[2],y-.215,P[3]),(P[2],y-.185,P[3]),(P[0],y-.185,P[1])]; obj(V,[(0,1,2,3)],'ledd',smooth=False); L=math.hypot(c[0]-a[0],c[1]-a[1]); lamp(((a[0]+c[0])/2+n[0]*.03,y-.2,(a[1]+c[1])/2+n[1]*.03),L,.03,3.2*L,(1,.80,.56),(n[0],0,n[1]),dk=.95)
def panels(x0,x1,y0,y1,z,mat,n,face='z',t=.03,line='gold'):   # stone panels with thin brass joints
    w=(x1-x0)/n
    for i in range(n):
        a,c=x0+i*w+.004,x0+(i+1)*w-.004
        if face=='z': box(a,c,y0,y1,z,z+t,mat,bev=.003,skip='Z',res=34)
        elif face=='Z': box(a,c,y0,y1,z-t,z,mat,bev=.003,skip='z',res=34)
        elif face=='x': box(z,z+t,y0,y1,a,c,mat,bev=.003,skip='X',res=34)
        else: box(z-t,z,y0,y1,a,c,mat,bev=.003,skip='x',res=34)
    vboxes([((x0+i*w-.004,x0+i*w+.004,y0,y1,min(z,z+t*.6*(1 if face=='z' else -1)),max(z,z+t*.6*(1 if face=='z' else -1)),line) if face in'zZ' else (min(z,z+t*.6*(1 if face=='x' else -1)),max(z,z+t*.6*(1 if face=='x' else -1)),y0,y1,x0+i*w-.004,x0+i*w+.004,line)) for i in range(n+1)])
def pendant(x,z,y0,y,r=.22,pw=26,m='gold'): railing_lamp(x,z,y0,y,'iron',m,pw,(1,.80,.56),dk=.8,r=r)
def linelights(Zs,Xs,y,x0=-12.2,x1=12.2):
    for z in Zs: box(x0,x1,y-.012,y+.001,z-.075,z+.075,'iron',bev=0,skip='y',res=14); led(x0+.05,x1-.05,y-.0135,y-.0125,z-.05,z+.05,'ledw'); [lamp((x,y-.03,z),(x1-x0)/4,.10,34,(1,.90,.76),dk=1.) for x in np.linspace(x0,x1,9)[1::2]]
    for x,a,c in Xs: box(x-.075,x+.075,y-.012,y+.001,a,c,'iron',bev=0,skip='y',res=14); led(x-.05,x+.05,y-.0135,y-.0125,a+.05,c-.05,'ledw'); [lamp((x,y-.03,z),.10,(c-a)/2,30,(1,.90,.76),dk=1.) for z in(a+(c-a)*.25,a+(c-a)*.75)]
def flight(x0,x1,za,ya,zb,yb,skirtx,face):   # twenty oak steps between white strings, light under every nose
    n=20; dz=(zb-za)/n; s=1 if dz>0 else -1; L=[]
    for i in range(n):
        top=ya+(yb-ya)*(i+.5)/n; z=za+dz*(i+.5); a,c=sorted((z-dz/2-s*.03,z+dz/2)); box(x0,x1,top-.055,top,a,c,'oak',bev=.004,res=36); q=sorted((z+dz/2-s*.02,z+dz/2)); box(x0+.02,x1-.02,top-.055-.195,top-.055,*q,'cream',bev=0,skip='yY',res=24); q=sorted((z-dz/2-s*.012,z-dz/2-s*.004)); led(x0+.1,x1-.1,top-.064,top-.056,*q)
    lamp(((x0+x1)/2,(ya+yb)/2-.02,(za+zb)/2),(x1-x0)*.8,abs(zb-za)*.9,26,(1,.80,.56),(0,-1,0),dk=.9)
    k=(yb-ya)/(zb-za); q=lambda z,h:(ya+k*(z-za)+h)
    # the closed side under the steps
    for sx in(skirtx,): 
        t=.05; xi,xo=(sx-t/2,sx+t/2); P=[(za,ya),(zb,ya),(zb,q(zb,-.02)),(za,q(za,.16))]; P=[(za,ya-.0),(zb,ya),(zb,yb-.02),(za,ya+.16)]; V=[(x,y,z) for x in(xi,xo) for z,y in P]; U=[(z/1.6,y/1.6) for x in(0,1) for z,y in P]; fl=s>0; f0,f1=(0,1,2,3),(7,6,5,4)
        obj(V,[f0 if fl else f0[::-1],f1 if fl else f1[::-1],(3,2,6,7) if fl else (7,6,2,3)],face,U,smooth=False)
    balustrade((skirtx,za),(skirtx,zb),ya+.10,yb+.02,1.06)
# =================================================================================================== first floor: the cash hall
zone(-X,X,F1,C1,ZB,ZF,eye=(-3.0,2.1,3.8))
floor(-X,X,ZB,ZF,F1,'marb',44,holes=[]); floor(-X,X,ZB,ZF,C1,'ceiling',20,down=True,holes=[(ATR[0],ATR[1],ATR[2],ATR[3]),ST1]); room(-X,X,ZB,ZF,F1,C1,'wall',res=26,mats={'X':'lime','x':'lime','Z':'lime'},skip='z'); frontglass(F1,C1,True)
for p in rim(-X,X,ZB,ZF): strip([q for q in p],[(.014,F1),(.014,F1+.11),(0,F1+.115)],'skirt') if p[0][1]<10.8 or p[-1][1]<10.8 else None
M('rose',pic=ART+'rose.png',rough=.24); disc((0,F1+.0012,4.2),2.62,'rose',80); lathe((0,0,4.2),[(2.66,F1+.001),(2.61,F1+.0016)],'gold',80)
for x0,x1,z0,z1 in((-6.4,6.4,-1.40,-1.28),(-6.4,6.4,7.28,7.40),(-6.4,-6.28,-1.28,7.28),(6.28,6.4,-1.28,7.28)): box(x0,x1,F1,F1+.0014,z0,z1,'green',bev=0,skip='Y',res=20)
# --- the left wall: three cash machines let into green marble, the rates above, a clock
panels(.35,5.25,F1,3.35,-X,'green',5,'x'); box(-X,-X+.10,3.35,3.41,.30,5.30,'gold',bev=.003,skip='X',res=20); lamp((-X+.10,3.44,2.8),.04,4.8,16,(1,.80,.56),(.2,1,0),dk=.95); box(-X+.03,-X+.07,2.80,3.18,1.3,4.3,'iron',bev=.003,skip='X',res=20); strips('words',1,8,(-X+.072,2.99,2.8),2.75,.344,PI/2)
def atm(z):
    with at(-X+.03,F1,z):
        pr=[(0,0),(.62,0),(.66,.05),(.66,.84),(.77,.96),(.79,1.00),(.55,1.09),(.45,1.57),(.70,1.68),(.72,1.72),(.72,1.90),(.70,1.92),(0,1.92)]
        prism(pr[::-1],-.42,.42,(['green','gold','green','gold','atm_w','iron','atm_w','steel','steel','atm_w','atm_w','iron'][::1]+['atm_w','atm_w'])[:13]+['atm_w'])
        n=Vector((.48,.10,0)).normalized(); t=Vector((-.10,.48,0)).normalized(); c=Vector((.50,1.33,0))+n*.004; q=lambda a,b,o=0:tuple(c+Vector((0,0,1))*(-a)+t*b+n*o)
        for a0,a1,b0,b1,o,mt in((-.30,.30,-.20,.20,.0,'iron'),): obj([q(a0,b0,o),q(a1,b0,o),q(a1,b1,o),q(a0,b1,o)],[(0,1,2,3)],mt,smooth=False)
        m=M('s_atm',pic=ART+'atm.png',rough=.12,emit=(1.9,)*3,dk=1.); obj([q(-.225,-.165,.002),q(.225,-.165,.002),q(.225,.165,.002),q(-.225,.165,.002)],[(0,1,2,3)],m,[(0,0),(1,0),(1,1),(0,1)],smooth=False)
        for i in range(4):
            for s in(-1,1): o=[q(s*.262+dx,.10-.065*i+dy,h) for h in(.0,.010) for dx,dy in((-.018,-.013),(.018,-.013),(.018,.013),(-.018,.013))]; obj(o,[(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],'steel',smooth=False)
        # the shelf: keys, the card's mouth, the money's mouth
        n2=Vector((.09,.24,0)).normalized(); t2=Vector((-.24,.09,0)).normalized(); c2=Vector((.67,1.045,0)); q2=lambda a,b,o:tuple(c2+Vector((0,0,1))*(-a)+t2*b+n2*o)
        def key(a,b,w,h,mt,z_=.010): o=[q2(a+dx,b+dy,k) for k in(0,z_) for dx,dy in((-w,-h),(w,-h),(w,h),(-w,h))]; obj(o,[(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],mt,smooth=False)
        key(0,0,.135,.082,'iron',.004); [key(-.085+.042*c_,.054-.036*r_,.017,.014,'steel',.012) for r_ in range(4) for c_ in range(3)]; M('kr',col=(.55,.05,.04),rough=.4); M('ky',col=(.70,.50,.05),rough=.4); M('kg',col=(.05,.40,.14),rough=.4); [key(.075,.054-.036*r_,.034,.014,k,.012) for r_,k in enumerate(('kr','ky','kg'))]
        box(.658,.672,.56,.70,-.26,.26,'steel',bev=.004,skip='X'); box(.672,.674,.615,.645,-.21,.21,'black',bev=0,skip='X'); box(.46,.53,1.14,1.20,.29,.39,'steel',bev=.004) if 0 else None
        M('ledg',col=(.2,1,.45),emit=(1.2,6,2.4),dk=1.); key(-.30,.0,.055,.030,'iron',.018); key(-.30,.0,.040,.004,'ledg',.0195); key(.30,.0,.055,.030,'iron',.018); key(.30,.0,.040,.004,'black',.0195)
        for s in(-1,1): prism([(.55,1.0),(.86,1.02),(.80,1.50),(.60,1.55)][::-1],s*.43-.008,s*.43+.008,['green']*5)
        led(.715,.7215,1.80,1.815,-.40,.40); lamp((.60,1.66,0),.10,.7,3.5,(1,.90,.74),(0,-1,0),dk=1.); cell('bank',0,0,1,1,(.7212,1.86,0),.0,.0) if 0 else None
[atm(1.4+1.4*i) for i in range(3)]
box(-X,-X+.05,F1+1.35,F1+3.45,-4.2,-1.0,'iron',bev=.004,skip='X',res=24); cell('rates',0,0,1,1,(-X+.0515,F1+2.4,-2.6),3.08,2.02,PI/2,1.5); lamp((-X+.12,F1+2.4,-2.6),2.9,1.9,5,(.6,.9,.8),(1,0,0),dk=1.); model('wall_clock',(-X+.05,F1+3.72,-2.6),PI/2,1.9,tris=2500,tex=256)
stripboards(-X,-X+.035,F1+.12,C1,-ZF*0-10.6,-4.6,'walnut',40,gap=.30,face='x')
# --- sofas in the corner by the glass
box(-X+.10,-7.7,F1,F1+.014,5.95,9.95,'carpg',bev=.006,skip='Y',res=40)
model('sofa_03',(-12.15,F1+.0,7.9),PI/2,1.0,tris=7000,tex=512); model('coffee_table_round_01',(-10.0,F1,7.9),0,.92,tris=3500,tex=512); [model('modern_arm_chair_01',(-8.4,F1,z),-PI/2,1.0,tris=5000,tex=512) for z in(6.6,9.2)]
[box(-10.25+.24*i,-10.05+.24*i,F1+.452,F1+.460,7.72+.1*i,8.0+.1*i,m,bev=.001,skip='Y') for i,m in enumerate(('green','iron','band'))]; model('potted_plant_04',(-10.15,F1+.45,7.55),0,1.1,tris=1500,tex=256)
panels(5.6,10.7,F1,3.35,-X,'walnut',4,'x',.02,'gold'); [picture((-X+.02,2.35,z),1.15,1.5,a,'x','frame_dark',.10) for z,a in((7.0,'art1'),(8.9,'art3'))]
# --- the round desk: fluted walnut, a ring of pale stone, light at its foot
dc=(-4.5,F1,3.5)
with at(*dc):
    n=52; L=[]; V=[];F_=[]
    lathe((0,0,0),[(1.02,0),(1.02,.10)],'iron',56); lathe((0,0,0),[(1.045,.10),(1.045,1.0)],'walnut',72)
    for i in range(n):
        a=i/n*2*PI; e=np.array([math.cos(a),0,math.sin(a)]); p=np.array([-e[2],0,e[0]]); o=len(V); V+=[tuple(e*1.04-p*.036+[0,y,0]) for y in(.10,1.0)]+[tuple(e*1.088-p*.026+[0,y,0]) for y in(.10,1.0)]+[tuple(e*1.088+p*.026+[0,y,0]) for y in(.10,1.0)]+[tuple(e*1.04+p*.036+[0,y,0]) for y in(.10,1.0)]; F_+=[(o,o+1,o+3,o+2)[::-1],(o+2,o+3,o+5,o+4)[::-1],(o+4,o+5,o+7,o+6)[::-1]]
    obj(V,F_,'walnut',smooth=False,name='flutes'); lathe((0,0,0),[(1.06,.045),(1.06,.075)],'ledd',60); lathe((0,0,0),[(.66,1.005),(1.16,1.005),(1.175,1.012),(1.175,1.05),(1.165,1.06),(.665,1.06),(.66,1.05),(.66,1.005)],'cream',72); lathe((0,0,0),[(1.178,1.018),(1.178,1.026)],'gold',72); lathe((0,0,0),[(.70,.0),(.70,1.0)][::-1],'walnut',48)
    [lamp((math.cos(a)*1.09,.06,math.sin(a)*1.09),.55,.03,1.6,(1,.80,.56),(math.cos(a),-.5,math.sin(a)),dk=.95) for a in np.linspace(0,2*PI,9)[:-1]]
    box(-.62,.62,.56,.80,1.075,1.105,'iron',bev=.004,skip='Z',res=30); strips('words',2,8,(0,.68,1.107),1.16,.145); monitor((-.55,1.06,.62),PI-.7,.48,.28,'scr_work',1.8,1.); model('potted_plant_04',(.80,1.06,.35),0,1.1,tris=1500,tex=256); [box(.28+.004*i,.49+.004*i,1.061+.004*i,1.064+.004*i,.80,.92,'band',bev=0,skip='Y') for i in range(6)]
# the queue's ticket post
with at(3.0,F1,7.0):
    lathe((0,0,0),[(.27,0),(.27,.018),(.07,.035)],'iron',32); box(-.15,.15,.02,1.02,-.06,.06,'atm_w',bev=.015); box(-.10,.10,.80,.825,.0605,.0625,'black',bev=0,skip='Z'); P=Matrix.Rotation(-.50,3,'X'); c=Vector((0,1.17,.05)); V=[tuple(c+P@Vector((x,y,z))) for z in(-.035,.0) for x,y in((-.27,-.215),(.27,-.215),(.27,.215),(-.27,.215))]; obj(V,[(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)],'iron',smooth=False); m=M('s_nav',pic=ART+'navbat.png',rough=.12,emit=(1.3,)*3,dk=1.); obj([tuple(c+P@Vector((x,y,.0015))) for x,y in((-.25,-.195),(.25,-.195),(.25,.195),(-.25,.195))],[(0,1,2,3)],m,[(0,0),(1,0),(1,1),(0,1)],smooth=False)
# --- the lounge on the right, benches facing the windows
box(3.9,8.7,F1,F1+.014,8.2,10.6,'carpg',bev=.006,skip='Y',res=40); [model('Sofa_01',(x,F1+.012,10.15),PI,1.0,tris=5000,tex=512) for x in(5.0,7.6)]; model('modern_coffee_table_01',(6.3,F1+.012,9.0),PI/2,1.0,tris=2500,tex=512); model('potted_plant_04',(6.45,F1+.40,9.0),1,1.0,tris=1500,tex=256) if 0 else None
for x in(-3.9,4.15): rbox((x,F1+.30,-1.95),1.5,.13,.46,'leather_b',r=.04,n=5,bulge=.010); [box(x+s*.62-.02,x+s*.62+.02,F1,F1+.31,-2.13,-1.77,'gold',bev=.004) for s in(-1,1)]
for i,(x,z) in enumerate(((-12.0,10.3),(-12.0,5.5),(8.9,10.3),(-7.0,-3.0),(7.0,-3.0))): tallpot((x,F1,z),['potted_plant_01','potted_plant_02'][i%2],i,'iron' if i%2 else 'gold',.33,.52,1.2 if i%2==0 else 1.3)
# --- the tellers' counter: stone top, fluted walnut, four windows under a dark beam
cz=-4.6; box(-7.5,7.5,F1+.10,F1+1.06,cz-.34,cz+.33,'walnut',skip='yY',res=40,bev=.004); L=[(-7.5+.10*i+.012,-7.5+.10*i+.088,F1+.10,F1+1.06,cz+.33,cz+.375,'walnut') for i in range(150)]; vboxes(L,'flutes'); box(-7.45,7.45,F1,F1+.10,cz-.30,cz+.30,'iron',skip='yY'); led(-7.45,7.45,F1+.075,F1+.095,cz+.305,cz+.315); lamp((0,F1+.08,cz+.33),14.9,.03,34,(1,.80,.56),(0,-.5,1),dk=.95); box(-7.6,7.6,F1+1.06,F1+1.12,cz-.42,cz+.52,'cream',bev=.006,res=44); box(-7.605,7.605,F1+1.045,F1+1.058,cz+.40,cz+.51,'gold',bev=0,res=20)
WX=(-5.6,-1.9,1.9,5.6); edges=[-7.45]+[x+s*.62 for x in WX for s in(-1,1)]+[7.45]
for i in range(0,len(edges)-1):
    a,c=edges[i],edges[i+1]; lo=F1+1.12 if i%2==0 else F1+1.36; glassp([(a+.01,lo,cz-.2),(c-.01,lo,cz-.2),(c-.01,F1+2.42,cz-.2),(a+.01,F1+2.42,cz-.2)])
for x in edges: box(x-.014,x+.014,F1+1.12,F1+2.55,cz-.222,cz-.178,'gold',bev=.003,skip='Y')
box(-7.7,7.7,F1+2.55,F1+3.05,cz-.45,cz+.42,'walnut',bev=.005,res=40); led(-7.6,7.6,F1+2.543,F1+2.549,cz+.30,cz+.33); led(-7.6,7.6,F1+2.543,F1+2.549,cz-.36,cz-.33); [lamp((x,F1+2.53,cz+.2),3.5,.12,26,(1,.86,.66),(0,-1,.1),dk=.95) for x in(-5.6,-1.9,1.9,5.6)]; [tube([(x,F1+3.05,cz),(x,C1,cz)],.018,'gold',8) for x in(-7.2,-2.4,2.4,7.2)]
strips('words',0,8,(0,F1+2.80,cz+.4225),2.4,.30)
for i,x in enumerate(WX):
    cell('nums',i*.25+.012,.03,(i+1)*.25-.012,.47,(x,F1+2.80,cz+.4215),.40,.40,0,1.5); box(x-.22,x+.22,F1+1.121,F1+1.135,cz-.30,cz+.02,'steel',bev=.003,skip='Y'); monitor((x+.55,F1+1.12-.0,cz-.36),PI,.46,.27,'scr_work',1.7,1.) if 0 else monitor((x+.58,F1+1.12,cz-.30),PI+.25,.46,.27,'scr_work',1.7,1.); model('stationery_supplies',(x-.55,F1+1.12,cz-.26),i,1.0,tris=900,tex=256); model('potted_plant_04',(x-.98,F1+1.12,cz+.22),i*2,.95,tris=1500,tex=256) if i%2==0 else None
    with at(x,F1,-5.95,0): None
# --- behind them: the lit name on walnut, two desks, cabinets
stripboards(-12.6,1.30,F1+.12,C1,ZB,ZB+.04,'walnut',92,gap=.28); box(-9.15,-2.85,F1+2.42,F1+4.40,ZB+.04,ZB+.12,'iron',bev=.004,skip='Z',res=24); M('bankpic',pic=ART+'bank.png',rough=.3,emit=(.9,)*3,dk=1.); obj([(-8.45,F1+2.47,ZB+.1215),(-3.55,F1+2.47,ZB+.1215),(-3.55,F1+4.35,ZB+.1215),(-8.45,F1+4.35,ZB+.1215)],[(0,1,2,3)],'bankpic',[(0,0),(1,0),(1,1),(0,1)],smooth=False); [panels(a,c,F1+2.45,F1+4.37,ZB+.09,'green',1) for a,c in((-9.12,-8.46),(-3.54,-2.88))]; [lamp((-6,y,ZB+.10),6.2,.03,20,(1,.80,.56),(0,s,.12),dk=.95) for y,s in((F1+2.40,-1),(F1+4.42,1))]
for k,x in enumerate((-9.0,-4.8)):
    with at(x,F1,-8.2):
        box(-1.0,1.0,.735,.775,-.475,.475,'oak',bev=.004,res=50); box(-.97,.97,.06,.735,.36,.385,'walnut',bev=.003,res=40); [box(s*.96-.02,s*.96+.02,0,.735,-.44,.36,'iron',bev=.003,skip='y') for s in(-1,1)]; monitor((.38,.776,-.02),PI+.1,.56,.32,'scr_work',1.8,1.); keyboard((.38,.776,-.24),PI); model('desk_lamp_arm_01',(-.80,.776,-.2),.6,1.0,tris=1800,tex=256); [box(-.45+.02*i,-.22+.02*i,.776+.012*i,.787+.012*i,-.15,.17,m,bev=.001,skip='Y') for i,m in enumerate(('band','green','band'))]; cup((-.05,.776,-.15),.037,.085)
    model('GreenChair_01',(x,F1,-7.0),PI,1.0,tris=3000,tex=512); officechair((x+.55,F1,-9.35),.25)
for i in range(6): x=-12.35+.0*i; None
for i in range(5): 
    x=-1.75+.62*i; box(x-.30,x+.30,F1,F1+1.12,ZB+.05,ZB+.50,'atm_w',bev=.004,skip='ZY',res=36); [box(x-.285,x+.285,F1+.03+.27*j,F1+.285+.27*j,ZB+.50,ZB+.512,'cream',bev=.003,skip='Z',res=30) for j in range(4)]; vboxes([(x-.06,x+.06,F1+.20+.27*j,F1+.215+.27*j,ZB+.512,ZB+.528,'gold') for j in range(4)])
books(-1.95,F1+1.121,ZB+.38,1.3,seed=31,h=.27,d=.2); model('potted_plant_04',(.25,F1+1.12,ZB+.28),0,1.5,tris=1500,tex=256)
# --- the vault's front: steel plates with bolts, the window, the frame of the door
def bolts(P): V=[];F_=[]
vz=-7.6; pl=[(1.35,2.0,F1,C1),(4.0,5.4,F1,C1),(7.4,9.35,F1,C1),(5.4,7.4,F1+2.6,C1),(2.0,4.0,F1,1.05),(2.0,4.0,2.70,C1)]
for zz,s in((vz+.15,1),(vz-.15,-1)):
    for a,c,y0,y1 in pl:
        n=max(1,round((y1-y0)/1.3)); 
        for j in range(n): ya,yc=y0+(y1-y0)*j/n,y0+(y1-y0)*(j+1)/n; z=sorted((zz-s*.012,zz+s*.012)); box(a+.006,c-.006,ya+.006,yc-.006,z[0],z[1],'steelp',bev=.006,skip='Z' if s>0 else 'z',res=30)
        if s>0:
            for j in range(n):
                ya,yc=y0+(y1-y0)*j/n,y0+(y1-y0)*(j+1)/n
                for bx in(a+.09,c-.09):
                    for by in(ya+.09,yc-.09): obj([(bx+math.cos(t)*.017,by+math.sin(t)*.017,zz+.012+h) for h in(0,.010) for t in np.linspace(0,2*PI,7)[:-1]],[tuple(range(6,12))]+[(i,(i+1)%6,(i+1)%6+6,i+6) for i in range(6)],'steel',smooth=False,name='bolt')
    z=sorted((zz,zz+s*.05)); [box(x-.09,x+.09,F1,F1+2.69,*z,'steel',bev=.006,skip=('Z' if s>0 else 'z')+'Y',res=24) for x in(5.31,7.49)]; box(5.22,7.58,F1+2.60,F1+2.78,*z,'steel',bev=.006,skip='Z' if s>0 else 'z',res=24)
    for x0,x1,y0,y1 in((1.92,4.08,.97,1.05),(1.92,4.08,2.70,2.78),(1.92,2.0,1.05,2.70),(4.0,4.08,1.05,2.70)): box(x0,x1,y0,y1,*z,'steel',bev=.006,skip='Z' if s>0 else 'z',res=24)
box(5.38,5.42,F1,F1+2.6,vz-.15,vz+.15,'steel',bev=.003,skip='XyY'); box(7.38,7.42,F1,F1+2.6,vz-.15,vz+.15,'steel',bev=.003,skip='xyY'); box(5.4,7.4,F1+2.58,F1+2.62,vz-.15,vz+.15,'steel',bev=.003,skip='yxX')
for (o,u,v,n) in(((2.0,1.05,vz-.15),(0,0,.3),(0,1.65,0),(1,0,0)),((4.0,1.05,vz+.15),(0,0,-.3),(0,1.65,0),(-1,0,0)),((2.0,1.05,vz+.15),(2,0,0),(0,0,-.3),(0,1,0)),((2.0,2.70,vz-.15),(2,0,0),(0,0,.3),(0,-1,0))): rect(o,u,v,'steel',30,n=np.array(n,float))
glassp([(2.0,1.05,vz),(4.0,1.05,vz),(4.0,2.70,vz),(2.0,2.70,vz)]); box(5.75,7.05,F1+3.45,F1+3.95,vz+.16,vz+.20,'iron',bev=.004,skip='Z'); strips('words',3,8,(6.4,F1+3.70,vz+.2015),2.6*.5*1.2,.195*1.0*1.0) ; led(5.75,7.05,F1+3.425,F1+3.435,vz+.17,vz+.18); lamp((6.4,F1+3.2,vz+.4),1.6,.1,10,(1,.86,.66),(0,-1,-.3),dk=.95)
wall((9.35,ZB),(9.35,vz+.15),F1,C1,'lime',res=26); [wall((1.35,vz+.15),(1.35,ZB),F1,C1,'lime',res=26)]
# deposit boxes behind the stairs
for r in range(5):
    for k in range(6): x,y=9.95+k*.45,F1+.45+r*.5; box(x-.215,x+.215,y-.235,y+.235,ZB+.02,ZB+.33,'steelp',bev=.006,skip='Z',res=36); tube([(x+.10,y,ZB+.33),(x+.10,y,ZB+.345)],.022,'gold',12); box(x-.13,x-.02,y+.06,y+.11,ZB+.33,ZB+.334,'band',bev=0,skip='Z')
lamp((11.1,F1+3.2,ZB+.9),2.4,.1,14,(1,.88,.70),(0,-1,-.4),dk=.95); box(9.70,12.5,F1+3.05,F1+3.11,ZB,ZB+.34,'gold',bev=.003,skip='Z')
[model('security_camera_01',p,y,1.0,tris=1500,tex=256) for p,y in(((-12.4,4.3,10.3),PI*.75),((12.4,4.3,-10.3),-PI*.25))]
# --- the stairs to the second floor, their wall of green marble
flight(9.6,12.62,6.25,F1,-3.75,F2,9.5,'green'); panels(9.5,X,F1,F2-.33,-3.74,'green',3,'z',.02); panels(9.5,X,F1,F2-.33,-3.86,'green',3,'Z',.02); box(-.0+10.35,11.85,2.88,3.22,6.33,6.37,'iron',bev=.004) if 0 else None
with at(X-.012,3.2,7.6,-PI/2): box(-.62,.62,-.14,.14,-.01,.02,'iron',bev=.004,skip='Z'); strips('words',6,8,(0,0,.0215),1.9*.6,.142)
linelights((-9.4,-6.2),(),C1,-12.2,1.0); linelights((8.6,),(),C1,-12.2,12.2); linelights((),((-7.9,-3.4,7.2),(7.9,-3.4,7.2)),C1); spots([(x,-2.3) for x in(-5.6,-1.9,1.9,5.6)]+[(-11.6,z) for z in(1.4,2.8,4.2)]+[(-10,7.9),(3.0,-6.4),(6.4,-6.4)],C1,22,(1,.88,.70),dk=.95)
edge(F2,ATR,0,''); edge(F2,ST1,0,'1')
# the lift's shaft: slim steel posts, glass with a hoop at each metre and a quarter, the doors' lintels
def shaft(y0,y1,k):
    for sx in(-1.1,1.1):
        for sz in(-1.0,1.2): box(sx-.05,sx+.05,y0,y1,sz-.05,sz+.05,'steel',bev=.006,skip='yY',res=20)
    n=round((y1-y0)/1.25)
    for i in range(n):
        a,c=y0+(y1-y0)*i/n+.02,y0+(y1-y0)*(i+1)/n-.02
        for P in([(-1.1,-.95),(-1.1,1.15)],[(1.1,-.95),(1.1,1.15)],[(-1.05,1.2),(1.05,1.2)]): (xa,za),(xb,zb)=P; glassp([(xa,a,za),(xb,a,zb),(xb,c,zb),(xa,c,za)])
        for x0,x1,z0,z1 in((-1.12,-1.08,-.95,1.15),(1.08,1.12,-.95,1.15),(-1.05,1.05,1.18,1.22)): box(x0,x1,c-.0,c+.04,z0,z1,'steel',bev=.003,res=14)
    f=[F1,F2,F3][k]; box(-1.05,1.05,f+2.42,f+2.52,-1.06,-.98,'steel',bev=.004,res=20); glassp([(1.05,f+2.54,-1.0),(-1.05,f+2.54,-1.0),(-1.05,y1,-1.0),(1.05,y1,-1.0)]); box(-.62,.62,f+2.58,f+3.14,-1.09,-1.04,'iron',bev=.004,res=20); cell('nums',k/3+.004,.515,(k+1)/3-.004,.985,(0,f+2.86,-1.0915),.72,.50,PI,1.6); box(-1.55,-1.37,f+1.0,f+1.28,-1.07,-1.03,'steel',bev=.004); ball((-1.46,f+1.15,-1.071),.020,'ledd',10); tube([(-1.46,f+1.0,-1.05),(-1.46,f,-1.05)],.012,'steel',8)
shaft(F1,F2-.0,0)
# =================================================================================================== the vault
zone(1.68,9.02,F1,C1,ZB,vz-.16,eye=(4.4,1.9,-8.9))
floor(1.65,9.05,ZB,vz-.15,F1,'dkmarb',40) if 0 else floor(1.65,9.05,ZB,vz-.15,F1+.002,'dkmarb',40); floor(1.65,9.05,ZB,vz-.15,C1,'steelp',26,down=True); wall((1.65,vz-.15),(1.65,ZB),F1,C1,'steelp',res=30) if 0 else None
for a,c in(((1.65,ZB+.015),(9.05,ZB+.015)),((9.05,ZB),(9.05,vz-.15)),((1.65,vz-.15),(1.65,ZB))): wall(a,c,F1,C1,'steelp',res=30)
def bar(c,yaw=0,s=1.0):   # a cast bar of gold
    with at(*c,yaw): l,l2,w,w2,h=.125*s,.112*s,.04*s,.030*s,.042*s; V=[(-l,0,-w),(l,0,-w),(l,0,w),(-l,0,w),(-l2,h,-w2),(l2,h,-w2),(l2,h,w2),(-l2,h,w2)]; obj(V,[(4,7,6,5),(0,4,5,1),(1,5,6,2),(2,6,7,3),(3,7,4,0)],'goldb',smooth=False,name='bar')
def bundle(c,yaw=0):
    with at(*c,yaw): vboxes([(-.08,.08,0,.028,-.036,.036,'note'),(-.022,.022,-.0004,.0286,-.0365,.0365,'band')],'notes')
rb=random.Random(8)
for lv in range(3):
    y=F1+.5+.7*lv; box(1.80,8.80,y-.02,y+.02,-10.5,-9.70,'steel',bev=.004,res=40); led(1.85,8.75,y-.026,y-.021,-9.76,-9.745); lamp((5.3,y-.03,-9.75),6.9,.02,12,(1,.86,.62),(0,-1,-.6),dk=1.)
    for k in range(12):
        x=2.2+k*.565
        if (k+lv)%3==0:
            for i in range(3):
                for j in range(4):
                    for h in range(rb.randrange(2,5)): bundle((x-.17+.17*i,y+.021+.029*h,-10.36+.17*j*1.0),PI/2*0+rb.uniform(-.05,.05)) if j<4 else None
        else:
            n=[4,3,2,1] if lv<2 else [3,2,1]
            for h,m in enumerate(n): [bar((x+(i-(m-1)/2)*.088,y+.021+.0425*h,-10.05),PI/2) for i in range(m)]
            for h,m in enumerate(n[1:]): [bar((x+(i-(m-1)/2)*.088,y+.021+.0425*h,-10.33),PI/2) for i in range(m)]
for x in(1.80,4.13,6.46,8.80): [box(x-.02,x+.02,F1,F1+2.35,z-.02,z+.02,'steel',bev=.003,skip='Y') for z in(-10.48,-9.72)]
for s,x in((1,1.65),(-1,9.05)):
    for r in range(7):
        for k in range(4): z,y=-9.35+.42*k,F1+.42+.30*r; a=sorted((x,x+s*.05)); box(a[0],a[1],y-.14,y+.14,z-.20,z+.20,'steelp',bev=.004,skip='X' if s>0 else 'x',res=30); tube([(x+s*.05,y,z+.12),(x+s*.062,y,z+.12)],.018,'gold',10)
box(2.6,8.1,C1-.012,C1,-9.35,-9.05,'iron',bev=0,skip='y'); led(2.65,8.05,C1-.0135,C1-.0125,-9.3,-9.1,'ledw'); [lamp((x,C1-.03,-9.2),2.4,.2,95,(1,.92,.80),dk=1.) for x in(4.0,6.7)]
# =================================================================================================== second floor: the business centre
zone(-X,X,F2,C2,ZB,ZF,eye=(1.6,F2+1.8,-3.4))
floor(-X,X,ZB,ZF,F2,'floor2',44,holes=[ATR,ST1]); floor(-X,X,ZB,ZF,C2,'ceiling',20,down=True,holes=[ATR,ST2]); room(-X,X,ZB,ZF,F2,C2,'wall',res=26,mats={'X':'wallg','x':'wall','Z':'wall'},skip='z'); frontglass(F2,C2)
for p in rim(-X,X,ZB,ZF): strip(p,[(.014,F2),(.014,F2+.09),(0,F2+.095)],'skirt')
for a,c in(((-6,-1),(-1.2,-1)),((1.2,-1),(6,-1)),((6,-1),(6,7)),((6,7),(-6,7)),((-6,7),(-6,-1))): balustrade(a,c,F2)
[balustrade(a,c,F2) for a,c in(((9.4,-3.75),(9.4,6.25)),((9.4,6.25),(12.66,6.25)))]; edge(F3,ATR,0,''); edge(F3,ST2,0,'3'); shaft(F2,F3,1)
flight(-12.62,-9.6,-3.75,F2,6.25,F3,-9.5,'walnut'); panels(-X,-9.5,F2,F3-.33,6.24,'walnut',3,'Z',.02); panels(-X,-9.5,F2,F3-.33,6.36,'walnut',3,'z',.02)
with at(-X+.012,F2+3.0,-5.1,PI/2): box(-.62,.62,-.14,.14,-.01,.02,'iron',bev=.004,skip='Z'); strips('words',7,8,(0,0,.0215),1.14,.142)
# open desks
for i in range(3):
    x=1.5+3.0*i
    with at(x,F2,-8.3):
        box(-1.0,1.0,.735,.770,-.475,.475,'oak',bev=.004,res=50); [tube([(s*.92,.735,-.42),(s*.92,.02,-.42),(s*.92,.02,.42),(s*.92,.735,.42)],.018,'iron',8) for s in(-1,1)]; box(-.98,.98,.735,1.16,.452,.478,'felt',bev=.006,res=36); monitor((-.30,.771,.12),PI,.60,.34,['scr_work','scr_chart','scr_work'][i],1.8,1.); keyboard((-.30,.771,-.14),PI); model('potted_plant_04',(.72,.771,.1),i,1.05,tris=1500,tex=256); cup((.30,.771,-.05),.037,.085); [box(.40+.01*j,.62+.01*j,.771+.012*j,.782+.012*j,-.33,-.03,m,bev=.001,skip='Y') for j,m in enumerate(('green','band'))]; box(.52,.92,.10,.66,-.44,.10,'atm_w',bev=.004,res=30)
    officechair((x-.25,F2,-9.35),.1*(i-1)); pendant(x,-8.3,C2,F2+2.5,.20,24)
for i in range(4):
    x=1.2+2.75*i; box(x-1.2,x+1.2,F2+.0,F2+2.35,ZB,ZB+.02,'walnut',bev=0,skip='ZY',res=36) if 0 else None
stripboards(-3.9,X,F2+.09,C2,ZB,ZB+.035,'oak',118,gap=.35); [picture((x,F2+2.35,ZB+.04),1.5,1.05,a,'z','frame_dark',.08) for x,a in((0,'art2'),(3.0,'art4'),(6.0,'road'))]
for i in range(6): x=9.55+.52*i; box(x-.25,x+.25,F2,F2+1.12,ZB+.04,ZB+.46,'walnut',bev=.004,skip='ZY',res=36); box(x-.235,x+.235,F2+.03,F2+1.09,ZB+.46,ZB+.475,'cream',bev=.004,skip='Z',res=34); vboxes([(x+.17,x+.182,F2+.48,F2+.66,ZB+.475,ZB+.49,'gold')])
books(9.5,F2+1.121,ZB+.36,1.5,seed=8,h=.27,d=.2); model('ceramic_vase_02',(11.5,F2+1.12,ZB+.25),0,size=('y',.36),tris=1800,tex=256); model('potted_plant_04',(12.1,F2+1.12,ZB+.25),0,1.5,tris=1500,tex=256)
# the soft corner
M('sand',col=(1,1,1)); disc((-10.0,F2+.012,8.6),2.0,'carpg',56); lathe((-10,F2,8.6),[(2.0,0),(2.0,.012)],'carpg',56)
D('pouf1','knitted_fleece','b8743c'); D('pouf2','knitted_fleece','c9bda6'); D('pouf3','knitted_fleece','3f6a58')
for i,(x,z) in enumerate(((-11.4,8.0),(-10.0,9.7),(-8.6,8.1))): lathe((x,F2+.012,z),[(.02,0),(.34,.0),(.43,.05),(.47,.16),(.46,.30),(.40,.40),(.28,.445),(.02,.45)],'pouf%d'%(i+1),36)
with at(-10.0,F2+.012,8.35): lathe((0,0,0),[(.22,0),(.22,.012),(.018,.03),(.018,.36)],'iron',28); lathe((0,.36,0),[(.32,0),(.33,.006),(.33,.022),(.001,.026)],'oak',40); cup((.1,.387,.05),.036,.065); model('potted_plant_04',(-.1,.386,-.06),0,.8,tris=1500,tex=256)
pendant(-10.0,8.5,C2,F2+2.35,.30,40); [picture((-X+.01,F2+2.2,z),1.2,.9,a,'x','frame_dark',.08) for z,a in((7.6,'art1'),(9.3,'art2'))]
disc((9.4,F2+.012,8.7),2.1,'carpo',56); lathe((9.4,F2,8.7),[(2.1,0),(2.1,.012)],'carpo',56); [model('mid_century_lounge_chair',(x,F2+.012,9.6),PI,1.0,tris=4500,tex=512) for x in(8.0,10.6)]; model('modern_coffee_table_01',(9.3,F2+.012,8.1),PI/2,1.0,tris=2500,tex=512); picture((X-.01,F2+2.2,8.6),1.7,1.2,'art3','X','frame_dark',.10)
for i,(x,z) in enumerate(((-7.0,10.3),(12.0,10.3),(6.8,-2.0))): tallpot((x,F2,z),['potted_plant_02','potted_plant_01'][i%2],i,'iron',.27,.58,1.35 if i%2==0 else 1.2)
linelights((8.6,),(),C2,-8.9,12.2); linelights((),((-7.9,-3.4,7.2),(7.9,-3.4,7.2)),C2); linelights((-4.6,),(),C2,-9.0,12.2); spots([(x,-9.6) for x in(0,3,6,10)]+[(11.1,z) for z in(-2.5,1,4.5)],C2,20,(1,.88,.70),dk=.95)
# the glass wall of the meeting room (its door stands open), steel at foot and head
mz=-6.0
def glasswall(P,y0,h=4.42,rail='iron',H=None):
    for (xa,za),(xb,zb) in P:
        L=math.hypot(xb-xa,zb-za); n=max(1,round(L/1.5)); 
        for i in range(n): q=lambda t:(xa+(xb-xa)*t,za+(zb-za)*t); (a0,b0),(a1,b1)=q(i/n),q((i+1)/n); glassp([(a0,y0+.06,b0),(a1,y0+.06,b1),(a1,y0+h,b1),(a0,y0+h,b0)]); 
        x0,x1=sorted((xa,xb)); z0,z1=sorted((za,zb)); [box(x0-.02,x1+.02,a,c,z0-.03,z1+.03,rail,bev=.003,res=16) for a,c in((y0,y0+.06),(y0+h,y0+h+.10))]; [box(x-.02,x+.02,y0+.06,y0+h,z-.03,z+.03,rail,bev=.003,res=16) for x,z in((xa,za),(xb,zb))]
        [box(q(i/n)[0]-.012,q(i/n)[0]+.012,y0+.06,y0+h,q(i/n)[1]-.012,q(i/n)[1]+.012,rail,bev=.002,res=14) for i in range(1,n)]
glasswall((((-X+.03,mz),(-6.6,mz)),((-5.4,mz),(-4.0,mz)),((-4.0,mz),(-4.0,ZB+.03))),F2); box(-6.6,-5.4,F2+2.5,F2+2.56,mz-.03,mz+.03,'iron',bev=.003); box(-6.6,-5.4,F2+4.42,F2+4.52,mz-.03,mz+.03,'iron',bev=.003); glassp([(-6.6,F2+2.56,mz),(-5.4,F2+2.56,mz),(-5.4,F2+4.42,mz),(-6.6,F2+4.42,mz)]); [box(x0,x1,F2+4.52,C2,z0,z1,'cream',bev=0,skip='yY',res=20) for x0,x1,z0,z1 in((-X,-3.97,mz-.03,mz+.03),(-4.03,-3.97,ZB,mz-.03))]
box(-10.3,-7.7,F2+2.42,F2+2.78,mz+.02,mz+.05,'iron',bev=.004) ; strips('words',4,8,(-9.0,F2+2.60,mz+.0515),2.5,.3125)
zone(-X,-4.05,F2,C2,ZB,mz-.05,eye=(-8.4,F2+1.75,-7.2)); box(-12.2,-4.6,F2,F2+.012,ZB+.25,-6.35,'carpet',bev=.004,skip='Y',res=36)
stripboards(-X,-10.55,F2+.09,C2,ZB,ZB+.035,'walnut',20,gap=.30); stripboards(-6.25,-4.05,F2+.09,C2,ZB,ZB+.035,'walnut',20,gap=.30); box(-10.35,-6.45,F2+1.18,F2+3.40,ZB,ZB+.07,'iron',bev=.004,skip='Z',res=24); cell('bchart',0,0,1,1,(-8.4,F2+2.29,ZB+.0715),3.82,2.14,0,1.4); lamp((-8.4,F2+2.29,ZB+.12),3.7,2.0,8,(.6,.85,.85),(0,0,1),dk=1.)
with at(-8.4,F2,-8.35):
    box(-2.5,2.5,.71,.75,-.70,.70,'walnut',bev=.006,res=50); [box(sx*1.6-.30,sx*1.6+.30,.012,.71,-.22,.22,'iron',bev=.006,skip='yY') for sx in(-1,1)]; box(-.7,.7,.7505,.752,-.10,.10,'iron',bev=0,skip='Y')
    for i in range(3):
        for s in(-1,1): x=-1.8+1.8*i; box(x-.15,x+.15,.7505,.753,s*.45-.105,s*.45+.105,'band',bev=0,skip='Y'); tube([(x+.19,.757,s*.42-.07),(x+.19,.757,s*.42+.07)],.004,'iron',6); lathe((x-.26,.7505,s*.38),[(.028,0),(.033,.11),(.031,.11),(.026,.008),(.001,.006)],'porcelain',14)
    model('potted_plant_04',(0,.752,0),0,1.2,tris=1500,tex=256)
for i in range(3): x=-10.2+1.8*i; officechair((x,F2+.012,-7.28),PI); officechair((x,F2+.012,-9.42),0)
box(-10.6,-6.2,F2+2.62,F2+2.68,-8.40,-8.30,'iron',bev=.004,res=24); led(-10.55,-6.25,F2+2.612,F2+2.619,-8.385,-8.315,'ledw'); lamp((-8.4,F2+2.6,-8.35),4.3,.08,60,(1,.88,.70),dk=1.); [tube([(x,F2+2.68,-8.35),(x,C2,-8.35)],.004,'iron',5) for x in(-10.2,-6.6)]; spots([(-11.6,-7.2),(-5.2,-7.2),(-11.6,-9.8),(-5.2,-9.8)],C2,20,(1,.88,.70),dk=.95)
# =================================================================================================== third floor: VIP
zone(-X,X,F3,C3,ZB,ZF,eye=(2.0,F3+1.8,-3.0))
floor(-X,X,ZB,ZF,F3,'dkmarb',44,holes=[ATR,ST2]); room(-X,X,ZB,ZF,F3,C3,'walld',res=26,mats={'X':'walld','x':'wall','Z':'walld'},skip='z'); frontglass(F3,C3)
SK=[(-4.0+4.0*i-1.7,-4.0+4.0*i+1.7,1.0+4.0*j-1.7,1.0+4.0*j+1.7) for i in range(3) for j in range(2)]
floor(-X,X,ZB,ZF,C3,'ceiling',20,down=True,holes=SK)
for x0,x1,z0,z1 in SK: rect((x0,C3+.14,z0),(x1-x0,0,0),(0,0,z1-z0),'sky',12,n=np.array([0,-1.,0])) if 0 else obj([(x0,C3+.14,z0),(x1,C3+.14,z0),(x1,C3+.14,z1),(x0,C3+.14,z1)],[(0,1,2,3)],'sky',smooth=False); [wall(a,c,C3,C3+.14,'cream',res=16) for a,c in(((x0,z0),(x1,z0)),((x1,z0),(x1,z1)),((x1,z1),(x0,z1)),((x0,z1),(x0,z0)))]; lamp(((x0+x1)/2,C3+.10,(z0+z1)/2),3.2,3.2,230,(.90,.95,1.0),dk=2.2); vboxes([((x0+x1)/2-.02,(x0+x1)/2+.02,C3+.08,C3+.13,z0,z1,'iron'),(x0,x1,C3+.08,C3+.13,(z0+z1)/2-.02,(z0+z1)/2+.02,'iron')])
for p in rim(-X,X,ZB,ZF): strip(p,[(.014,F3),(.014,F3+.09),(0,F3+.095)],'iron')
for a,c in(((-6,-1),(-1.2,-1)),((1.2,-1),(6,-1)),((6,-1),(6,7)),((6,7),(-6,7)),((-6,7),(-6,-1)),((-9.4,-3.75),(-9.4,6.25)),((-12.66,-3.75),(-9.4,-3.75))): balustrade(a,c,F3,rail='gold')
shaft(F3,C3,2)
# the exchange wall and its three armchairs
stripboards(-X,1.9,F3+.09,C3,ZB,ZB+.035,'walnut',112,gap=.30); box(-10.95,-1.85,F3+.76,F3+4.04,ZB+.03,ZB+.10,'iron',bev=.004,skip='Z',res=20); cell('birja',0,0,1,1,(-6.4,F3+2.40,ZB+.1015),8.98,3.18,0,1.5); lamp((-6.4,F3+2.4,ZB+.16),8.8,3.0,18,(.6,.8,.9),(0,0,1),dk=1.); box(-10.4,-3.6,F3,F3+.012,-8.7,-6.7,'carpg',bev=.004,skip='Y',res=36); [model('GreenChair_01',(x,F3+.012,-7.6),PI,1.0,tris=3000,tex=512) for x in(-9,-7,-5)]
# the cafe
with at(10.45,F3,7.2):
    box(-1.95,1.95,.08,1.03,-.33,.33,'walnut',bev=.004,skip='yY',res=36); vboxes([(-1.95+.10*i+.012,-1.95+.10*i+.088,.08,1.03,.33,.372,'walnut') for i in range(39)],'flutes'); box(-1.92,1.92,0,.08,-.30,.30,'iron',skip='yY'); led(-1.93,1.93,.055,.075,.305,.315); lamp((0,.06,.34),3.8,.03,9,(1,.80,.56),(0,-.5,1),dk=.95); box(-2.02,2.02,1.03,1.075,-.42,.46,'green',bev=.006,res=44); [cup((.9+.1*i,1.076,-.2),.036,.065) for i in range(4)]; model('potted_plant_04',(-1.7,1.076,-.1),0,1.2,tris=1500,tex=256); plate((.35,1.076,.05),.14,'porcelain') if 0 else None; model('carrot_cake',(.2,1.076,-.08),0,1.0,tris=2500,tex=256); monitor((-.8,1.076,-.15),PI,.34,.24,'scr_work',1.6,1.)
with at(10.5,F3,5.4):
    box(-1.9,1.9,.06,.92,-.30,.28,'iron',bev=.004,skip='yY',res=30); box(-1.94,1.94,.92,.95,-.32,.31,'green',bev=.004,res=40); model('espresso',(-.9,.95,0),0,size=('x',.72),tris=6000,tex=512); [cup((-.35+.1*i,.95,-.12+.1*(i%2)),.036,.065) for i in range(7)]; [bottle((.55+.11*i,.95,-.15),.29,.036,['green','goldb','iron','ky'][i%4]) for i in range(9)]
    box(-2.05,2.15,0,3.0,-.42,-.32,'walnut',bev=.004,skip='Y',res=34); [box(-1.9,-.15,1.50+.42*j,1.525+.42*j,-.32,-.10,'gold',bev=.002,skip='Z') for j in range(3)]; [cup((-1.8+.12*i,1.525+.42*j,-.2),.036,.075) for j in range(2) for i in range(13)]; books(-1.8,2.365,-.14,1.4,seed=4,h=.24,d=.15); box(.02,1.80,1.60,2.86,-.32,-.29,'iron',bev=.004,skip='Z'); cell('bkafe',0,0,1,1,(.91,2.23,-.2885),1.68,1.20,0,1.0); [lamp((x,2.98,-.1),1.6,.06,10,(1,.82,.58),(0,-1,-.3),dk=.95) for x in(-1.0,1.0)]
[model('bar_chair_round_01',(9.0+k,F3,8.1),k*1.3,1.0,tris=2200,tex=256) for k in range(4)]; [pendant(9.2+1.25*k,7.25,C3,F3+2.25,.17,20) for k in range(3)]
model('coffee_table_round_01',(4.6,F3,9.4),0,.8,tris=3500,tex=512); [model('GreenChair_01',(x,F3,9.4),y,1.0,tris=3000,tex=512) for x,y in((3.5,PI/2),(5.7,-PI/2))]; [cup((4.6+a,F3+.394,9.4+c),.036,.065) for a,c in((-.2,.1),(.22,-.08))]
box(-9.0,-6.2,F3,F3+.012,9.0,10.6,'carpg',bev=.004,skip='Y',res=36); model('Sofa_01',(-7.6,F3+.012,10.15),PI,1.0,tris=5000,tex=512)
for i,(x,z) in enumerate(((-5.0,10.3),(2.0,10.3),(-6.8,-2.0))): tallpot((x,F3,z),['potted_plant_01','potted_plant_02'][i%2],i,'gold',.33,.52,1.2 if i%2==0 else 1.3)
[picture((X-.01,F3+2.3,z),1.6,1.15,a,'X','frame_oak',.10) for z,a in((0.2,'art2'),(2.9,'art4'))]; [picture((-X+.01,F3+2.3,z),1.5,1.1,a,'x','frame_oak',.10) for z,a in((8.6,'art3'),)]
linelights((8.6,),(),C3,-12.2,12.2); linelights((-3.6,),(),C3,-12.2,12.2); linelights((),((-7.9,-3.2,7.2),(7.9,-3.2,7.2)),C3); spots([(-10,-8.8),(-7,-8.8),(-4,-8.8),(11,1.5),(11,-1.5)],C3,20,(1,.86,.66),dk=.95)
# the hanging spiral of glass and brass round the lift
sp=random.Random(2)
for i in range(64):
    a=2*PI*i/20.0+.3; t=i/63; r1,r2=4.4-.5*t,2.25-.25*t; x,z=math.cos(a)*r1,3.5+math.sin(a)*r2; y=F1+5.6+7.6*t; h=.55+.25*sp.random(); tube([(x,y+h,z),(x,C3 if not any(q[0]<x<q[1] and q[2]<z<q[3] for q in SK) else C3+.14,z)],.0025,'iron',4,caps=False); tube([(x,y,z),(x,y+h,z)],.030,'ledd' if i%2==0 else 'goldb',10); tube([(x,y+h,z),(x,y+h+.05,z)],.034,'gold',10); (lamp((x,y+h/2,z),.05,.05,9,(1,.80,.54),kind='POINT',dk=.8) if i%4==0 else None)
# the director's room
vf=-5.5; glasswall((((2.0,vf),(6.8,vf)),((8.0,vf),(X-.03,vf)),((2.0,vf),(2.0,ZB+.03))),F3,rail='gold'); box(6.8,8.0,F3+2.5,F3+2.56,vf-.03,vf+.03,'gold',bev=.003); box(6.8,8.0,F3+4.42,F3+4.52,vf-.03,vf+.03,'gold',bev=.003); glassp([(6.8,F3+2.56,vf),(8.0,F3+2.56,vf),(8.0,F3+4.42,vf),(6.8,F3+4.42,vf)]); box(3.35,5.45,F3+2.42,F3+2.78,vf+.02,vf+.05,'iron',bev=.004); strips('words',5,8,(4.4,F3+2.60,vf+.0515),2.5,.3125); [box(x0,x1,F3+4.52,C3,z0,z1,'cream',bev=0,skip='yY',res=20) for x0,x1,z0,z1 in((1.97,X,vf-.03,vf+.03),(1.97,2.03,ZB,vf-.03))]
zone(2.05,X,F3,C3,ZB,vf-.05,eye=(7.4,F3+1.75,-7.6)); box(4.6,11.2,F3,F3+.012,-10.2,-6.0,'carpg',bev=.004,skip='Y',res=36); box(2.05,X,F3+.09,C3,ZB,ZB+.03,'walnut',bev=0,skip='ZYy',res=36); vboxes([(x-.004,x+.004,F3+.09,C3,ZB+.030,ZB+.0315,'gold') for x in np.linspace(2.05,X,9)[1:-1]])
with at(7.4,F3+.012,-8.6):
    box(-1.0,1.0,.70,.76,-.475,.475,'walnut',bev=.006,res=50); box(-.60,.60,.7605,.763,-.40,.05,'leather_b',bev=0,skip='Y'); box(-.94,.94,.0,.70,.34,.40,'walnut',bev=.004,skip='yY',res=40); vboxes([(-.94,.94,.10,.115,.40,.404,'gold'),(-.94,.94,.58,.595,.40,.404,'gold')]); [box(s*.70-.24,s*.70+.24,0,.70,-.44,.34,'walnut',bev=.004,skip='yY',res=36) for s in(-1,1)]; monitor((.45,.763,.10),PI+.25,.56,.32,'scr_chart',1.8,1.); keyboard((.40,.763,-.20),PI); model('desk_lamp_arm_01',(-.80,.761,-.05),.6,1.05,tris=1800,tex=256); model('horse_statue_01',(-.55,.761,.22),.4,.9,tris=4000,tex=256,own={'all':'gold'}); cup((-.25,.763,-.2),.036,.065); [box(-.15+.02*i,.08+.02*i,.763+.012*i,.774+.012*i,-.02,.28,m,bev=.001,skip='Y') for i,m in enumerate(('green','band','green'))]
officechair((7.4,F3+.012,-9.62),0,'leather_t'); [model('mid_century_lounge_chair',(x,F3+.012,-7.1),PI,.95,tris=4500,tex=512) for x in(6.4,8.4)]; model('sofa_03',(12.15,F3,-8.2),-PI/2,1.0,tris=7000,tex=512); [picture((x,F3+2.55,ZB+.03),1.25,1.55,a,'z','frame_oak',.09) for x,a in((5.7,'art1'),(7.4,'art4'),(9.1,'art2'))]; [lamp((x,F3+3.65,ZB+.28),.5,.05,7,(1,.82,.58),(0,-1,-.45),dk=.95) for x in(5.7,7.4,9.1)]
for j in range(6): y=F3+.12+.44*j; box(2.35,4.45,y-.012,y+.012,ZB+.03,ZB+.34,'walnut',bev=.002,skip='Z',res=36); (books(2.40,y+.013,ZB+.28,1.98,seed=50+j,h=.30,d=.2) if j<5 else None)
[box(x-.015,x+.015,F3,F3+2.34,ZB+.03,ZB+.34,'walnut',bev=.002,skip='Z',res=36) for x in(2.35,3.40,4.45)]; model('brass_vase_03',(4.0,F3+2.34,ZB+.2),0,size=('y',.4),tris=1800,tex=256); tallpot((2.6,F3,-6.1),'potted_plant_02',2,'gold',.33,.52,1.3); tallpot((11.9,F3,-10.2),'potted_plant_01',1,'iron',.33,.52,1.1)
pendant(7.4,-8.5,C3,F3+2.45,.34,46); spots([(3.4,-9.6),(4.4,-7.0),(10.6,-9.4),(10.6,-7.0),(7.4,-6.4)],C3,20,(1,.86,.66),dk=.95)
# fire extinguishers and call points on the right wall, one a floor
for f in(F1,F2,F3): model('korean_fire_extinguisher_01',(X-.20,f,.6),-PI/2,1.0,tris=1500,tex=256); model('fire_alarm',(X-.005,f+1.35,.05),-PI/2,1.4,tris=1200,tex=128)
light.finish('bank',1.73728,exposure=0.6,long=1.1,atlas=2048)
