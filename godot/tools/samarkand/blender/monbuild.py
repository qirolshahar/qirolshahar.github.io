# the monuments put together from monkit's parts, to the measures of the real ones. usage: monbuild.py W name[,name]
import sys,json,numpy as np,math
from monkit import *
sys.path.insert(0,sys.argv[1]+'/py')
_L=json.load(open(sys.argv[1]+'/out/layout2.json'))['land']; _H=np.array(_L['h'],float)
def hy(x,z):      # the city's ground
    u=(x-_L['x0'])/_L['step']; v=(z-_L['z0'])/_L['step']; i,j=int(u),int(v); u-=i; v-=j; a,b,c,e=_H[j,i],_H[j,i+1],_H[j+1,i],_H[j+1,i+1]; return a+(b-a)*u+(c-a)*v if u+v<1 else e+(c-e)*(1-u)+(b-e)*(1-v)
W=sys.argv[1]; FT=json.load(open(W+'/out/fit.json')); D2=360
DOMEB=[(.985,0),(1.0,.12),(.99,.25),(.94,.40),(.82,.55),(.645,.69),(.44,.82),(.22,.925),(.09,.975),(.0,1.0)]; DOMER=[(.90,0),(.965,.07),(1.0,.18),(.985,.33),(.92,.48),(.80,.62),(.64,.75),(.45,.86),(.24,.945),(.10,.985),(0.,1.)]
def dome(M,c,y,R,H,rib=None,lay='dome',prof=None,su=None,tint=W1,n=40,spike=True):
    P=[(r*R,h*H) for r,h in(prof or(DOMER if rib else DOMEB))]; M.lathe(c,y,P,lay,n,tint,su=su or max(4,round(2*math.pi*R/2.6)),rib=rib)
    if spike: M.lathe(c,y+H-.1,[(.16,0),(.30,.25),(.14,.5),(.22,.75),(.05,1.1),(0,1.9)],'plaster',8,(.95,.70,.22))
def court(M,F,s0,s1,d0,d1,h0,h1,floors,n,pw,ph,pd,iw,dep=1.5,wall='vine_d',through=(),dep2=None,skip=(),centre=(0,0),zones=None):
    """four rows of cells round a yard with a deep bay in the middle of each; F's d runs from d1 (far) to d0 (near the front)"""
    cs,cd=(s0+s1)/2+centre[0],(d0+d1)/2+centre[1]; HO=[]
    for k,(o,turn,L0,L1,c) in enumerate((((0,d0),180,-s1,-s0,-cs),((0,d1),0,s0,s1,cs),((s0,0),90,d1,d0,cd),((s1,0),-90,-d0,-d1,-cd))):
        G=Frame(F.o+F.r*o[0]+F.n*o[1],F.ang+turn,F.y0)
        if turn in(90,-90):      # its r must run along F's n
            pass
        sg=1
        chk=G.r@F.n if turn in(90,-90) else G.r@F.r
        if turn in(90,-90): L0,L1,c=(d1,d0,cd) if chk>0 else (-d0,-d1,-cd)
        else: L0,L1,c=(s0,s1,cs) if chk>0 else (-s1,-s0,-cs)
        want=dict(zip((180,0,90,-90),(-F.n,F.n,F.r,-F.r)))[turn]
        if G.n@want<0: G=Frame(G.o,G.ang+180,F.y0); L0,L1,c=-L1,-L0,-c
        if k in skip: continue
        w=pw/2; na=max(1,round((c-w-L0)/((L1-L0-pw)/(2*n)))); nb=max(1,2*n-na)
        if c-w-L0>1.5: M.arcade(G,L0,c-w,na,floors,0,dep,wall)
        if L1-c-w>1.5: M.arcade(G,c+w,L1,nb,floors,0,dep,wall)
        cw=iw/2+.7; P_=[G.p(c+a,0,b)[[0,2]]-F.o for a,b in((-pw/2,.5),(pw/2,.5),(pw/2,-2.2),(cw,-2.2),(cw,.5-pd-.7),(-cw,.5-pd-.7),(-cw,-2.2),(-pw/2,-2.2))]; HO.append(Polygon([(float(q@F.r),float(q@F.n)) for q in P_]).buffer(.02))
        A=(iw,h0+(ph-h0)*.50,h0+(ph-h0)*.80); tp=h0+(ph-h0)*.845
        M.portal(G,c,pw,h0,h0+.9,ph,.5,A,.9,tp,(tp+.15,ph-.85),'vine_b',0,back=-2.2,side='brick',face='vine_d',lowside=h1-.3,deep=.5-pd-.7); M.bay(G,c,A,h0,.5,pd,h0+(A[1]-h0)*.86,'vine_g','star8b',rear=(min(3.4,iw*.42),h0+2.7,h0+4.4,'door' if k not in through else 'open',None if k not in through else through[k]),honey=.5)
    return HO
def ringroof(M,F,o,i,h,lay='tin',tint=(.90,.90,.88),extra=None):
    g=sbox(*o).difference(sbox(*i)); g=g.difference(extra) if extra is not None else g; M.floor(F,g,h,lay,tint)
