# the shapes of the two underpasses: floors, walls, columns, parapets, lamps; each face has its own strip of the picture of light.
# under.py -> out/under.pkl   layers: numbers of the ground pictures (export.py LAY); 100 the clad wall, 101 bare concrete, 102 a lamp, 103 painted steel
import json,pickle,math,sys,numpy as np
sys.path.insert(0,'/tmp/claude-0/s/512271166213/scratchpad/sam3/py'); from own import Own
S='/tmp/claude-0/s/512271166213/scratchpad/sam3/out/'; U=json.load(open(S+'under.json')); G=json.load(open(S+'layout2.json'))['land']; H=np.array(G['h']); GX,GZ,ST=G['x0'],G['z0'],G['step']
def hgt(x,z):
    u=(np.asarray(x)-GX)/ST; v=(np.asarray(z)-GZ)/ST; i=np.clip(u.astype(int),0,H.shape[1]-2); j=np.clip(v.astype(int),0,H.shape[0]-2); a=u-i; b=v-j; h00,h10,h01,h11=H[j,i],H[j,i+1],H[j+1,i],H[j+1,i+1]; return np.where(a+b<1,h00+(h10-h00)*a+(h01-h00)*b,h11+(h01-h11)*(1-a)+(h10-h11)*(1-b))
D=5.0; PAD=2; OUT=[]; ASPH,SLAB,STONE,KERB,GDARK,PAINT=0,3,9,10,14,12
for q in U:
    s_,P,N,g,y,hw,off=[np.array(q[k],float) for k in('s','p','n','g','y','hw','off')]; a,b=q['deck']; e0,e1=q['open']; cw=q['cw']; tram=q['tram']; I=lambda A,s:np.interp(s,s_,A); WT=q['wall']; SL=.95
    def pt(s,o): return np.stack([I(P[:,0],s)+I(N[:,0],s)*o,I(P[:,1],s)+I(N[:,1],s)*o],-1)
    def gr(s,o): c=pt(s,o); return hgt(c[...,0],c[...,1])
    O=Own(q['name'])
    def add(v,uv,layer,tint,want,solid=True): O.add(v,uv,layer,tint,want,solid)
    # the stations: every 2 m, and the ends of the deck exactly
    def st(sa,sb): n=max(1,round((sb-sa)/2)); return np.linspace(sa,sb,n+1)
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
