# zone.py OUT : the ground, the roadside and the far things of the crash zone. One stretch of 960 m that repeats along the road
import sys,os,numpy as np
sys.path.insert(0,os.path.dirname(__file__)); from kit import Kit
from scipy.spatial import cKDTree
OUT=sys.argv[1]; P=960.0; rng=np.random.default_rng(7)
# ---------------------------------------------------------------- the lie of the land; everything repeats after 960 m
def waves(seed,lx,lz,oct_=4):
    r=np.random.default_rng(seed); T=[]
    for o in range(oct_):
        for _ in range(7): kx=np.round(P/lx*2**o*r.uniform(.4,1.3)*r.choice([-1,1])); T.append((2*np.pi*kx/P,2*np.pi/lz*2**o*r.uniform(-1.2,1.2),r.uniform(0,6.283),.55**o))
    A=np.sqrt(sum(t[3]**2 for t in T)/2); return lambda x,z: sum(a*np.sin(kx*x+kz*z+p) for kx,kz,p,a in T)/A
w1=waves(1,330,300,3); w2=waves(2,90,80,3); w3=waves(3,22,20,2); w4=waves(4,260,240,2)
sm=lambda a,b,v: (lambda t: t*t*(3-2*t))(np.clip((v-a)/(b-a),0,1))
def height(x,z):
    x,z=np.broadcast_arrays(np.asarray(x,float),np.asarray(z,float)); o=np.abs(z); R=z>0
    d=np.where(R,z-15,-31.8-z)                                 # metres from the edge of the motorway
    hill=np.where(R,(10+8*w1(x,z))*sm(6,95,d)+(20+14*w4(x,z))*sm(80,330,d)+26*sm(260,560,d),(3+2.2*w1(x,z))*sm(10,120,d)+(6+5*w4(x,z))*sm(150,380,d)+30*sm(330,560,d))
    h=hill+w2(x,z)*(.25+1.5*sm(20,140,d))*sm(2,30,d)+w3(x,z)*.12*sm(1,8,d)-.45*sm(0,2.5,d)*(1-sm(4,9,d)); return np.where(d<0,-.03,h)
RC=[5.9,8,10.2,11.6,13,14.4,15.6,17,18.6,20.6,23,26,29.5,34,39.5,46,54,63,74,87,102,120,140,163,190,222,260,305,360,425,500,600]; LC=[-5.9,-8,-10.2,-11.4,-12.6,-13.8]; LO=[-31.4,-32.4,-33.8,-35.4,-37.4,-40,-43,-47,-52,-58,-65,-74,-85,-98,-114,-133,-155,-182,-214,-252,-298,-352,-416,-492,-600]
NX=192; X=np.linspace(0,P,NX+1)
def sheet(cols,v0,v1,rev):
    Z=np.array(cols,float); q=np.stack([np.stack([X,height(X,z),0*X+z],1) for z in Z],0); v=np.linspace(v0,v1,len(Z)); uv=np.stack([np.broadcast_to(X/P,(len(Z),NX+1)),np.broadcast_to(v[:,None],(len(Z),NX+1))],-1); return q,uv
# ---------------------------------------------------------------- things
K=Kit(); FAR=Kit(); ph=lambda x,z: float(height(x,z))
# the median: a low concrete wall with planting behind it, seen from the driver's left
NJ=[(-.30,0),(-.30,.08),(-.16,.28),(-.10,.82),(.10,.82),(.16,.28),(.30,.08),(.30,0)]
K.sweep('concrete',NJ,0,P,5,-13.7,0,(.86,.84,.80))
# the other carriageway: the same road
for a,b in((0,P),): 
    n=240; zz=np.array([-13.4,-16,-19,-22,-25,-28,-31.6]); xx=np.linspace(0,P,n+1); q=np.stack([np.stack([xx,0*xx-.005,0*xx+z],1) for z in zz],0); uv=np.stack([np.broadcast_to((zz[:,None]+22.5+10.24)/20.48,(len(zz),n+1)),np.broadcast_to(xx[None]/40.96,(len(zz),n+1))],-1); K.grid('road',q,(1,1,1),uv,flip=False)
# W-beam rails
WB=[(-.02,.42),(.05,.47),(.05,.54),(-.02,.59),(.05,.64),(.05,.71),(-.02,.76)]
for z,m in((-31.9,1),):
    K.sweep('steel:m',WB,0,P,4,z,0,(.80,.82,.84),mirror=m); K.sweep('steel:m',[(b[0],b[1]) for b in WB[::-1]],0,P,8,z,0,(.62,.64,.66),mirror=m)
    for x in np.arange(2,P,4.0): K.box('steel:n',(x,.36,z-m*.10),(.09,.80,.14),C=(.66,.67,.68),skip='b')
