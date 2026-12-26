# The block of flats (scripts/podyezd.gd): a stair hall of five floors with its stair-house on the roof, and the two
# neighbours' flats whose doors stand open (Kv. 4 on the second floor, Kv. 7 on the fourth)
import sys; sys.dont_write_bytecode=True
from stuff import *; import light
common(); PI=math.pi; F,ST,ROOF=.12,3.2,16.12; HX=3.0; ZF,ZB=6.84,-6.84; FOOT,HEAD=.8,-4.2; DZ=6.1; lv=lambda k:F+k*ST
D('terr','terrazzo_tiles','c2bbad',rough=.5); D('terr2','terrazzo_tiles','a7a196',rough=.55); D('terr3','terrazzo_tiles','4a4d4c',rough=.5); D('lime','white_stucco','d3cdc0',nor=.35); D('dado','white_stucco','6b8a7b',nor=.3,rough=.55); D('under','plastered_wall_04','b9b6ae'); M('stripe',col=(.030,.032,.034),rough=.7); M('iron',col=(.028,.030,.033),rough=.42); T('oak','oak_veneer_01',rough=.8); T('walnut','walnut_veneer',rough=.7); M('sill',col=(.82,.81,.78),rough=.25); M('potw',col=(.78,.76,.72),rough=.6)
M('elon',pic=ART+'elon.png',rough=.9); M('kv',pic=ART+'kv.png',rough=.45); M('mail',col=(.17,.20,.22),rough=.4); M('mail2',col=(.24,.28,.30),rough=.38); D('mat1','hessian_380','6d5138'); D('mat2','hessian_380','3d4648'); M('door1',col=(.105,.046,.028),rough=.4); M('door2',col=(.055,.062,.066),rough=.4); M('door3',col=(.10,.115,.10),rough=.4); M('tin',col=(.40,.41,.41),rough=.4)
def band(P,n,mat,off,ch,res=36):
    """a painted band on the wall x=const: P=[((z0,y0),(z1,y1),h)..] pieces h high standing on a line that may climb"""
    x=(HX-off)*-n; tot=sum(abs(q[1][0]-q[0][0]) for q in P); hh=max(q[2]+abs(q[1][1]-q[0][1]) for q in P); c=chart(tot,hh,res); s=0
    for (za,ya),(zc,yc),h in P:
        L=abs(zc-za); y0=min(ya,yc); C=np.array([[x,ya,za],[x,yc,zc],[x,yc+h,zc],[x,ya+h,za]]); t=[[s,ya-y0],[s+L,yc-y0],[s+L,yc-y0+h],[s,ya-y0+h]]; N=np.array([n,0,0.])
        if np.cross(C[1]-C[0],C[3]-C[0])@N<0: C=C[::-1]; t=t[::-1]
        poly(C,N,_uvm(mat,C,np.array([0,0,-1. if n>0 else 1.]),np.array([0,1.,0]),(0,0)),mat,c,t); s+=L
from kit import _uvm
def plank(x0,x1,za,ya,zc,yc,up,dn,mat,ends=False,res=36):
    """a board x0..x1 wide along the line (za,ya)-(zc,yc), its top `up` over the line, its underside `dn` below, plumb ends"""
    A=lambda x,z,y:(x,y,z); Q=[]; s=1 if zc>za else -1
    for P,N in(([A(x0,za,ya+up),A(x1,za,ya+up),A(x1,zc,yc+up),A(x0,zc,yc+up)],(0,1,0)),([A(x0,za,ya-dn),A(x1,za,ya-dn),A(x1,zc,yc-dn),A(x0,zc,yc-dn)],(0,-1,0)),([A(x0,za,ya-dn),A(x0,zc,yc-dn),A(x0,zc,yc+up),A(x0,za,ya+up)],(-1,0,0)),([A(x1,za,ya-dn),A(x1,zc,yc-dn),A(x1,zc,yc+up),A(x1,za,ya+up)],(1,0,0)),*([([A(x0,za,ya-dn),A(x1,za,ya-dn),A(x1,za,ya+up),A(x0,za,ya+up)],(0,0,-s)),([A(x0,zc,yc-dn),A(x1,zc,yc-dn),A(x1,zc,yc+up),A(x0,zc,yc+up)],(0,0,s))] if ends else [])):
        P=np.array(P,float); n=np.cross(P[1]-P[0],P[3]-P[0]); 
        if n@np.array(N,float)<0: P=P[::-1]; n=-n
        n/=np.linalg.norm(n); u=P[1]-P[0]; W=np.linalg.norm(u); u/=W; v=np.cross(n,u); H=abs((P[3]-P[0])@v); c=chart(W,max(H,.01),res); t=[[(p-P[0])@u,(p-P[0])@v] for p in P]; m0=min(a[1] for a in t); m1=min(a[0] for a in t); poly(P,n,_uvm(mat,P,u,v,(0,0)),mat,c,[[a[0]-m1,a[1]-m0] for a in t])
