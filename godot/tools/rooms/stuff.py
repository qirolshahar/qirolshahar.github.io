# Things that rooms are furnished with, made of the kit's parts
from kit import *
ART=S+'art/'
def common():
    """the surfaces used everywhere"""
    M('white',col=(.80,.79,.76),rough=.45); M('black',col=(.012,.012,.013),rough=.35); M('steel',col=(.62,.62,.61),rough=.28,metal=1); M('chrome',col=(.78,.78,.78),rough=.08,metal=1); M('brass',col=(.72,.50,.22),rough=.25,metal=1); M('darkmetal',col=(.045,.045,.05),rough=.38,metal=.0); M('porcelain',col=(.84,.84,.83),rough=.08); M('ceiling',col=(.82,.815,.80),rough=.95)
    M('glasspane',col=(.75,.86,.88),rough=.03,glass=.10); M('mirror',col=(.93,.94,.94),rough=.02,metal=1); M('screen',col=(.008,.008,.01),rough=.08); M('plastic_w',col=(.78,.78,.77),rough=.35); M('rubber',col=(.02,.02,.02),rough=.8)
    M('bulb',col=(1,.93,.80),emit=(14,11.5,8)); M('led',col=(1,.86,.66),emit=(5,3.9,2.6)); M('shade',col=(.90,.82,.68),emit=(1.9,1.35,.80),rough=.9)
BOOK=['7a2a24','2b4a68','c9a24f','2f5d46','d9d0bd','4a3558','a8552e','1f2a36','8a8f7a']
def hexc(h,k=1.0): return tuple((int(h[i:i+2],16)/255)**2.2*k for i in(0,2,4))
def vboxes(L,name='b'):
    """many small plain boxes as one shape: [(x0,x1,y0,y1,z0,z1,surface)..]"""
    V=[];F=[];m=[];U=[]
    for x0,x1,y0,y1,z0,z1,mt in L:
        for k in 'xXzZyY':
            u,v=AX[k]; n=np.array(NR[k],float); c=np.array([(x0+x1)/2,(y0+y1)/2,(z0+z1)/2]); e=np.array([abs(x1-x0),abs(y1-y0),abs(z1-z0)])/2; a,q=e@np.abs(u),e@np.abs(v); f=c+n*(e@np.abs(n)); o=len(V); V+=[f-u*a-v*q,f+u*a-v*q,f+u*a+v*q,f-u*a+v*q]; s=MATS[mt]['size'] if MATS[mt]['tex'] else 1; U+=[((p@u)/s,(p@v)/s) for p in V[-4:]]; F.append((o,o+1,o+2,o+3)); m.append(mt)
    return obj(V,F,None,U,smooth=False,mats=m,name=name)
def books(x,y,z,L,axis='x',h=.24,d=.17,seed=0,lean=True,face=1):
    """a row of books of length L, their backs towards +z (or +x)"""
    r=random.Random(seed); t=0; B=[]
    for i,c in enumerate(BOOK): M('book%d'%i,col=hexc(c),rough=.6)
    M('pages',col=(.75,.70,.58),rough=.9)
    while t<L-.02:
        w=r.uniform(.018,.05); hh=h*r.uniform(.78,1.0); dd=d*r.uniform(.82,1.); m='book%d'%r.randrange(len(BOOK)); 
        if r.random()<.06: t+=r.uniform(.03,.09); continue
        a=(t,t+w-.001,y,y+hh); B.append((x+a[0],x+a[1],y,y+hh,z-dd*face,z,m) if axis=='x' else (x-dd*face,x,y,y+hh,z+a[0],z+a[1],m)); B.append((x+a[0]+.003,x+a[1]-.003,y+hh-.003,y+hh+.001,z-dd*face,z-.012*face,'pages') if axis=='x' else (x-dd*face,x-.012*face,y+hh-.003,y+hh+.001,z+a[0]+.003,z+a[1]-.003,'pages')); t+=w
    vboxes(B,'books')