# tall lamps in the median, one arm out over each road in turn
for i,x in enumerate(np.arange(24,P,48.0)):
    s=1 if i%2==0 else -1; H=11.2; g=np.linspace(0,1,8); arm=np.stack([0*g+x,H-1.1+1.35*np.sin(g*1.45),-12.8+s*4.4*g],1); K.tube('steel:m',[(x,0,-12.8),(x,4,-12.8),(x,8,-12.8),(x,H-1.1,-12.8)],[.13,.115,.10,.085],7,(.74,.76,.78)); K.tube('steel:m',arm,np.linspace(.075,.045,8),6,(.74,.76,.78)); K.box('steel:m',arm[-1]+[0,.0,s*.34],(.26,.12,.78),C=(.60,.61,.62)); K.tube('concrete:m',[(x,0,-12.8),(x,.55,-12.8)],.30,8,(.8,.78,.75),True)
# signs beyond the right-hand rail
def board(x,z,w,h,row,y0=2.3):
    y=ph(x,z)
    for dz in(-w*.32,w*.32): K.box('steel:m',(x+.09,y+(y0+h)/2-.2,z+dz),(.11,y0+h+.4,.11),C=(.62,.63,.64),skip='b')
    K.quad('signs',(x,y+y0,z-w/2),(x,y+y0,z+w/2),(x,y+y0+h,z+w/2),(x,y+y0+h,z-w/2),step=1.5,uv=(0,1-row*.25-.004,1,1-row*.25-.246)); K.box('steel:m',(x+.03,y+y0+h/2,z),(.05,h,w),C=(.5,.51,.52),skip='l')
board(150,15.8,5.6,2.8,0); board(430,15.8,5.6,2.8,1); board(700,15.8,5.6,2.8,2); board(890,15.4,2.6,2.6*.5,3,2.4)
# oil pumps
def pump(x,z,yaw,a,C):
    y=ph(x,z); c,s=np.cos(yaw),np.sin(yaw); w=lambda u,h,v: (x+u*c+v*s,y+h,z-u*s+v*c)
    K.box('concrete',w(.4,.10,0),(9.4,.6,2.6),yaw,(.86,.82,.74)); 
    for v in(-.75,.75): K.tube('paint',[w(-1.5,.3,v),w(0,5.6,v*.35)],.13,6,C); K.tube('paint',[w(1.5,.3,v),w(0,5.6,v*.35)],.13,6,C); K.tube('paint',[w(-.85,2.4,v*.80),w(.85,2.4,v*.80)],.08,5,C)
    ca,sa=np.cos(a),np.sin(a); b=lambda u,h: w(u*ca-h*sa,5.75+u*sa+h*ca,0); K.box('paint',b(-.2,.12),(8.4,.62,.36),yaw,C,pitch=a); 
    for h0,h1,u0,u1 in((-1.15,-.55,4.0,4.55),(-.55,.35,4.0,4.85),(.35,1.10,4.0,4.6)): K.box('paint',b((u0+u1)/2,(h0+h1)/2),(u1-u0,h1-h0,.44),yaw,tuple(np.array(C)*.92),pitch=a)
    K.tube('steel',[b(4.7,-1.0),(b(4.7,0)[0],y+.6,b(4.7,0)[2])],.035,5,(.45,.45,.45)); K.box('paint',w(-3.4,1.25,0),(1.9,1.9,1.3),yaw,(.30,.32,.33)); an=2.2
    for v in(-.95,.95): p=w(-3.4,1.7,v); q=b(-4.0,0); q=(q[0]+v*s*.7,q[1],q[2]+v*c*.7); K.tube('paint',[p,q],.10,5,C); K.box('paint',(p[0]-.8*c,p[1]-.5,p[2]+.8*s),(2.1,1.1,.30),yaw,(.55,.16,.10),pitch=.6)
    K.tube('steel',[w(4.7,.2,0),w(4.7,1.5,0)],.16,6,(.5,.5,.48),True)