BB=((.28,.5,'cha'),)
def goramir(M):
    y0=FT['goramir']['y0']; F=Frame((265,490),251.75,y0); g=.40; k0=len(M.pc); c=-5.9; f=-2.8
    # the long front to the yard: tall blind arches in blue mosaic frames, a deep white bay in the middle
    A=(6.2,8.6,13.1); M.portal(F,c,10.6,g,g+1.3,16.5,f+.35,A,.95,14.3,(14.45,15.6),'vine_b',2,('vine_b','vine_d'),'vine_d',f-2.4,side='brick',lowside=12.0,pw=.85,deep=f-7.2,edge='cha'); M.bay(F,c,A,g,f+.35,6.6,7.8,'plaster','plaster',rear=(3.6,4.4,6.6,'plain',None),honey=.62,zone='ins',niches=False,hd=1.5,dado='star12b')
    for sg,lo,hi in((-1,-22.6,c-5.3),(1,c+5.3,12.0)):
        tk=[]; w=hi-lo; tk.append(M.band(F,(lo,11.1),(hi,11.1),1.0,'ins',f)); tk.append(M.band(F,(lo,10.72),(hi,10.72),.38,'cha',f)); out=(lambda a:(lo+a if sg<0 else hi-a)); E=[]
        def fld(a,b,h0,h1,deep,back='brick',lat=None):
            x0,x1=sorted((out(a),out(b))); m=(x0+x1)/2; ww=x1-x0; A_=arch(ww,h0,h1-min(ww*.62,1.9),h1,6,m); s_=Polygon(A_); tk.append(s_); tk.append(M.archband(F,A_,.16,'rope',f)); M.reveal(F,A_,f,f-deep,'brick'); M.poly(F,s_,f-deep,back)
            if lat=='door': M.misc(F,m-.6,m+.6,h0,h0+2.3,f-deep+.05,0)
            if lat=='lat': M.misc(F,m-.5,m+.5,h0+2.7,h0+4.2,f-deep+.05,1); M.misc(F,m-.5,m+.5,h0,h0+1.9,f-deep+.05,0)
        fld(1.3,5.0,g,9.3,.5)
        for a,b,l in((5.8,7.1,None),(7.8,10.4,'door' if sg<0 else 'lat'),(w-3.7,w-.75,None)): fld(a,b,g,5.7,.45 if l is None else .9,lat=l); fld(a,b,6.5,10.3,.4)
        u=unary_union(tk)
        for a in(.9,5.4,7.45,10.75): 
            x=out(a); t=M.band(F,(x+.16,g+.9),(x+.16,10.72),.32,'loz',f); tk.append(t)
        for z0,z1 in((5.4,w-.3),): 
            a,b=sorted((out(z0),out(z1))); r=sbox(a,6.05,b,6.35).difference(unary_union(tk))
            for q in(r.geoms if hasattr(r,'geoms') else [r]):
                if q.area>.02: x0,_,x1,_=q.bounds; tk.append(M.band(F,(x0,6.05),(x1,6.05),.30,'cha',f))
        u=unary_union(tk).buffer(.001); M.poly(F,sbox(lo,g+.9,hi,12.1).difference(u),f,'vine_d'); M.poly(F,sbox(lo,g,hi,g+.9).difference(u),f,'brick'); M.poly(F,sbox(lo,g,hi,12.1).difference(u.buffer(.4)),f-.3,'vine_d'); M.floor(F,sbox(lo,-9 if sg>0 else -12,hi,f),12.1,'tin',(.86,.88,.90))
        x=lo if sg<0 else hi
    # brick piers the minarets grow out of, the two minarets
    for x in(-23.4,12.6): M.solid(F,x-1.2,x+1.2,g,12.4,f-3.2,f+.1,'brick'); q=F.p(x,0,f-.6); M.minaret((q[0],q[2]),y0,1.9 if False else 12.4,26.7,1.5,1.32,'ban_net',True,24,((12.6,.6,'cha'),(24.3,.9,'ins'),(25.5,.7,'flo')),su=3) if False else M.minaret((q[0],q[2]),y0,2.0,26.7,1.55,1.32,'ban_net',True,24,((2.2,.6,'cha'),(24.3,.9,'ins'),(25.5,.7,'flo')),su=3)
    # the tomb: an eight-sided house of brick with girih, a tall drum with great letters, the ribbed dome
    q=F.p(-6.1,0,-20.4); C=(q[0],q[2]); a8=math.radians(F.ang)+math.pi/8; ap=9.55
    M.lathe(C,y0,[(ap/math.cos(math.pi/8),g),(ap/math.cos(math.pi/8),g+1.2)],'brick',8,su=32,a0=a8,smooth=False)
    M.lathe(C,y0,[(ap/math.cos(math.pi/8),g+1.2),(ap/math.cos(math.pi/8),12.6)],'ban_a',8,su=10,sv=6,a0=a8,smooth=False); M.lathe(C,y0,[(ap/math.cos(math.pi/8)+.03,12.6),(ap/math.cos(math.pi/8)+.03,13.3)],'bands',8,su=24,a0=a8,smooth=False,band='flo'); M.lathe(C,y0,[(ap/math.cos(math.pi/8),13.3),(7.2,13.7)],'brick',8,su=20,a0=a8,smooth=False)
    M.lathe(C,y0,[(7.15,13.7),(7.15,14.6)],'ban_b',40,su=8,sv=5.6); M.lathe(C,y0,[(7.2,14.6),(7.2,19.6)],'bands',40,su=3,band='kuf'); M.lathe(C,y0,[(7.15,19.6),(7.15,20.6)],'bands',40,su=7,band='cha'); M.lathe(C,y0,[(7.2,20.6),(7.2,22.3)],'bands',40,su=6,band='ins'); M.lathe(C,y0,[(7.2,22.3),(7.42,22.9),(7.55,23.3)],'honey',40,su=12,sv=1.0)
    dome(M,C,y0+23.2,7.95,13.2,(60,.125),su=18,tint=(.74,.98,1.10))
    for a in(-17,-6,5): M.flood(F,(a,.7,13),(a,9,-3),5200)
    for a,d in((-20,-9),(8,-8)): M.flood(F,(a,12.8,d),(-6.1,25,-20.4),4200)
    M.flood(F,(-6,.7,52),(-6,10,37),5200)
    # rooms beside it with metal roofs, the small dome, the great brick hall that was never finished
    M.solid(F,-23.6,-15.4,g,10.4,-26.5,-6,'brick',W1,'lbt','tin'); M.solid(F,-15.4,-9,g,11.4,-13.5,-6,'brick',W1,'lt','tin'); M.solid(F,1.6,12.0,g,11.9,-14.5,-6,'brick',W1,'rbt','tin'); q=F.p(3.6,0,-7.6); M.lathe((q[0],q[2]),y0,[(3.0,11.9),(3.0,12.6)],'brick',20,su=9); dome(M,(q[0],q[2]),y0+12.6,3.1,2.4,None,'brick',[(1,0),(.93,.35),(.74,.66),(.42,.90),(0,1)],su=9,n=20,spike=False)
    H=(3.9,15.2,-31.2,-13.0); 
    for x0,x1 in((H[0],H[0]+1.9),(H[1]-1.9,H[1])): M.solid(F,x0,x1,g,13.0,H[2],H[3],'brick',W1,'lrfbt')
    m=(H[0]+H[1])/2; A=arch(H[1]-H[0]-3.8,g,9.6,15.6,8,m); B=Polygon([(H[0],g),(H[0],13.0),(m-3.2,18.2),(m+3.2,18.2),(H[1],13.0),(H[1],g)]); B2=Polygon([(H[0],13.0-3),(H[0],13.0),(m-3.2,18.2),(m+3.2,18.2),(H[1],13.0),(H[1],10.0)]).difference(Polygon(A)); 
    M.poly(F,B2,H[3],'brick'); M.poly(F,B2,H[2],'brick',back=True); M.reveal(F,A,H[3],H[2],'brick'); M.poly(F,Polygon(A),H[2]+.6,'brick')
    for a,b in(((H[0],13.0),(m-3.2,18.2)),((m-3.2,18.2),(m+3.2,18.2)),((m+3.2,18.2),(H[1],13.0))): l=math.hypot(b[0]-a[0],b[1]-a[1]); M.quad(F.p(*a,H[3]),F.p(*b,H[3]),F.p(*b,H[2]),F.p(*a,H[2]),[(0,0),(l/2,0),(l/2,9.1),(0,9.1)],'brick',W1,(0,1,0))
    M.cur=2
    # the gate over the way in: mosaic on both sides, open to walk through
    P=Frame(F.p(c,0,36.6)[[0,2]],F.ang,y0); A=(5.6,8.8,14.0); O=(2.6,3.7,5.7)
    M.portal(P,0,9.9,g,2.2,17.6,0,A,.8,14.75,(14.9,16.3),'vine_b',3,('vine_b','star8','vine_d'),'vine_d',-5.3,side='brick',roof='brick',pw=.72,edge='cha')
    pl=[(-1,0),(-1,-.5),(-.72,-1),(.72,-1),(1,-.5),(1,0)]; M.bay(P,0,A,g,0,2.3,8.0,'vine_d','plaster',honey=.75,hd=1.6,dado='vine_b',plan=pl,niches=False,rear=(3.3,3.9,6.1,'x',1.1))
    K=Frame(P.o-P.n*5.3,P.ang+180,y0); A2=(5.4,8.4,13.2); M.portal(K,0,9.9,g,2.2,17.6,0,A2,.7,13.9,None,'vine_b',0,face='brick',edge='loz',marb=True); M.bay(K,0,A2,g,0,.9,7.6,'brick','vine_d',honey=.8,niches=False,hd=0,dado=None,zone=None,plan=[(-1,0),(-1,-.5),(-.9,-1),(.9,-1),(1,-.5),(1,0)],rear=(3.0,3.8,5.9,'x',1.0))
    for sg in(-1,1):
        a,b=sorted((sg*4.95,sg*7.6)); M.solid(P,a,b,g,12.2,-5.3,-.9,'brick',W1,'lrft')
        g_=[]; m=(a+b)/2
        for y0_,y1_ in((g,6.0),(6.9,10.6)): B=arch(1.7,y0_,y1_-1.2,y1_,5,m if K.r@P.r>0 else -m); g_.append(Polygon(B)); M.reveal(K,B,0,-.4,'plaster'); M.poly(K,Polygon(B),-.4,'plaster')
        a2,b2=(a,b) if K.r@P.r>0 else (-b,-a); M.poly(K,sbox(a2,g,b2,12.2).difference(unary_union(g_)),0,'vine_g')
    # low walls of the old school and the lodge that stood beside the yard, brick, a metre high; the yard's own walls
    def low(a,b,w=.9,h=1.0,z=g): 
        a,b=np.array(a,float),np.array(b,float); l=np.hypot(*(b-a)); t=(b-a)/l; G=Frame(F.p(*[a[0]],0,a[1])[[0,2]],0,y0); G.r=F.r*t[0]+F.n*t[1]; G.n=np.array((-G.r[1],G.r[0])); M.solid(G,-w/2,l+w/2,z-.6,z+h,-w/2,w/2,'brick',W1,'lrfbt')
    M.sink(k0,y0+g,.8)
    low((-23.6,f),(-23.6,30.6),.8,2.3); low((12.6,f),(12.6,30.6),.8,2.3); low((-23.6,30.9),(c-7.8,30.9),.8,2.3); low((c+7.8,30.9),(12.6,30.9),.8,2.3)
    for x0,x1,d0,d1,nx,nd in((-46,-24.5,8,30,5,4),(13.6,34,6,28,4,4)):      # rooms in rows round an open yard
        for i in range(nx+1): x=x0+(x1-x0)*i/nx; low((x,d1-4.6),(x,d1)); low((x,d0),(x,d0+4.6)) if not(x0<-24 and i>3) else None
        low((x0,d1),(x1,d1)); low((x0,d0),(x1,d0)); [low((x0+(x1-x0)*(i+.32)/nx,d1-4.6),(x0+(x1-x0)*(i+1)/nx,d1-4.6)) for i in range(nx)]
        X=x0 if x0<-24 else x1; [low((X,d0+4.6+(d1-d0-9.2)*k/3),(X+(4.6 if x0<-24 else -4.6),d0+4.6+(d1-d0-9.2)*k/3)) for k in range(4)]; low((X,d0+4.6),(X,d1-4.6))
    return F
