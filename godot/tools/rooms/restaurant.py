# The national restaurant "Samarqand" (interiors.gd add_eatery "restaurant")
import sys; sys.dont_write_bytecode=True
from goods import *; import light
common(); F,H=.122,4.52; PI=math.pi
D('floor','terrazzo_tiles','8d7c66',rough=.7) if 0 else T('floor','rectangular_parquet',rough=1.3,col=(.72,.66,.60)); D('wall','white_stucco','c9b48f',nor=.35); D('wall_r','white_stucco','7c3a28',nor=.35); D('dark','white_stucco','2a211b',nor=.3); T('walnut','walnut_veneer',rough=.8,col=(.80,.74,.70)); T('oak','oak_veneer_01',rough=.85,col=(.8,.74,.68)); D('marble','marble_01','4a4038',rough=.5); D('cloth','rough_linen','e6e0d3'); D('red_v','velour_velvet','7a1a1f'); D('seat','velour_velvet','274b5c')
M('skirt',col=(.16,.085,.045),rough=.45); M('sill',col=(.22,.12,.06),rough=.35); M('iron',col=(.03,.03,.032),rough=.42); A('koshin','koshin.png',.62,.16); A('ceil','ceil.png',1.29,.55); A('ikat1','ikat1.png',.62,.85); A('ikat2','ikat2.png',.62,.85); M('suz',pic=ART+'suzani.png',rough=1); M('rug1',pic=ART+'rug1.png',rough=1); M('rug2',pic=ART+'rug2.png',rough=1); M('plov',pic=ART+'plov.png',rough=.45); M('gold',col=(.72,.48,.18),rough=.28,metal=1); M('tea_l',col=(.30,.13,.02),rough=.06); M('tom',col=(.50,.04,.02),rough=.25); M('cuc',col=(.25,.42,.12),rough=.4); M('herb',col=(.05,.17,.03),rough=.6); M('napk',col=(.80,.78,.74),rough=.9); M('meat',col=(.16,.055,.025),rough=.45); M('glassw',col=(.85,.92,.93),rough=.02,glass=.10)
shopbox(F,H,'wall','wall_r','dark','floor','walnut',eye=(1.0,1.8,2.4))
# --- the painted ceiling: panels between dark beams
nx,nz=6,4; bx=[-SX+2*SX*i/nx for i in range(nx+1)]; bz=[-SZ+2*SZ*i/nz for i in range(nz+1)]
for i in range(nx):
    for j in range(nz):
        x0,x1,z0,z1=bx[i]+.13,bx[i+1]-.13,bz[j]+.13,bz[j+1]-.13; k=1.17; cx,cz=(x0+x1)/2,(z0+z1)/2
        for a in(-.5,.5):
            for b_ in(-1,0,1) if 0 else(-.5,.5): 
                c=(cx+a*k,H-.055,cz+b_*k); h=k/2-.012; obj([(c[0]-h,c[1],c[2]-h),(c[0]+h,c[1],c[2]-h),(c[0]+h,c[1],c[2]+h),(c[0]-h,c[1],c[2]+h)],[(0,1,2,3)],M('ceilp',pic=ART+'ceil.png',rough=.6),[(0,0),(1,0),(1,1),(0,1)],smooth=False)
        box(cx-k-.0,cx+k+.0,H-.05,H,cz-k,cz+k,'oak',skip='Yy',res=30)
for x in bx: box(x-.10,x+.10,H-.20,H,-SZ,SZ,'walnut',skip='YzZ',res=32,bev=.012)
for z in bz: box(-SX,SX,H-.19,H,z-.10,z+.10,'walnut',skip='YxX',res=32,bev=.012)
for x in bx[1:-1]:
    for z in bz[1:-1]: lathe((x,H-.26,z),[(.001,0),(.05,.012),(.085,.035),(.095,.06),(.12,.066)],'gold',14)
# --- tiled dado with a gold line, all round but the front
def dado(x0,x1,z0,z1,n):
    (box if n in'xX' or 1 else 0)(x0,x1,F,F+1.02,z0,z1,'koshin',skip='yY',res=46,bev=.0)