def flight(x0,x1,za,ya,zb,yb,open_,rx):
    n=10; dz=(zb-za)/n; dy=(yb-ya)/n; s=1 if dz>0 else -1; xo=x1 if open_>0 else x0
    for i in range(n):
        t=ya+dy*(i+.5); a,c=za+dz*i,za+dz*(i+1); lo,hi=min(a,c),max(a,c); nz=a-.022*s
        box(x0,x1,t-.036,t,min(nz,c),max(nz,c),'terr2',bev=.006,skip='xXZY' if s<0 else 'xXzY',res=40); rect((x0,t-dy*1.02,a),(x1-x0,0,0),(0,dy*1.02-.034,0),'terr',30,n=np.array([0,0,-s],float))
        box(x0+.05,x1-.05,t,t+.003,min(a+.02*s,a+.06*s),max(a+.02*s,a+.06*s),'stripe',bev=0,skip='Y')
        box(xo-.0 if open_>0 else xo-.012,xo+.012 if open_>0 else xo,t-.17,t-.0,lo-.0,hi,'lime',bev=0,skip='X' if open_>0 else 'x')
    rect((x0,yb-dy*.52,zb),(x1-x0,0,0),(0,dy*.52-.001,0),'terr',30,n=np.array([0,0,-s],float))
    plank(x0,x1 if open_<0 else x1+.013,za,ya,zb,yb,-.10,.30,'under') if open_>0 else plank(x0-.013,x1,za,ya,zb,yb,-.10,.30,'under')
    # the rail: an oak grip on black steel, thin square bars
    plank(rx-.030,rx+.030,za,ya,zb,yb,.985,-.945,'oak',True,60); plank(rx-.012,rx+.012,za,ya,zb,yb,.945,-.925,'iron',True); plank(rx-.012,rx+.012,za,ya,zb,yb,.13,-.105,'iron',True); m=38; B=[]
    for i in range(m+1):
        q=(i+.0)/m; y=ya+(yb-ya)*q; z=za+(zb-za)*q; k=.011 if i%19 else .02; B.append((rx-k,rx+k,y+(.10 if i%19 else -.12),y+.94,z-k,z+k,'iron'))
    vboxes(B)