def registan(M):
    y0=FT['registan']['y0']
    # ---- Ulugbek's school, west of the square
    F=Frame((806,-186),-12.4,y0); g=1.65; c=5.7; k0=len(M.pc); M.cur=1; [M.flood(F,(a,1.7,15),(a,15,-2),7800) for a in(-17,-4,15.4,28)]
    A=(17.4,19.4,27.6); M.portal(F,c,33.8,g,4.2,32.6,-.9,A,1.75,30.4,None,'star12w',3,('pan_a','star8b','ban_b'),'vine_g',-11.4,edge='rope',side='ban_a',lowside=g,pw=3.0,capb='loz'); M.bay(F,c,A,g,-.9,9.0,15.4,rear=(4.8,8.2,11.6,'open',3.5),vsc=(5.4,5.4),dado='marble',hd=2.6)
    for a,b in((-21.7,c-16.9),(c+16.9,32.5)): wing(M,F,a,b,g,17.0,-2.8)
    for x in(-15.4,26.2): p=F.p(x,0,-8); M.lathe((p[0],p[2]),y0,[(3.75,16.6),(3.75,17.4)],'brick',24,su=10); dome(M,(p[0],p[2]),y0+17.4,3.8,3.3,None,'brick',[(1,0),(.94,.33),(.76,.65),(.44,.89),(0,1)],su=10,n=24,spike=False)
    for x in(-21.7,32.5): p=F.p(x,0,-3.9); minar(M,(p[0],p[2]),y0+g,2.7,31.8,1.95,1.5)
    for x in(-20.4,31.4): p=F.p(x,0,-76.6); M.minaret((p[0],p[2]),y0+g,2.6,15.8,1.75,1.6,'ban_net',False,20,((2.7,.7,'cha'),(14.6,.9,'ins')),su=4); M.lathe((p[0],p[2]),y0+g,[(1.75,15.8),(1.5,16.1),(0,16.6)],'brick',16,su=4)
    side(M,F,-22,33,-78,-3.6,g,16.6,5.5,18.4)
    HO=court(M,F,-10.8,22.2,-22.2,-54.6,g,14.8,[(g,8.2),(8.2,14.8)],3,12.2,19.3,6.0,7.4,through={0:3.4}); ringroof(M,F,(-22,-78,33,-3.0),(-10.8,-54.6,22.2,-22.2),14.9,extra=unary_union(HO+[sbox(c-16.88,-11.38,c+16.88,0)]))
    M.sink(k0,y0+g,.5); M.terrace(F,sbox(-25.5,-81.5,36.5,3.6),g,.6,steps=((-25.5,36.5,3.6,2,.42),)) 
    for a,b,d0,d1,h in((-22,33,-78,-3,1.7),):      # the outer walls stand above the roofs
        M.solid(F,a+.6,b-.6,14.9,16.6,-77.4,-77.3,'brick',W1,'f'); G=Frame(F.o+F.r*(a+.6),F.ang-90,F.y0); 
    # ---- Sherdor, across from it
    F=Frame((868,-207),168.1,y0); g=3.0; c=1.95; k0=len(M.pc); M.cur=2; [M.flood(F,(a,1.7,17),(a,15,0),7800) for a in(-21,-7,11,25)]; A=(16.6,18.6,26.4)
    M.portal(F,c,33.3,g,6.0,34.2,.6,A,2.0,29.7,(31.3,33.0),'vine_b',3,('pan_a','star8b','ban_b'),'vine_g',-9.8,side='ban_a',spand2=('tiger_l','tiger_r',7.6),pw=3.0,lowside=g,insk='kuf2',capb='loz'); M.bay(F,c,A,g,.6,8.8,15.4,rear=(4.8,9.2,12.6,'open',3.7),vsc=(5.4,5.4),hd=2.6)
    for a,b in((-26,c-16.65),(c+16.65,29.8)): wing(M,F,a,b,g,16.9,-.9)
    for x in(-18.3,22.3): p=F.p(x,0,-7.7); C=(p[0],p[2]); M.lathe(C,y0,[(3.85,16.4),(3.85,17.4)],'brick',30,su=10); M.lathe(C,y0,[(3.78,17.4),(3.78,20.0)],'ban_b',30,su=5); M.lathe(C,y0,[(3.82,20.0),(3.82,21.4)],'bands',30,su=4,band='ins'); M.lathe(C,y0,[(3.82,21.4),(4.05,22.1)],'honey',30,su=6,sv=.9); dome(M,C,y0+22.0,4.35,7.6,(36,.10),su=10)
    for x in(-26,29.8): p=F.p(x,0,-2.3); minar(M,(p[0],p[2]),y0+g,2.9,27.6,1.95,1.42)
    for x in(-24.4,28): p=F.p(x,0,-65.7); M.minaret((p[0],p[2]),y0+g,2.6,14.6,1.7,1.55,'ban_net',False,20,((2.7,.7,'cha'),(13.4,.9,'ins')),su=4); dome(M,(p[0],p[2]),y0+g+14.6,1.6,1.5,None,'brick',[(1,0),(.94,.33),(.76,.65),(.44,.89),(0,1)],su=5,n=18,spike=False)
    side(M,F,-26.2,29.7,-67.5,-1.4,g,16.5,1.8,None)
    HO=court(M,F,-17.3,20.2,-21.3,-57.9,g,16.0,[(g,9.3),(9.3,16.0)],3,12.0,19.4,6.4,7.4,through={0:3.6}); ringroof(M,F,(-26.2,-67.5,29.7,-1.2),(-17.3,-57.9,20.2,-21.3),16.05,extra=unary_union(HO+[sbox(c-16.63,-9.78,c+16.63,1)]))
    M.sink(k0,y0+g,.6); M.terrace(F,sbox(-29.5,-71,33.2,6.4),g,.6,steps=((c-8.6,c+8.6,6.4,9,.40),))
    # ---- Tillakori, the golden one, closes the square to the north
    F=Frame((816,-239),78.25,y0); g=2.95; c=11.9; k0=len(M.pc); M.cur=3; [M.flood(F,(a,1.7,8),(a,12,-8),6400) for a in(-15,2,22,39)]; M.flood(F,(-12,16.6,-13),(-20.3,28,-46.6),7000); A=(13.0,15.6,22.0)
    M.portal(F,c,26.4,g,5.1,27.8,-7.1,A,2.3,24.6,(24.9,26.4),'vine_b',4,('star8','star12b'),'vine_g',-10.6,pw=2.0,lowside=15.8,capb='flo',deep=-16.4,side='star8b'); bayT(M,F,c,A,g)
    for sg in(-1,1):      # golden suns in the corner fields
        for x,y in((4.6,22.6),(1.0,23.7)): p=c+sg*x; r=1.05 if x>2 else .6; M.poly(F,Polygon([(p+r*(1 if k%2 else .72)*math.cos(math.pi*k/16),y+r*(1 if k%2 else .72)*math.sin(math.pi*k/16)) for k in range(32)]),-7.06,'plaster',(.93,.66,.16)); M.poly(F,Polygon([(p+r*.45*math.cos(math.pi*k/8),y+r*.45*math.sin(math.pi*k/8)) for k in range(16)]),-7.02,'star8',(1,1,1))
    M.arcade(F,-19.6,c-13.2,4,[(g,9.4),(9.4,16.0)],-8.6,1.7,'vine_d','vine_g',hb=1.5); M.arcade(F,c+13.2,43.4,4,[(g,9.4),(9.4,16.0)],-8.6,1.7,'vine_d','vine_g',hb=1.5)
    for a,b in((-20.9,-19.6),(43.4,44.7)): M.rect(F,a,b,g,16.0,-8.6,'vine_d')
    for x in(-20.8,44.6): p=F.p(x,0,-9.7); C=(p[0],p[2]); M.minaret(C,y0+g,1.9,12.6,1.45,1.40,'ban_net',False,20,((2.0,.6,'cha'),(11.7,.8,'flo')),su=3); lantern(M,C,y0+g+12.6)
    M.solid(F,-29.4,-20.6,g-1.6,9.0,-13,-10.4,'ban_a',W1,'lft','tin')
    side(M,F,-29.4,44.4,-78.5,-10.2,g-.9,9.3,None,None,top='loz',front2=(-19.6,44.4,-16.0,16.0))
    HO=court(M,F,-10.2,35.2,-24.0,-69.6,g,9.9,[(g,9.9)],4,10.4,14.6,5.2,6.6,through={0:1.8},skip=(2,)); ringroof(M,F,(-29.4,-78.5,44.4,-16.0),(-10.2,-69.6,35.2,-24.0),9.5,extra=unary_union(HO+[sbox(-18.2,-54,-8,-39)])); M.floor(F,sbox(-19.6,-16.0,44.4,-8.6),15.9,'tin',(.9,.9,.88)); M.solid(F,-19.6,44.4,9.5,16.0,-16.0,-15.9,'brick',W1,'b')
    p=F.p(c,0,-14.6); M.lathe((p[0],p[2]),y0,[(8.3,22.7),(7.4,23.4),(4.6,24.6),(0,25.4)],'tin',10,(.62,.22,.17),su=8,smooth=False)      # the red tin hood behind the great front
    # the mosque's gate to the yard and its dome
    G=Frame(F.o+F.r*-10.2,F.ang,y0); G.n,G.r=F.r.copy(),-F.n.copy(); mc=46.6; A=(8.6,11.0,15.6); M.portal(G,mc,14.0,g,g+1.1,20.9,.3,A,1.2,17.0,(17.2,18.6),'vine_b',2,('star12b','vine_d'),'vine_d',-2.4,side='ban_b',pw=.9,lowside=9.4,deep=-6.4); M.bay(G,mc,A,g,.3,6.0,9.6,'vine_d','star8',rear=(3.6,6.0,8.4,'door',None),honey=.5)
    for a,b,n in((24.0,mc-7.0,3),(mc+7.0,69.6,3)): M.arcade(G,a,b,n,[(g,9.9)],0,1.6,'vine_d')
    q=F.p(-20.3,0,-46.6); C=(q[0],q[2]); a4=math.radians(F.ang)+math.pi/4
    for r,h0_,h1_,l,b in((9.2,9.4,12.6,'ban_a',None),(9.24,12.6,14.0,'bands','ins'),(7.9,14.0,16.0,'ban_b',None),(7.4,16.0,18.0,'star8b',None)): M.lathe(C,y0,[(r*math.sqrt(2),h0_),(r*math.sqrt(2),h1_)],l,4,su=max(4,round(8*r/(SC.get(l,(6,6))[0] if not b else 5.6))),a0=a4,smooth=False,band=b); M.lathe(C,y0,[(r*math.sqrt(2),h1_),(r*math.sqrt(2)*.7,h1_+.02)],'tin',4,(.9,.9,.88),su=6,a0=a4,smooth=False)
    M.lathe(C,y0,[(6.45,18.0),(6.45,21.2)],'ban_b',36,su=8); M.lathe(C,y0,[(6.5,21.2),(6.5,23.2)],'bands',36,su=5,band='ins'); M.lathe(C,y0,[(6.45,23.2),(6.6,24.4)],'honey',36,su=10,sv=1.1); dome(M,C,y0+24.4,6.75,10.4,None,su=16,tint=(.86,1.12,1.16),n=44)
    M.sink(k0,y0+g,.6); M.sink(k0,y0+g-1.6,.8); M.sink(k0,y0+g-.9,.8); M.terrace(F,sbox(-30.4,-79.5,46.6,-.6),g,.6,steps=((c-7.2,c+7.2,-.6,9,.40),))
    M.cur=4
    # ---- the great flight of steps south of the square, up to where one looks at it from
    S_=Frame((848.8,-139.7),258.25,y0); n=13; r_=1.95/n
    for i in range(1,n): M.solid(S_,-27.4,27.4,.4,1.35+r_*i,-.9*(i+1),-.9*i,'marble',(.95,.94,.92),'lrft','pave')
    # the landing at its head runs out into the city's own ground: its far edge lies on it to the centimetre
    gs=np.linspace(-27.4,27.4,23); gd=[-.9*n-i*(33-.9*n)/8 for i in range(9)]; Y=[[y0+3.30+(hy(*S_.p(a,0,-33)[[0,2]])+.03-y0-3.30)*(i/8)**1.4 for a in gs] for i in range(9)]
    P=[[np.array([S_.p(a,0,d)[0],Y[i][j],S_.p(a,0,d)[2]]) for j,a in enumerate(gs)] for i,d in enumerate(gd)]; M.grid(P,[[(a/2.4,d/2.4) for a in gs] for d in gd],'pave',(.95,.94,.92),(0,1,0))
    [M.solid(S_,a,a+.7,.4,4.0,-33.1,-.6,'marble',W1,'lrfbt','marble') for a in(-28.1,27.4)]
    # the long shop with a red tin roof north of Ulugbek's school
    G=Frame((745,-225),78.25,y0); M.wall(G,-29.5,29.5,.9,4.8,3.3,'brick',.8,'loz',.4,[Polygon(arch(2.2,.9,2.8,3.7,4,-26+4.0*i)) for i in range(14)]); [ (M.reveal(G,arch(2.2,.9,2.8,3.7,4,-26+4.0*i),3.3,2.9,'plaster'),M.poly(G,Polygon(arch(2.2,.9,2.8,3.7,4,-26+4.0*i)),2.9,'plaster'),M.misc(G,-26.8+4.0*i,-25.2+4.0*i,1.0,3.0,2.94,0 if i%2 else 2)) for i in range(14)]; M.solid(G,-29.5,29.5,.9,4.8,-3.3,3.29,'brick',W1,'lrb'); M.quad(G.p(-30,4.75,3.8),G.p(30,4.75,3.8),G.p(30,6.3,0),G.p(-30,6.3,0),[(0,0),(16,0),(16,1.1),(0,1.1)],'tin',(.62,.22,.20),(0,1,0)); M.quad(G.p(-30,4.75,-3.8),G.p(30,4.75,-3.8),G.p(30,6.3,0),G.p(-30,6.3,0),[(0,0),(16,0),(16,1.1),(0,1.1)],'tin',(.62,.22,.20),(0,1,0)); [M.poly(G,Polygon([(x-.01,0),(x+.01,0),(x,.01)]),0,'brick') for x in()]
    for sg in(-1,1): Q=Frame(G.o+G.r*29.5*sg,G.ang,y0); Q.n=G.r*sg; Q.r=np.array((Q.n[1],-Q.n[0])); M.poly(Q,Polygon([(-3.3,4.7),(3.3,4.7),(0,6.2)]),0,'brick')
    # ---- Chorsu, the old domed market
    F=Frame((938.4,-265.6),78,y0); M.cur=5; k0=len(M.pc); chorsu(M,F,y0,3.15); M.sink(k0,y0+3.15,.4); a_=[(17.6*math.cos(math.pi*(i+.5)/6),17.6*math.sin(math.pi*(i+.5)/6)) for i in range(12)]; M.terrace(F,Polygon(a_),3.15,1.4)
    return F
