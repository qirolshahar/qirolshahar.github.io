# the shapes of the two underpasses: floors, walls, columns, parapets, lamps; each face has its own strip of the picture of light.
# under.py -> out/under.pkl   layers: numbers of the ground pictures (export.py LAY); 100 the clad wall, 101 bare concrete, 102 a lamp, 103 painted steel
import json,pickle,math,sys,numpy as np
sys.path.insert(0,'/tmp/claude-0/s/512271166213/scratchpad/sam4/py'); from own import Own
S='/tmp/claude-0/s/512271166213/scratchpad/sam4/out/'; U=json.load(open(S+'under.json')); G=json.load(open(S+'layout2.json'))['land']; H=np.array(G['h']); GX,GZ,ST=G['x0'],G['z0'],G['step']
def hgt(x,z):
    u=(np.asarray(x)-GX)/ST; v=(np.asarray(z)-GZ)/ST; i=np.clip(u.astype(int),0,H.shape[1]-2); j=np.clip(v.astype(int),0,H.shape[0]-2); a=u-i; b=v-j; h00,h10,h01,h11=H[j,i],H[j,i+1],H[j+1,i],H[j+1,i+1]; return np.where(a+b<1,h00+(h10-h00)*a+(h01-h00)*b,h11+(h01-h11)*(1-a)+(h10-h11)*(1-b))
