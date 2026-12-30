# the station: a hall under a wide roof on flared columns, a clock tower with a turquoise panel (after photographs of the real one, looked at only)
# stationw.py -> out/station.pkl      layers: 101 concrete, 104 stone cladding, 105 turquoise mosaic, 106 glass, 107 the clock, 108 fluted concrete, 109 blue letters, 110 white metal
import sys,json,math,pickle,numpy as np,bpy
S='/tmp/claude-0/s/512271166213/scratchpad/sam4/'; sys.path.insert(0,S+'py'); from own import Own
G=json.load(open(S+'out/layout2.json'))['land']; H=np.array(G['h'])
def hg(x,z): u=(x-G['x0'])/G['step']; v=(z-G['z0'])/G['step']; i,j=int(u),int(v); p,q=u-i,v-j; h=H; return float(h[j,i]+(h[j,i+1]-h[j,i])*p+(h[j+1,i]-h[j,i])*q) if p+q<1 else float(h[j+1,i+1]+(h[j+1,i]-h[j+1,i+1])*(1-p)+(h[j,i+1]-h[j+1,i+1])*(1-q))
O0=np.array([-3195.5,-3576.7]); A=np.array([.99,.141]); A/=np.hypot(*A); N=np.array([-A[1],A[0]]); F0=-44.95
g2=lambda u,v:O0+A*u+N*v; P=lambda u,v,h:(lambda q:np.array([q[0],F0+h,q[1]]))(g2(u,v)); D=lambda a,b,c=0:np.array([A[0]*a+N[0]*b,c,A[1]*a+N[1]*b]); UP=(0,1,0)
O=Own('station',2048,3.2); W=(1,1,1); BEI=(.80,.72,.58); CON=(.80,.78,.73)
U0,U1,VF,VB=-24.,62.,-11.3,-58.5
# ---- the plinth with its steps
E0,E1,EF,EB=U0-2.5,U1+2.5,1.5,VB-1.0; ST=7
O.quad(P(E0,EF,0),P(E1,EF,0),P(E1,VF,0),P(E0,VF,0),13,(.95,.95,.95),UP,uv=(E0,0,E1,EF-VF),step=6)
for i in range(ST): O.quad(P(E0,EF+.34*i,-.155*(i+1)),P(E1,EF+.34*i,-.155*(i+1)),P(E1,EF+.34*i,-.155*i),P(E0,EF+.34*i,-.155*i),13,(.86,.85,.84),D(0,1),uv=(E0,0,E1,.155),step=20); O.quad(P(E0,EF+.34*(i+1),-.155*(i+1)),P(E1,EF+.34*(i+1),-.155*(i+1)),P(E1,EF+.34*i,-.155*(i+1)),P(E0,EF+.34*i,-.155*(i+1)),13,(.95,.95,.95),UP,uv=(E0,0,E1,.34),step=20)
for u,sd in((E0,-1),(E1,1)): O.quad(P(u,EB,-1.6),P(u,EF+.34*ST,-1.6),P(u,EF,0),P(u,EB,0),13,(.9,.9,.9),D(sd,0))
# ---- the walls of the hall: glass with white slats before it, stone at the sides and the back
HG=11.0
O.quad(P(U0,VF,0),P(U1,VF,0),P(U1,VF,HG),P(U0,VF,HG),106,W,D(0,1),step=6)
for u,sd in((U0,-1),(U1,1)): O.quad(P(u,VF,-1.5),P(u,VB,-1.5),P(u,VB,HG),P(u,VF,HG),104,BEI,D(sd,0),step=8)
O.quad(P(U0,VB,-1.5),P(U1,VB,-1.5),P(U1,VB,3.6),P(U0,VB,3.6),104,BEI,D(0,-1),step=8); O.quad(P(U0,VB,3.6),P(U1,VB,3.6),P(U1,VB,8.6),P(U0,VB,8.6),106,W,D(0,-1),step=8); O.quad(P(U0,VB,8.6),P(U1,VB,8.6),P(U1,VB,HG),P(U0,VB,HG),104,BEI,D(0,-1),step=8)
CU=[U0+7.17+14.33*k for k in range(6)]
for k in range(6):      # between the columns: slats, and the doors of three bays
    a,b=CU[k]-6.4,CU[k]+6.4
    for i in range(6): c=g2((a+b)/2,VF+.55); O.box(c,A,N,b-a,.34,F0+4.5+i*.95,F0+4.72+i*.95,110,W,bottom=True)
    if k in(1,2,3,4):
        c=g2(CU[k]+7.17 if k<4 else CU[k]-7.17,VF+1.2); 