def bayT(M,F,c,A,g):
    # Tillakori's bay: two rows of arched rooms round a five-sided bay, a honeycomb half dome with gold
    M.bay(F,c,A,g,-7.1,8.6,13.4,'vine_g','star12b',rear=(4.2,6.6,8.7,'open',1.9),hd=2.1,honey=.35,vt=(1,.92,.72))
def minar(M,C,y,hb,h1,r0,r1): M.minaret(C,y,hb,h1-2.4,r0,r1,'ban_net',True,24,((hb+.1,1.5,'kuf'),(hb+1.6,.6,'cha'),(h1-6.6,1.5,'ins'),(h1-5.0,.7,'flo')),su=4)
def lantern(M,C,y):
    M.lathe(C,y,[(1.5,0),(1.62,.35),(1.4,.4)],'honey',16,su=2,sv=1); 
    for k in range(8): t=math.pi*k/4; M.lathe((C[0]+1.12*math.cos(t),C[1]+1.12*math.sin(t)),y+.4,[(.16,0),(.14,2.0)],'vine_g',6,su=1)
    M.lathe(C,y+2.4,[(1.32,-.25),(1.34,.6)],'bands',16,su=2,band='flo'); M.lathe(C,y+.35,[(1.4,0),(0,.02)],'brick',16); dome(M,C,y+3.0,1.5,2.1,None,su=5,tint=(.86,1.12,1.16),n=16)
