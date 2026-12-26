# The two flats in the block whose doors stand open. Both have the same plan (a mirror image of one another): living
# room with a kitchen along the partition, a bedroom behind it. Kv. 4 (second floor, right) is a family's home with
# carpets, books and a suzani; Kv. 7 (fourth floor, left) belongs to someone young: dark kitchen, records, bare wood.
from stuff import *; from kit import *; import kit
PI=math.pi
def flat(k,s,st):
    F=.12+k*3.2+.004; H=.12+(k+1)*3.2-.30; A_=st=='A'; sx=lambda *q:(min(s*q[0],s*q[1]),max(s*q[0],s*q[1])); X0,X1=3.15,9.84; ZF,ZB=6.84,-6.84; zl,zb=-1.34,-1.46; sw=lambda t:t.translate(str.maketrans('xX','Xx')) if s<0 else t
    P=lambda x,y,z:(s*x,F+y,z); Y=lambda a:a if s>0 else -a       # a yaw seen in the mirror
    def bx(a,c,y0,y1,z0,z1,m,skip='',**q): lo,hi=sx(a,c); box(lo,hi,F+y0,F+y1,z0,z1,m,skip=sw(skip),**q)
    wa,wb,wc=('pw_a','pw_b','pw_c') if A_ else ('pw_d','pw_e','pw_f'); fl='par_a' if A_ else 'par_b'; wd='walnut' if A_ else 'oak'; dr='drape_a' if A_ else 'drape_b'
    lo,hi=sx(X0,X1); inn,out=('X','x') if s>0 else ('x','X')
    def win(a,z,zo,seed,rad=True,full=True):   # in the front or back wall
        d=1 if zo>z else -1; x0,x1=s*a-.75,s*a+.75; y0,y1=F+.896,F+2.396; reveal(x0,x1,y0,y1,z,zo-.03*d,wa if d>0 else wb); sash(x0+.005,x1-.005,y0+.004,y1-.004,zo-.05*d,'white',2,t=.055,d=.07); portal((s*a,(y0+y1)/2,zo+.02*d),1.5,1.5,(0,0,-d)); pane(x0,x1,y0,y1,zo-.035*d,-d); y=H-.16
        tube([(x0-.38,y,z-.09*d),(x1+.38,y,z-.09*d)],.012,'brass' if A_ else 'iron',10)
        for i,(p,q) in enumerate(((x0-.36,x0+.16),(x1-.16,x1+.36))): curtain(p,q,z-.095*d,F+.015,y-.01,dr,folds=5,depth=.045,seed=seed+i)
        curtain(x0+.04,x0+.62,z-.05*d,F+.03,y-.02,'sheer',folds=11,depth=.02,seed=seed+5,two=True); 
        if rad: radiator((s*a,F+.12,z-.05*d),1.2,.58,0 if d<0 else PI)
    def winx(z,seed,drape=True):               # in the side wall
        x,xo=s*X1,s*10.0; y0,y1=F+.896,F+2.396; reveal(z-.75,z+.75,y0,y1,x,xo-.03*s,wa if z>-1.4 else wb,axis='z'); sash(z-.745,z+.745,y0+.004,y1-.004,xo-.05*s,'white',2,axis='z',t=.055,d=.07); portal((xo+.02*s,(y0+y1)/2,z),1.5,1.5,(-s,0,0)); pane(z-.75,z+.75,y0,y1,xo-.035*s,-s,axis='z')
        if drape:
            y=H-.16; tube([(x-.09*s,y,z-1.13),(x-.09*s,y,z+1.13)],.012,'brass' if A_ else 'iron',10); [curtain(p,q,x-.095*s,F+.015 if drape==1 else y0-.12,y-.01,dr,folds=5,depth=.045,axis='z',seed=seed+i) for i,(p,q) in enumerate(((z-1.11,z-.62),(z+.62,z+1.11)))]
    # ================================================= living room
    zone(lo,hi,F,H,zl,ZF,eye=(s*6.4,F+1.55,3.2))
    hz=[(s*a-.75,s*a+.75,F+.896,F+2.396) for a in(5.,8.)]; hs=[(z-.75,z+.75,F+.896,F+2.396) for z in(0.,4.)]; dd=sx(7.6,8.6)
    room(lo,hi,zl,ZF,F,H,wa,{'z':hz,out:hs,inn:[(5.55,6.65,F-.1,F+2.146)],'Z':[(*dd,F-.1,F+2.196)]},res=46,mats={inn:wc}); floor(lo,hi,zl,ZF,F,fl,72); floor(lo,hi,zl,ZF,H,'ceiling',36,down=True); cornice([(lo,zl),(hi,zl),(hi,ZF),(lo,ZF),(lo,zl)],H,'ceiling',.09)
    for p in rim(lo,hi,zl,ZF,{'Z':[(dd[0]-.06,dd[1]+.06)],inn:[(5.49,6.71)]}): strip(p,[(.014,F),(.014,F+.078),(.008,F+.088),(0,F+.09)],'skirt')
    doorway(*dd,F+2.196,zb,zl,'white',sill=F-.01); doorway(5.55,6.65,F+2.146,*sx(3.02,X0),'walnut',axis='z',sill=F-.01)
    win(5.,ZF,7.0,3+k); win(8.,ZF,7.0,13+k); winx(0.,5+k,2); winx(4.,9+k,2)
    # --- the television, on the wall by the door
    with at(s*(X0+.24),F,2.4,Y(PI/2)):
        if A_:
            model('credenza',(0,0,-.0),0,size=('x',1.8),tris=1500,tex=512,drop=('plane_plane_0',)) if 0 else None
            box(-.95,.95,.12,.50,-.21,.21,wd,res=50); [box(-.945+i*.63,-.945+i*.63+.625,.13,.49,.21,.226,wd,bev=.003,skip='Z',res=50) for i in range(3)]; [tube([(x_,0,z_),(x_*.985,.12,z_*.9)],.015,'brass',8) for x_ in(-.85,.85) for z_ in(-.15,.15)]
        else: box(-.95,.95,.20,.46,-.21,.21,'white',res=50); [box(-.945+i*.946,-.945+i*.946+.942,.205,.455,.21,.226,'white',bev=.003,skip='Z',res=50) for i in range(2)]
        box(-.73,.73,.86,1.70,-.215,-.175,'black',bev=.005,res=40); obj([(-.72,.87,-.1735),(.72,.87,-.1735),(.72,1.69,-.1735),(-.72,1.69,-.1735)],[(0,1,2,3)],'tv',[(0,0),(1,0),(1,1),(0,1)],smooth=False); lamp((0,1.28,-.12),1.3,.75,9,(.55,.72,1),(0,0,1))
    ty=.50 if A_ else .46; model('ceramic_vase_01' if A_ else 'gaming_console',P(X0+.24,ty,3.12 if A_ else 1.9),Y(PI/2) if not A_ else 0,scale=.7 if A_ else 1,tris=1200,tex=128); model('standing_picture_frame_01',P(X0+.24,ty,1.62),Y(PI/2-.2),1.0,tris=500,tex=128); model('ceramic_vase_03',P(X0+.24,ty,3.22 if not A_ else 2.96),0,.6,tris=700,tex=128)
    # coats and shoes behind the open door
    with at(s*(X0+.005),F,4.62,Y(PI/2)):
        box(-.55,.55,1.62,1.74,0,.022,wd,bev=.004,skip='Z',res=45); [tube([(q,1.70,.02),(q,1.68,.07),(q,1.71,.085)],.006,'brass' if A_ else 'iron',6) for q in(-.42,-.14,.14,.42)]
        box(-.55,.55,.38,.41,0,.30,wd,bev=.004,res=45); box(-.55,.55,.10,.125,0,.30,wd,bev=.003,res=45); [box(a,a+.025,0,.38,0,.30,wd,bev=.003,res=45) for a in(-.55,.525)]
    for i,z in enumerate((4.30,4.60,4.92)): model(('shoe3','shoe','shoe3')[i],P(X0+.17,.126,z),Y([.1+PI/2,.1,-.1+PI/2][i]),size=('z' if i!=1 else 'x',.29),tris=800,tex=128)
    if A_: hung('jac',P,None,None) if 0 else None
    # --- the seats round the carpet
    bx(6.0,9.0,0,.012,1.15,3.65,'rug3' if A_ else 'rug2',skip='Y',bev=.004,res=60,fit='y')
    if A_: model('Sofa_01',P(9.24,0,2.4),Y(-PI/2),tris=9000,tex=512); cush=(('suz',1.86,.12),('cu_a',2.94,-.1))
    else: model('sofa_02',P(9.24,0,2.4),Y(-PI/2),tris=9000,tex=512); cush=(('cu_b',1.86,.1),('cu_c',2.94,-.12))
    for m_,z,a in cush: cushion(P(9.21,.62,z),.44,.42,.16,m_,Y(-PI/2)+a,-.36,seed=int(z*9))
    model('modern_coffee_table_01' if A_ else 'coffee_table_round_01',P(7.62,0,2.4),PI/2 if A_ else 0,1.05 if A_ else .92,tris=2600,tex=512)
    if A_: model('tea_set_01',P(7.62,.415,2.25),Y(.5),.85,tris=6500,tex=512); model('wooden_bowl_01',P(7.62,.415,2.85),0,.9,tris=900,tex=128); [fruit(P(7.62+a,.505+q,2.85+c),.038,m_) for a,c,q,m_ in((.04,.02,0,'orange'),(-.045,.02,0,'apple'),(0,-.045,0,'orange'),(0,.0,.05,'apple'))]
    else: books(s*7.62-.1,F+.395,2.34,.10,seed=8,h=.2) if 0 else None; model('gamepad',P(7.70,.40,2.25),.6,1.0,tris=1200,tex=256); cup(P(7.48,.40,2.62),.04,.09); model('potted_plant_04',P(7.60,.40,2.46),0,.9,tris=2200,tex=256)
    model('mid_century_lounge_chair' if A_ else 'modern_arm_chair_01',P(7.6,0,4.85),Y(math.atan2(-.2,-2.6)),1.0,tris=5000,tex=512)
    # a standing lamp, a tall plant, a picture or the suzani
    q=P(9.46,0,4.62); lathe(q,[(.14,0),(.14,.018),(.012,.03)],'iron',24); tube([(q[0],q[1]+.02,q[2]),(q[0],q[1]+1.42,q[2])],.011,'brass' if A_ else 'iron',8); lathe((q[0],q[1]+1.36,q[2]),[(.21,0),(.15,.27)],'shade',26); lathe((q[0],q[1]+1.36,q[2]),[(.148,.268),(.208,.002)],'shade',26); lamp((q[0],q[1]+1.48,q[2]),.05,0,30,(1,.72,.42),dk=.5,kind='POINT')
    tallpot(P(9.30,0,6.15),'potted_plant_01' if A_ else 'potted_plant_02',k,'potw' if A_ else 'iron',r=.26,h=.40,k=.85,tris=5000)
    if A_:
        # --- the bookcase stands between the windows
        with at(s*6.5,F,ZF-.004,PI): D_=.30; W=1.02; hh=2.1; box(-W/2,-W/2+.022,0,hh,0,D_,wd); box(W/2-.022,W/2,0,hh,0,D_,wd); box(-W/2+.02,W/2-.02,.05,hh,0,.01,wd,skip='Z',res=30); [box(-W/2+.022,W/2-.022,y,y+.02,0,D_-.004,wd,skip='xX',res=50) for y in(.05,.44,.83,1.22,1.61,2.08)]
        for j,y in enumerate((.07,.46,.85,1.24,1.63)): books(s*6.5-.48,F+y,ZF-.17,.94 if j%2 else .58,seed=20+j,h=.26,face=-1) if 1 else None
        for j,y in((0,.07),(2,.85),(4,1.63)): model(('wicker_basket_01','ceramic_vase_04','brass_vase_01')[j//2],(s*6.5+.31,F+y,ZF-.16),.4,(.7,.7,.7)[j//2],tris=1300,tex=128)
    else:
        # --- records on a low chest, a guitar-sized picture over it
        with at(s*6.5,F,ZF-.24,PI): box(-.55,.55,.10,.62,-.2,.2,'oak',res=50); box(-.545,-.003,.11,.61,.2,.216,'oak',bev=.003,skip='Z'); box(.003,.545,.11,.61,.2,.216,'oak',bev=.003,skip='Z'); [box(a,a+.03,0,.10,b_,b_+.03,'iron') for a in(-.52,.49) for b_ in(-.17,.14)]; box(-.24,.22,.62,.70,-.17,.17,'walnut',bev=.006); lathe((-.05,.70,0),[(.001,.012),(.145,.012),(.15,.004),(.15,0)],'black',32); lathe((-.05,.7125,0),[(.001,.001),(.048,.0)],'terra',20); tube([(.16,.70,-.1),(.16,.745,-.1),(.04,.725,.03)],.005,'chrome',6); model('potted_plant_04',(.40,.62,0),1,1.2,tris=2400,tex=256)
        books(s*6.5-.02+.28,F+.62,ZF-.2,.2,seed=5,h=.26,face=-1) if 0 else None; picture((s*6.5,F+1.62,ZF),.78,1.0,'art2','Z','frame_dark')
    picture(P(7.2,1.62,zl),.55,.75,'art4' if A_ else 'art1','z','frame_oak' if A_ else 'frame_dark') if 0 else None
    model('wall_clock',(s*(X0+.03),F+2.15,3.72),Y(PI/2),1.0,tris=1500,tex=256,sit=True)
    # --- the kitchen along the partition, x 3.95..6.95
    kf,kt=('kit_a','stone_a') if A_ else ('kit_b','stone_b'); kx0,kx1=3.93,6.93; n=5; w=(kx1-kx0)/n; hd='brass' if A_ else 'iron'; zf=zl+.60
    bx(kx0,kx1,0,.10,zl,zf-.05,'black',skip='Z'); bx(kx0,kx1,.10,.86,zl,zf,kf,skip='ZyY',res=40); bx(kx0-.01,kx1+.01,.86,.895,zl,zf+.025,kt,bev=.004,skip='Z',res=60); bx(kx0,kx1,.895,1.46,zl,zl+.012,'til_a' if A_ else 'til_b',skip='ZyYxX',res=55)
    for i in range(n):
        a,c=kx0+i*w+.003,kx0+(i+1)*w-.003
        if i==1: model('oven',P((a+c)/2,.24,zl+.31),0,size=('y',.60),tris=3500,tex=64,turn=-PI/2,drop=('Hard Shiny',)); continue
        if i==3: [bx(a,c,y0,y1,zf,zf+.02,kf,bev=.003,skip='Z') or tube([P((a+c)/2-.08,y1-.045,zf+.043),P((a+c)/2+.08,y1-.045,zf+.043)],.0055,hd,8) for y0,y1 in((.105,.38),(.386,.62),(.626,.855))]
        else: bx(a,c,.105,.855,zf,zf+.02,kf,bev=.003,skip='Z'); tube([P(c-.05,.62,zf+.043),P(c-.05,.79,zf+.043)],.0055,hd,8)
        if i: bx(a,c,1.46,2.16,zl+.32,zl+.34,kf if not A_ else 'kit_w',bev=.003,skip='Z')
    if 1: a,c=kx0+.003,kx0+w-.003; bx(a,c,1.46,2.16,zl+.32,zl+.34,kf if not A_ else 'kit_w',bev=.003,skip='Z')
    for a,c in((kx0,kx0+w),(kx0+2*w,kx1)): bx(a,c,1.46,2.16,zl,zl+.32,kf if not A_ else 'kit_w',skip='Zz',res=35); vboxes([(*sx(a+.04,c-.04),F+1.454,F+1.4595,zl+.15,zl+.18,'led')]); lamp(P((a+c)/2,1.445,zl+.165),c-a-.1,.03,9*(c-a),(1,.80,.56),dk=.7)
    oc=kx0+1.5*w; bx(oc-.29,oc+.29,.895,.901,zl+.06,zl+.56,'hob',bev=.002,skip='Y'); bx(oc-w/2+.004,oc+w/2-.004,1.52,1.57,zl,zl+.46,'steel'); bx(oc-.15,oc+.15,1.57,2.16,zl,zl+.27,'steel'); lamp(P(oc,1.51,zl+.27),.3,.3,6,(1,.86,.66))
    for a,b_,r_ in((-.14,.17,.09),(.14,.17,.075),(-.14,.43,.075),(.14,.43,.09)): lathe(P(oc+a,.9012,zl+b_),[(r_,0),(r_-.004,.0006)],'hobring',22)
    model('pot_enamel_01' if A_ else 'vintage_electric_kettle',P(oc-.14,.902,zl+.17),1,.95,tris=1800,tex=256); (model('brass_pot_01',P(oc+.14,.902,zl+.43),.5,.9,tris=1300,tex=256) if A_ else None)
    sk=kx0+3.5*w; bx(sk-.30,sk+.30,.8955,.899,zl+.10,zl+.50,'steel',bev=.001,skip='Y'); model('ksink',P(sk,.725,zl+.31),0,size=('x',.52),tris=3000,tex=64,own={'all':'steel'})
    model('coffee' if not A_ else 'jug_01',P(kx0+.34,.895,zl+.27),Y(.1),**(dict(size=('y',.36),tris=3000,tex=512) if not A_ else dict(scale=1.0,tris=1200,tex=256))); model('wooden_cutting_board',P(kx0+2.4*w,1.09,zl+.05),0,.8,rx=PI/2-.12,sit=False,tris=500,tex=256); model('micro2',P(kx1-.36,.895,zl+.28),0,.85,tris=1142,tex=512); model('potted_plant_04',P(kx0+2.75*w,.895,zl+.16),1,.8,tris=1800,tex=256)
    bx(kx0,kx1,2.16,H-F,zl,zl+.32,wa,bev=0,skip='ZyY',res=30); model('fridge2' if not A_ else 'fridge2',P(X0+.39,0,zl+.40),0,scale=(.72,1.0,.62),tris=722,tex=512,turn=-PI/2,own={'all':'steel' if not A_ else 'white'}); bx(X0,kx0-.004,2.0,H-F,zl,zl+.32,wa,bev=0,skip='ZyxX',res=30)
    # --- a table for two under a lamp
    tc=P(5.3,0,1.25)
    with at(*tc):
        if A_: rbox((0,.715,0),1.45,.036,.86,'walnut',r=.012,n=3); [tube([(a*.64,0,c*.35),(a*.58,.715,c*.30)],.024,'walnut',10) for a in(-1,1) for c in(-1,1)]
        else: lathe((0,.715,0),[(.001,0),(.46,0),(.48,.012),(.475,.03),(.001,.03)],'oak',40); lathe((0,0,0),[(.30,0),(.30,.012),(.05,.03),(.035,.08),(.035,.715)],'iron',28)
    ty=.752 if A_ else .746
    for z_ in(-1,1): model('dining_chair_02' if A_ else 'painted_wooden_chair_01',(tc[0],F,tc[2]+z_*.74),0 if z_<0 else PI,(1.0,.95,.95) if A_ else 1.0,tris=2400,tex=256,**({'own':{'all':'vel_a'}} if A_ else {})); lathe((tc[0],F+ty,tc[2]+z_*.24),[(.001,.002),(.07,0),(.12,.016),(.117,.018),(.07,.006),(.001,.005)],'porcelain',24); cup((tc[0]+.19,F+ty,tc[2]+z_*.22),.036,.07)
    if A_: bowl((tc[0]-.35,F+ty,tc[2]),.13,.07); model('hamburger_buns',(tc[0]-.35,F+ty+.03,tc[2]),.3,.9,tris=1100,tex=256); model('ceramic_vase_02',(tc[0]+.45,F+ty,tc[2]),0,.65,tris=900,tex=128)
    else: model('ceramic_vase_03',(tc[0]-.22,F+ty,tc[2]),0,.7,tris=700,tex=128)
    q=(tc[0],H-1.05,tc[2]); tube([(q[0],q[1]+.23,q[2]),(q[0],H,q[2])],.003,'black',5); lathe(q,[(.20,0),(.19,.06),(.09,.16),(.022,.19),(.018,.235)],'vel_l' if A_ else 'black',28); lathe(q,[(.019,.20),(.085,.155),(.185,.06),(.196,.002)],'brass' if not A_ else 'white',28); ball((q[0],q[1]+.07,q[2]),.032,'bulb',12); lamp((q[0],q[1]+.03,q[2]),.18,.18,34,(1,.76,.48),spread=150,dk=.7)
    spots([(s*a,z) for a,z in((4.0,4.6),(4.0,2.4),(6.6,5.6),(6.6,3.2),(8.6,5.6),(8.6,3.2),(8.1,-.3),(8.6,1.0),(5.3,3.0),(5.3,.1))],H,20,dk=.75)
    # ================================================= bedroom
    zone(lo,hi,F,H,ZB,zb,eye=(s*6.8,F+1.55,-4.4))
    room(lo,hi,ZB,zb,F,H,wb,{'Z':hz,out:[(-4.75,-3.25,F+.896,F+2.396)],'z':[(*dd,F-.1,F+2.196)]},res=46,mats={'z':wc}); floor(lo,hi,ZB,zb,F,fl,66); floor(lo,hi,ZB,zb,H,'ceiling',34,down=True); cornice([(lo,ZB),(hi,ZB),(hi,zb),(lo,zb),(lo,ZB)],H,'ceiling',.09)
    for p in rim(lo,hi,ZB,zb,{'z':[(dd[0]-.06,dd[1]+.06)]}): strip(p,[(.014,F),(.014,F+.078),(.008,F+.088),(0,F+.09)],'skirt')
    win(5.,ZB,-7.0,23+k); win(8.,ZB,-7.0,33+k,rad=False); winx(-4.,41+k,2)
    bc=s*5.75; hb=.0
    with at(bc,F,zb-1.22,PI):   # its head stands to the partition
        if A_:
            model('bed',(0,0,-.0),0,(.93,.98,.98),fine=.4,tris=11000,tex=128,own={'whiteCloth':'jersey','Wood':'walnut','Cloth':'linen'})
            def bl(u,v): x=-.96+1.92*u; e=abs(u-.5)*2; dr_=max(0,(e-.93)/.07); z=.42+.70*v; return (x+(.03*(1 if u>.5 else -1) if dr_>0 else 0),.665+.012*math.sin(u*23+v*3)*(1-dr_)+.01*math.sin(v*19)-.30*dr_,z+.015*math.sin(u*11))
            sheet(bl,40,9,'knit',(2.4,.72),two=True)
        else: model('bed2',(0,0,0),0,1.0,tris=9000,tex=512)
    for q_ in(-1,1):
        n_=(bc+q_*(1.33 if A_ else 1.14),F,zb-.26)
        if A_: 
            with at(n_[0],F,n_[2],PI): box(-.25,.25,.16,.52,-.20,.20,'walnut'); [box(-.245,.245,y0,y1,.20,.216,'walnut',bev=.002,skip='Z') for y0,y1 in((.17,.34),(.346,.51))]; [box(a,a+.025,0,.16,c,c+.025,'brass') for a in(-.24,.215) for c in(-.18,.155)]
        else: 
            with at(n_[0],F,n_[2],PI): box(-.21,.21,.40,.43,-.18,.18,'oak'); box(-.21,.21,.10,.125,-.18,.18,'oak'); [box(a,a+.022,0,.40,c,c+.022,'iron') for a in(-.21,.188) for c in(-.18,.158)]
        h_=.52 if A_ else .43; lathe((n_[0],F+h_,n_[2]),[(.07,0),(.075,.02),(.05,.09),(.016,.15),(.011,.22)],'potw' if A_ else 'iron',20); lathe((n_[0],F+h_+.20,n_[2]),[(.14,0),(.10,.19)],'shade',22); lathe((n_[0],F+h_+.20,n_[2]),[(.098,.188),(.138,.002)],'shade',22); lamp((n_[0],F+h_+.30,n_[2]),.04,0,17,(1,.70,.40),dk=.7,kind='POINT')
    if A_: obj([(bc-.72,F+1.30,zb-.012),(bc+.72,F+1.30,zb-.012),(bc+.72,F+2.38,zb-.012),(bc-.72,F+2.38,zb-.012)][::-1],[(0,1,2,3)],'suz',[(1,1),(0,1),(0,0),(1,0)],smooth=False); tube([(bc-.78,F+2.39,zb-.014),(bc+.78,F+2.39,zb-.014)],.010,'walnut',8)
    else: [picture((bc+a,F+1.72,zb),w_,h_,ar,'Z','frame_dark') for a,w_,h_,ar in((-.42,.62,.82,'art1'),(.42,.62,.82,'art3'))]
    bx(4.5,7.6,0,.012,-5.4,-3.0,'rug1' if A_ else 'rug4',skip='Y',bev=.004,res=55,fit='y' if A_ else False)
    # wardrobe, desk under the window with its chair
    with at(s*X0,F,-5.35,Y(PI/2)):
        box(-1.1,1.1,0,2.35,0,.60,wd if A_ else 'white',skip='Z',res=40); [box(-1.095+i*.73,-1.095+i*.73+.727,.06,2.32,.60,.622,(wd if A_ else 'white') if i!=1 else 'mirror',bev=.003,skip='Z',res=40) for i in range(3)]; [box(-1.095+i*.73+d_,-1.095+i*.73+d_+.02,.06,2.32,.622,.634,hd,bev=.002,skip='Z') for i in range(3) for d_ in(0,.707)]
    dz=ZB+.40
    with at(s*8.05,F,dz,0): box(-.75,.75,.715,.745,-.33,.33,'walnut' if A_ else 'oak',bev=.004,res=60); [box(a,a+.035,0,.715,c,c+.035,hd) for a in(-.73,.695) for c in(-.31,.275)]; monitor((-.05,.745,-.13),.0,.60,.35); keyboard((-.05,.746,.13)); model('desk_lamp_arm_01',(.58,.745,-.10),-.6,.75,tris=2200,tex=256) if A_ else cup((.5,.745,.05),.04,.09); books(-.70,.745,-.2,.16,seed=31,h=.22); lamp((-.05,.95,.0),.5,.3,5,(.6,.75,1),(0,-.3,1))
    officechair((s*8.05,F,-5.55),PI+.35,'leather_b' if A_ else 'grey_l'); model('metal_trash_can',P(9.05,0,-6.35),0,.55,tris=900,tex=256) if 0 else None
    model('dresser' if A_ else 'sideboard',P(9.55,0,-2.35),Y(-PI/2),size=('x',1.4) if A_ else ('x',1.35),tris=1388,tex=512); q=.80 if A_ else .74; model('ornate_mirror_01' if A_ else 'potted_plant_01',P(9.79 if A_ else 9.55,.95 if A_ else q-.02,-2.35 if A_ else -1.95),Y(-PI/2),1.25 if A_ else .55,tris=3000,tex=512); model('ceramic_vase_01',P(9.55,q,-2.85),0,.7,tris=900,tex=128)
    spots([(s*a,z) for a,z in((4.3,-2.6),(4.3,-5.6),(6.4,-5.6),(8.6,-5.6),(8.6,-2.6))],H,18,dk=.6)
D('pw_a','white_stucco','d2c6ae',nor=.35); D('pw_b','white_stucco','a9b6b4',nor=.35); D('pw_c','white_stucco','a8806a',nor=.35); D('pw_d','white_stucco','cbc9c3',nor=.35); D('pw_e','white_stucco','b9b4aa',nor=.35); D('pw_f','white_stucco','66767f',nor=.35)
T('par_a','herringbone_parquet',rough=1.1); D('par_b','laminate_floor_03','9c8a72',rough=1.0); M('skirt',col=(.80,.79,.76),rough=.4); M('sheer',col=(.88,.87,.84),rough=1,sheer=.6); D('drape_a','rough_linen','9b6b4e'); D('drape_b','rough_linen','6f7a7c'); M('rug1',pic=ART+'rug1.png',rough=1); M('rug2',pic=ART+'rug2.png',rough=1); M('rug3',pic=ART+'rug3.png',rough=1); D('rug4','curly_teddy_natural','d9d2c4'); M('suz',pic=ART+'suzani.png',rough=1)
D('cu_a','velour_velvet','8f3d2c'); D('cu_b','velour_velvet','3f6157'); D('cu_c','knitted_fleece','c9a24f'); D('vel_a','velour_velvet','6b3a2c'); M('vel_l',col=(.33,.12,.075),rough=.5); M('terra',col=(.45,.12,.06),rough=.6); D('jersey','cotton_jersey','e8e6e2'); D('linen','rough_linen','c9bda8'); D('knit','knitted_fleece','6d7f86'); D('leather_b','brown_leather','5a3a22',rough=.9); D('grey_l','leather_white','4a4d50')
M('kit_a',col=(.76,.72,.62),rough=.40); M('kit_w',col=(.82,.80,.76),rough=.38); M('kit_b',col=(.13,.18,.17),rough=.42); D('stone_a','marble_01','e2dfd8',rough=.6); D('stone_b','granite_tile_03','4a4b4c',rough=.5); D('til_a','interior_tiles','c9d3cf',rough=.6); D('til_b','interior_tiles','d8d6d0',rough=.6); M('hob',col=(.006,.006,.007),rough=.06); M('hobring',col=(.10,.10,.10),rough=.3); M('tv',pic=ART+'tv.png',rough=.15,emit=(1.7,1.7,1.7),dk=.32); M('scr_work',pic=ART+'scr_work.png',rough=.15,emit=(1.6,1.6,1.6),dk=.35)
flat(1,1,'A'); flat(3,-1,'B')