for s in(-1,1): box(s*SX,s*(SX-.018),F+.12,F+1.00,-SZ,SZ,'koshin',skip='zZyY'+('X' if s<0 else 'x'),res=52,bev=0); box(s*SX,s*(SX-.05),F+1.00,F+1.045,-SZ,SZ,'walnut',skip='zZ',res=30,bev=.006); box(s*(SX-.05),s*(SX-.054),F+1.012,F+1.03,-SZ,SZ,'gold',skip='zZ',res=10,bev=0)
# --- the counter: koshin front framed in carved walnut
cx,cz=-3.0,-4.6; y1=F+1.10; top=y1+.0125
box(cx-3.0,cx+3.0,F+.08,y1-.03,cz-.40,cz+.40,'walnut',skip='Yy',res=40); box(cx-2.97,cx+2.97,F,F+.08,cz-.37,cz+.37,'black',skip='Y'); box(cx-3.10,cx+3.10,y1-.03,y1+.012,cz-.50,cz+.50,'marble',res=62)
for i in range(6):
    x0=cx-3.0+i*1.0; box(x0+.07,x0+.93,F+.20,y1-.12,cz+.401,cz+.408,'koshin',skip='Z',res=52,bev=0)
    for a,b_,c,d in((x0+.0,x0+1.0,F+.09,F+.19),(x0,x0+1.0,y1-.12,y1-.03),(x0,x0+.07,F+.19,y1-.12),(x0+.93,x0+1.0,F+.19,y1-.12)): box(a,b_,c,d,cz+.40,cz+.43,'walnut',skip='Z',res=36,bev=.004)
    for a,b_,c,d in((x0+.07,x0+.93,F+.19,F+.20),(x0+.07,x0+.93,y1-.13,y1-.12),(x0+.07,x0+.08,F+.2,y1-.13),(x0+.92,x0+.93,F+.2,y1-.13)): box(a,b_,c,d,cz+.405,cz+.424,'gold',skip='Z',res=10,bev=.002)
vboxes([(cx-2.95,cx+2.95,y1-.042,y1-.034,cz+.44,cz+.455,'led')]); lamp((cx,y1-.05,cz+.462),5.8,.02,14,(1,.70,.38),(0,-1,.25),dk=.8)
# the back counter with drawers
box(cx-3.0,cx+3.0,F,F+.90,-5.80,-5.32,'walnut',skip='Z',res=36); box(cx-3.02,cx+3.02,F+.90,F+.935,-5.81,-5.28,'marble',res=50)
for i in range(8): x0=cx-3+i*.75; box(x0+.015,x0+.735,F+.12,F+.62,-5.32,-5.30,'walnut',bev=.004,skip='Z',res=36); box(x0+.015,x0+.735,F+.64,F+.88,-5.32,-5.30,'walnut',bev=.004,skip='Z',res=36); [ball((x0+.375,F+h,-5.29),.014,'gold',8) for h in(.76,.56)]
# a tall samovar: a brass urn on a square foot, a tap, two handles, a teapot on its crown
def samovar(c,s=1.0):
    with at(*c,0):
        q=lambda P:[(r*s,h*s) for r,h in P]; box(-.13*s,.13*s,0,.03*s,-.13*s,.13*s,'gold',bev=.006); [ball((a*s,.0+.012*s,b_*s),.022*s,'gold',8) for a in(-.12,.12) for b_ in(-.12,.12)]
        lathe((0,0,0),q([(.10,.03),(.055,.06),(.050,.09),(.09,.13),(.16,.20),(.185,.30),(.178,.40),(.150,.48),(.155,.50),(.120,.515),(.085,.53),(.065,.58),(.085,.60),(.085,.615),(.03,.62),(.001,.62)]),'gold',28); [tube([(k*.17*s,.40*s,0),(k*.24*s,.43*s,0),(k*.25*s,.36*s,0),(k*.18*s,.30*s,0)],.011*s,'gold',7,smoothpath=2) for k in(-1,1)]; tube([(0,.20*s,.15*s),(0,.20*s,.24*s),(0,.165*s,.245*s)],[.014*s,.012*s,.009*s],'gold',8); tube([(-.03*s,.235*s,.215*s),(.03*s,.235*s,.215*s)],.006*s,'gold',6)
    teapot((c[0],c[1]+.617*s,c[2]),.5,.85*s)