def wing(M,F,a,b,g,h,d):
    # the wall between the portal and a minaret: two rows of fields with girih, a lattice window in the middle of the lower one
    tk=[]; w=b-a; n=3; p=w/n; tk.append(M.band(F,(a,h-.7),(b,h-.7),.7,'flo',d)); m2=g+2.6+(h-.7-g-2.6)/2
    tk.append(M.band(F,(a,m2-.2),(b,m2-.2),.4,'cha',d))
    for i in range(n):
        x=a+(i+.5)*p; ww=p-.9
        for r,(y0,y1) in enumerate(((g+2.75,m2-.35),(m2+.35,h-.9))):
            mid=i==n//2 and r==0; q=1.5 if mid else ww; B=arch(q,g if mid else y0,y1-q*.5-.35,y1-.35,5,x); tk.append(Polygon(B)); M.reveal(F,B+([] if mid else [B[0]]),d,d-(.8 if mid else .15),'brick'); M.poly(F,Polygon(B),d-(.8 if mid else .15),'vine_g' if mid else ('ban_b','pan_a')[(i+r)%2],o=(x,(y0+y1)/2))
            if mid: M.misc(F,x-.6,x+.6,g,g+2.0,d-.75,3); M.misc(F,x-.62,x+.62,g+3.0,y1-1.2,d-.75,1)
            else: fr=sbox(x-ww/2,y0,x+ww/2,y1).difference(Polygon(B)); M.poly(F,fr,d,'vine_d'); tk.append(fr)
    u=unary_union(tk).buffer(.001); M.poly(F,sbox(a,g,b,g+2.6).difference(u),d,'marble',(1,.99,.97)); M.poly(F,sbox(a,g+2.6,b,h).difference(u),d,'vine_g'); M.floor(F,sbox(a,d-9,b,d),h,'brick'); G=F
def side(M,F,s0,s1,d0,d1,g,h,cp,ph,top='flo',front2=None):
    """the long outer walls: slanted squares of glazed brick from end to end, a gate in the middle where there is one"""
    B=Frame(F.o+F.n*d0,F.ang+180,F.y0); k=1 if B.r@F.r>0 else -1; a,b=sorted((k*s0,k*s1)); M.wall(B,a,b,g,h,0,'ban_a',1.0,top)
    for x,sg in((s0,-1),(s1,1)):
        G=Frame(F.o+F.r*x,F.ang,F.y0); G.n=F.r*sg; G.r=np.array((G.n[1],-G.n[0])); k=1 if G.r@F.n>0 else -1; a,b=sorted((k*d0,k*d1)); m=(a+b)/2
        if cp is not None and ph: M.wall(G,a,m-5.3,g,h,0,'ban_a',1.0,top); M.wall(G,m+5.3,b,g,h,0,'ban_a',1.0,top); A=(5.8,g+7.6,g+12.2); M.portal(G,m,10.6,g,g+1.4,ph+.3,.5,A,.9,g+13.0,(g+13.1,g+14.6),'vine_b',2,('star8b','ban_b'),'vine_g',-1.5,side='brick',pw=.9,lowside=h-.5); M.bay(G,m,A,g,.5,4.2,g+7.0,'vine_d','star8b',rear=(2.6,g+2.6,g+4.2,'door',None),honey=.4)
        else: M.wall(G,a,b,g,h,0,'ban_a',1.0,top)
        if front2 and sg>0: M.wall(G,*sorted((k*front2[2],k*-8.6)),h-.6,front2[3],0.02,'ban_b',0,'flo')
def chorsu(M,F,y0,g):
    # twelve sides, a gate on every second one, six small domes round the great one
    R=15.4; n=12
    for i in range(n):
        t=F.ang+i*360/n; ap=R*math.cos(math.pi/n); G=Frame(F.o+np.array((math.cos(math.radians(t)),math.sin(math.radians(t))))*ap,t,y0); w=2*R*math.sin(math.pi/n)/2; op=[]
        if i%2==0: B=arch(4.2,g,g+3.2,g+5.4,6,0); op=[Polygon(B)]; M.reveal(G,B,0,-1.6,'plaster'); M.poly(G,Polygon(B),-1.6,'plaster'); M.misc(G,-1.0,1.0,g,g+2.9,-1.55,0); op.append(M.archband(G,B,.3,'cha',0))
        else:
            B=arch(2.0,g+.6,g+2.6,g+3.6,5,0); op=[Polygon(B)]; M.reveal(G,B+[B[0]],0,-.3,'brick'); M.poly(G,Polygon(B),-.3,'brick'); M.misc(G,-.6,.6,g+1.0,g+2.6,-.25,1)
        M.band(G,(-w,g+7.2),(w,g+7.2),.5,'loz',0); M.poly(G,sbox(-w,g,w,g+7.2).difference(unary_union(op).buffer(.001)),0,'brick')
    c=(F.o[0],F.o[1]); M.lathe(c,y0,[(R,g+7.7),(6.5,g+8.3)],'tin',12,(.86,.90,.94),su=14,a0=math.radians(F.ang+15),smooth=False); M.lathe(c,y0,[(6.8,g+8.0),(6.8,g+10.3),(6.45,g+10.35),(6.45,g+11.4)],'brick',32,su=20); dome(M,c,y0+g+11.4,6.4,4.7,None,'brick',[(1,0),(.95,.30),(.80,.60),(.52,.85),(.2,.97),(0,1)],su=20,n=36,spike=False)
    for i in range(6): t=math.radians(F.ang+i*60); p=(c[0]+10.6*math.cos(t),c[1]+10.6*math.sin(t)); M.lathe(p,y0,[(2.3,g+7.7),(2.3,g+8.6)],'brick',16,su=7); dome(M,p,y0+g+8.6,2.3,1.6,None,'brick',[(1,0),(.94,.33),(.76,.65),(.44,.89),(0,1)],su=7,n=16,spike=False)