for u in(CU[0]+7.17,CU[1]+7.17,CU[2]+7.17,CU[3]+7.17,CU[4]+7.17):
    O.box(g2(u,VF+1.3),A,N,5.4,2.6,F0+3.0,F0+3.35,110,(.93,.93,.93),bottom=True)
    for sd in(-1,1): O.box(g2(u+sd*2.6,VF+1.3),A,N,.2,2.6,F0,F0+3.0,104,BEI,top=False)
# ---- the flared columns: a square shaft that opens into a square of the roof
def column(u,v,hw,hd,top=HG):
    b=.85; n=9; t=np.linspace(0,1,n); hh=np.concatenate([[0],4.6+(top-4.6)*t]); f=np.concatenate([[0],1-np.sqrt(np.clip(1-t**1.9,0,1))]); wu=b+(hw-b)*f; wv=b+(hd-b)*f; s=np.r_[0,np.cumsum(np.hypot(np.diff(hh),np.diff(wu)))]
    for ax,sd in((0,1),(0,-1),(1,1),(1,-1)):
        e=[]
        for q in(-1,1): e.append(np.stack([P(u+q*x,v+sd*y,h) if ax==0 else P(u+sd*x,v+q*y,h) for x,y,h in zip(wu,wv,hh)]))
        w=wu if ax==0 else wv; O.add(np.stack(e),np.stack([np.stack([-w,s],1),np.stack([w,s],1)]),108,CON,D(0,sd,-.2) if ax==0 else D(sd,0,-.2))
for u in CU: column(u,-3.6,7.05,6.4)
for u in CU: column(u,-26.0,7.05,8.0) if False else None
# ---- the roof: a wide slab with a white edge, a blue line and a raised middle
R0,R1,RF,RB=U0-6.,U1+6.,3.6,VB-3.
O.quad(P(R0,RF,HG),P(R1,RF,HG),P(R1,VF,HG),P(R0,VF,HG),101,(.86,.83,.76),(0,-1,0),step=8)
for u,a,b in((R0,R0,U0),(R1,U1,R1)): O.quad(P(a,VF,HG),P(b,VF,HG),P(b,RB,HG),P(a,RB,HG),101,(.86,.83,.76),(0,-1,0))
O.quad(P(U0,VB,HG),P(U1,VB,HG),P(U1,RB,HG),P(U0,RB,HG),101,(.86,.83,.76),(0,-1,0),step=8)
def rim(y0,y1,o,layer,tint):
    a,b,c,d=R0-o,R1+o,RF+o,RB-o
    O.quad(P(a,c,y0),P(b,c,y0),P(b,c,y1),P(a,c,y1),layer,tint,D(0,1),step=10); O.quad(P(a,d,y0),P(b,d,y0),P(b,d,y1),P(a,d,y1),layer,tint,D(0,-1),step=10); O.quad(P(b,c,y0),P(b,d,y0),P(b,d,y1),P(b,c,y1),layer,tint,D(1,0),step=10); O.quad(P(a,c,y0),P(a,d,y0),P(a,d,y1),P(a,c,y1),layer,tint,D(-1,0),step=10)
rim(HG,HG+.75,0,101,(.93,.88,.78)); rim(HG+.75,HG+.92,.05,103,(.10,.26,.55)); rim(HG+.92,HG+1.55,.10,110,(.96,.95,.92))
O.quad(P(R0-.1,RF+.1,HG+1.55),P(R1+.1,RF+.1,HG+1.55),P(R1+.1,RB-.1,HG+1.55),P(R0-.1,RB-.1,HG+1.55),21,(.9,.9,.9),UP,step=12)
MU=(U0+U1)/2-2; O.box(g2(MU,RF-1.1),A,N,24.,2.6,F0+HG+1.55,F0+HG+3.0,101,(.93,.88,.78))
# ---- the letters
def letters(txt,u,v,h,size):
    cu=bpy.data.curves.new('t','FONT'); cu.body=txt; cu.font=bpy.data.fonts.load('/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf'); cu.size=size; cu.extrude=.10; cu.align_x='CENTER'; cu.resolution_u=3; cu.space_character=1.18; o=bpy.data.objects.new('t',cu); bpy.context.scene.collection.objects.link(o); bpy.context.view_layer.update()
    me=o.to_mesh(); me.calc_loop_triangles(); co=np.array([v_.co[:] for v_ in me.vertices]); f=np.array([t.vertices[:] for t in me.loop_triangles]); nn=np.array([t.normal[:] for t in me.loop_triangles]); V=co[f].reshape(-1,3); M=np.repeat(nn,3,0); w=np.stack([P(u+q[0],v+q[2],h+q[1]) for q in V]); m=np.stack([D(q[0],q[2],q[1]) for q in M]); fi=np.arange(len(w)).reshape(-1,3); x=np.cross(w[1::3]-w[0::3],w[2::3]-w[0::3]); fl=(x*m[0::3]).sum(1)<0; fi[fl]=fi[fl][:,::-1]; O.raw(w,m,V[:,:2],fi,109,W); print(txt,len(fi))