samovar((cx-2.1,top,cz+.0),1.15)
for i in range(5): paxbowl((cx-1.66+i*.13,top,cz+.16+.03*(i%2)))
[teapot((cx-1.55+i*.29,top,cz-.18),.4+i,1.) for i in range(3)]
M('non',pic=ART+'non.png',rough=.45); box(cx-.35,cx+1.05,top,top+.02,cz-.26,cz+.24,'oak',bev=.006,res=40); [loaf((cx-.12+i*.31,top+.021+.05*l,cz-.02+.04*(i%2)),.15,yaw=i*2.+l) for i in range(4) for l in range(2 if i!=2 else 3)]
# a dome of glass over sweets, a till screen, a bell
for i in range(2): X0=cx+1.45+i*.44; lathe((X0,top,cz+.05),[(.10,0),(.05,.015),(.03,.07),(.15,.085),(.16,.095),(.001,.098)],'porcelain',22); lathe((X0,top+.099,cz+.05),[(.145,0),(.145,.10),(.10,.17),(.02,.195),(.018,.22),(.001,.222)],'glassw',22); [ball((X0+.055*math.cos(a)*(k>0),top+.118+.028*(k>1),cz+.05+.055*math.sin(a)*(k>0)),.022,['meat','gold','cloth'][k%3],8,.8) for k,a in enumerate(np.linspace(0,12,9))]
monitor((cx+2.6,top,cz-.10),PI,.34,.24,'scr_work',2.0,1.); rbox((cx+2.35,top,cz+.22),.08,.045,.15,'iron',r=.012)
# --- the wall behind: three arched niches with shelves of porcelain, the menus between brass lamps
for i in range(3):
    x0=cx-2.85+i*1.95; x1=x0+1.80; ym=F+1.12; yt=F+2.62; r=(x1-x0)/2; xc=(x0+x1)/2; zb=-SZ; n=14
    arch=[(x0,ym),(x0,yt)]+[(xc-math.cos(a)*r,yt+math.sin(a)*r*.52+(.06*math.sin(a)**8)) for a in np.linspace(0,PI,n)][1:-1]+[(x1,yt),(x1,ym)]
    # the arch's frame: a walnut band with a gold bead, standing 24 cm off the wall
    for (ax,ay),(bx_,by_) in zip(arch[:-1],arch[1:]):
        d=np.array([bx_-ax,by_-ay]); L=np.hypot(*d); nn=np.array([-d[1],d[0]])/L*-1; w=.055
        P=[(ax,ay),(bx_,by_),(bx_-nn[0]*-w,by_-nn[1]*-w),(ax-nn[0]*-w,ay-nn[1]*-w)]; q=[(0,0),(L/1.2,0),(L/1.2,.05),(0,.05)]
        obj([(p[0],p[1],zb+.25) for p in P]+[(ax,ay,zb),(bx_,by_,zb),(bx_,by_,zb+.25),(ax,ay,zb+.25)]+[(P[3][0],P[3][1],zb+.25),(P[2][0],P[2][1],zb+.25),(P[2][0],P[2][1],zb),(P[3][0],P[3][1],zb)],[(0,1,2,3),(4,5,6,7),(8,9,10,11)],None,q*3,smooth=False,mats=['walnut']*3)
    tube([(p[0],p[1],zb+.252) for p in arch],.007,'gold',6); box(x0-.05,x1+.05,ym-.05,ym,zb,zb+.27,'walnut',skip='Z',res=40)
    poly_=[(x0,yt)]+[(p[0],p[1]) for p in arch[2:-2]]+[(x1,yt)]; g_=[(p[0],ym+(p[1]-ym)*k/12) for k in range(13) for p in poly_]; w_=len(poly_); obj([(p[0],p[1],zb+.004) for p in g_],[(k*w_+i,k*w_+i+1,(k+1)*w_+i+1,(k+1)*w_+i) for k in range(12) for i in range(w_-1)],'koshin',[(p[0]/.62,p[1]/.62) for p in g_],smooth=False)
    for lv in range(3):
        y=ym+.0+lv*.52; w=0 if lv<3 else .1
        if lv: box(x0+.02,x1-.02,y-.016,y+.016,zb+.006,zb+.235,'walnut',skip='Z',res=40,bev=.004)
        yy=y+.0165 if lv else y+.001; vboxes([(x0+.06,x1-.06,y+.49 if lv<2 else y+.50,y+.497 if lv<2 else y+.507,zb+.20,zb+.212,'led')]) if lv<2 else None; lamp((xc,(y+.485) if lv<2 else yt+.36,zb+.20),(x1-x0)*(.9 if lv<2 else .5),.02,4.6,(1,.76,.46),(0,-1,-.35),dk=.7)
        rr=random.Random(i*7+lv); x=x0+.14
        while x<x1-.12:
            k=rr.randrange(5); z=zb+.12
            if k==0: teapot((x+.05,yy,z),rr.uniform(-.6,.6),.95); x+=.30
            elif k==1: M('paxta',pic=ART+'paxta.png',rough=.12); R=.145; 
            if k==1:
                # a big plate leaning on the wall
                a=.24; V=[];U=[]; m_=22
                for q_,h_ in((0,.004),(.6,.006),(1,.03)):
                    for t_ in range(m_): t=t_/m_*2*PI; v=Vector((math.cos(t)*q_*R,math.sin(t)*q_*R,h_)); v=Matrix.Rotation(-a,3,'X')@v; V.append((x+R*.8+v.x,yy+R*math.cos(a)+v.y,zb+.055+v.z)); U.append((.5+.495*q_*math.cos(t),.5+.495*q_*math.sin(t)))
                obj(V,[(K*m_+t_,(K+1)*m_+t_,(K+1)*m_+(t_+1)%m_,K*m_+(t_+1)%m_) for K in range(2) for t_ in range(m_)],'paxta',U,name='pl'); x+=.36
            elif k==2: [paxbowl((x+.0+q_*.13,yy+l_*.022,z)) for q_ in range(2) for l_ in range(3)]; x+=.32
            elif k==3: model(['brass_vase_01','brass_pot_02','brass_goblets','brass_vase_03'][rr.randrange(4)],(x+.08,yy,z),rr.random()*6,.62,tris=1000,tex=128); x+=.30
            elif k==4: model('ceramic_vase_01',(x+.08,yy,z),rr.random()*6,.62,tris=800,tex=128); x+=.28