for x,z,yw,a,C in((96,-62,.3,.22,(.36,.25,.18)),(262,-78,-.4,-.18,(.34,.30,.24)),(348,-58,.1,.05,(.38,.22,.15)),(610,-70,.9,.25,(.30,.30,.28)),(742,-92,-.2,-.24,(.38,.26,.18)),(520,58,2.7,.1,(.36,.25,.18))): pump(x,z,yw,a,C)
# a pipeline on trestles
zp=-43.5
for k,(dy,r,C) in enumerate(((3.05,.30,(.70,.66,.58)),(3.0,.17,(.52,.30,.20)),(2.98,.12,(.62,.63,.64)))): n=81; xx=np.linspace(0,P,n); K.tube('paint',np.stack([xx,0*xx+dy+r,0*xx+zp-.55+k*.62],1),r,8 if k==0 else 6,C)
for x in np.arange(6,P,12.0):
    y=ph(x,zp)
    for dz in(-.85,.95): K.box('steel:m',(x,(y+2.9)/2-.1,zp+dz),(.16,2.9-y+.3,.16),C=(.50,.36,.28),skip='b')
    K.box('steel:m',(x,2.9,zp+.05),(.18,.20,2.3),C=(.50,.36,.28)); 
# pylons with their wires over the right-hand hills
top=[]
for x in np.arange(120,P,240.0):
    z=92+10*np.sin(x); y=ph(x,z); H=31; legs=[(a,b) for a in(-1,1) for b in(-1,1)]; W=lambda h: 2.7*max(1-h/H,0)**1.15+.34
    for a,b in legs: hs=np.linspace(0,H,7); K.tube('steel',[(x+a*W(h),y+h-.3*(h==0),z+b*W(h)) for h in hs],.10,4,(.58,.60,.62))
    hs=np.linspace(0,H,10)
    for h0,h1 in zip(hs[:-1],hs[1:]):
        for sd in range(4): a0,b0=[(-1,-1),(1,-1),(1,1),(-1,1)][sd]; a1,b1=[(-1,-1),(1,-1),(1,1),(-1,1)][(sd+1)%4]; K.tube('steel',[(x+a0*W(h0),y+h0,z+b0*W(h0)),(x+a1*W(h1),y+h1,z+b1*W(h1))],.045,3,(.58,.60,.62))
    for h,L in((20,5.6),(25,4.6),(29.5,3.6)):
        for s in(-1,1): K.tube('steel',[(x,y+h+.5,z),(x,y+h,z+s*L)],.08,4,(.58,.60,.62)); K.tube('steel',[(x,y+h-.6,z),(x,y+h,z+s*L)],.06,4,(.58,.60,.62)); K.tube('paint',[(x,y+h,z+s*L),(x,y+h-1.5,z+s*L)],.09,5,(.36,.22,.16))
    top.append((x,y,z))
for i,(x,y,z) in enumerate(top):
    x2,y2,z2=top[(i+1)%len(top)]; x2+=P if i==len(top)-1 else 0; g=np.linspace(0,1,11); sag=np.sin(g*np.pi)*5.5
    for h,L in((20,5.6),(25,4.6),(29.5,3.6)):
        for s in(-1,1): q=np.stack([x+(x2-x)*g,y+h-1.5+(y2-y)*g-sag,z+(z2-z)*g+s*L],1); K.tube('wire',q,.028,3,(.10,.10,.11))
# a water tower
def tower(x,z,H,r):
    y=ph(x,z); prof=[(0.02,H-1.6),(r*.5,H-1.2),(r*.88,H-.2),(r,H+1.2),(r,H+5.2),(r*.96,H+5.5),(r*.5,H+6.8),(.02,H+7.4)]; g=np.linspace(0,2*np.pi,25); q=np.array([[(x+a*np.cos(t),y+b,z+a*np.sin(t)) for t in g] for a,b in prof]); K.grid('paint',q,(.86,.86,.82))
    for t in np.arange(6)*np.pi/3: K.tube('paint',[(x+r*1.12*np.cos(t),y-.3,z+r*1.12*np.sin(t)),(x+r*.86*np.cos(t),y+H+.4,z+r*.86*np.sin(t))],.16,6,(.80,.80,.76))
    for h in(H*.33,H*.66): K.tube('steel',[(x+r*1.03*np.cos(t),y+h,z+r*1.03*np.sin(t)) for t in np.arange(7)*np.pi/3],.07,4,(.7,.7,.68))
    K.tube('paint',[(x,y,z),(x,y+H-1.3,z)],.42,8,(.80,.80,.76))