def bibixonim(M):
    y0=FT['bibixonim']['y0']; F=Frame((1175,-850),-3.75,y0); g=-11.9; k0=len(M.pc); [M.flood(F,(a,g+.2,12),(a,8,-6),7800) for a in(-17,-5,6,18)]
    # the great mosque: the portal between two eight-sided towers, the hall, the drum with letters, the vast blue dome
    A=(18.4,8.0,18.4); M.portal(F,.4,30.0,g,g+2.4,29.2,-6.2,A,1.5,22.4,(23.0,27.6),'star12w',5,('pan_a','ban_b'),'vine_g',-16.7,edge='loz',side='ban_a',sc2=(3.4,2.94),pw=2.6,capb='loz',lowside=g); M.bay(F,.4,A,g,-6.2,9.2,4.3,'brick','ban_b',rear=(6.2,-4.0,1.0,'lat',None),vsc=(5.4,5.4),hd=2.4)
    for x in(-17.2,17.9):
        p=F.p(x,0,-4.6); C=(p[0],p[2]); r0,r1=2.95,2.35; a0=math.radians(F.ang)+math.pi/8; r=lambda h:r0+(r1-r0)*(h-g)/(43); M.lathe(C,y0,[(r0*1.05,g),(r0*1.05,g+2.4)],'marble',8,(1,.99,.97),su=8,sv=1.6,a0=a0,smooth=False); h=g+2.4
        while h<30.4:
            e=min(h+5.0,30.4); M.lathe(C,y0,[(r(h),h),(r(e),e)],'pan_a',8,su=8,sv=3.98,a0=a0,smooth=False); 
            if e<30.3: M.lathe(C,y0,[(r(e)+.02,e),(r(e+.9)+.02,e+.9)],'bands',8,su=5,a0=a0,smooth=False,band='ins'); 
            h=e+.9
        M.lathe(C,y0,[(r(30.4)+.1,30.4),(r(30.4)+.1,31.2),(0,31.3)],'brick',8,su=8,a0=a0,smooth=False)
    a,b,d0,d1=-11.3,12.1,-39.2,-16.7
    B=Frame(F.o+F.n*d0,F.ang+180,y0); k=1 if B.r@F.r>0 else -1
    def hall(G,p,q):
        m=(p+q)/2; W_=arch(2.2,-2.2,.4,2.0,5,m); u=[Polygon(W_)]; M.reveal(G,W_+[W_[0]],0,-1.2,'brick'); M.poly(G,Polygon(W_),-1.2,'brick'); M.misc(G,m-1.1,m+1.1,-2.2,.9,-1.1,1)
        u.append(M.band(G,(p,3.7),(q,3.7),2.7,'kuf',0)); u.append(M.band(G,(p,6.4),(q,6.4),.5,'cha',0)); n=6; pp=(q-p)/n
        for i in range(n): x=p+(i+.5)*pp; V=arch(pp-1.1,g+.5,-9.2,-7.4,5,x); u.append(Polygon(V)); M.reveal(G,V,0,-.5,'brick'); M.poly(G,Polygon(V),-.5,'brick')
        u=unary_union(u).buffer(.001); M.poly(G,sbox(p,g,q,-6.6).difference(u),0,'brick'); M.poly(G,sbox(p,-6.6,q,6.9).difference(u),0,'ban_a')
    p,q=sorted((k*a,k*b)); hall(B,p,q)
    for x,sg in((a,-1),(b,1)):
        G=Frame(F.o+F.r*x,F.ang,y0); G.n=F.r*sg; G.r=np.array((G.n[1],-G.n[0])); k=1 if G.r@F.n>0 else -1; p,q=sorted((k*d0,k*d1)); hall(G,p,q)
    M.floor(F,sbox(a,d0,b,d1),6.9,'tin',(.86,.90,.94)); q=F.p(.4,0,-27.9); C=(q[0],q[2]); a8=math.radians(F.ang)+math.pi/8; ap=9.55/math.cos(math.pi/8)
    M.lathe(C,y0,[(ap,6.9),(ap,7.5)],'brick',8,su=32,a0=a8,smooth=False); M.lathe(C,y0,[(ap,7.5),(ap,10.2)],'star8b',8,su=24,a0=a8,smooth=False); M.lathe(C,y0,[(ap+.05,10.2),(ap+.05,11.1),(8.9,11.2)],'bands',8,su=20,a0=a8,smooth=False,band='flo')
    M.lathe(C,y0,[(8.9,11.1),(8.9,12.0)],'bands',44,su=9,band='cha'); M.lathe(C,y0,[(8.88,12.0),(8.88,15.4)],'bands',44,su=4,band='kuf'); M.lathe(C,y0,[(8.9,15.4),(8.9,17.6)],'bands',44,su=6,band='ins'); M.lathe(C,y0,[(8.88,17.6),(9.3,18.9)],'honey',44,su=16,sv=1.2); dome(M,C,y0+18.8,9.45,14.6,None,su=22,tint=(.90,1.10,1.12),n=52)
    M.cur=2
    # two smaller mosques at the sides of the yard with ribbed domes
    for (x,zz),ang in(((1198.6,-888.3),83.1),((1211.0,-821.2),-97)):
        G=Frame((x,zz),ang,y0); A=(7.2,-2.2,2.6); M.portal(G,0,13.4,g,g+1.8,7.4,0,A,1.2,3.6,(3.9,5.4),'vine_b',2,('star8b','ban_b'),'vine_g',-4.2,side='ban_b',pw=1.1,capb='loz',lowside=g); M.bay(G,0,A,g,0,4.0,-3.4,'vine_d','star8b',rear=(3.0,-8.6,-6.2,'door',None),honey=.4); M.solid(G,-7.2,7.2,g,.6,-16.4,-4.2,'ban_b',W1,'lrbt','tin')
        q=G.p(0,0,-10.3); C=(q[0],q[2]); M.lathe(C,y0,[(6.0,.6),(6.0,2.0)],'brick',8,su=18,a0=math.radians(ang)+math.pi/8,smooth=False); M.lathe(C,y0,[(5.3,2.0),(5.3,5.4)],'bands',36,su=3,band='kuf'); M.lathe(C,y0,[(5.32,5.4),(5.32,6.8)],'bands',36,su=6,band='ins'); M.lathe(C,y0,[(5.32,6.8),(5.6,7.6)],'honey',36,su=9,sv=1); dome(M,C,y0+7.5,5.9,8.6,(44,.085),su=14)
    M.cur=3
    # the way in from the street, the east gate, and brick walls with girih round the yard
    G=Frame((1254.6,-860.6),-9.0,y0); A=(13.4,6.4,14.6); M.portal(G,0,26.5,g,g+2.2,22.6,8.4,A,1.5,17.0,(17.4,20.2),'star12w',4,('pan_a','ban_b'),'vine_g',-7.6,edge='loz',side='ban_a',sc2=(3.0,2.6),pw=2.6,capb='loz',lowside=g); M.bay(G,0,A,g,8.4,8.4,4.0,'brick','ban_b',rear=(5.0,-6.0,-2.4,'open',2.4),vsc=(5.4,5.4),hd=2.4)
    K=Frame(G.o-G.n*7.6,G.ang+180,y0); A2=(9.0,.6,7.0); M.portal(K,0,26.5,g,g+1.8,22.6,0,A2,1.2,8.2,(8.6,10.4),'vine_b',4,('ban_b','star8b'),'vine_g',edge='loz',pw=3.4,capb='loz'); M.bay(K,0,A2,g,0,2.9,-1.2,'vine_d','star8b',rear=(4.6,-6.0,-2.4,'open',2.35),hd=1.6,honey=.4,plan=[(-1,0),(-1,-.5),(-.7,-1),(.7,-1),(1,-.5),(1,0)],niches=False)
    for sg in(-1,1): p=G.p(sg*15.4,0,6.6); M.minaret((p[0],p[2]),y0+g,2.4,33.0,2.3,1.9,'pan_a',False,8,((8,.9,'ins'),(14.5,.9,'ins'),(21,.9,'ins'),(27.5,.9,'ins')),su=8); M.lathe((p[0],p[2]),y0+g,[(1.95,33.0),(2.05,33.6),(0,33.8)],'brick',8,su=6)
    O=[(1250.6,-912.1),(1129.1,-897.0),(1139.6,-795.2),(1265.0,-810.0)]; e0,e1=G.p(-13.2 if G.p(-13.2,0,0)[2]<G.p(13.2,0,0)[2] else 13.2,0,-1)[[0,2]],G.p(13.2 if G.p(-13.2,0,0)[2]<G.p(13.2,0,0)[2] else -13.2,0,-1)[[0,2]]
    ln=[(tuple(e0),O[0]),(O[0],O[1]),(O[1],O[2]),(O[2],O[3]),(O[3],tuple(e1))]; mid=np.array((1200,-856.))
    for a_,b_ in ln:
        a_,b_=np.array(a_),np.array(b_); l=np.hypot(*(b_-a_)); t=(b_-a_)/l; n=np.array((t[1],-t[0])); n=-n if n@(mid-a_)>0 else n
        for sg,off in((1,0),(-1,-1.6)):
            G=Frame(a_+n*off if sg>0 else a_+n*off,0,y0); G.n=n*sg; G.r=np.array((G.n[1],-G.n[0])); k=G.r@t>0; p,q=(0,l) if k else (-l,0); nn=max(1,round(l/5.2)); u=[]; pp=(q-p)/nn; h=g+6.4
            for i in range(nn): x=p+(i+.5)*pp; V=arch(pp-1.5,g+.9,g+3.3,g+4.7,5,x); u.append(Polygon(V)); M.reveal(G,V+[V[0]],0,-.22,'brick'); M.poly(G,Polygon(V),-.22,'ban_b' if i%2 else 'star8b',o=(x,g+2.6))
            u.append(M.band(G,(p,h-.75),(q,h-.75),.55,'loz',0)); M.poly(G,sbox(p,g-.8,q,h).difference(unary_union(u).buffer(.001)),0,'brick')
        G=Frame(a_,0,y0); G.n=n; G.r=np.array((n[1],-n[0])); p,q=(0,l) if G.r@t>0 else (-l,0); M.floor(G,sbox(p,-1.6,q,0),g+6.4,'brick')
    M.sink(k0,y0+g,.9)
    # the great marble stand for the book in the middle of the yard
    L_=Frame((1212,-856.5),-6.6,y0); M.terrace(L_,sbox(-2.6,-3.4,2.6,3.4),g+.75,g-.6,'marble',steps=((-1.2,1.2,3.4,4,.35),)); M.terrace(L_,sbox(-1.7,-2.0,1.7,2.0),g+1.35,g+.7,'marble')
    for sg in(-1,1): M.quad(L_.p(-1.35,g+1.35,sg*.12),L_.p(1.35,g+1.35,sg*.12),L_.p(1.35,g+3.0,sg*1.35),L_.p(-1.35,g+3.0,sg*1.35),[(0,1.2),(1.1,1.2),(1.1,0),(0,0)],'marble',W1,L_.v(0,1,-sg)); M.quad(L_.p(-1.35,g+1.35,sg*.55),L_.p(1.35,g+1.35,sg*.55),L_.p(1.35,g+3.0,sg*1.55),L_.p(-1.35,g+3.0,sg*1.55),[(0,1.2),(1.1,1.2),(1.1,0),(0,0)],'marble',W1,L_.v(0,-1,sg)); [M.poly((lambda Q:(setattr(Q,'n',L_.r*e),setattr(Q,'r',np.array(((L_.r*e)[1],-(L_.r*e)[0]))),Q)[2])(Frame(L_.o+L_.r*1.35*e,0,y0)),Polygon([(k_*sg*.12,g+1.35),(k_*sg*.55,g+1.35),(k_*sg*1.55,g+3.0),(k_*sg*1.35,g+3.0)]).buffer(0),0,'marble') for e in(-1,1) for k_ in[1 if np.array(((L_.r*e)[1],-(L_.r*e)[0]))@L_.n>0 else -1]]; M.quad(L_.p(-1.35,g+3.0,sg*1.35),L_.p(1.35,g+3.0,sg*1.35),L_.p(1.35,g+3.0,sg*1.55),L_.p(-1.35,g+3.0,sg*1.55),[(0,0),(1,0),(1,.1),(0,.1)],'marble',W1,(0,1,0))
    return F