def picture(c,w,h,art,n='z',frame='frame_dark',mount=.05,fw=.022):
    """a framed picture hung at c (its middle, on the wall); n: which way it looks"""
    yaw={'z':0,'x':math.pi/2,'Z':math.pi,'X':-math.pi/2}[n]; a=M('art_'+art,pic=ART+art+'.png',rough=.5); M('mount',col=(.80,.78,.73),rough=.9); M('frame_dark',col=(.03,.022,.016),rough=.35); M('frame_oak',col=(.42,.27,.14),rough=.45)
    with at(*c,yaw):
        W,H=w/2,h/2; box(-W,W,-H,H,.002,.012,'mount',bev=0,skip='Z',res=50); rect((-W+mount,-H+mount,.0135),(w-2*mount,0,0),(0,h-2*mount,0),a,70,uv=[[0,0],[1,0],[1,1],[0,1]])
        for x0,x1,y0,y1 in((-W-fw,W+fw,H,H+fw),(-W-fw,W+fw,-H-fw,-H),(-W-fw,-W,-H,H),(W,W+fw,-H,H)): box(x0,x1,y0,y1,0,.03,frame,bev=.002,skip='Z',res=30)
def spots(P,y,power=14,col=(1,.80,.56),dk=0,r=.045,spread=110):
    """small round lamps let into the ceiling"""
    m='bulb' if dk==0 else M('bulb_d',col=(1,.96,.90),emit=(14,12.6,10.5),dk=.8)
    for x,z in P:
        lathe((x,y-.001,z),[(r+.018,-.006),(r+.002,-.006),(r,.0)],'white',18); lathe((x,y-.003,z),[(r,0),(.001,.0005)],m,14) if 0 else obj([(x+math.cos(a)*r,y-.003,z+math.sin(a)*r) for a in np.linspace(0,2*math.pi,15)[:-1]],[tuple(range(14))],m); lamp((x,y-.03,z),.07,.07,power,col,spread=spread,dk=dk)
def skirting(path,mat='skirt',h=.09,t=.014): strip(path,[(0,h),(0,h)] if 0 else [(t,0),(t,h-.012),(t*.55,h-.002),(0,h)],mat)
def cornice(path,y,mat='ceiling',s=.09): strip(path,[(0,y-s),(s*.12,y-s),(s*.16,y-s*.82),(s*.30,y-s*.66),(s*.55,y-s*.34),(s*.82,y-s*.18),(s*.86,y-s*.1),(s,y-s*.08),(s,y)],mat)
def doorway(x0,x1,y1,z0,z1,mat,axis='x',t=.018,w=.07,sill=0.0):
    """a wooden casing round an opening through a wall (from face z0 to face z1); axis 'z': the wall runs along z"""
    def B(a0,a1,y0,y1_,b0,b1): box(a0,a1,y0,y1_,b0,b1,mat,bev=.003,res=40) if axis=='x' else box(b0,b1,y0,y1_,a0,a1,mat,bev=.003,res=40)
    B(x0,x0+t,sill,y1,z0-.002,z1+.002); B(x1-t,x1,sill,y1,z0-.002,z1+.002); B(x0,x1,y1-t,y1,z0-.002,z1+.002)
    for a,b_ in((z0-.016,z0-.001),(z1+.001,z1+.016)): B(x0-w+t,x0+t*.5,sill,y1+w-t,a,b_); B(x1-t*.5,x1+w-t,sill,y1+w-t,a,b_); B(x0-w+t,x1+w-t,y1-t*.5,y1+w-t,a,b_)
