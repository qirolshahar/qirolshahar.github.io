# Shop goods: packets, cans, bottles, bread and fruit in rows
from stuff import *
from kit import _tf
class Goods:
    """many small things as two shapes (flat-sided and round), with pictures from the sheets goods1/2 and labels"""
    def __init__(s,seed=1): s.r=random.Random(seed); s.V=[];s.F=[];s.U=[];s.M=[]; s.v=[];s.f=[];s.u=[];s.m=[]; [M(n,pic=ART+n+'.png',rough=r) for n,r in(('goods1',.42),('goods2',.42),('labels',.28))]; M('lid_s',col=(.62,.62,.62),rough=.3,metal=1); M('lid_r',col=(.55,.03,.03),rough=.35); M('lid_b',col=(.03,.12,.45),rough=.35); M('lid_w',col=(.8,.8,.8),rough=.4); M('drink_d',col=(.05,.018,.01),rough=.08); M('drink_o',col=(.75,.25,.03),rough=.08); M('drink_w',col=(.55,.68,.74),rough=.06); M('drink_g',col=(.12,.32,.06),rough=.08); M('milk',col=(.82,.82,.80),rough=.3)
    def box(s,p,rt,n,w,h,d,k,yaw=0):
        """p: middle of the front's foot; rt: to the right along the shelf (seen from the front), n: outwards"""
        rt,n=np.array(rt,float),np.array(n,float); c,q=math.cos(yaw),math.sin(yaw); rt,n=rt*c-n*q,n*c+rt*q; p=np.array(p,float); up=np.array([0,h,0]); sh='goods1' if k<12 else 'goods2'; k%=12; u0,v1=(k%4)/4+.004,1-(k//4)/3-.004; u1,v0=u0+.242,v1-.325; L,Rr=p-rt*w/2,p+rt*w/2; B=-n*d; o=len(s.V)
        s.V+=[tuple(_tf(q)) for q in(L,Rr,Rr+up,L+up, Rr,Rr+B,Rr+B+up,Rr+up, L+B,L,L+up,L+B+up, L+up,Rr+up,Rr+up+B,L+up+B)]; e=.02
        s.U+=[(u0,v0),(u1,v0),(u1,v1),(u0,v1), (u1-e,v0),(u1,v0),(u1,v1),(u1-e,v1), (u0,v0),(u0+e,v0),(u0+e,v1),(u0,v1), (u0,v1-.03),(u1,v1-.03),(u1,v1),(u0,v1)]
        s.F+=[tuple(range(o+4*i,o+4*i+4)) for i in range(4)]; s.M+=[sh]*4
    def turned(s,p,prof,mats,k=None,seg=10,yaw=None):
        """prof [(r,h)..]; mats per ring; a ring called 'labels' shows label k once round"""
        p=_tf(p); y0=s.r.random()*6.3 if yaw is None else yaw
        for i in range(len(prof)-1):
            o=len(s.v)
            for r,h in prof[i:i+2]:
                for j in range(seg+1): a=y0-j/seg*2*math.pi; s.v.append((p[0]+math.cos(a)*r,p[1]+h,p[2]+math.sin(a)*r)); t=(h-prof[i][1])/max(1e-6,prof[i+1][1]-prof[i][1]); s.u.append(((k%4)/4+.003+j/seg*.244,1-(k//4)/8-.122+t*.119) if mats[i]=='labels' else (.5,.5))
            for j in range(seg): s.f.append((o+j,o+j+1,o+seg+2+j,o+seg+1+j)); s.m.append(mats[i])
    def can(s,p,r,h,k,seg=10,back=False):
        if back: return s.turned(p,[(r,0),(r,h*.93),(.001,h*.97)],['labels','lid_s'],k,6)
        s.turned(p,[(r*.86,0),(r,h*.05),(r,h*.93),(r*.86,h),(.001,h*.985)],['lid_s','labels','lid_s','lid_s'],k,seg)
    def bott(s,p,r,h,k,fill='drink_d',cap='lid_r',seg=8,back=False):
        if back: return s.turned(p,[(r,h*.34),(r,h*.62),(r*.36,h*.90),(r*.36,h)],['labels',fill,cap],k,5)
        s.turned(p,[(r*.95,0),(r,h*.34),(r,h*.62),(r*.82,h*.74),(r*.36,h*.90)],[fill,'labels',fill,fill],k,seg); s.turned(p,[(r*.40,h*.90),(r*.40,h),(.001,h)],[cap,cap],None,6)
    def shelf(s,p0,rt,n,L,hmax,deep=.26,kinds=range(24),round_=.2,gap=.02,fill=.97,tins=range(16,24),talls=range(16)):
        """a stocked shelf: p0 its front left corner, L long; groups of two to four of a kind"""
        t=.02; rt,n,p0=[np.array(q,float) for q in(rt,n,p0)]; r=s.r; kinds=list(kinds)
        while t<L-.09:
            if r.random()<round_:
                c=r.randrange(2,5); tall=hmax>.27 and r.random()<(.6 if len(tins) else 1); k=r.choice(list(talls if tall else tins or talls)); ra=.036 if tall else r.choice([.034,.042]); h=r.uniform(.23,min(.30,hmax-.03)) if tall else r.uniform(.10,.135); fi,ca=r.choice([('drink_d','lid_r'),('drink_o','lid_b'),('drink_w','lid_b'),('drink_g','lid_w'),('milk','lid_b')]) if k<24 else [('drink_w','lid_b'),('milk','lid_r'),('drink_g','lid_w'),('drink_d','lid_w')][k%4]
                for i in range(c):
                    if t+2*ra>L: break
                    for row in range(1 if tall else 2):
                        if r.random()>fill: continue
                        q=p0+rt*(t+ra)-n*(ra+.012+row*2.1*ra)
                        s.bott(q,ra,h,k,fi,ca) if tall else [s.can(q+np.array([0,l*h*1.01,0]),ra,h,k,8,row>0) for l in range(2 if h*2<hmax-.03 and (i+row)%2==0 else 1)]
                    t+=2*ra+.004
            else:
                k=r.choice(kinds); w=r.uniform(.12,.23); h=min(w*r.uniform(1.25,1.6),hmax-.02); c=r.randrange(2,5); d=r.uniform(.6,1.)*deep
                for i in range(c):
                    if t+w>L: break
                    if r.random()<fill: s.box(p0+rt*(t+w/2)-n*(.012+r.uniform(0,.018)),rt,n,w*.985,h,d,k,r.uniform(-.035,.035))
                    t+=w+.003
            t+=gap*r.uniform(.4,1.4)
    def done(s,name='goods'):
        if s.V: obj(s.V,s.F,None,s.U,smooth=False,mats=s.M,name=name)
        if s.v: obj(s.v,s.f,None,s.u,smooth=True,sharp=35,mats=s.m,name=name+'_r')
def loaf(c,r,tilt=(0,0),yaw=0,seg=16):
    """the round bread of Samarkand"""
    M('non',pic=ART+'non.png',rough=.45); P=[(0,.018),(.25,.020),(.42,.026),(.58,.048),(.78,.060),(.93,.046),(1,.018),(.9,0)]; V=[];U=[];F=[]; m=Matrix.Rotation(tilt[0],3,'X')@Matrix.Rotation(tilt[1],3,'Z')@Matrix.Rotation(yaw,3,'Y')
    for q,h in P:
        for j in range(seg): a=j/seg*2*math.pi; v=m@Vector((math.cos(a)*q*r,h*r/.14,math.sin(a)*q*r)); V.append((c[0]+v.x,c[1]+v.y,c[2]+v.z)); U.append((.5+math.cos(a)*q*.49,.5+math.sin(a)*q*.49))
    for i in range(len(P)-1):
        for j in range(seg): k=(j+1)%seg; F.append((i*seg+j,i*seg+k,(i+1)*seg+k,(i+1)*seg+j))
    obj(V,F,'non',U,name='non')
FR=dict(apple=[('8e1420',.4),('b02a22',.4),('7a0f18',.35)],green=[('8fae2a',.4),('a4bf3c',.4)],orange=[('e0780e',.5),('d8690a',.5)],lemon=[('e8c21c',.45),('dcb414',.45)],pear=[('a8a83a',.45),('b8a040',.45)],tomato=[('c02014',.22),('a81a10',.22)],anor=[('9a1a24',.42),('7c1420',.4),('b04a34',.45)],potato=[('a88452',.85),('98764a',.85)],onion=[('b8743a',.45),('a8622c',.45)],plum=[('2c1634',.4),('3a1c44',.4)],aubergine=[('1c0a22',.18),('240e2a',.18)])
def heap(x0,x1,y,z0,z1,kind,r,rise=.0,layers=2,seed=0,seg=9,sq=1.0):
    """fruit heaped in a box; rise: how much higher the back lies"""
    g=random.Random(seed); C=FR[kind]; [M(f'fr_{kind}{i}',col=hexc(c),rough=q) for i,(c,q) in enumerate(C)]; V=[];F=[];mm=[]; 
    for l in range(layers):
        nx=max(1,int((x1-x0-l*r)/(2.02*r))); nz=max(1,int((z1-z0-l*r)/(1.9*r)))
        for i in range(nx):
            for j in range(nz):
                if l and g.random()<.12: continue
                k=r*g.uniform(.9,1.06); x=x0+(i+.5+(j%2)*.24*(1 if nx>1 else 0))*(x1-x0)/nx*.96; z=z0+(j+.5)*(z1-z0)/nz; yy=y+r+l*r*1.45+rise*(z1-z)/max(.01,(z1-z0))+g.uniform(-.006,.006); m=Matrix.Rotation(g.uniform(-.6,.6),3,'X')@Matrix.Rotation(g.uniform(-.6,.6),3,'Z'); o=len(V); N=6; mt=f'fr_{kind}{g.randrange(len(C))}'
                for a in range(N+1):
                    t=math.pi*a/N; rr,h=math.sin(t)*k+1e-4,math.cos(t)*k*sq*(1-.18*abs(math.cos(t))**6)
                    for q in range(seg): v=m@Vector((math.cos(q/seg*6.2832)*rr,h,math.sin(q/seg*6.2832)*rr)); V.append((x+v.x,yy+v.y,z+v.z))
                F+=[(o+a*seg+q,o+a*seg+(q+1)%seg,o+(a+1)*seg+(q+1)%seg,o+(a+1)*seg+q) for a in range(N) for q in range(seg)]; mm+=[mt]*(N*seg)
    obj(V,F,None,None,mats=mm,name='fruit')
def sign(c,w,row,n='z',h=None,t=.05,lit=1.2,dk=1.,both=False):
    """a lit board with row `row` of the sheet of signs"""
    h=h or w/8; M('signs',pic=ART+'signs.png',rough=.4,emit=(lit,lit,lit),dk=dk); yaw={'z':0,'x':math.pi/2,'Z':math.pi,'X':-math.pi/2}[n]
    with at(*c,yaw):
        box(-w/2-.012,w/2+.012,-h/2-.012,h/2+.012,-t,-.002,'black',bev=.003,res=30); v1=1-row/8; q=[(0,v1-.125),(1,v1-.125),(1,v1),(0,v1)]
        e=min(w,h*8.2)/2; P=[(-e,e,0,1)]+([(-w/2,-e,.004,.008),(e,w/2,.992,.996)] if w/2>e+.01 else [])   # the lettering keeps its proportions, the board goes on at its sides
        for a,b,u0,u1 in P:
            q=[(u0,v1-.125),(u1,v1-.125),(u1,v1),(u0,v1)]; obj([(a,-h/2,0),(b,-h/2,0),(b,h/2,0),(a,h/2,0)],[(0,1,2,3)],'signs',q,smooth=False)
            if both: obj([(-a,-h/2,-t-.002),(-b,-h/2,-t-.002),(-b,h/2,-t-.002),(-a,h/2,-t-.002)],[(0,1,2,3)],'signs',q,smooth=False)
