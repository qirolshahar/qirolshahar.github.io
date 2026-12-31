# the bridge over the railway on Motrid street, as the street photographs show it: ramps between walls of stone, four lanes, steel
# guard rails, walks behind panels of cast lattice, lamps with two arms; and the lattice as a mesh of its own (it is seen through)
import math,numpy as np
from own import Own
ASPH,PAINT,KERB=0,12,10; STONE,CONC,LAMP,STEEL,GALV=104,101,102,103,111; W1=(1,1,1); UPV=(0,1,0)
def build(q,hgt):
    s_,P,N,g,y,foot=[np.array(q[k],float) for k in('s','p','n','g','y','foot')]; a,b=q['deck']; e0,e1=q['open']; I=lambda A,s:np.interp(s,s_,A); c=(a+b)/2; HR,HE=7.4,8.8
    O=Own(q['name']); R=Own(q['name']+'_net',D=3.0)
    pt=lambda s,o:np.stack([I(P[:,0],s)+I(N[:,0],s)*o,I(P[:,1],s)+I(N[:,1],s)*o],-1); fy=lambda s:I(y,s); gr=lambda s,o:(lambda c_:hgt(c_[...,0],c_[...,1]))(pt(s,o)); ft=lambda s:I(foot,s)
    st=lambda sa,sb,d=2.:np.linspace(sa,sb,max(1,round((sb-sa)/d))+1)
    def band(T,sa,sb,o0,y0,o1,y1,layer,tint,want,plan=False,d=2.,v0=0.,**kw):
        """a band along the road between two lines: how far out (o) and how high (y, over the road's level unless it is a function)"""
        s=st(sa,sb,d); f=lambda v:np.broadcast_to(v(s),len(s)) if callable(v) else np.full(len(s),float(v)); A,B=f(o0),f(o1); Y0=f(y0)+(0 if callable(y0) else fy(s)); Y1=f(y1)+(0 if callable(y1) else fy(s)); p0,p1=pt(s,A),pt(s,B); v=np.stack([np.stack([p0[:,0],Y0,p0[:,1]],1),np.stack([p1[:,0],Y1,p1[:,1]],1)])
        uv=v[:,:,[0,2]] if plan else np.stack([np.stack([s,np.full(len(s),v0)],1),np.stack([s,v0+np.hypot(A-B,Y1-Y0)],1)]); w=np.asarray(want,float)
        if w.shape==(2,): k=len(s)//2; w=np.array([I(N[:,0],s[k])*w[0],w[1],I(N[:,1],s[k])*w[0]])
        T.add(v,uv,layer,tint,w,**kw)
    def across(sA,yA,sB,yB,o0,o1,layer,tint,want,o0b=None,o1b=None,n=9):
        """a band across the road: from the line (sA, yA) to the line (sB, yB)"""
        oa=np.linspace(o0,o1,n); ob=np.linspace(o0 if o0b is None else o0b,o1 if o1b is None else o1b,n); pa,pb=pt(np.full(n,sA),oa),pt(np.full(n,sB),ob); f=lambda v,o:np.broadcast_to(v(o),n) if callable(v) else np.full(n,float(v)); ya,yb=f(yA,oa),f(yB,ob); O.add(np.stack([np.stack([pa[:,0],ya,pa[:,1]],1),np.stack([pb[:,0],yb,pb[:,1]],1)]),np.stack([np.stack([oa,0*oa],1),np.stack([ob,np.full(n,np.abs(yb-ya).mean()+abs(sA-sB))],1)]),layer,tint,want)
    # the carriageway and its lines
    for sg in(-1,1):
        band(O,e0,e1,0,0,sg*HR,0,ASPH,(.86,.86,.88),UPV,plan=True)
        for o in(.15,HR-.28): band(O,e0,e1,sg*(o-.065),.012,sg*(o+.065),.012,PAINT,W1,UPV,solid=False)
        s=e0+1.
        while s+3<e1: band(O,s,s+3,sg*3.62-.06,.012,sg*3.62+.06,.012,PAINT,W1,UPV,solid=False); s+=9.
        # the kerb, the walk, the edge beam
        band(O,e0,e1,sg*HR,0,sg*HR,.26,KERB,W1,(-sg,0)); band(O,e0,e1,sg*HR,.26,sg*(HR+.34),.26,KERB,W1,UPV); band(O,e0,e1,sg*(HR+.34),.26,sg*(HE-.25),.24,CONC,(.86,.85,.82),UPV)
        band(O,e0,e1,sg*(HE-.25),.24,sg*(HE-.25),.44,CONC,(.96,.95,.92),(-sg,0)); band(O,e0,e1,sg*(HE-.25),.44,sg*(HE+.05),.44,CONC,(.96,.95,.92),UPV)
        for sa,sb,dn in((e0,a,.62),(a,b,1.55),(b,e1,.62)): band(O,sa,sb,sg*(HE+.05),lambda s,dn=dn,sg=sg:np.maximum(fy(s)-dn,gr(s,sg*(HE+.05))-.3),sg*(HE+.05),.44,CONC,(.95,.94,.91),(sg,0))
        # the walls of the ramps lean a little; slabs of stone
        for sa,sb in((e0,a),(b,e1)):
            s=st(sa,sb); k=s[fy(s)-gr(s,sg*HE)>.75]
            if len(k)<2: continue
            u0,u1=k[0],k[-1]; band(O,u0,u1,lambda s,sg=sg:sg*ft(s),lambda s,sg=sg:gr(s,sg*ft(s))-.25,sg*HE,-.60,STONE,(.93,.90,.84),(sg,.2)); band(O,u0,u1,sg*HE,-.62,sg*(HE+.05),-.62,CONC,(.8,.8,.78),(0,-1,0),solid=False)
        # the guard rail: a folded band of steel on posts, seen from both sides
        o_=[(.10,.60),(.02,.68),(.09,.76),(.02,.84),(.10,.92)]
        for (u0,h0),(u1,h1) in zip(o_,o_[1:]):
            for w in(-1,1): band(O,e0+1,e1-1,sg*(HR+u0),h0,sg*(HR+u1),h1,GALV,(.74,.76,.78),(sg*w,(h1-h0)*0+.2*(1 if w*(u1-u0)<0 else -1)),d=4.,v0=h0-.6,solid=w<0)
        s=e0+2.
        while s<e1-1:
            z=pt(np.array([s]),np.array([sg*(HR+.17)]))[0]; t=np.array([I(N[:,0],s),I(N[:,1],s)]); u=np.array([-t[1],t[0]]); O.box(z,u,t,.10,.12,fy(s)+.24,fy(s)+.93,GALV,(.70,.72,.74),solid=False); s+=4.
        # the lattice between dark posts, a rail on top of it
        band(O,e0+.5,e1-.5,sg*(HE-.02),1.44,sg*(HE+.06),1.44,STEEL,(.30,.34,.38),UPV,d=4.,solid=False)
        for w in(-1,1): band(O,e0+.5,e1-.5,sg*(HE+.02+.04*w),1.38,sg*(HE+.02+.04*w),1.44,STEEL,(.30,.34,.38),(sg*w,0),d=4.,solid=False)
        band(O,e0+.5,e1-.5,sg*(HE-.10),.44,sg*(HE-.10),1.40,STEEL,W1,(-sg,0),d=4.) if False else None
        s=e0+.6; post=[]
        while s<e1-.4: post.append(s); s+=3.
        for i,s in enumerate(post):
            z=pt(np.array([s]),np.array([sg*(HE+.02)]))[0]; t=np.array([I(N[:,0],s),I(N[:,1],s)]); u=np.array([-t[1],t[0]]); O.box(z,u,t,.13,.13,fy(s)+.42,fy(s)+1.62,STEEL,(.17,.18,.20),solid=False)
        for i in range(0,len(post)-1,16):
            u0,u1=post[i],post[min(i+16,len(post)-1)]; band(R,u0,u1,sg*(HE+.02),.47,sg*(HE+.02),1.39,0,(.60,.62,.62),(-sg,0),d=3.,solid=True)
    # the lamps: a mast that parts in two arms, lattice between them
    H=[]
    def tube(path,rad,col,sides=6):
        path=np.array(path,float); n=len(path); T=np.gradient(path,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]; r=np.linspace(rad[0],rad[1],n); s0=pt_t; b1=np.array([s0[0],0,s0[1]]); b2=np.cross(T,b1); b2/=np.linalg.norm(b2,axis=1)[:,None]; l=np.r_[0,np.cumsum(np.linalg.norm(np.diff(path,axis=0),axis=1))]
        for k in range(sides):
            f0,f1=2*math.pi*k/sides,2*math.pi*(k+1)/sides; d0=b1*math.cos(f0)+b2*math.sin(f0); d1=b1*math.cos(f1)+b2*math.sin(f1); O.add(np.stack([path+d0*r[:,None],path+d1*r[:,None]]),np.stack([np.stack([l,0*l],1),np.stack([l,0*l+.1],1)]),GALV,col,(d0+d1)[0],solid=False)
    s=e0+10.; k=0
    while s<e1-6:
        for sg in(-1,1):
            t=np.array([I(N[:,0],s),I(N[:,1],s)])*sg; pt_t=np.array([-t[1],t[0]]); o=pt(np.array([s]),np.array([sg*(HE+.24)]))[0]; y0=float(fy(s)); W_=lambda d,h:(o[0]-t[0]*d,y0+h,o[1]-t[1]*d); COL=(.52,.60,.66)
            O.box(o,pt_t,t,.42,.42,y0-.6,y0+.55,CONC,(.9,.9,.88),solid=False)
            tube([W_(0,h) for h in(.5,2.,3.6)],(.115,.095),COL)
            inn=[(0,3.6),(.16,4.7),(.40,5.8),(.72,6.9),(1.15,8.),(1.75,9.05),(2.55,9.9),(3.35,10.35),(4.1,10.45)]; out=[(0,3.6),(-.16,4.5),(-.44,5.4),(-.86,6.15),(-1.4,6.65),(-1.95,6.80)]
            tube([W_(*p) for p in inn],(.085,.05),COL); tube([W_(*p) for p in out],(.075,.045),COL)
            for (d,h),dn in((inn[-1],1),(out[-1],-1)):
                c_=np.array(W_(d+.22*dn,h-.04)); O.box(c_[[0,2]],t,pt_t,.74,.24,c_[1]-.05,c_[1]+.06,STEEL,(.40,.43,.46),bottom=False,solid=False); e=[c_+np.array([t[0]*i*.33+pt_t[0]*j*.10,-.055,t[1]*i*.33+pt_t[1]*j*.10]) for i,j in((-1,-1),(1,-1),(1,1),(-1,1))]; O.quad(e[0],e[1],e[2],e[3],LAMP,W1,(0,-1,0),solid=False); H.append([float(c_[0]),float(c_[1]-.06),float(c_[2])])
            # the vase of lattice: between the arms, its top edge hangs
            m=[(inn[i],out[i]) for i in range(0,5)]; A_=np.array([W_(*p) for p,_ in m]); B_=np.array([W_(*p) for _,p in m]); up=np.array([p[1] for p,_ in m])-3.6; R.add(np.stack([A_,B_]),np.stack([np.stack([-np.array([p[0] for p,_ in m]),up],1),np.stack([-np.array([p[0] for _,p in m]),np.array([p[1] for _,p in m])-3.6],1)]),1,(.56,.64,.70),(pt_t[0],0,pt_t[1]),solid=False)
        s+=28.; k+=1
    # where the ramps end at the rails: the abutments, under the deck its beams, piers of four columns
    for s0,sd in((a,1),(b,-1)):
        d=(pt(np.array([s0+sd]),np.array([0.]))-pt(np.array([s0]),np.array([0.])))[0]; f0=float(ft(np.array([s0]))[0]); across(s0,lambda o:gr(np.full(len(o),s0),o)-.3,s0,float(fy(s0))-.40,-f0,f0,CONC,(.90,.89,.86),(d[0],0,d[1]),-HE,HE)
    band(O,a,b,-HE-.05,-.42,HE+.05,-.42,CONC,(.80,.80,.78),(0,-1,0))
    for o in np.linspace(-7.6,7.6,7):
        for w in(-1,1): band(O,a,b,o+.26*w,-1.50,o+.26*w,-.42,CONC,(.86,.85,.82),(w,0),solid=False)
        band(O,a,b,o-.26,-1.50,o+.26,-1.50,CONC,(.84,.83,.80),(0,-1,0),solid=False)
    for w in(-1,1): band(O,a,b,w*(HE+.05),-1.55,w*(HE-.30),-1.55,CONC,(.84,.83,.80),(0,-1,0),solid=False); band(O,a,b,w*(HE-.30),-1.55,w*(HE-.30),-.42,CONC,(.84,.83,.80),(-w,0),solid=False)
    for s0 in(c-10.6,c+10.6):
        t=np.array([I(N[:,0],s0),I(N[:,1],s0)]); u=np.array([-t[1],t[0]]); z=pt(np.array([s0]),np.array([0.]))[0]; yt=float(fy(s0))-1.50; O.box(z,t,u,16.6,1.05,yt-.85,yt,CONC,(.90,.89,.86),top=True,bottom=True)
        for o in(-6.6,-2.2,2.2,6.6):
            p=pt(np.array([s0]),np.array([o]))[0]; y0=float(gr(np.array([s0]),np.array([o]))[0])-.3; f=np.linspace(0,2*math.pi,15); r=.46; v=np.stack([np.stack([p[0]+np.cos(f)*r,0*f+y0,p[1]+np.sin(f)*r],1),np.stack([p[0]+np.cos(f)*r,0*f+yt-.85,p[1]+np.sin(f)*r],1)]); O.add(v,np.stack([np.stack([f*r,0*f],1),np.stack([f*r,0*f+yt-.85-y0],1)]),CONC,(.92,.91,.88),(1,0,0))
    O.extra=dict(lamps=H,cols=[],night=True); R.extra=dict(lamps=[],cols=[],net=True); return [O.done(),R.done()]