def reveal(x0,x1,y0,y1,zi,zo,mat,sill='sill',axis='x'):
    """the sides of a window or door hole in an outer wall, and the board under it. zi: the room's face, zo: the glass"""
    q=lambda x,y,z:(x,y,z) if axis=='x' else (z,y,x); s=1 if zo>zi else -1; d=abs(zo-zi)
    def R(o,u,v,m,n): rect(q(*o),q(*u),q(*v),m,50,n=np.array(q(*n),float)) if np.cross(q(*u),q(*v))@np.array(q(*n),float)>0 else rect(np.array(q(*o),float)+np.array(q(*u),float),-np.array(q(*u),float),q(*v),m,50,n=np.array(q(*n),float))
    R((x0,y0,zi),(0,0,zo-zi),(0,y1-y0,0),mat,(1,0,0)); R((x1,y0,zi),(0,0,zo-zi),(0,y1-y0,0),mat,(-1,0,0)); R((x0,y1,zi),(x1-x0,0,0),(0,0,zo-zi),mat,(0,-1,0))
    if sill:
        a,c=(zi-.05*s,zo); lo,hi=min(a,c),max(a,c); (box(x0-.03,x1+.03,y0-.03,y0+.004,lo,hi,sill,bev=.006) if axis=='x' else box(lo,hi,y0-.03,y0+.004,x0-.03,x1+.03,sill,bev=.006))
def sash(x0,x1,y0,y1,z,mat,n=2,axis='x',t=.06,d=.06,rail=None):
    """a window's frame with n panes"""
    def B(a0,a1,b0,b1,k=0): box(a0,a1,b0,b1,z-d/2+k,z+d/2-k,mat,bev=.004,res=40) if axis=='x' else box(z-d/2+k,z+d/2-k,b0,b1,a0,a1,mat,bev=.004,res=40)
    B(x0,x1,y0,y0+t); B(x0,x1,y1-t,y1); B(x0,x0+t,y0+t,y1-t); B(x1-t,x1,y0+t,y1-t)
    for i in range(1,n): x=x0+(x1-x0)*i/n; B(x-t*.6,x+t*.6,y0+t,y1-t)
    if rail: B(x0+t,x1-t,rail-t*.4,rail+t*.4,.005)
def pane(x0,x1,y0,y1,z,n,axis='x'):
    """the daylight in a window's glass, seen from inside (n: +1 when inside lies towards +z)"""
    M('daylight',col=(1,1,1),veil=(.150,.158,.168),glass=.5,rough=.05); P=[(x0,y0,z),(x1,y0,z),(x1,y1,z),(x0,y1,z)]; P=P if n>0 else P[::-1]; obj([p if axis=='x' else (p[2],p[1],p[0]) for p in P],[(0,1,2,3) if axis=='x' else (3,2,1,0)],'daylight',[(0,0),(1,0),(1,1),(0,1)],smooth=False)
def bottle(c,h,r,mat,cap='black',seg=12):
    p=[(r*.9,0),(r,.01*1),(r,h*.58),(r*.8,h*.68),(r*.36,h*.78),(r*.32,h*.94)]; lathe(c,p,mat,seg); lathe((c[0],c[1]+h*.92,c[2]),[(r*.36,0),(r*.36,h*.08),(.001,h*.08)],cap,seg)
def cup(c,r=.04,h=.09,mat='porcelain'): lathe(c,[(.001,.003),(r*.7,0),(r*.92,h*.3),(r,h),(r*.92,h),(r*.82,h*.3),(.001,h*.12)],mat,16)
def bowl(c,r=.13,h=.07,mat='porcelain'): lathe(c,[(r*.35,0),(r*.4,.006),(r*.8,h*.45),(r,h),(r*.96,h),(r*.75,h*.5),(.001,h*.22)],mat,22)
def ball(c,r,mat,seg=12,sq=1.0): lathe((c[0],c[1]-r*sq,c[2]),[(r*math.sin(a)+1e-4,r*sq*(1-math.cos(a))) for a in np.linspace(0,math.pi,8)],mat,seg)
def fruit(c,r,kind,seed=0): M('apple',col=(.52,.035,.03),rough=.3); M('orange',col=(.80,.27,.02),rough=.5); M('pear',col=(.45,.46,.06),rough=.4); ball(c,r,kind)
def towel(x0,x1,y,z,L,mat,axis='x',t=.018):
    """a towel over a rail at height y"""
    w=abs(x1-x0); prof=[(-t,-L),(-t*1.1,-L*.5),(-t,-.02),(-t*.5,.006),(0,.012),(t*.5,.006),(t,-.02),(t*1.1,-L*.4),(t,-L*.8)]; n=len(prof)-1
    def f(u,v): k=v*n; i=min(n-1,int(k)); q=k-i; a=prof[i][0]*(1-q)+prof[i+1][0]*q; h=prof[i][1]*(1-q)+prof[i+1][1]*q; x=x0+(x1-x0)*u; a+=.004*math.sin(u*9)*min(1,-h*4 if h<0 else 0); return (x,y+h,z+a) if axis=='x' else (z+a,y+h,x)
    sheet(f,8,n*2,mat,(w,L*1.8),two=True)