OG=(1.06,.98,.84)      # old yellow brick
def turret(M,C,y,h,r,cap=True):      # a round brick tower with a lantern under a ribbed cap
    M.lathe(C,y,[(r*1.12,-.4),(r*1.12,.7),(r,.75),(r*.93,h)],'brick',16,OG,su=max(1,round(2*math.pi*r/2)))
    M.lathe(C,y+h,[(r*.95,0),(r*1.12,.12),(r*1.12,.42),(r*.9,.5)],'plaster',16,su=3)
    M.lathe(C,y+h+.5,[(r*.62,0),(r*.62,1.45)],'plaster',8,(.30,.28,.26),su=1)
    for k in range(8): t=math.pi*k/4; M.lathe((C[0]+r*.8*math.cos(t),C[1]+r*.8*math.sin(t)),y+h+.5,[(r*.13,0),(r*.11,1.15),(r*.2,1.45)],'plaster',6,su=1)
    M.lathe(C,y+h+1.95,[(r*.9,0),(r*1.02,.1),(r*1.02,.35)],'plaster',16,su=3)
    M.lathe(C,y+h+2.3,[(r*1.02,0),(r*1.2,.35),(r*1.22,.7),(r*1.05,1.1),(r*.6,1.45),(0,1.6)],'brick',16,(1.0,.86,.76),su=3,rib=(14,.10))
def gate(M,F,c,W,h,d,back,w,hs,ha,tow=True,dw=2.7,dh=3.5):
    """a brick gate one walks through: blind niches at the sides, a wide arch, the passage behind it"""
    A=arch(w,0,hs,ha,8,c); D=arch(dw,0,dh-.7,dh,5,c); tk=[Polygon(A)]; X=W/2
    for sg in(-1,1):
        x=c+sg*(w/2+(X-w/2)/2+.02); q=(X-w/2)*.46
        for a,b in((1.3,h*.42),(h*.47,h*.80)): B=arch(q,a,b-q*.55,b,5,x); tk.append(Polygon(B)); M.reveal(F,B+[B[0]],d,d-.18,'brick',OG); M.poly(F,Polygon(B),d-.18,'brick',(1.0,.93,.80))
    fr=sbox(c-w/2-.35,ha+.55,c+w/2+.35,h-.7); tk.append(fr); M.reveal(F,[(c-w/2-.35,ha+.55),(c-w/2-.35,h-.7),(c+w/2+.35,h-.7),(c+w/2+.35,ha+.55),(c-w/2-.35,ha+.55)],d,d-.12,'brick',OG); M.poly(F,fr,d-.12,'brick',(1.0,.93,.80))
    M.poly(F,sbox(c-X,-.4,c+X,h).difference(unary_union(tk).buffer(.001)),d,'brick',OG); m=d-1.9; M.reveal(F,A,d,m,'brick',OG); M.poly(F,Polygon(A).difference(Polygon(D).buffer(.28)),m,'brick',(1.10,.90,.76)); M.poly(F,Polygon(A).intersection(Polygon(D).buffer(.28)).difference(Polygon(D).buffer(.001)),m+.04,'plaster')
    M.reveal(F,D,m+.04,back,'plaster'); M.poly(F,sbox(c-X,-.4,c+X,h).difference(Polygon(D).buffer(.001)),back,'brick',OG,back=True)
    for x,sg in((c-X,'l'),(c+X,'r')): M.solid(F,x,x+.001,-.4,h,back,d,'brick',OG,sg)
    M.floor(F,sbox(c-X,back,c+X,d),h,'brick'); M.floor(F,sbox(c-dw/2,back,c+dw/2,m),.02,'pave'); M.floor(F,sbox(c-w/2,m,c+w/2,d),.02,'pave')
    if tow: [turret(M,tuple(F.p(c+sg*(X+.25),0,d-.55)[[0,2]]),F.y0,h+.35,.95) for sg in(-1,1)]
def cells(M,F,a,b,d,dep,h,n,back=True,out=0):
    """a row of low brick cells with arched doors, little domes on the roof"""
    p=(b-a)/n; tk=[]
    for i in range(n):
        x=a+(i+.5)*p; A=arch(p*.66,0,h*.50,h*.80,5,x); tk.append(Polygon(A)); M.reveal(F,A,d,d-.7,'brick',OG); M.poly(F,Polygon(A),d-.7,'plaster',(.98,.95,.88)); M.misc(F,x-.55,x+.55,0,2.0,d-.65,0); M.misc(F,x-.4,x+.4,2.3,h*.72,d-.65,1)
        c=F.p(x,0,d-dep/2); dome(M,(c[0],c[2]),F.y0+h-.1,min(p,dep)*.40,min(p,dep)*.24,None,'brick',[(1,0),(.93,.38),(.74,.68),(.42,.90),(0,1)],su=5,n=16,tint=OG,spike=False)
    M.band(F,(a,h-.45),(b,h-.45),.30,'loz',d+.001,OG); u=unary_union(tk).buffer(.001); M.poly(F,sbox(a,-.4,b,h).difference(u),d,'brick',OG); M.floor(F,sbox(a,d-dep,b,d),h,'plaster',(.80,.76,.68))
    for sg,x in((-1,a),(1,b)): Q=edgef(F,x,0,sg); k=1 if Q.r@F.n>0 else -1; M.poly(Q,sbox(min(k*(d-dep),k*d),-.4,max(k*(d-dep),k*d),h+(.5 if back else 0)),0,'brick',OG)      # the two ends of the row
    if back: M.poly(F,sbox(a,-.4,b,h+.5),d-dep,'brick',OG,back=True); M.poly(F,sbox(a,h-.05,b,h+.5),d-dep+.35,'brick',OG); M.floor(F,sbox(a,d-dep,b,d-dep+.35),h+.5,'brick')
def tomb(M,F,a,b,h,door=2.2,oct_=3.3,r=5.6,H=7.4,drum=.9,butt=True,iwan=False):
    """a plain old tomb: a cube, eight sides, a round drum, a pointed brick dome"""
    for k in range(4):
        G=F.sub(0,0,90*k); w,d=(a,b) if k%2==0 else (b,a); big=iwan and k==0
        A=arch(5.6,0,6.2,8.9,8,0) if big else arch(2.3,0,3.4,5.0,6,0); D=1.9 if big else .75; M.reveal(G,A,d,d-D,'brick',OG)
        B=arch(1.5,0,2.2,2.9,5,0); M.poly(G,Polygon(A).difference(Polygon(B).buffer(.001)),d-D,'brick' if not big else 'star8b',OG); M.reveal(G,B,d-D,d-D-.4,'brick',OG); M.poly(G,Polygon(B),d-D-.4,'plaster',(.35,.3,.26)); M.misc(G,-.75,.75,0,2.35,d-D-.35,0)
        M.poly(G,sbox(-w,-.5,w,h).difference(Polygon(A).buffer(.001)),d,'brick',OG); M.band(G,(-w,h-.6),(w,h-.6),.34,'loz',d+.001,OG)
        if butt and k in(1,2,3):
            for x in(-w*.62,w*.62): M.quad(G.p(x-.9,-.5,d+1.5),G.p(x+.9,-.5,d+1.5),G.p(x+.7,h*.62,d+.02),G.p(x-.7,h*.62,d+.02),[(0,0),(.9,0),(.8,-h*.33),(.1,-h*.33)],'brick',OG,G.v(0,.2,1)); [M.poly(Q,Polygon([(-1.5,-.5),(0,-.5),(0,h*.62)]) if sg*1>0 else Polygon([(0,-.5),(1.5,-.5),(0,h*.62)]),0,'brick',OG) for sg in(-1,1) for Q in[edgef(G,x+sg*.8,d,sg)]]
    M.floor(F,sbox(-a,-b,a,b),h,'brick',OG); c=(F.o[0],F.o[1]); R=min(a,b)*.93/math.cos(math.pi/8); a0=math.radians(F.ang)+math.pi/8
    M.lathe(c,F.y0,[(R,h),(R,h+oct_)],'brick',8,OG,su=24,a0=a0,smooth=False); M.lathe(c,F.y0,[(R*1.02,h+oct_-.35),(R*1.02,h+oct_-.02),(r,h+oct_+.05)],'brick',8,OG,su=24,a0=a0,smooth=False)
    for k in range(8): G=Frame(F.o,F.ang+45*k,F.y0); d=R*math.cos(math.pi/8)+.02; B=arch(1.5,h+.8,h+1.9,h+2.7,5,0); M.poly(G,Polygon(arch(2.0,h+.55,h+2.0,h+3.0,5,0)).difference(Polygon(B)),d+.05,'brick',(.98,.88,.74)); M.poly(G,Polygon(B),d+.01,'plaster',(.16,.14,.12) if k%2==0 else OG)
    M.lathe(c,F.y0,[(r,h+oct_),(r,h+oct_+drum),(r*1.05,h+oct_+drum+.1),(r*1.05,h+oct_+drum+.35)],'brick',36,OG,su=18); dome(M,c,F.y0+h+oct_+drum+.35,r*.99,H,None,'brick',[(1,0),(.99,.16),(.94,.34),(.84,.52),(.68,.70),(.46,.85),(.20,.96),(0,1)],su=18,n=36,tint=OG)