D=5.0; PAD=2; OUT=[]; ASPH,SLAB,STONE,KERB,GDARK,PAINT=0,3,9,10,14,12
name_up=lambda q:False      # which side of the bridge the water main runs: upstream (east)
for q in U:
    s_,P,N,g,y,hw,off=[np.array(q[k],float) for k in('s','p','n','g','y','hw','off')]; a,b=q['deck']; e0,e1=q['open']; cw=q['cw']; tram=q['tram']; I=lambda A,s:np.interp(s,s_,A); WT=q['wall']; SL=.95
    def pt(s,o): return np.stack([I(P[:,0],s)+I(N[:,0],s)*o,I(P[:,1],s)+I(N[:,1],s)*o],-1)
    def gr(s,o): c=pt(s,o); return hgt(c[...,0],c[...,1])
    O=Own(q['name'])
    def add(v,uv,layer,tint,want,solid=True): O.add(v,uv,layer,tint,want,solid)
    # the stations: every 2 m, and the ends of the deck exactly
    def st(sa,sb): n=max(1,round((sb-sa)/2)); return np.linspace(sa,sb,n+1)
    if q.get('up'): import over; OUT+=over.build(q,hgt); continue
    if q.get('canal'):
        fy=lambda s:I(y,s); W1=(1,1,1); UPV=(0,1,0); T_=lambda s:I(g,s); hw_=float(hw[0]); BW=2.9; WATER,GREEN,SOIL,WALL=17,7,16,STONE
        def strip(sa,sb,o0,y0,o1,y1,layer,tint,want,solid=True,flat=False):
            s=st(sa,sb); p0,p1=pt(s,np.full(len(s),o0)),pt(s,np.full(len(s),o1)); y0=y0(s) if callable(y0) else y0; y1=y1(s) if callable(y1) else y1; v=np.stack([np.stack([p0[:,0],np.broadcast_to(y0,len(s)),p0[:,1]],1),np.stack([p1[:,0],np.broadcast_to(y1,len(s)),p1[:,1]],1)])
            uv=v[:,:,[0,2]] if layer in(WATER,GREEN,SOIL) else np.stack([np.stack([s,np.zeros(len(s))],1),np.stack([s,np.abs(v[1,:,1]-v[0,:,1])+abs(o1-o0)],1)]); w=np.asarray(want,float)
            if w.shape==(2,): c=len(s)//2; w=np.array([I(N[:,0],s[c])*w[0],w[1],I(N[:,1],s[c])*w[0]])
            add(v,uv,layer,tint,w,solid)
        bk=lambda s,o:fy(s)+.12+(T_(s)-.30-fy(s)-.12)*(abs(o)-BW)/(hw_-.35-BW)      # the slope of the bank
        for sa,sb,kind in((e0,a,'open'),(a,b,'deck'),(b,e1,'open')):
            strip(sa,sb,-BW-.3,fy,BW+.3,fy,WATER,W1,UPV)
            for sg in(-1,1):
                if kind=='open':
                    o_=[BW,BW+.9,BW+2.2,hw_-.35]
                    for k in range(3): strip(sa,sb,sg*o_[k],lambda s,o=o_[k]:bk(s,o)-(.25 if o==BW else 0),sg*o_[k+1],lambda s,o=o_[k+1]:bk(s,o),101 if k==0 else GREEN,(.80,.79,.74) if k==0 else (W1 if k==2 else (.86,.92,.82)),(-sg,1.0))
                    strip(sa,sb,sg*(hw_-.35),lambda s:T_(s)-.30,sg*(hw_-.35),lambda s:T_(s)+.16,WALL,(.95,.94,.92),(-sg,0)); strip(sa,sb,sg*(hw_-.35),lambda s:T_(s)+.16,sg*(hw_+WT),lambda s:T_(s)+.16,WALL,(.95,.94,.92),UPV); strip(sa,sb,sg*(hw_+WT),lambda s,sg=sg:gr(s,np.full(len(s),sg*(hw_+WT)))-.2,sg*(hw_+WT),lambda s:T_(s)+.16,WALL,(.95,.94,.92),(sg,0))
                else:
                    strip(sa,sb,sg*BW,lambda s:fy(s)-.2,sg*BW,lambda s:fy(s)+.7,101,(.84,.83,.79),(-sg,0)); strip(sa,sb,sg*BW,lambda s:fy(s)+.7,sg*hw_,lambda s:fy(s)+.7,101,(.80,.79,.75),UPV)
                    strip(sa,sb,sg*hw_,lambda s:fy(s)+.7,sg*hw_,lambda s:T_(s)-.5,101,(.86,.85,.81),(-sg,0))
        # the railings along both banks and over the bridge: posts, three rails, thin bars between
        STEEL=103; COLR=(.16,.24,.30)
        def rail(A_,B_,ya,yb,h=1.05,bars=.22,base=0.):
            A_=np.array(A_,float); B_=np.array(B_,float); L_=np.hypot(*(B_-A_)); 
            if L_<.4: return
            u=(B_-A_)/L_; v=np.array([-u[1],u[0]]); up=lambda t:ya+(yb-ya)*t/L_
            O.box(A_+u*.04,u,v,.07,.07,ya+base,ya+base+h+.06,STEEL,COLR,solid=False)
            for hh,th in((.10,.035),(h-.17,.030),(h,.05)):
                for sd in(-1,1): c0,c1=A_+v*sd*.02,B_+v*sd*.02; O.quad((c0[0],ya+base+hh-th/2,c0[1]),(c1[0],yb+base+hh-th/2,c1[1]),(c1[0],yb+base+hh+th/2,c1[1]),(c0[0],ya+base+hh+th/2,c0[1]),STEEL,COLR,(v[0]*sd,0,v[1]*sd))
                c0,c1=A_-v*.02,A_+v*.02; d0,d1=B_-v*.02,B_+v*.02; O.quad((c0[0],ya+base+hh+th/2,c0[1]),(d0[0],yb+base+hh+th/2,d0[1]),(d1[0],yb+base+hh+th/2,d1[1]),(c1[0],ya+base+hh+th/2,c1[1]),STEEL,COLR,UPV,solid=False)
            n_=max(1,int(L_/bars)); VS=[]; FS=[]; NS=[]
            for i in range(1,n_):
                t=i*L_/n_; c=A_+u*t; y0=up(t)+base+.10; y1=y0+h-.27; k=len(VS)
                for w_ in(u*.011+v*0,v*.011):
                    k=len(VS); VS+=[(c[0]-w_[0],y0,c[1]-w_[1]),(c[0]+w_[0],y0,c[1]+w_[1]),(c[0]+w_[0],y1,c[1]+w_[1]),(c[0]-w_[0],y1,c[1]-w_[1])]; NS+=[(v[0],.3,v[1])]*4; FS+=[(k,k+1,k+2),(k,k+2,k+3),(k,k+2,k+1),(k,k+3,k+2)]
            if VS: O.raw(np.array(VS),np.array(NS,float),np.zeros((len(VS),2)),np.array(FS),STEEL,COLR)
        O.quad((0,-900,0),(1,-900,0),(1,-899,0),(0,-899,0),STEEL,COLR,(0,0,1),solid=False) if False else None
        for sg in(-1,1):
            for sa,sb in((e0,a),(b,e1)):
                s=np.linspace(sa,sb,max(2,int(round((sb-sa)/2.5)))+1); c=pt(s,np.full(len(s),sg*(hw_+.05))); yy=T_(s)
                for i in range(len(s)-1): rail(c[i],c[i+1],float(yy[i])+.16,float(yy[i+1])+.16,h=.95)
        ce=lambda s:np.minimum(gr(s,0*s),np.minimum(gr(s,0*s-hw_),gr(s,0*s+hw_)))-.95
        s=st(a,b); p0,p1=pt(s,np.full(len(s),-hw_)),pt(s,np.full(len(s),hw_)); add(np.stack([np.stack([p0[:,0],ce(s),p0[:,1]],1),np.stack([p1[:,0],ce(s),p1[:,1]],1)]),np.stack([np.stack([s,0*s],1),np.stack([s,0*s+2*hw_],1)]),101,(.80,.80,.78),(0,-1,0))
        for s0,sd in((a,-1),(b,1)):      # the side of the bridge: a beam, a low plinth, the railing on it
            o=np.linspace(-(hw_+WT),hw_+WT,13); s1=s0+sd*.45; pp=lambda s,oo:pt(np.full(len(oo),s),oo); top=gr(np.full(13,s0),o)+.34; yl=float(ce(np.array([s0]))[0]); d=pt(np.array([s1]),np.array([0.]))-pt(np.array([s0]),np.array([0.])); d=(d/np.linalg.norm(d))[0]
            def face(sA,yA,sB,yB,layer,tint,want): A1,B1=pp(sA,o),pp(sB,o); yA=np.broadcast_to(yA,13); yB=np.broadcast_to(yB,13); h=np.abs(yB-yA).mean()+abs(sA-sB); add(np.stack([np.stack([A1[:,0],yA,A1[:,1]],1),np.stack([B1[:,0],yB,B1[:,1]],1)]),np.stack([np.stack([o,np.zeros(13)],1),np.stack([o,np.full(13,h)],1)]),layer,tint,want)
            face(s1,yl-.25,s1,top,101,(.96,.95,.92),(d[0],0,d[1])); face(s1,top,s0,top,STONE,(.95,.94,.92),UPV); face(s0,top-.6,s0,top,STONE,(.95,.94,.92),(-d[0],0,-d[1])); face(s1,yl-.25,s0,yl-.25,101,(.8,.8,.78),(0,-1,0)); face(s0,yl-.25,s0,yl+.02,101,(.8,.8,.78),(-d[0],0,-d[1]))
            c=pp(s0+sd*.22,o)
            for i in range(12): rail(c[i],c[i+1],float(top[i]),float(top[i+1]),h=.95)
        for s0,sd in((e0,1),(e1,-1)):      # where our map ends the water goes into a culvert
            o=np.linspace(-(hw_+WT),hw_+WT,9); c=pt(np.full(9,s0),o); y0=float(fy(np.array([s0]))[0]); yt=gr(np.full(9,s0),o)+.16; d=(pt(np.array([s0+sd]),np.array([0.]))-pt(np.array([s0]),np.array([0.])))[0]; add(np.stack([np.stack([c[:,0],np.full(9,y0-.3),c[:,1]],1),np.stack([c[:,0],yt,c[:,1]],1)]),np.stack([np.stack([o,np.zeros(9)],1),np.stack([o,yt-y0],1)]),101,(.86,.85,.81),(d[0],0,d[1]))
            r=2.2; ang=np.linspace(0,math.pi,13); e=pt(np.full(13,s0+sd*.03),np.cos(ang)*r); add(np.stack([np.stack([e[:,0],np.full(13,y0-.1),e[:,1]],1),np.stack([e[:,0],y0+.3+np.sin(ang)*1.7,e[:,1]],1)]),np.zeros((2,13,2)),GDARK,(.10,.10,.10),(d[0],0,d[1]),False)
        # the water main beside the bridge, painted light blue, on two saddles
        s0=b+3.0 if name_up(q) else a-3.0; o=np.linspace(-(hw_+3),hw_+3,17); c=pt(np.full(17,s0),o); yp=float(T_(np.array([s0]))[0])+.75; ax=np.array([c[-1][0]-c[0][0],0,c[-1][1]-c[0][1]]); ax/=np.linalg.norm(ax); sx=np.array([-ax[2],0,ax[0]])
        for k in range(12):
            q0,q1=2*math.pi*k/12,2*math.pi*(k+1)/12; off0=sx*math.cos(q0)*.32+np.array([0,math.sin(q0)*.32,0]); off1=sx*math.cos(q1)*.32+np.array([0,math.sin(q1)*.32,0]); C=np.stack([c[:,0],np.full(17,yp),c[:,1]],1); add(np.stack([C+off0,C+off1]),np.stack([np.stack([o,0*o],1),np.stack([o,0*o+.17],1)]),STEEL,(.36,.58,.68),tuple(off0+off1),k%3==0)
        for sg in(-1,1):
            c=pt(np.array([s0]),np.array([sg*(hw_+2.6)]))[0]; O.box(c,np.array([ax[0],ax[2]]),np.array([sx[0],sx[2]]),.8,1.0,yp-1.6,yp+.05,101,(.86,.85,.81))
        O.extra=dict(lamps=[],cols=[]); OUT.append(O.done()); continue
    parts=[(e0,a,'open'),(a,b,'deck'),(b,e1,'open')]
    fy=lambda s:I(y,s)
    def band(sa,sb,o0,dy0,o1,dy1,layer,tint,want,ref=fy,uvv=None,**kw):
        s=st(sa,sb); A=o0(s) if callable(o0) else np.full(len(s),o0); B=o1(s) if callable(o1) else np.full(len(s),o1); r0=ref(s) if not isinstance(ref,tuple) else ref[0](s); r1=ref(s) if not isinstance(ref,tuple) else ref[1](s)
        p0,p1=pt(s,A),pt(s,B); y0=r0+dy0; y1=r1+dy1; v=np.stack([np.stack([p0[:,0],y0,p0[:,1]],1),np.stack([p1[:,0],y1,p1[:,1]],1)])
        if layer<100 and abs(np.mean(y0-y1))<.3 and np.mean(np.abs(A-B))>.3: uv=v[:,:,[0,2]]
        else:
            h=np.hypot(A-B,y1-y0); 
            if uvv=='top': uv=np.stack([np.stack([s,np.zeros(len(s))],1),np.stack([s,-(y1-y0)],1)])      # measured from the first line (the floor) up
            else: uv=np.stack([np.stack([s,np.zeros(len(s))],1),np.stack([s,h],1)])
        w=np.asarray(want,float)
        if w.shape==(2,): c=int(len(s)/2); w=np.array([I(N[:,0],s[c])*w[0],w[1],I(N[:,1],s[c])*w[0]])
        add(v,uv,layer,tint,w,**kw)
    UPV=(0,1,0); W1=(1,1,1)
    HW=lambda sg:(lambda s:sg*I(hw,s)); OF=lambda sg,d:(lambda s:sg*(I(off,s)+d)); mi=-cw/2
    for sa,sb,kind in parts:
        for sg in(-1,1):
            band(sa,sb,OF(sg,mi),0,OF(sg,cw/2),0,ASPH,W1,UPV)                                     # the carriageway
            band(sa,sb,OF(sg,cw/2),0,OF(sg,cw/2),.18,KERB,W1,(-sg,0)); band(sa,sb,OF(sg,cw/2),.18,HW(sg),.18,KERB,W1,UPV)      # the high kerb at the wall
            for o in(mi+.22,cw/2-.22): band(sa,sb,OF(sg,o-.07),.012,OF(sg,o+.07),.012,PAINT,W1,UPV,solid=False)
            s=sa+1.0
            while s+3<sb-.5: band(s,s+3,OF(sg,-.07),.012,OF(sg,.07),.012,PAINT,W1,UPV,solid=False); s+=9.0
        if tram:
            for sg in(-1,1): band(sa,sb,OF(sg,mi),0,OF(sg,mi),.14,KERB,W1,(sg,0)); band(sa,sb,OF(sg,mi),.14,OF(sg,mi-.30),.14,KERB,W1,UPV)
            band(sa,sb,OF(-1,mi-.30),.05,OF(1,mi-.30),.05,SLAB,(.86,.86,.86),UPV)
            for sg in(-1,1): band(sa,sb,OF(sg,mi-.30),.14,OF(sg,mi-.30),.05,KERB,W1,(-sg,0))
        elif kind=='deck':
            for sg in(-1,1): band(sa,sb,OF(sg,mi),0,OF(sg,mi),4.75,101,(.92,.92,.90),(sg,0))
        else:
            for sg in(-1,1): band(sa,sb,OF(sg,mi),0,OF(sg,mi-.12),.82,101,(.88,.88,.86),(sg,.3))
            band(sa,sb,OF(-1,mi-.12),.82,OF(1,mi-.12),.82,101,(.88,.88,.86),UPV)
    if tram:      # the rails
        for k,(r0) in enumerate([-1,1]):
            for u in(-.76,.76):
                f=(lambda s,r0=r0,u=u:np.interp(s,q['s'],np.interp(q['s'],*q['tr'][k]))+u) if q.get('tr') else (lambda s,r0=r0,u=u:np.full(len(s),r0*2.05+u))
                band(e0,e1,lambda s,f=f:f(s)-.055,.066,lambda s,f=f:f(s)+.055,.066,GDARK,(.75,.72,.70),UPV,solid=False)
    # walls: clad with stone, a frieze of blue tiles; above the street a parapet with a hand rail
    for sg in(-1,1):
        tp=lambda s,sg=sg:gr(s,sg*(I(hw,s)+WT/2)); ed=lambda s,sg=sg:gr(s,sg*(I(hw,s)+WT))
        for sa,sb in((e0,a),(b,e1)):
            n=st(sa,sb); dp=tp(n)-fy(n); ok=n[dp>.25]; 
            if len(ok)<2: continue
            u0,u1=ok[0],ok[-1]; hp=.95
            band(u0,u1,HW(sg),.18,HW(sg),hp,100,W1,(-sg,0),ref=(fy,tp),uvv='top'); band(u0,u1,HW(sg),hp,lambda s,sg=sg:sg*(I(hw,s)+WT),hp,STONE,(.95,.94,.92),UPV,ref=tp)
            band(u0,u1,lambda s,sg=sg:sg*(I(hw,s)+WT),-.25,lambda s,sg=sg:sg*(I(hw,s)+WT),hp,STONE,(.95,.94,.92),(sg,0),ref=(ed,tp))
            for u,sd in((u0,-1),(u1,1)):      # the blunt ends
                if abs(u-(a if sa==e0 else b))<.1: continue
                A_=np.array([sg*I(hw,u),sg*(I(hw,u)+WT)]); c=pt(np.array([u,u]),A_); yb=min(float(fy(np.array([u]))[0]),float(ed(np.array([u]))[0]))-.1; yt=float(tp(np.array([u]))[0])+hp; t=np.array([-I(N[:,1],u),0,I(N[:,0],u)])*-1
                v=np.array([[(c[0,0],yb,c[0,1]),(c[1,0],yb,c[1,1])],[(c[0,0],yt,c[0,1]),(c[1,0],yt,c[1,1])]]); d=pt(np.array([u+sd]),np.array([0.]))-pt(np.array([u]),np.array([0.])); add(v,np.array([[(0,0),(WT,0)],[(0,yt-yb),(WT,yt-yb)]]),STONE,(.95,.94,.92),(d[0,0],0,d[0,1]))
    ce=lambda s:np.minimum(gr(s,0*s),np.minimum(gr(s,-I(hw,s)),gr(s,I(hw,s))))-SL
    for sg in(-1,1): band(a,b,HW(sg),.18,HW(sg),0,100,W1,(-sg,0),ref=(fy,ce),uvv='top')
    band(a,b,HW(-1),0,HW(1),0,101,(.80,.80,.78),(0,-1,0),ref=ce)
    for s0,sd in((a,-1),(b,1)):      # the front of the deck: a beam with a parapet, between the walls
        o=np.linspace(-(I(hw,s0)+WT),I(hw,s0)+WT,15); th=.40; s1=s0+sd*th; pp=lambda s,oo:pt(np.full(len(oo),s),oo); yl=float(ce(np.array([s0]))[0]); yt=gr(np.full(15,s0),o)+1.0; d=pt(np.array([s1]),np.array([0.]))-pt(np.array([s0]),np.array([0.])); d=(d/np.linalg.norm(d))[0]
        def face(sA,yA,sB,yB,layer,tint,want):
            p0,p1=pp(sA,o),pp(sB,o); yA=np.broadcast_to(yA,15); yB=np.broadcast_to(yB,15); h=np.abs(yB-yA).mean()+abs(sA-sB); add(np.stack([np.stack([p0[:,0],yA,p0[:,1]],1),np.stack([p1[:,0],yB,p1[:,1]],1)]),np.stack([np.stack([o,np.zeros(15)],1),np.stack([o,np.full(15,h)],1)]),layer,tint,want)
        ins=o.copy(); face(s1,yl-.0,s1,yt,101,(.96,.95,.92),(d[0],0,d[1])); face(s1,yt,s0,yt,STONE,(.95,.94,.92),UPV); face(s0,gr(np.full(15,s0),o)-.1,s0,yt,STONE,(.95,.94,.92),(-d[0],0,-d[1])); face(s1,yl,s0,yl,101,(.8,.8,.78),(0,-1,0))
        # a blue band with a white edge on the beam
        yb0=yl+.30; p=pp(s1+sd*.012,o); 
        for h0,h1,c in((.0,.42,(.10,.26,.55)),(.42,.50,(1,1,1)),(-.08,.0,(1,1,1))): add(np.stack([np.stack([p[:,0],np.full(15,yb0+h0),p[:,1]],1),np.stack([p[:,0],np.full(15,yb0+h1),p[:,1]],1)]),np.stack([np.stack([o,np.zeros(15)],1),np.stack([o,np.full(15,h1-h0)],1)]),103,c,(d[0],0,d[1]),solid=False)
    # columns between the streets and the tram
    COL=[]
    if tram:
        s=a+3.0
        while s<b-2:
            for sg in(-1,1):
                o=sg*(float(I(off,s))+mi-.32); c=[pt(np.array([s+i]),np.array([o+j]))[0] for i,j in((-.32,-.24),(.32,-.24),(.32,.24),(-.32,.24))]; y0=float(fy(np.array([s]))[0]); y1=float(ce(np.array([s]))[0]); m_=np.mean(c,0); COL.append([float(m_[0]),y0,float(m_[1]),float(math.atan2(I(N[:,1],s),I(N[:,0],s))),y1-y0])
                for i in range(4):
                    p,r=c[i],c[(i+1)%4]; w=np.linalg.norm(r-p); out=(p+r)/2-m_; add(np.array([[(p[0],y0,p[1]),(r[0],y0,r[1])],[(p[0],y1,p[1]),(r[0],y1,r[1])]]),np.array([[(0,0),(w,0)],[(0,y1-y0),(w,y1-y0)]]),101,(.93,.93,.91),(out[0],0,out[1]),solid=False)
            s+=6.0
    # lamps under the deck: a row over each carriageway
    LMP=[]; s=a+2.0
    while s<b-1:
        for sg in(-1,1):
            for du in((-1.75,1.75) if s-a<22 or b-s<22 else (0,)):      # near the mouths twice as many
                o=sg*float(I(off,s))+du; yy=float(ce(np.array([s]))[0])-.07; c=[pt(np.array([s+i]),np.array([o+j]))[0] for i,j in((-.7,-.11),(.7,-.11),(-.7,.11),(.7,.11))]; add(np.array([[(c[0][0],yy,c[0][1]),(c[1][0],yy,c[1][1])],[(c[2][0],yy,c[2][1]),(c[3][0],yy,c[3][1])]]),np.array([[(0,0),(1,0)],[(0,1),(1,1)]]),102,(1,1,1),(0,-1,0),solid=False); m_=np.mean(c,0); LMP.append([float(m_[0]),yy,float(m_[1])])
        s+=4.0
    O.extra=dict(lamps=LMP,cols=COL); OUT.append(O.done())
pickle.dump(OUT,open(S+'under.pkl','wb'))