for i,x in enumerate((cx-.9*0-1.95+0.0,)): pass

with at(cx,F+3.66,-SZ+.03): M('signr',pic=ART+'samarqand.png',rough=.5,emit=(1.1,)*3,dk=1.); box(-1.55,1.55,-.30,.30,-.03,.02,'walnut',skip='Z',res=40,bev=.01); obj([(-1.44,-.22,.0215),(1.44,-.22,.0215),(1.44,.22,.0215),(-1.44,.22,.0215)],[(0,1,2,3)],'signr',[(0,0),(1,0),(1,1),(0,1)],smooth=False); [box(a,b_,c,d,.02,.026,'gold',skip='Z',bev=.002) for a,b_,c,d in((-1.46,1.46,.22,.235),(-1.46,1.46,-.235,-.22),(-1.46,-1.445,-.22,.22),(1.445,1.46,-.22,.22))]
# --- the dining tables: white cloths, an ikat runner, plov in a blue dish, tea and bread
def dtable(t,k):
    with at(*t,0):
        W_,D_,h=2.0,.9,.755; [box(sx*(W_/2-.14)-.035,sx*(W_/2-.14)+.035,0,h-.02,sz*(D_/2-.12)-.035,sz*(D_/2-.12)+.035,'walnut',bev=.004,res=25) for sx in(-1,1) for sz in(-1,1)]; box(-W_/2,W_/2,h-.03,h-.004,-D_/2,D_/2,'walnut',res=20)
        def cl(u,v,q=0):   # the cloth over the edge, in soft folds
            pass
        rr=random.Random(k); per=[(-1.012,-.462),(1.012,-.462),(1.012,.462),(-1.012,.462)]; pts=[]
        for (a,b_),(c,d) in zip(per,per[1:]+per[:1]):
            n_=int(math.hypot(c-a,d-b_)/.075); pts+=[(a+(c-a)*i/n_,b_+(d-b_)*i/n_,i/n_) for i in range(n_)]
        n_=len(pts); V=[];U=[]; ln=[0]
        for i in range(n_): ln.append(ln[-1]+math.hypot(pts[(i+1)%n_][0]-pts[i][0],pts[(i+1)%n_][1]-pts[i][1]))
        ph=rr.random()*6; dirs=[]
        for i in range(n_+1):
            x,z,f_=pts[i%n_]; s_=ln[i]; cor=min(f_,1-f_)*3; nx_=(x/1.012 if abs(x)>1.0 else 0); nz_=(z/.462 if abs(z)>.45 else 0); 
            for q,y in enumerate((h+.004,h-.012,h-.10,h-.20,h-.29)): g=(0,.006,.012,.026,.040)[q]*(1+.8*math.sin(s_*17+ph+.8*math.sin(s_*5)))*.7+(0,.004,.008,.012,.014)[q]; V.append((x+nx_*g,y-(.012*math.sin(s_*9+ph) if q==4 else 0)-(.05 if q==4 and f_==0 else 0),z+nz_*g)); U.append((s_/.6,y/.6))
        obj(V,[(i*5+q,i*5+q+1,(i+1)*5+q+1,(i+1)*5+q) for i in range(n_) for q in range(4)],'cloth',U,sharp=80); rect((-1.012,h+.004,.462),(2.024,0,0),(0,0,-.924),'cloth',64)
        y=h+.0045; box(-1.0,1.0,y,y+.003,-.17,.17,'ikat1' if k%2 else 'ikat2',bev=0,skip='y',res=60); [obj([(s*1.0,y+.003,-.17),(s*1.0,y+.003,.17),(s*1.026,h-.22,.17),(s*1.026,h-.22,-.17)],[(0,1,2,3) if s<0 else (3,2,1,0)],'ikat1' if k%2 else 'ikat2',[(0,0),(.55,0),(.55,.36),(0,.36)],smooth=False) for s in(-1,1)]
        y+=.0035
        if k!=2:   # a lagan of plov
            lathe((-.02,y,0),[(.11,0),(.12,.006),(.225,.035),(.235,.040),(.228,.042),(.12,.014),(.001,.012)],'porcelain',30); n2=26; V=[];U=[]
            for q,hh in((0,.105),(.35,.092),(.7,.060),(1,.028)):
                for t_ in range(n2): a=t_/n2*2*PI; w_=1+.05*math.sin(3*a+k); V.append((-.02+math.cos(a)*q*.195*w_,y+hh*(1+.06*math.sin(5*a+q*7)*(q>0)),math.sin(a)*q*.195*w_)); U.append((.5+.48*q*math.cos(a),.5+.48*q*math.sin(a)))
            obj(V,[(K*n2+t_,(K)*n2+(t_+1)%n2,(K+1)*n2+(t_+1)%n2,(K+1)*n2+t_) for K in range(3) for t_ in range(n2)],'plov',U,name='pl',rec=1) if 0 else obj(V,[(K*n2+(t_+1)%n2,K*n2+t_,(K+1)*n2+t_,(K+1)*n2+(t_+1)%n2) for K in range(3) for t_ in range(n2)][::1],'plov',U,name='pl')
        loaf((-.55,y,.02),.135,yaw=k); loaf((-.55,y+.045,.03),.13,(.05,.03),k+1.) if k%2 else None; teapot((.50,y,.04),.6+k,1.0)
        for sx in(-.5,.5):
            for sz in(-1,1):
                plate((sx,y,sz*.31),.125); paxbowl((sx+.20*(1 if sz>0 else -1),y,sz*.255)); lathe((sx+.20*(1 if sz>0 else -1),y,sz*.255),[(.052,.040),(.001,.0405)],'tea_l',14)
                [rbox((sx+(.155 if q else -.155)*1.0,y,sz*.315),.014 if q else .018,.004,.19,'steel',r=.002,n=1) for q in range(2)] ; rbox((sx-.20*(1 if sz>0 else -1),y,sz*.33),.09,.006,.15,'napk',r=.003,n=1,yaw=.1)
        lathe((.24,y,-.02),[(.05,0),(.055,.005),(.095,.035),(.098,.038),(.05,.012),(.001,.010)],'porcelain',20)
        for q in range(15): a=q*2.4; r_=.012+.016*math.sqrt(q)*1.15; lathe((.24+math.cos(a)*r_,y+.022+.003*(q%3),-.02+math.sin(a)*r_),[(.018,0),(.018,.005),(.001,.0055)],['tom','cuc','tom','herb'][q%4],8)
        for sx in(-.5,.5):
            for sz in(-1,1): model('dining_chair_02',(sx,0,sz*(.75+.02*((k+int(sx*2))%2))),(0 if sz<0 else PI)+.05*math.sin(k*3+sx*4+sz),1.0,tris=1500,tex=512)