def edgef(G,x,d,sg):      # a wall standing out from G's face at s=x, looking to +-s; its own s runs along G's outward side
    Q=Frame(G.o+G.r*x+G.n*d,G.ang,G.y0); Q.n=G.r*sg; Q.r=np.array((Q.n[1],-Q.n[0])); return Q
def eski(M):
    # Ruhobod, the oldest tomb of the city, and the school before it
    y0=FT['ruhobod']['y0']+.02; F=Frame((187.7,239.1),77.7,y0); tomb(M,F,6.8,7.7,10.4); M.terrace(F,sbox(-10.4,-11.2,10.4,11.2).difference(sbox(-6.8,-7.7,6.8,7.7)),.42,-3.4,'pave','marble',(1.0,.93,.82)); [M.flood(F,(a,.8,16),(a*.4,9,5),4200) for a in(-9,9)]
    M.cur=2; F=Frame((194.1,285.6),76.3,y0); a,b=28.6,23.6; dp=8.2; h=4.3
    cells(M,F.sub(0,0,180),-a,-7,-(b-dp),dp,h,5); cells(M,F.sub(0,0,180),7,a,-(b-dp),dp,h,5)
    G=F.sub(0,0,90); k=1 if G.n@F.r>0 else -1      # the rows at the two ends look into the yard
    for sg in(-1,1): Q=Frame(F.o,F.ang+90*sg,y0); cells(M,Q,-(b-dp),b-dp,-(a-8.8),8.8,h,6)
    gate(M,F,0,13.2,10.2,b+.5,b-dp-.2,5.4,5.0,7.3)      # to Gur Emir: two turrets
    N_=F.sub(0,0,180); gate(M,N_,0,9.6,7.4,b+.3,b-3.2,4.4,3.6,5.3,False)
    for s0,s1 in((-a,-4.8),(4.8,a)): M.solid(N_,s0,s1,-.4,4.0,b-.7,b,'brick',OG,'lrftb')
    for sg in(-1,1): Q=Frame(F.o,F.ang+90*sg,y0); w=[-(b-dp)-.2,-b] if Q.r@F.n>0 else [b-dp+.2,b]; w=sorted(w); M.solid(Q,w[0],w[1],-.4,4.0,a-.6,a,'brick',OG,'lrftb')
    [M.flood(F,(c_,.8,b+11),(c_*.5,6,b),3600) for c_ in(-8,8)]
    M.cur=3; F=Frame((172.8,332.7),2,y0); mosque(M,F); turret(M,(188.5,322.0),y0,8.6,1.02)
    M.cur=4; F=Frame((342.2,558.9),98.7,FT['oqsaroy']['y0']+.02); tomb(M,F,7.7,9.9,9.8,oct_=2.6,r=5.2,H=6.2,drum=4.2,butt=False,iwan=True); [M.flood(F,(a_,.8,17),(a_*.4,9,8),4200) for a_ in(-8,8)]
WD=(.66,.42,.24)
def mosque(M,F):
    """white walls behind a tall porch on carved wooden posts, a painted ceiling, a brick floor waist high; F looks out of the porch"""
    a,d0,d1,d2=11.0,-8.8,1.6,8.6; g=1.1; h=6.2; M.terrace(F,sbox(-a,d1,a,d2+.4),g,-.4,'brick','brick',OG,steps=((-2.2,2.2,d2+.4,5,.34),))
    for sg,x in((-1,-a),(1,a)): Q=edgef(F,x,0,sg); k=1 if Q.r@F.n>0 else -1; M.poly(Q,sbox(min(k*d0,k*d1),-.4,max(k*d0,k*d1),h+.5),0,'brick',OG)
    M.poly(F,sbox(-a,-.4,a,h+.5),d0,'brick',OG,back=True); ho=[]
    for x in(-8.6,-5.4,5.4,8.6): ho.append(sbox(x-.65,g+.9,x+.65,g+3.3)); M.reveal(F,[(x-.65,g+.9),(x-.65,g+3.3),(x+.65,g+3.3),(x+.65,g+.9),(x-.65,g+.9)],d1,d1-.25,'plaster'); M.misc(F,x-.65,x+.65,g+.9,g+3.3,d1-.25,1)
    for x in(-3.2,0,3.2): B=arch(1.5,g,g+2.3,g+2.8,4,x); ho.append(Polygon(B)); M.reveal(F,B,d1,d1-.3,'plaster'); M.poly(F,Polygon(B),d1-.3,'plaster',WD); M.misc(F,x-.7,x+.7,g,g+2.35,d1-.27,0)
    M.poly(F,sbox(-a,g,a,h-.4).difference(unary_union(ho).buffer(.001)),d1,'plaster',(1.03,1.02,.99)); M.band(F,(-a,h-1.0),(a,h-1.0),.6,'flo',d1+.01)
    M.floor(F,sbox(-a,d1,a,d2),h-.42,'star8b',(.86,.62,.48),up=-1); M.floor(F,sbox(-a-.35,d0,a+.35,d2+.35),h+.5,'tin',(.72,.74,.76))
    for sg,x in((-1,-a-.35),(1,a+.35)): Q=edgef(F,x,0,sg); k=1 if Q.r@F.n>0 else -1; M.band(Q,(min(k*d1,k*(d2+.35)),h-.45),(max(k*d1,k*(d2+.35)),h-.45),.95,'flo',0); M.poly(Q,sbox(min(k*d0,k*d1),h-.0,max(k*d0,k*d1),h+.5),0,'brick',OG)
    M.floor(F,sbox(-a-.35,d2,a+.35,d2+.35),h-.45,'plaster',WD,up=-1); M.band(F,(-a-.35,h-.45),(a+.35,h-.45),.95,'flo',d2+.35)
    M.solid(F,-3.1,3.1,h+.45,h+1.7,d2-1.2,d2+.4,'brick',OG,'lrfbt'); M.band(F,(-2.9,h+.62),(2.9,h+.62),.9,'cha',d2+.42)
    for x in(-10.4,-6.5,-2.6,2.6,6.5,10.4):
        c=F.p(x,0,d2-.35); C=(c[0],c[2]); M.lathe(C,F.y0+g,[(.34,0),(.36,.25),(.22,.38)],'marble',8,su=1); M.lathe(C,F.y0+g,[(.17,.36),(.27,.62),(.25,.85),(.15,1.05),(.17,1.3),(.145,h-g-1.05),(.17,h-g-.95),(.34,h-g-.45)],'plaster',10,WD,su=1)
if __name__=='__main__':
    for n in sys.argv[2].split(','):
        M=Mon(); globals()[n](M)
        for m,cur in((('regA',(1,2)),('regB',(3,4,5))) if n=='registan' else ((n,None),)): D=M.pack(2048,cur=cur); np.savez_compressed(f'{W}/out/new_{m}.npz',FL=np.array(M.fl,np.float32),**D); print(m,'OK',D['V'].min(0).round(1),D['V'].max(0).round(1),'groups',np.unique(D['G'],return_counts=True))