def radiator(c,w,h,yaw=0): model('radiator',c,yaw,scale=(w/3.04,h/2.0,.42),fine=.7,tris=2500,tex=128,own={'all':'white'})
def panel_door(x0,x1,y0,y1,z,mat,hand='steel',t=.04,side=1,knob=True):
    """a flush inner door with two sunk fields, standing in its frame"""
    box(x0,x1,y0,y1,z-t/2,z+t/2,mat,bev=.003,res=45); w=x1-x0
    for a,b_ in((y0+.12,y0+(y1-y0)*.42),(y0+(y1-y0)*.42+.12,y1-.12)):
        for s in(1,-1):
            zz=z+s*(t/2+.001)
            for q in((x0+.11,x1-.11,a,a+.018),(x0+.11,x1-.11,b_-.018,b_),(x0+.11,x0+.128,a,b_),(x1-.128,x1-.11,a,b_)): box(q[0],q[1],q[2],q[3],zz-.004,zz+.008*s if s>0 else zz+.004,mat,bev=.002,res=25)
    if knob:
        kx=x1-.07 if side>0 else x0+.07
        for s in(1,-1): tube([(kx,y0+1.0,z+s*t/2),(kx,y0+1.0,z+s*(t/2+.05)),(kx-.12*side,y0+1.0,z+s*(t/2+.055))],.009,hand,8)
def monitor(c,yaw=0,w=.62,h=.36,pic='scr_work',on=2.2,dk=.35):
    with at(*c,yaw):
        lathe((0,0,-.02),[(.12,0),(.12,.008),(.02,.012),(.016,.13)],'darkmetal',18); box(-w/2,w/2,.12,.12+h,-.03,.0,'black',bev=.004,res=40); m=M('on_'+pic,pic=ART+pic+'.png',rough=.2,emit=(on,on,on),dk=dk); u=.008; obj([(-w/2+u,.12+u*2,.0015),(w/2-u,.12+u*2,.0015),(w/2-u,.12+h-u,.0015),(-w/2+u,.12+h-u,.0015)],[(0,1,2,3)],m,[(0,0),(1,0),(1,1),(0,1)])
def keyboard(c,yaw=0):
    with at(*c,yaw):
        box(-.21,.21,0,.012,-.065,.065,'darkmetal',bev=.003,res=60); M('keys',col=(.05,.05,.055),rough=.5); vboxes([(-.2+.0265*i,-.2+.0265*i+.022,.012,.018,-.058+.024*j,-.058+.024*j+.02,'keys') for j in range(5) for i in range(15)]); rbox((.29,0,0),.06,.032,.1,'darkmetal',r=.014,n=3)
def A(name,art,size,rough=.8,col=(1,1,1),**k):
    """one of our own pictures as a repeating surface, `size` metres a repeat"""
    if name not in MATS: M(name,file=dict(c=ART+art,n=None,r=None),size=size,col=col,rough=rough,**k); MATS[name]['tex']='own:'+art
    return name