for k,t in enumerate(((-1.5,F,.2),(-1.5,F,3.2),(2.7,F,.2),(2.7,F,3.2))): dtable(t,k)
# --- the tapchan: a carved platform with a rail, quilts, bolsters and a low table
with at(5.4,F,-3.2):
    W_,D_=3.6,2.6; box(-W_/2,W_/2,.36,.46,-D_/2,D_/2,'walnut',res=46,bev=.01); box(-W_/2+.05,W_/2-.05,.05,.36,-D_/2+.05,D_/2-.05,'walnut',skip='Yy',res=30)
    for x in np.linspace(-W_/2+.04,W_/2-.04,5): lathe((x,.0,D_/2-.04),[(.045,0),(.05,.05),(.03,.08),(.05,.18),(.032,.28),(.045,.36)],'walnut',12)
    def rail(a,c,n_):
        a,c=np.array(a),np.array(c); L=np.linalg.norm(c-a); d=(c-a)/L; [lathe((p[0],.46,p[1]),[(.032,0),(.034,.05),(.022,.09),(.034,.20),(.022,.31),(.030,.35),(.038,.40),(.030,.44),(.001,.47)],'walnut',10) for p in(a+(c-a)*i/n_ for i in range(n_+1))]; tube([(a[0],.80,a[1]),(c[0],.80,c[1])],.018,'walnut',8); tube([(a[0],.56,a[1]),(c[0],.56,c[1])],.014,'walnut',8)
        m_=int(L/.105); [lathe(((a+(c-a)*i/m_)[0],.565,(a+(c-a)*i/m_)[1]),[(.009,0),(.015,.06),(.008,.115),(.015,.17),(.009,.23)],'walnut',7) for i in range(1,m_)]
    rail((-W_/2+.05,-D_/2+.05),(W_/2-.05,-D_/2+.05),3); rail((W_/2-.05,-D_/2+.05),(W_/2-.05,D_/2-.05),2); rail((-W_/2+.05,-D_/2+.05),(-W_/2+.05,D_/2-.95),1)
    rect((-W_/2+.10,.462,D_/2-.10),(W_-.20,0,0),(0,0,-D_+.20),'rug1',60,uv=[[0,0],[1,0],[1,1],[0,1]])
    for i in range(4): rbox((-1.18+i*.79,.463,-D_/2+.42),.77,.075,.56,['ikat1','red_v','ikat2','seat'][i],r=.03,n=4,bulge=.012)
    rbox((W_/2-.42,.463,.28),.56,.075,1.55,'ikat2',r=.03,n=4,bulge=.012); 
    for i in range(5): cushion((-1.42+i*.70,.76,-D_/2+.17),.60,.36,.16,['red_v','ikat2','seat','ikat1','red_v'][i],0,-.22,0,seed=i)
    [cushion((W_/2-.17,.76,-.25+i*.72),.60,.36,.16,['seat','ikat1'][i],-PI/2,-.22,0,seed=9+i) for i in range(2)]
    box(-.72,.72,.74,.775,-.48,.46,'walnut',res=55,bev=.006); [lathe((sx*.62,.463,sz*.38),[(.035,0),(.025,.05),(.036,.14),(.022,.21),(.035,.28)],'walnut',10) for sx in(-1,1) for sz in(-1,1)]; box(-.66,.66,.775,.778,-.20,.20,'ikat1',skip='y',bev=0,res=60)
    y=.779; teapot((-.22,y,.05),2.2,1.05); [paxbowl((-.42+.3*i,y,-.30+.03*(i%2))) for i in range(4)]; loaf((.28,y,.0),.14,yaw=1.); loaf((.30,y+.045,.01),.13,(.04,-.05),2.); lathe((.05,y,.30),[(.06,0),(.065,.006),(.12,.05),(.115,.05),(.001,.012)],'porcelain',20); [ball((.05+.05*math.cos(q*1.3)*(q>0),y+.045+.02*(q%2),.30+.05*math.sin(q*1.3)*(q>0)),.028,'meat' if q%3 else 'gold',8) for q in range(6)]