tower(205,-128,20,4.4)
# sheds, tanks, a chimney by the other road
def shed(x,z,w,d,h,C,yaw=0.0):
    y=min(ph(x+a*w/2,z+b*d/2) for a in(-1,1) for b in(-1,1))-.3; H=h+ph(x,z)-y; c,s=np.cos(yaw),np.sin(yaw); q=lambda u,v,k: (x+u*c+v*s,y+k,z-u*s+v*c); a,b=w/2,d/2; r=H+d*.11
    K.quad('corr',q(-a,b,0),q(a,b,0),q(a,b,H),q(-a,b,H),C,5); K.quad('corr',q(a,-b,0),q(-a,-b,0),q(-a,-b,H),q(a,-b,H),C,5)
    for e in(-1,1): K.quad('corr',q(e*a,e*b,0),q(e*a,-e*b,0),q(e*a,-e*b,H),q(e*a,e*b,H),C,5); K.add('corr',[q(e*a,e*b,H),q(e*a,-e*b,H),q(e*a,0,r)],[[0,1,2]],[(e*c,0,-e*s)]*3,[(0,H),(d,H),(b,r)],C)
    o=.5; K.quad('corr',q(-a-o,b+o,H-.1),q(a+o,b+o,H-.1),q(a+o,0,r),q(-a-o,0,r),tuple(np.array(C)*.9),6); K.quad('corr',q(a+o,-b-o,H-.1),q(-a-o,-b-o,H-.1),q(-a-o,0,r),q(a+o,0,r),tuple(np.array(C)*.9),6)
    for k in range(int(w//11)): u=-a+6+k*11; K.box('paint',q(u,b+.02,2.2+ph(x,z)-y),(4.2,4.4,.12),yaw,(.30,.36,.40)); K.box('paint',q(u+4.6,b+.03,H-1.6),(3.2,1.1,.08),yaw,(.16,.20,.24))
for a in((410,-112,46,20,8.5,(.74,.76,.76)),(470,-128,34,24,10.5,(.66,.44,.34)),(560,-120,52,22,8,(.62,.70,.74)),(826,-118,44,20,9,(.78,.75,.66)),(28,-122,40,20,8,(.60,.66,.62)),(884,-140,30,26,12,(.72,.72,.72))): shed(*a)
for i,(x,z) in enumerate(((655,-118),(673,-124),(691,-118),(664,-137),(683,-139))): y=ph(x,z)-.4; r=7.2; g=np.linspace(0,2*np.pi,29); hs=[0,2.4,4.8,7.2,9.4]; K.grid('paint',np.array([[(x+r*np.cos(t),y+h,z+r*np.sin(t)) for t in g] for h in hs]),(.84,.83,.79)); K.grid('paint',np.array([[(x+a*np.cos(t),y+b,z+a*np.sin(t)) for t in g] for a,b in((r,9.4),(r*.5,10.4),(.02,10.8))]),(.78,.77,.74))
y=ph(505,-150); K.tube('concrete',[(505,y-1,-150),(505,y+14,-150),(505,y+28,-150),(505,y+42,-150)],[2.1,1.8,1.55,1.35],14,(.80,.74,.70)); K.tube('paint',[(505,y+42,-150),(505,y+44,-150),(505,y+46,-150)],[1.37,1.33,1.30],14,(.55,.14,.10),True)
# fences of posts and wire along the hills
for x in np.arange(0,P,6.0): z=27+2*np.sin(x*2*np.pi/P*3); y=ph(x,z); K.box('wood:n',(x,y+.6,z),(.09,1.5,.09),C=(.55,.46,.36),skip='b')
for h in(.55,.95,1.25): xx=np.linspace(0,P,161); zz=27+2*np.sin(xx*2*np.pi/P*3); K.tube('wire:n',np.stack([xx,height(xx,zz)+h,zz],1),.012,3,(.25,.24,.22))
# ---------------------------------------------------------------- the houses of the town beyond the other road (boxes with windows)
def house(kit,x,z,w,d,h,row,yaw,C):
    y=ph(x,z)-1.2; H=h+1.2; c,s=np.cos(yaw),np.sin(yaw); q=lambda u,v,k: (x+u*c+v*s,y+k,z-u*s+v*c); a,b=w/2,d/2
    for A,B,L in((q(-a,b,0),q(a,b,0),w),(q(a,b,0),q(a,-b,0),d),(q(a,-b,0),q(-a,-b,0),w),(q(-a,-b,0),q(-a,b,0),d)): t=np.array([0,H,0]); kit.quad('front',A,B,np.array(B)+t,np.array(A)+t,C,8,(round(L/3.2)/8,(row+0)/1.0,0,row+round(h/3.1)/8)[:0] or (0,0,max(1,round(L/3.2))/8,max(1,round(H/3.1))/8))
    kit.quad('concrete',q(-a,b,H),q(a,b,H),q(a,-b,H),q(-a,-b,H),(.7,.68,.66),8); kit.box('concrete',q(0,0,H+1.0),(w*.35,2,d*.4),yaw,(.72,.70,.68),skip='b')
R=np.random.default_rng(23); spots=[]
for _ in range(900):
    x,z=R.uniform(0,P),-R.uniform(168,470); t=np.exp(-((x-700)/170)**2)*sm(-190,-300,z)
    if any(np.hypot((x-a+P/2)%P-P/2,z-b)<r+13 for a,b,r in spots): continue
    big=R.random()<.55*t; w,d=(R.uniform(18,30),R.uniform(16,26)) if big else (R.uniform(11,24),R.uniform(9,14)); h=R.uniform(26,58)*(.6+.6*t) if big else R.choice([3.4,6.4,9.4,12.4],p=[.4,.3,.2,.1]); spots.append((x,z,max(w,d)*.62)); C=[(.86,.80,.70),(.80,.72,.64),(.74,.74,.74),(.70,.76,.80),(.88,.86,.82),(.72,.58,.50)][R.integers(6)]; house(K,x,z,w,d,h,0,R.choice([0,.12,-.2,.35]),C)
    if len(spots)>=66: break
# ---------------------------------------------------------------- what grows: place, kind, size
V=[]; R=np.random.default_rng(31)
def free(x,z,r=3): return all(abs((x-a+P/2)%P-P/2)>r+14 or abs(z-b)>r+14 for a,b in((96,-62),(262,-78),(348,-58),(610,-70),(742,-92),(520,58),(205,-128))) and not(-150<z<-100 and any(abs(x-a)<36 for a in(410,470,560,826,28,884,673,505)))
for x in np.arange(1,P,2.3): V.append((x+R.uniform(-.8,.8),-12.8+R.uniform(-.35,.35),1 if R.random()<.62 else 0,R.uniform(.45,.95)))      # the median's planting: straw and shrubs
n=0
while n<760:      # shrubs on the dry hills, in crowds
    z=R.uniform(17,420)**1; x=R.uniform(0,P); d=(w2(x,z)+w1(x*1.0,z*1.3))*.5
    if R.random()<np.clip(.10+.5*d,0,1)*(1.25-z/600): V.append((x,z,0,R.uniform(.9,2.6)*(1+z/500))); n+=1
n=0
while n<300:
    z=-R.uniform(35,420); x=R.uniform(0,P)
    if free(x,z) and R.random()<np.clip(.25+.5*w2(x,z),0,1): V.append((x,z,0,R.uniform(.9,2.4))); n+=1
for _ in range(620): s=R.choice([1,-1],p=[.62,.38]); z=s*(R.uniform(14.2,40) if s>0 else R.uniform(33,60)); V.append((R.uniform(0,P),z,1,R.uniform(.5,1.15)))      # dry grass near the road
for x in np.arange(16,P,32.0): V.append((x+R.uniform(-3,3),15.4+R.uniform(-.5,.9),2,R.uniform(.85,1.2))) if R.random()<.72 else 0      # palms on the right
for x in np.arange(30,P,40.0): V.append((x+R.uniform(-4,4),-35.5+R.uniform(-1,1.2),2,R.uniform(.8,1.15))) if R.random()<.6 else 0
for _ in range(150): s=R.choice([1,-1]); x,z=R.uniform(0,P),(R.uniform(30,300) if s>0 else -R.uniform(48,440)); V.append((x,z,3,R.uniform(.8,1.5))) if free(x,z) else 0      # trees
V=np.array(V); y=height(V[:,0],V[:,1]); np.savez(OUT+'/plants.npz',x=V[:,0]%P,y=np.where((V[:,1]<-11)&(V[:,1]>-14),.0,y-.08),z=V[:,1],kind=V[:,2].astype(int),size=V[:,3])
a,ua=sheet(RC,0,.5,False); L2,ub=sheet(LC[::-1],.985,1.0,False); L1,uc=sheet(LO[::-1],.5,.98,False)
G=Kit()
for q,u in((a,ua),(L2,ub),(L1,uc)): G.grid('land',q,(1,1,1),u,flip=True)
g=G.out()['land']; print('land up',(g['N'][:,1]>0).mean(),len(g['F'])); o=K.out()
for k,q in o.items(): t=q['V'][q['F']]; c=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]); print(k,'tris',len(q['F']),'verts',len(q['V']),'winding',round(float(((c*q['N'][q['F']].mean(1)).sum(1)>0).mean()),3))
print('road up',(o['road']['N'][:,1]>0).mean(),'plants',np.bincount(V[:,2].astype(int)),'houses',len(spots))
np.savez(OUT+'/zone.npz',**{f'{k}_{j}':v for k,q in list(o.items())+[('land',g)] for j,v in q.items()}); np.savez(OUT+'/cols.npz',right=RC,left=LO,mid=LC)