SX,SZ=7.82,5.82; SW=[(-5.80,-3.165),(-2.835,-.165),(.165,2.835),(3.165,5.80)]
def shopbox(F,H,wall,back,front,floor_,ceil,sill='wall',eye=(1.75,1.9,2.6),mats={}):
    """the empty 16 x 12 m shop that five of the city's places share (interiors.gd _shop_sides): four windows a side, glass front"""
    zone(-SX,SX,F,H,-SZ,SZ,eye=eye); sw=[(a,c,1.25,3.40) for a,c in SW]
    room(-SX,SX,-SZ,SZ,F,H,wall,{'x':sw,'X':sw,'z':[(-SX,-2,.5,3.3),(2,SX,.5,3.3),(-2,2,F-.1,3.3)]},res=40,mats={'Z':back,'z':front,**mats}); floor(-SX,SX,-SZ,SZ,F,floor_,72); floor(-SX,SX,-SZ,SZ,H,ceil,34,down=True)
    for s in(-1,1):
        for a,c in SW: reveal(a,c,1.25,3.40,s*SX,s*7.97,sill,axis='z'); portal((s*7.98,2.325,(a+c)/2),c-a,2.15,(-s,0,0)); pane(a,c,1.29,3.36,s*7.965,-s,axis='z')
    portal((-5,1.9,5.98),6,2.8,(0,0,-1)); portal((5,1.9,5.98),6,2.8,(0,0,-1)); portal((0,1.7,5.98),4,3.2,(0,0,-1)); [pane(a,c,.5,3.3,5.97,-1) for a,c in((-SX,-2),(2,SX))]
    for p in rim(-SX,SX,-SZ,SZ,{'z':[(-2,2)]}): strip(p,[(.012,F),(.012,F+.11),(0,F+.115)],'skirt')
def stripboards(x0,x1,y0,y1,z0,z1,mat,n,gap=.35,face='z'):
    """upright slats in front of a flat board"""
    L=[]; a0,a1=(x0,x1) if face in'zZ' else (z0,z1); w=(a1-a0)/n
    for i in range(n): p=a0+i*w; L.append((p+w*gap/2,p+w*(1-gap/2),y0,y1,z0,z1,mat) if face in'zZ' else (x0,x1,y0,y1,p+w*gap/2,p+w*(1-gap/2),mat))
    vboxes(L)
def railing_lamp(x,z,H,y,shade='black',inner='brass',power=22,col=(1,.74,.44),dk=.6,r=.17):
    """a hanging lamp with a metal bell"""
    tube([(x,y+.26,z),(x,H,z)],.0035,'black',5); lathe((x,H-.03,z),[(.055,0),(.055,.03)],'black',14); lathe((x,y,z),[(r,0),(r*.97,.03),(r*.62,.13),(r*.22,.19),(.03,.22),(.024,.27)],shade,24); lathe((x,y,z),[(.026,.20),(r*.58,.125),(r*.94,.028),(r*.985,.001)],inner,24); M('bulb_h',col=(1,.90,.72),emit=(13,9.6,5.6),dk=dk); ball((x,y+.075,z),.036,'bulb_h',12); lamp((x,y+.035,z),r*1.2,r*1.2,power,col,spread=145,dk=dk)
def board(c,w,h,art,n='z',frame='oak',lit=0,dk=0,f=.04):
    """a framed board with one of our pictures (a menu, a poster)"""
    yaw={'z':0,'x':math.pi/2,'Z':math.pi,'X':-math.pi/2}[n]; m=M('bd_'+art,pic=ART+art+'.png',rough=.55,emit=(lit,)*3 if lit else None,dk=dk)
    with at(*c,yaw): box(-w/2-f,w/2+f,-h/2-f,h/2+f,0,.03,frame,bev=.004,skip='Z',res=40); rect((-w/2,-h/2,.0315),(w,0,0),(0,h,0),m,70,uv=[[0,0],[1,0],[1,1],[0,1]]) if not lit else obj([(-w/2,-h/2,.0315),(w/2,-h/2,.0315),(w/2,h/2,.0315),(-w/2,h/2,.0315)],[(0,1,2,3)],m,[(0,0),(1,0),(1,1),(0,1)],smooth=False)
def disc(c,r,mat,seg=24,up=1):
    """a flat round thing with its picture seen from above"""
    a=[i/seg*2*math.pi for i in range(seg)]; obj([(c[0]+math.cos(t)*r,c[1],c[2]+math.sin(t)*r) for t in a],[tuple(range(seg))[::-1]],mat,[(.5+.499*math.cos(t),.5+.499*math.sin(t)) for t in a],smooth=False)