[(rect((SX-.008,1.55+.0,-3.2+.0 +.95),(0,0,-1.9),(0,1.75,0),'suz',60,uv=[[0,0],[1,0],[1,1],[0,1]])) if 0 else None]
with at(5.4,F,-SZ): box(-1.28,1.28,1.28,3.10,.0,.012,'dark',skip='Z',bev=.003,res=20); rect((-1.25,1.31,.0135),(2.5,0,0),(0,1.76,0),'suz',80,uv=[[0,0],[1,0],[1,1],[0,1]]); tube([(-1.38,3.13,.03),(1.38,3.13,.03)],.018,'walnut',10); [ball((q,3.13,.03),.032,'gold',10) for q in(-1.4,1.4)]
board((1.35,F+2.25,-SZ),1.30,1.30,'menu_r','z','walnut')
# --- hanging brass lanterns, plants, door mat, rugs
def lantern(x,z,y,s=1.0,p=24):
    tube([(x,y+.46*s,z),(x,H-.2,z)],.006,'gold',6); lathe((x,y,z),[(.001,0),(.02*s,.0),(.05*s,.03*s),(.12*s,.05*s),(.13*s,.06*s)],'gold',16); n=8; pr=[(.13,.06),(.185,.16),(.185,.24),(.12,.36),(.06,.41),(.05,.44),(.02,.47)]
    for i in range(n): a=i/n*2*PI; tube([(x+math.cos(a)*r*s,y+h*s,z+math.sin(a)*r*s) for r,h in pr],.006*s,'gold',5)
    for r,h in pr[1:4]: tube([(x+math.cos(i/16*2*PI)*r*s,y+h*s,z+math.sin(i/16*2*PI)*r*s) for i in range(17)],.005*s,'gold',5)
    lathe((x,y,z),[(.125*s,.065*s),(.178*s,.16*s),(.178*s,.24*s),(.115*s,.355*s)],M('amber',col=(.95,.62,.25),emit=(2.6,1.35,.42),dk=1.),16); lathe((x,y,z),[(.115*s,.355*s),(.06*s,.41*s),(.05*s,.44*s),(.02*s,.47*s),(.001,.47*s)],'gold',16); lamp((x,y-.01,z),.20*s,.20*s,p*.7,(1,.68,.34),spread=165,dk=1.); lamp((x,y+.5*s,z),.14*s,.14*s,p*.2,(1,.68,.34),(0,1,0),spread=165,dk=1.)