letters('SAMARQAND',MU-28.5,RF-.10,HG+2.35,3.3); letters('VOKZAL',MU,RF+.05,HG+3.2,3.3); letters('SAMARQAND',MU+28.5,RF-.10,HG+2.35,3.3)
# ---- the clock tower on its steps
TU,TV=-33.,9.; TB=min(hg(*g2(TU+a,TV+b)) for a in(-8,0,8) for b in(-8,0,8))-F0; TT=max(hg(*g2(TU+a,TV+b)) for a in(-8,0,8) for b in(-8,0,8))-F0
for i,w in enumerate((15.,13.4,11.8)): O.box(g2(TU,TV),A,N,w,w,F0+(TB-.2 if i==0 else TT+.16*i),F0+TT+.16*(i+1),13,(.62,.42,.36))
y0=TT+.48; w=6.6; HT=29.0
for ax,sd in((0,1),(0,-1),(1,1),(1,-1)):
    e=(lambda q,h,o=0.:P(TU+q,TV+sd*(w/2+o),h)) if ax==0 else (lambda q,h,o=0.:P(TU+sd*(w/2+o),TV+q,h)); dr=D(0,sd) if ax==0 else D(sd,0)
    O.quad(e(-w/2,y0),e(w/2,y0),e(w/2,HT),e(-w/2,HT),104,(.86,.77,.60),dr)
    for hw,o,l,c,t0,t1,tp in((1.95,.05,103,(.10,.22,.52),y0+1.7,18.6,22.3),(1.68,.09,105,W,y0+1.95,18.5,21.7)):      # the panel, pointed at the top
        q=np.array([0,.5,.85,1.0]); ys=np.concatenate([[t0,t1],t1+(tp-t1)*q[1:]]); ws=np.concatenate([[hw,hw],hw*(1-q[1:])]); O.add(np.stack([np.stack([e(-a,b,o) for a,b in zip(ws,ys)]),np.stack([e(a,b,o) for a,b in zip(ws,ys)])]),np.stack([np.stack([-ws,ys],1),np.stack([ws,ys],1)]),l,c,dr,solid=False)
    r=1.62; c=25.4; O.add(np.stack([np.stack([e(-r,c,.06),e(0,c+r,.06)]),np.stack([e(0,c-r,.06),e(r,c,.06)])]),np.array([[(-r,0),(0,r)],[(0,-r),(r,0)]],float),107,W,dr,solid=False)
    # the crown leans outwards
    k=[(w/2,HT-.0),(w/2+.35,HT+.35),(w/2+1.25,HT+.95),(w/2+1.35,HT+1.0),(w/2+1.35,HT+1.35)]; s=np.arange(len(k))*.5
    ee=(lambda q,o,h:P(TU+q,TV+sd*o,h)) if ax==0 else (lambda q,o,h:P(TU+sd*o,TV+q,h)); O.add(np.stack([np.stack([ee(-a,a,b) for a,b in k]),np.stack([ee(a,a,b) for a,b in k])]),np.stack([np.stack([[-a,q] for (a,b),q in zip(k,s)]),np.stack([[a,q] for (a,b),q in zip(k,s)])]),101,(.90,.80,.62),dr+np.array([0,-.3,0]))
z=w/2+1.35; O.quad(P(TU-z,TV+z,HT+1.35),P(TU+z,TV+z,HT+1.35),P(TU+z,TV-z,HT+1.35),P(TU-z,TV-z,HT+1.35),21,(.9,.9,.9),UP)
O.box(g2(TU,TV),A,N,3.4,3.4,F0+HT+1.35,F0+HT+2.3,110,(.70,.80,.72)); O.box(g2(TU,TV),A,N,.12,.12,F0+HT+2.3,F0+HT+7.2,110,(.8,.8,.8))
LM=[[*(lambda q:(q[0],F0+HG-.6,q[1]))(g2(u,v))] for u in np.linspace(U0+3,U1-3,9) for v in(-8.,)]
O.extra=dict(lamps=LM,cols=[],plinth=dict(p=[[round(float(c),2) for c in g2(u,v)] for u,v in((E0,EB),(E1,EB),(E1,EF),(E0,EF))],y=F0,steps=[EF,.34*ST,.155*ST]),front=[float(c) for c in g2(20,30)],tower=[float(c) for c in g2(TU,TV)],hall=[[round(float(c),2) for c in g2(u,v)] for u,v in((U0,VB),(U1,VB),(U1,VF),(U0,VF))])
r=O.done(); pickle.dump(r,open(S+'out/station.pkl','wb')); print('tower foot',round(TB,2),round(TT,2))