def plate(c,r=.13,mat='paxta'):
    M('paxta',pic=ART+'paxta.png',rough=.12); lathe(c,[(r*.55,0),(r*.6,.004),(r*.99,r*.13),(r,r*.14)],'porcelain',22); n=22; V=[];U=[];F=[]
    for q,h in((0,.006),(.58,.007),(.98,r*.14)):
        for i in range(n): t=i/n*2*math.pi; V.append((c[0]+math.cos(t)*q*r,c[1]+h,c[2]+math.sin(t)*q*r)); U.append((.5+.495*q*math.cos(t),.5+.495*q*math.sin(t)))
    for k in range(2):
        for i in range(n): j=(i+1)%n; F.append((k*n+i,(k+1)*n+i,(k+1)*n+j,k*n+j))
    obj(V,F,mat,U)
def paxbowl(c,r=.062,h=.055):
    """a piala"""
    M('paxta_b',pic=ART+'paxta_b.png',rough=.12); P=[(r*.45,0),(r*.5,.004),(r*.82,h*.5),(r,h)]; n=16; V=[];U=[];F=[]
    for k,(q,y) in enumerate(P):
        for i in range(n+1): t=-i/n*2*math.pi; V.append((c[0]+math.cos(t)*q,c[1]+y,c[2]+math.sin(t)*q)); U.append((i/n,k/3))
    F=[(k*(n+1)+i,k*(n+1)+i+1,(k+1)*(n+1)+i+1,(k+1)*(n+1)+i) for k in range(3) for i in range(n)]; obj(V,F,'paxta_b',U); lathe(c,[(.001,h*.2),(r*.75,h*.45),(r*.97,h)],'porcelain',n)
def teapot(c,yaw=0,s=1.0):
    """an Uzbek teapot with the cotton flower"""
    M('paxta_b',pic=ART+'paxta_b.png',rough=.12)
    with at(*c,yaw):
        P=[(.035,0),(.062,.012),(.078,.045),(.074,.080),(.050,.105),(.036,.112)]; n=20; V=[];U=[]; P=[(a*s,b_*s) for a,b_ in P]
        for k,(q,y) in enumerate(P):
            for i in range(n+1): t=-i/n*2*math.pi; V.append((math.cos(t)*q,y,math.sin(t)*q)); U.append((i/n,k/5))
        obj(V,[(k*(n+1)+i,k*(n+1)+i+1,(k+1)*(n+1)+i+1,(k+1)*(n+1)+i) for k in range(5) for i in range(n)],'paxta_b',U); lathe((0,.110*s,0),[(.040*s,0),(.034*s,.010*s),(.010*s,.018*s),(.011*s,.028*s),(.001,.034*s)],'porcelain',16); tube([(.070*s,.045*s,0),(.110*s,.070*s,0),(.125*s,.112*s,0)],[.015*s,.011*s,.008*s],'porcelain',8,smoothpath=2); tube([(-.068*s,.085*s,0),(-.112*s,.082*s,0),(-.108*s,.040*s,0),(-.074*s,.030*s,0)],.006*s,'porcelain',7,smoothpath=2)