for x,z in((-1.5,.2),(-1.5,3.2),(2.7,.2),(2.7,3.2)): lantern(x,z,2.35,1.15)
lantern(5.4,-3.2,2.55,1.45,34); lantern(-5.7,.2,2.75,1.0,16); lantern(-5.7,3.2,2.75,1.0,16)
for s in(-1,1): model('potted_plant_01',(s*7.2,F,5.3),s*2,1.25,tris=5000,tex=512)
rect((-6.95,F+.004,4.4),(2.0,0,0),(0,0,-3.6),'rug2',70,uv=[[0,0],[0,1],[1,1],[1,0]]) if 0 else None
box(-1.35,1.35,F,F+.012,4.75,5.60,'red_v',bev=.003,skip='Y'); 
# a carved chest and a tall brass jug on the left wall, suzani above between the windows
with at(-SX+.30,F,-3.0): box(-.24,.28,.10,.72,-.75,.75,'walnut',res=40,bev=.012); box(-.26,.31,.72,.78,-.78,.78,'walnut',res=40,bev=.012); [box(.28,.292,.18,.64,z0,z0+.62,'koshin',skip='X',bev=0,res=50) for z0 in(-.69,.07)]; [box(-.2,.24,0,.10,z-.06,z+.06,'walnut') for z in(-.6,.6)]; model('brass_pot_01',(0,.78,-.42),.4,.9,tris=1500,tex=256); model('brass_vase_01',(0,.78,.10),.4,1.0,tris=1200,tex=256); model('jug_01',(.02,.78,.48),1.,.95,tris=1000,tex=256)
spots([(-5.6,-2.55),(-3.3,-2.55),(-.7,-2.55),(1.35,-4.6),(3.6,-1.45),(7.0,-1.45),(6.5,1.6),(-6.6,4.4)],H-.21,13,(1,.76,.50),dk=.8)
light.finish('restaurant',-.01021,exposure=1.6,atlas=2048)