def numplate(i,c,w,h,yaw): x,y=(i%5)*204,(i//5)*170; pic('kv',(x+2)/1024,1-(y+168)/512,(x+202)/1024,1-(y+2)/512,c,w,h,yaw)
def pic(mat,u0,v0,u1,v1,c,w,h,yaw=0,d=.004):
    """a part of a picture sheet as a thin plate facing +z turned by yaw"""
    with at(*c,yaw): obj([(-w/2,-h/2,d),(w/2,-h/2,d),(w/2,h/2,d),(-w/2,h/2,d)],[(0,1,2,3)],mat,[(u0,v0),(u1,v0),(u1,v1),(u0,v1)],smooth=False)
def flatdoor(k,s):
    """the shut door of a flat, its frame, number, bell, mat; the open ones only get the frame"""
    L=lv(k); w=.55; yaw=-s*PI/2; no=k*2+(0 if s<0 else 1); wood='door1' if (k*2+s)%3==0 else 'door2' if (k*2+s)%3==1 else 'door3'; op=(k,s) in OPEN
    with at(s*HX,L,DZ,yaw):   # local +z looks into the hall, +x to the right
        for a in(-1,1): box(min(a*(w-.005),a*(w+.075)),max(a*(w-.005),a*(w+.075)),0,2.225,-.05,.022,'walnut',bev=.004,res=40)
        box(-w-.075,w+.075,2.145,2.225,-.05,.022,'walnut',bev=.004,res=40)
        if not op:
            box(-w+.004,w-.004,.012,2.145,-.075,-.022,wood,bev=.004,skip='Z',res=50); [box(a,c,y0,y1,-.0225,-.012,wood,bev=.007,skip='Z',res=50) for a,c in((-w+.10,w-.10),) for y0,y1 in((.14,.72),(.82,1.20),(1.30,2.02))]
            tube([(w-.09,1.02,-.018),(w-.09,1.02,.040),(w-.20,1.02,.042)],.0095,'brass',10); lathe((0,0,0),[(.001,0)],'brass',4) if 0 else box(w-.115,w-.065,.92,1.14,-.021,-.013,'brass',bev=.003,skip='Z'); ball((0,1.55,-.016),.013,'chrome',10)
        box(w+.20,w+.27,1.38,1.49,0,.018,'plastic_w',bev=.006,skip='Z'); ball((w+.235,1.45,.017),.011,'brass',10,.6)
        numplate(no,(0,2.36,0),.20,.165,0) if 0 else numplate(no,(-w-.24,1.62,0),.17,.14,0)
    box(min(s*2.98,s*2.34),max(s*2.98,s*2.34),L,L+.013,DZ-.47,DZ+.47,'mat1' if (k+s)%2 else 'mat2',bev=.004,skip='Y')
def wallx(n,z0,z1,y0,y1,mat,holes=(),res=30,x=None):
    x=-n*HX if x is None else x
    if n>0: wall((x,z1),(x,z0),y0,y1,mat,[(z1-h[1],z1-h[0],h[2],h[3]) for h in holes],res)
    else: wall((x,z0),(x,z1),y0,y1,mat,[(h[0]-z0,h[1]-z0,h[2],h[3]) for h in holes],res)
def lampround(x,y,z,r=.20,p=52,dk=.8): lathe((x,y-.055,z),[(.001,0),(r*.7,.004),(r*.96,.02),(r,.05)],'shade2',28); lathe((x,y-.03,z),[(r,0),(r+.012,.0),(r+.012,.03)],'iron',28); lamp((x,y-.075,z),r*1.5,r*1.5,p,(1,.84,.64),dk=dk)
M('shade2',col=(.92,.88,.80),emit=(5,4.1,3.0),dk=.8,rough=.6); OPEN=[(1,1),(3,-1)]
for k in range(5):
    L=lv(k); M_=L+ST/2; T_=lv(k+1); top=T_-.30; zone(-HX,HX,L-(.3 if k else 0),T_-.3,ZB,ZF,eye=(0,L+1.7,2.2))
    dh=[(DZ-.55,DZ+.55,L,L+2.15)]
    for n in(1,-1): wallx(n,ZB,ZF,L if k else F,T_,'lime',dh)
    # the painted lower part climbs with the stairs; a slim dark line closes it
    for n in(1,-1):
        l=[((ZF,L),(DZ+.63,L),1.25),((DZ-.63,L),(FOOT,L),1.25)]; g=[((FOOT,L),(HEAD,M_),1.25)] if n>0 else [((HEAD,M_),(FOOT,T_),1.25)]; h=[((HEAD,M_),(ZB,M_),1.25)]
        for q in(l+g+h if n>0 else l,g+h if n<0 else ()):
            if q: band(q,n,'dado',.005,0); band([((a[0],a[1]+H_),(c[0],c[1]+H_),.022) for a,c,H_ in q],n,'stripe',.008,0)
    # front and back
    hz=[(-.75,.75,L,L+2.3)] if k==0 else [(-.9,.9,L+1.0,L+2.3)]; wall((HX,ZF),(-HX,ZF),L,T_ if k<4 else ROOF,'lime',[(HX-h[1],HX-h[0],h[2],h[3]) for h in hz],30); hb=([(HX-1.0,HX+1.0,M_+.9,T_)] if k<4 else [])+([(HX-1.0,HX+1.0,L,L+.5)] if k else []); wall((-HX,ZB),(HX,ZB),L,T_,'lime',[(a,c,y0,min(y1,T_)) for a,c,y0,y1 in hb],30)
    if k<4: wall((-HX,ZB),(HX,ZB),T_,T_+.001,'lime') if 0 else None
    def fband(x0,x1,z,y,n): c=chart(abs(x1-x0),1.25,36); P=np.array([[x0,y,z],[x1,y,z],[x1,y+1.25,z],[x0,y+1.25,z]]); P=P if n>0 else P[[1,0,3,2]]; poly(P,np.array([0,0,n*1.]),_uvm('dado',P,np.array([n*1.,0,0]),np.array([0,1.,0]),(0,0)),'dado',c,[[0,0],[abs(x1-x0),0],[abs(x1-x0),1.25],[0,1.25]]); box(x0,x1,y+1.25,y+1.272,min(z,z+.003*n),max(z,z+.003*n),'stripe',bev=0,skip='xXZ' if n>0 else 'xXz')
    if k==0: [fband(a,c,ZF-.005,L,-1) for a,c in((-HX,-.83),(.83,HX))]
    else: [fband(a,c,ZF-.005,L,-1) for a,c in((-HX,-.9),(.9,HX))]; c_=chart(1.8,1.0,36); P=np.array([[.9,L,ZF-.005],[-.9,L,ZF-.005],[-.9,L+.965,ZF-.005],[.9,L+.965,ZF-.005]]); poly(P,np.array([0,0,-1.]),_uvm('dado',P,np.array([-1.,0,0]),np.array([0,1.,0]),(0,0)),'dado',c_,[[0,0],[1.8,0],[1.8,.965],[0,.965]])
    if k<4: [fband(a,c,ZB+.005,M_,1) for a,c in((-HX,-1.0),(1.0,HX))]; c_=chart(2,.9,36); P=np.array([[-1,M_,ZB+.005],[1,M_,ZB+.005],[1,M_+.865,ZB+.005],[-1,M_+.865,ZB+.005]]); poly(P,np.array([0,0,1.]),_uvm('dado',P,np.array([1.,0,0]),np.array([0,1.,0]),(0,0)),'dado',c_,[[0,0],[2,0],[2,.865],[0,.865]])
    else: fband(-HX,HX,ZB+.005,M_,1)
    # landing, half landing, their edges and undersides
    floor(-HX,HX,FOOT,ZF,L,'terr',46,holes=[(-2.72,2.72,1.10,1.22),(-2.72,2.72,6.42,6.54),(-2.72,-2.60,1.22,6.42),(2.60,2.72,1.22,6.42)]); [floor(*q,L,'terr3',46) for q in((-2.72,2.72,1.10,1.22),(-2.72,2.72,6.42,6.54),(-2.72,-2.60,1.22,6.42),(2.60,2.72,1.22,6.42))]; floor(-HX,HX,FOOT,ZF,top,'ceiling',26,down=True)
    if k: rect((-HX,L-.30,FOOT),(2*HX,0,0),(0,.30,0),'lime',30,n=np.array([0,0,-1.]))
    floor(-HX,HX,ZB,HEAD,M_,'terr',40); rect((-HX,M_-.20,HEAD),(2*HX,0,0),(0,.20,0),'lime',30,n=np.array([0,0,1.]))
    if k: floor(-HX,HX,ZB,HEAD,M_-.20,'ceiling',26,down=True)
    flight(-HX,-.10,FOOT,L,HEAD,M_,1,-.14); flight(.10,HX,HEAD,M_,FOOT,T_,-1,.14)
    for y in(M_,): tube([(-.14,y+.965,HEAD-.02),(-.14,y+.965,HEAD-.07),(.14,y+.965,HEAD-.07),(.14,y+.965,HEAD-.02)],.026,'oak',10)
    if k: tube([(.14,L+.965,FOOT+.02),(.14,L+.965,FOOT+.07),(-.14,L+.965,FOOT+.07),(-.14,L+.965,FOOT+.02)],.026,'oak',10)
    for s in(-1,1): flatdoor(k,s)
    lampround(0,top,4.0); lampround(0,(lv(k+1)+ST/2-.2) if k<4 else ROOF+2.98,-5.5,p=44) if k<4 else None
    if k==0:
        # a store under the stairs, shut in by a wall
        wall((.0,FOOT),(HX,FOOT),F,top,'lime',(),36); fband(0,HX,FOOT+.005,F,1); P=np.array([[.0,F,FOOT],[.0,F,HEAD],[.0,M_-.30,HEAD],[.0,T_-.30,FOOT]]); poly(P,np.array([-1.,0,0]),_uvm('lime',P,np.array([0,0,1.]),np.array([0,1.,0]),(0,0)),'lime',chart(5,3,20),[[5,0],[0,0],[0,1.3],[5,2.9]]); P=np.array([[-.1,F,HEAD],[-.1,F,FOOT],[-.1,L-.1+.001,FOOT],[-.1,M_-.28,HEAD]]); poly(P,np.array([1.,0,0]),_uvm('lime',P,np.array([0,0,-1.]),np.array([0,1.,0]),(0,0)),'lime',chart(5,1.5,20),[[0,0],[5,0],[5,.01],[0,1.3]])
        with at(1.55,F,FOOT+.004): box(-.46,.46,0,2.06,0,.03,'walnut',bev=.004,skip='Z'); box(-.40,.40,.01,2.0,.03,.042,'door3',bev=.004,skip='Z'); tube([(.33,1.0,.04),(.33,1.0,.085),(.22,1.0,.087)],.0095,'steel',8); box(-.40,.40,.03,.20,.042,.045,'tin',bev=.001,skip='Z')
    # windows: over every half landing, over the entrance; a radiator, plants on the sill
    if k<4:
        y0,y1=M_+.9,M_+2.1; reveal(-1.0,1.0,y0,y1,ZB,-6.97,'lime'); sash(-.995,.995,y0+.004,y1-.004,-6.97,'white',2,t=.055,d=.07); portal((0,(y0+y1)/2,-7.0),2.0,1.2,(0,0,1)); pane(-1.0,1.0,y0,y1,-6.985,1); radiator((0,M_+.14,ZB+.055),1.4,.6,0)
        r=random.Random(k); [model(*q) for q in ()]; model('potted_plant_04',(-.62+.3*(k%2),y0+.004,ZB-.05),r.random()*6,1.0,tris=2500,tex=256); (model('potted_plant_02',(.60,y0+.004,ZB-.05),2,.42,tris=2600,tex=256) if k%2 else model('planter_pot_clay',(.55,y0+.004,ZB-.04),0,.34,tris=500,tex=128))
    if k:
        y0,y1=L+1.0,L+2.3; reveal(-.9,.9,y0,y1,ZF,6.97,'lime'); sash(-.895,.895,y0+.004,y1-.004,6.97,'white',2,t=.055,d=.07); portal((0,(y0+y1)/2,7.0),1.8,1.3,(0,0,-1)); pane(-.9,.9,y0,y1,6.985,-1)
    pic('kv',(k*170+1)/1024,0/512,(k*170+168)/1024,1-341/512,(-HX+.004,L+1.95,2.3),.34,.34,PI/2)
    # things people leave outside their doors
    if k==1: tallpot((-2.55,L,1.35),'potted_plant_01',3,'potw',r=.24,h=.40,k=.8,tris=5000); model('shoe3',(1.98+.30,L+.001,5.42),1.4+PI/2,size=('z',.29),tris=900,tex=128); model('shoe3',(1.98+.30,L+.001,5.29),1.5+PI/2,size=('z',.29),tris=900,tex=128)
    if k==2: model('vintage_wooden_drawer_01',(2.62,L,2.2),-PI/2,scale=(.6,.78,.52),tris=1800,tex=256); model('potted_plant_04',(2.62,L+.85,2.35),1,1.3,tris=2500,tex=256); model('wicker_basket_02',(2.62,L+.85,1.95),.4,.8,tris=1500,tex=256)
    if k==3: tallpot((2.52,L,1.4),'potted_plant_02',1,'mail',r=.28,h=.42,k=.9,tris=4500); model('shoe3',(-2.2,L+.014,5.45),0,size=('z',.29),tris=900,tex=128) if 0 else None
    if k==4: model('plastic_crate_02',(-2.6,L,1.5),PI/2,.9,tris=900,tex=128); model('cardboard_box_01',(-2.58,L+.30,1.5),1.4,.8,tris=400,tex=256); model('plastic_broom',(2.86,L,1.25),-PI/2,1.0,tris=900,tex=128) if 0 else None
    if k==0:
        # the lobby: steel post boxes, the notice board, a runner, plants, a bench
        with at(-HX,F,3.0,PI/2):
            box(-.86,.86,.86,1.84,0,.20,'mail',bev=.004,skip='Z',res=40)
            for r_ in range(4):
                for c_ in range(5): a=-.845+c_*.339; y=.875+r_*.24; box(a+.004,a+.335,y+.004,y+.236,.20,.208,'mail2',bev=.003,skip='Z',res=40); box(a+.07,a+.27,y+.175,y+.187,.208,.2095,'black',bev=0,skip='Z'); ball((a+.17,y+.10,.209),.010,'brass',8,1); vboxes([(a+.12,a+.22,y+.045,y+.07,.208,.2092,'plastic_w')])
        with at(HX,F,3.5,-PI/2): box(-.72,.72,1.12,2.08,0,.028,'walnut',bev=.004,skip='Z',res=40); pic('elon',0,0,1,1,(0,1.60,.026),1.36,.88); 
        with at(HX-.26,F,3.5,-PI/2): [box(-.70,.70,.42,.455,-.21+i*.105,-.115+i*.105,'oak',bev=.006,res=40) for i in range(4)]; [box(a-.02,a+.02,0,.42,-.19,.19,'iron',bev=.004) for a in(-.58,.58)]
        box(-.72,.72,F,F+.014,4.95,6.62,'mat2',bev=.005,skip='Y',res=40); doorway(-.75,.75,F+2.3,ZF,7.0,'walnut',sill=F-.01); tallpot((2.52,F,1.42),'potted_plant_02',2,'potw',r=.31,h=.46,k=1.0,tris=5000); model('korean_fire_extinguisher_01',(-2.82,F,4.55),PI/2,1.0,tris=1600,tex=256); model('potted_plant_01',(-2.50,F+.0,1.30),1,.9,tris=5000,tex=512) if 0 else None; model('utility_box_01',(1.75,F+1.35,ZF-.09),PI,.62,sit=False,tris=1200,tex=256); model('security_camera_01',(-2.75,top-.12,ZF-.18),2.4,1.0,sit=False,tris=900,tex=256)
# the stair-house on the roof
R=ROOF; HZ=2.40; zone(-HX,HX,R-.3,R+2.98,ZB,HZ,eye=(0,R+1.6,-1.5))
for n in(1,-1): wallx(n,ZB,HZ,R,R+2.98,'lime'); band([((HZ,R),(FOOT,R),1.25)],n,'dado',.005,0); band([((HZ,R+1.25),(FOOT,R+1.25),.022)],n,'stripe',.008,0)
wall((-HX,ZB),(HX,ZB),R,R+2.98,'lime',(),26); wall((HX,HZ),(-HX,HZ),R,R+2.98,'lime',[(HX-2.1,HX-.9,R-.1,R+2.2)],30); [fband(a,c,HZ-.005,R,-1) for a,c in((-HX,.82),(2.18,HX))]; floor(-HX,HX,FOOT,HZ,R,'terr',46); floor(-HX,HX,ZB,HZ,R+2.98,'ceiling',26,down=True); rect((-HX,R-.30,FOOT),(2*HX,0,0),(0,.30,0),'lime',30,n=np.array([0,0,-1.])); doorway(.9,2.1,R+2.2,HZ,HZ+.12,'walnut',sill=R-.01)
lampround(0,R+2.98,-1.0,p=52); pic('kv',851/1024,0,1018/1024,1-341/512,(0,R+1.9,HZ-.004),.34,.34,PI); plank(-HX,-.14,FOOT+.04,R,FOOT+.0401,R,0,0,'oak') if 0 else None
box(-HX+.0,-.11,R+.945,R+.985,FOOT+.02,FOOT+.08,'oak',bev=.006,res=50); vboxes([(-HX+.0,-.13,R+.925,R+.945,FOOT+.038,FOOT+.062,'iron'),(-HX,-.13,R+.105,R+.13,FOOT+.038,FOOT+.062,'iron')]+[(x-.011,x+.011,R+(.10 if i%11 else 0),R+.94,FOOT+.039,FOOT+.061,'iron') for i,x in enumerate(np.linspace(-HX+.02,-.14,23))]); model('ladder_sectioned_01',(-2.3,R,2.0),.2,1.0,tris=1800,tex=256) if 0 else None
model('wooden_crate_01',(-2.45,R,1.95),.1,.7,tris=900,tex=256); model('metal_toolbox',(-2.45,R+.42,1.95),.3,1.0,tris=1200,tex=256) if 0 else None
import podyezd_flats
light.finish('podyezd',-2.47521,exposure=1.5,atlas=2048)