def cafechair(c,yaw=0,wood='oak',iron='iron',pad=None,seat=.462):
    """a light chair: steel tube legs, a pressed wooden seat and a bent back; its front towards +z"""
    with at(*c,yaw):
        for sx in(-1,1):
            tube([(sx*.175,seat-.02,.165),(sx*.205,.0,.205)],[.013,.010],iron,8); tube([(sx*.205,.0,-.225),(sx*.175,seat-.02,-.165),(sx*.178,seat+.14,-.195),(sx*.172,seat+.36,-.235)],[.010,.013,.012,.010],iron,8)
        tube([(-.175,seat-.022,.165),(.175,seat-.022,.165)],.010,iron,7); tube([(-.175,seat-.022,-.165),(.175,seat-.022,-.165)],.010,iron,7); [tube([(sx*.175,seat-.022,-.165),(sx*.175,seat-.022,.165)],.010,iron,7) for sx in(-1,1)]
        def top(u,v):
            x,z=(u-.5)*2,(v-.5)*2; k=1/max(1,(abs(x)**4+abs(z)**4)**.25); x,z=x*k,z*k; return (x*.215,seat+.004-.012*(1-x*x)*(1-z*z)+(-.018*max(0,z-.7)),z*.21)
        sheet(top,8,8,wood,(.43,.42)); sheet(lambda u,v:(lambda p:(p[0],p[1]-.016,p[2]))(top(1-u,v)),8,8,wood,(.43,.42)); 
        n=20; E=[(math.cos(a),math.sin(a)) for a in np.linspace(0,2*math.pi,n+1)[:-1]]; E=[(x/((abs(x)**4+abs(z)**4)**.25)*.215,z/((abs(x)**4+abs(z)**4)**.25)*.21) for x,z in E]; V=[]
        for x,z in E: y=seat+.004-.018*max(0,z/.21-.7); V+=[(x,y,z),(x,y-.016,z)]
        obj(V,[(2*i,2*((i+1)%n),2*((i+1)%n)+1,2*i+1) for i in range(n)],wood)
        if pad: rbox((0,seat+.0,0),.40,.045,.39,pad,r=.02,n=3,bulge=.008)
        def back(u,v,o=0): a=(u-.5)*1.05; return (math.sin(a)*.235*(1-.04*abs(v-.5)),seat+.24+v*.17-.02*(2*u-1)**2*(1-v),-.262+.235*(1-math.cos(a))*.75-.02*v-o)
        sheet(lambda u,v:back(1-u,v,0),10,3,wood,(.44,.17)) if 0 else None
        W=[]; 
        for j in range(4):
            for i in range(11): W.append(back(i/10,j/3,0))
        for j in range(4):
            for i in range(11): W.append(back(i/10,j/3,.014))
        q=lambda s,j,i:s*44+j*11+i; Fc=[(q(0,j,i),q(0,j,i+1),q(0,j+1,i+1),q(0,j+1,i)) for j in range(3) for i in range(10)]+[(q(1,j,i+1),q(1,j,i),q(1,j+1,i),q(1,j+1,i+1)) for j in range(3) for i in range(10)]+[(q(0,3,i),q(0,3,i+1),q(1,3,i+1),q(1,3,i)) for i in range(10)]+[(q(0,0,i+1),q(0,0,i),q(1,0,i),q(1,0,i+1)) for i in range(10)]+[(q(0,j,0),q(0,j+1,0),q(1,j+1,0),q(1,j,0)) for j in range(3)]+[(q(0,j+1,10),q(0,j,10),q(1,j,10),q(1,j+1,10)) for j in range(3)]
        obj(W,Fc,wood,[(p[0]/.6,p[1]/.6) for p in W],sharp=40)
def glassp(P,mat='glasspane',two=True):
    """a sheet of clear glass seen from both sides: four corners"""
    U=[(0,0),(1,0),(1,1),(0,1)]; obj(P,[(0,1,2,3)],mat,U,smooth=False); (obj(P[::-1],[(0,1,2,3)],mat,U[::-1],smooth=False) if two else None)
def balustrade(a,c,ya,yc=None,h=1.06,rail='steel',mat='glasspane'):
    """glass between a floor and a handrail, from a to c (x,z); yc: the height at the far end (a stair)"""
    yc=ya if yc is None else yc; L=math.hypot(c[0]-a[0],c[1]-a[1]); n=max(1,round(L/1.25)); q=lambda t,h_:(a[0]+(c[0]-a[0])*t,ya+(yc-ya)*t+h_,a[1]+(c[1]-a[1])*t); g=.008/L
    for i in range(n): glassp([q(i/n+g,.10),q((i+1)/n-g,.10),q((i+1)/n-g,h-.06),q(i/n+g,h-.06)],mat)
    tube([q(0,h),q(1,h)],.024,rail,12); s=(c[0]-a[0])/L*.018,(c[1]-a[1])/L*.018; px,pz=-s[1],s[0]
    V=[];F_=[]
    for t in(0,1):
        for sx,hh in((-1,0),(1,0),(1,.115),(-1,.115)): p=q(t,hh); V.append((p[0]+px*sx,p[1],p[2]+pz*sx))
    obj(V,[(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7),(3,2,1,0),(4,5,6,7)],rail,smooth=False)
def officechair(c,yaw=0,pad='leather_b',arms=True):
    """a desk chair on five feet with a high back, its front towards +z"""
    with at(*c,yaw):
        for i in range(5): a=i/5*2*math.pi+.3; e=(math.cos(a)*.30,.055,math.sin(a)*.30); tube([(0,.085,0),e],.016,'chrome',7); ball((e[0],.028,e[2]),.028,'black',8)
        tube([(0,.07,0),(0,.40,0)],.026,'chrome',10); rbox((0,.40,0),.50,.095,.49,pad,r=.042,n=3,bulge=.014); rbox((0,.55,-.245),.47,.66,.085,pad,r=.038,n=3,bulge=.016); tube([(0,.42,-.15),(0,.47,-.31),(0,.75,-.295)],.017,'chrome',8)
        if arms: [tube([(s*.17,.42,.05),(s*.285,.44,.05),(s*.29,.62,.05)],.013,'chrome',7,smoothpath=1) for s in(-1,1)]; [rbox((s*.29,.62,.0),.055,.03,.28,'black',r=.012,n=1) for s in(-1,1)]
def tallpot(c,plant='potted_plant_01',seed=0,mat='iron',r=.33,h=.52,k=1.15,tris=4000,lift=.02):
    """a plant in a tall round pot"""
    top,rim={'potted_plant_01':(.531,.233),'potted_plant_02':(.336,.237)}[plant]; k=min(k,r*.92*.93/rim)      # its own clay pot stands inside, just under the rim
    lathe(c,[(r*.76,0),(r,h-.01),(r,h),(r*.94,h),(r*.92,h-.05),(rim*k*.97,h-.05)],mat,28); model(plant,(c[0],c[1]+h-.035-top*k,c[2]),seed*1.7,k,tris=tris,tex=512,mid=False)
def prism(prof,z0,z1,mats,name='prism'):
    """a side view [(x,y)..] (clockwise from the back foot) drawn out along z; mats: one surface per edge, then the sides'"""
    n=len(prof); V=[(x,y,z) for z in(z0,z1) for x,y in prof]; F_=[]; m=[]
    for i in range(n): j=(i+1)%n; F_.append((i,j,j+n,i+n)[::-1]); m.append(mats[i])
    F_+=[tuple(range(n)),tuple(range(2*n-1,n-1,-1))]; m+=[mats[-1]]*2; return obj(V,F_,None,smooth=False,mats=m,name=name)
def strips(sheet,i,n,c,w,h,yaw=0,e=5,dk=1.,lay='h'):
    """one line of a sheet of lit words"""
    m=M('lit_'+sheet,pic=ART+sheet+'.png',rough=.6,emit=(e,)*3,dk=dk)
    with at(*c,yaw): v1=1-i/n; obj([(-w/2,-h/2,0),(w/2,-h/2,0),(w/2,h/2,0),(-w/2,h/2,0)],[(0,1,2,3)],m,[(0,v1-1/n),(1,v1-1/n),(1,v1),(0,v1)],smooth=False)
def cell(sheet,u0,v0,u1,v1,c,w,h,yaw=0,e=1.6,dk=1.,tilt=0):
    """a part of a sheet of pictures, lit: u from the left, v from the top"""
    m=M('cel_'+sheet,pic=ART+sheet+'.png',rough=.4,emit=(e,)*3,dk=dk)
    with at(*c,yaw): s,k=math.sin(tilt),math.cos(tilt); obj([(x,y*k,-y*s) for x,y in((-w/2,-h/2),(w/2,-h/2),(w/2,h/2),(-w/2,h/2))],[(0,1,2,3)],m,[(u0,1-v1),(u1,1-v1),(u1,1-v0),(u0,1-v0)],smooth=False)
