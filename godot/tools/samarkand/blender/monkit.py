# parts of Timurid buildings as light real shapes: portals, deep vaulted bays, arcades, ribbed domes, minarets.
# lengths in metres; a frame has s along the wall (to the right for who looks at it), h up, d out of the wall
import numpy as np,math
import mapbox_earcut as earcut
from shapely.geometry import Polygon,box as sbox
from shapely.ops import unary_union
LAY=['ban_a','ban_b','ban_net','star8','star8b','star12w','star12b','hexnet','vine_b','vine_d','vine_g','bands','brick','dome','marble','honey','plaster','tin','misc','tiger_l','tiger_r','pan_a','pave']
SC=dict(ban_a=(6,6),ban_b=(4.2,4.2),ban_net=(3.2,3.2),star8=(1.5,1.5),star8b=(2.4,2.4),star12w=(4.6,3.98),pan_a=(2.3,3.98),pave=(2.4,2.4),star12b=(2.2,3.81),hexnet=(2.0,1.73),vine_b=(3.0,3.0),vine_d=(2.6,2.6),vine_g=(2.4,2.4),brick=(2.0,2.0),dome=(2.6,2.6),marble=(2.4,1.6),honey=(3.2,2.4),plaster=(3,3),tin=(3.6,3.6),misc=(1,1),tiger_l=(1,1),tiger_r=(1,1),bands=(4,4))
BAND=dict(ins=(0,232),kuf=(232,424),flo=(424,552),cha=(552,656),loz=(656,744),rope=(744,808),flo2=(808,904),kuf2=(904,1024))
W1=(1,1,1)
class Frame:
    def __init__(s,o,ang,y0=0.):
        a=math.radians(ang); s.o=np.array(o,float); s.n=np.array((math.cos(a),math.sin(a))); s.r=np.array((s.n[1],-s.n[0])); s.y0=y0; s.ang=ang
    def p(s,a,h,d): a,h,d=np.broadcast_arrays(np.asarray(a,float),np.asarray(h,float),np.asarray(d,float)); return np.stack([s.o[0]+s.r[0]*a+s.n[0]*d,s.y0+h,s.o[1]+s.r[1]*a+s.n[1]*d],-1)
    def v(s,a,h,d): return np.array((s.r[0]*a+s.n[0]*d,h,s.r[1]*a+s.n[1]*d))
    def sub(s,a,d,turn): return Frame(s.o+s.r*a+s.n*d,s.ang+turn,s.y0)      # turn: degrees, + turns the outward side towards -s ... see turn90
def archcurve(u,a=.54): u=np.clip(np.abs(u),0,1); return a*np.sqrt(np.clip(1-u**2.1,0,1))+(1-a)*(1-u)
def arch(w,h0,hs,ha,k=7,sc=0.):
    f=np.linspace(0,math.pi/2,k+1); u=np.cos(f); L=[(-w/2*x,hs+(ha-hs)*float(archcurve(x))) for x in u]; L[-1]=(0,ha); R=[(-x,y) for x,y in L[:-1]][::-1]; P=[(-w/2,h0)]+L+R+[(w/2,h0)]; return [(x+sc,y) for x,y in P]
class Mon:
    def __init__(s): s.pc=[]; s.cur=1; s.fl=[]
    def add(s,P,N,UV,L,lay,tint,T,size): s.pc.append((np.asarray(P,np.float32),np.asarray(N,np.float32),np.asarray(UV,np.float32),np.asarray(L,np.float32),LAY.index(lay),tint,np.asarray(T,np.int32),(max(size[0],.05),max(size[1],.05)),s.cur))
    def grid(s,P,UV,lay,tint=W1,hint=None,smooth=True):
        P=np.asarray(P,float); a,b=P.shape[:2]; UV=np.asarray(UV,float)
        su=np.linalg.norm(np.diff(P,axis=1),axis=2).sum(1).max(); sv=np.linalg.norm(np.diff(P,axis=0),axis=2).sum(0).max(); u=np.r_[0,np.linalg.norm(np.diff(P,axis=1),axis=2).max(0).cumsum()]; v=np.r_[0,np.linalg.norm(np.diff(P,axis=0),axis=2).max(1).cumsum()]; u/=max(u[-1],1e-6); v/=max(v[-1],1e-6)
        L=np.stack(np.broadcast_arrays(u[None,:],v[:,None]),-1)
        du=np.gradient(P,axis=1); dv=np.gradient(P,axis=0); n=np.cross(du,dv); ln=np.linalg.norm(n,axis=2,keepdims=True); n=n/np.maximum(ln,1e-9)
        bad=ln[...,0]<1e-7
        if bad.any() and not bad.all(): n[bad]=n[~bad].mean(0)
        i=np.arange(a*b).reshape(a,b); q=np.stack([i[:-1,:-1],i[:-1,1:],i[1:,1:],i[1:,:-1]],-1).reshape(-1,4); fl=False
        if hint is not None:
            h=hint(P) if callable(hint) else np.broadcast_to(np.asarray(hint,float),P.shape); fl=(n*h).sum()<0
        if fl: n=-n; q=q[:,::-1]
        T=np.concatenate([q[:,[0,1,2]],q[:,[0,2,3]]])
        if smooth: s.add(P.reshape(-1,3),n.reshape(-1,3),UV.reshape(-1,2),L.reshape(-1,2),lay,tint,T,(su,sv))
        else:
            p=P.reshape(-1,3); t=T.ravel(); nn=np.repeat(np.cross(p[T[:,1]]-p[T[:,0]],p[T[:,2]]-p[T[:,0]]),3,0); nn/=np.maximum(np.linalg.norm(nn,axis=1,keepdims=True),1e-9); s.add(p[t],nn,UV.reshape(-1,2)[t],L.reshape(-1,2)[t],lay,tint,np.arange(len(t)).reshape(-1,3),(su,sv))
    def quad(s,A,B,C,D,uv,lay,tint=W1,hint=None): s.grid([[A,B],[D,C]],[[uv[0],uv[1]],[uv[3],uv[2]]],lay,tint,hint)
    # ---- flat things on a wall
    def rect(s,F,s0,s1,h0,h1,d,lay,tint=W1,uv=None,sc=None,o=(0,0)):
        x,y=sc or SC[lay]; u=uv or ((s0-o[0])/x,(s1-o[0])/x,-(h0-o[1])/y,-(h1-o[1])/y); s.quad(F.p(s0,h0,d),F.p(s1,h0,d),F.p(s1,h1,d),F.p(s0,h1,d),[(u[0],u[2]),(u[1],u[2]),(u[1],u[3]),(u[0],u[3])],lay,tint,F.v(0,0,1))
    def poly(s,F,g,d,lay,tint=W1,sc=None,o=(0,0),uvf=None,back=False):
        x,y=sc or SC[lay]
        for q in (g.geoms if hasattr(g,'geoms') else [g]):
            if q.geom_type!='Polygon' or q.area<1e-4: continue
            R=[np.array(r.coords[:-1]) for r in [q.exterior]+list(q.interiors)]; v=np.concatenate(R); T=np.asarray(earcut.triangulate_float64(v,np.cumsum([len(r) for r in R]).astype(np.uint32)),np.int32).reshape(-1,3)
            if not len(T): continue
            P=F.p(v[:,0],v[:,1],d); a=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]).sum(0); n=F.v(0,0,-1 if back else 1)
            if a@n<0: T=T[:,::-1]
            lo,hi=v.min(0),v.max(0); L=(v-lo)/np.maximum(hi-lo,1e-6); UV=np.stack([(v[:,0]-o[0])/x,-(v[:,1]-o[1])/y],1) if uvf is None else uvf(v); s.add(P,np.repeat(n[None],len(P),0),UV,L,lay,tint,T,hi-lo)
    def floor(s,F,g,h,lay,tint=W1,sc=None,up=1):      # g in (s,d)
        x,y=sc or SC[lay]
        for q in (g.geoms if hasattr(g,'geoms') else [g]):
            if q.geom_type!='Polygon' or q.area<1e-4: continue
            R=[np.array(r.coords[:-1]) for r in [q.exterior]+list(q.interiors)]; v=np.concatenate(R); T=np.asarray(earcut.triangulate_float64(v,np.cumsum([len(r) for r in R]).astype(np.uint32)),np.int32).reshape(-1,3); P=F.p(v[:,0],h,v[:,1]); a=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]]).sum(0)
            if a[1]*up<0: T=T[:,::-1]
            lo,hi=v.min(0),v.max(0); s.add(P,np.tile((0,float(up),0),(len(P),1)),v/np.array((x,y)),(v-lo)/np.maximum(hi-lo,1e-6),lay,tint,T,hi-lo)
    def band(s,F,a,b,w,kind,d,tint=W1,off=0.):      # a strip of border: from a to b (s,h) runs its lower edge, w to the left of the way
        y0,y1=BAND[kind]; v0,v1=(y0+2)/1024,(y1-2)/1024; a,b=np.array(a,float),np.array(b,float); l=np.hypot(*(b-a)); t=(b-a)/l; n=np.array((-t[1],t[0])); u=l/(w/((y1-y0)/1024)); c,e=a+n*w,b+n*w; s.quad(F.p(*a,d),F.p(*b,d),F.p(*e,d),F.p(*c,d),[(off,v1),(off+u,v1),(off+u,v0),(off,v0)],'bands',tint,F.v(0,0,1)); return Polygon([a,b,e,c])
    def archband(s,F,A,w,kind,d,tint=W1):      # a strip round an arch (A as arch() gives it), outside the opening
        A=np.array(A); t=np.gradient(A,axis=0); t/=np.linalg.norm(t,axis=1)[:,None]; n=np.stack([-t[:,1],t[:,0]],1); k=len(A)//2; n[k]=(0,1.25); n[0]=n[1]=(-1,0); n[-1]=n[-2]=(1,0); B=A+n*w; y0,y1=BAND[kind]; v0,v1=(y0+2)/1024,(y1-2)/1024; u=np.r_[0,np.linalg.norm(np.diff(A,axis=0),axis=1).cumsum()]/(w/((y1-y0)/1024))
        s.grid(np.stack([F.p(A[:,0],A[:,1],d),F.p(B[:,0],B[:,1],d)]),np.stack([np.stack([u,np.full_like(u,v1)],1),np.stack([u,np.full_like(u,v0)],1)]),'bands',tint,F.v(0,0,1),False); return Polygon(np.concatenate([A,B[::-1]])).buffer(0)
    def reveal(s,F,A,d0,d1,lay,tint=W1,sc=None):      # the inside of an opening of outline A
        A=np.array(A); x,y=sc or SC[lay]; l=np.r_[0,np.linalg.norm(np.diff(A,axis=0),axis=1).cumsum()]; c=A.mean(0); P=np.stack([F.p(A[:,0],A[:,1],d0),F.p(A[:,0],A[:,1],d1)]); UV=np.stack([np.stack([l/x,np.zeros_like(l)],1),np.stack([l/x,np.full_like(l,abs(d1-d0)/y)],1)]); C=F.p(c[0],A[1][1]*.6+A[0][1]*.4,(d0+d1)/2); s.grid(P,UV,lay,tint,lambda P:C-P,False)
    def solid(s,F,s0,s1,h0,h1,d0,d1,lay,tint=W1,faces='lrtf',top=None):
        if 'f' in faces: s.rect(F,s0,s1,h0,h1,d1,lay,tint)
        x,y=SC[lay]
        if 'b' in faces: s.quad(F.p(s1,h0,d0),F.p(s0,h0,d0),F.p(s0,h1,d0),F.p(s1,h1,d0),[(s1/x,-h0/y),(s0/x,-h0/y),(s0/x,-h1/y),(s1/x,-h1/y)],lay,tint,F.v(0,0,-1))
        for k,a,sg in(('l',s0,-1),('r',s1,1)):
            if k in faces: s.quad(F.p(a,h0,d0),F.p(a,h0,d1),F.p(a,h1,d1),F.p(a,h1,d0),[(d0/x,-h0/y),(d1/x,-h0/y),(d1/x,-h1/y),(d0/x,-h1/y)],lay,tint,F.v(sg,0,0))
        if 't' in faces: s.floor(F,sbox(s0,d0,s1,d1),h1,top or 'brick')
    def misc(s,F,s0,s1,h0,h1,d,k,tint=W1,rep=(1,1)):      # k: 0 door, 1 lattice, 2 window, 3 dark
        x,y=(k%2)*.5,(k//2)*.5; e=.004; s.rect(F,s0,s1,h0,h1,d,'misc',tint,uv=(x+e,x+.5-e,y+.5-e,y+e))
    # ---- round things
    def lathe(s,c,y0,prof,lay,n=24,tint=W1,su=1,sv=None,rib=None,a0=0.,smooth=True,sect=None,band=None):
        """prof: (radius,height) from below; su: how many pictures round; rib: (number, depth) of ribs"""
        k=n if rib is None else rib[0]*4; t=a0+np.linspace(0,2*math.pi,k+1) if sect is None else np.linspace(*sect,k+1); prof=np.array(prof,float); m=np.ones(k+1)
        if rib: m=1-rib[1]*(1-np.abs(np.sin(np.arange(k+1)/4*math.pi))**.75)
        R=prof[:,0][:,None]*(m[None]*np.ones((len(prof),1))); R=np.where(prof[:,0][:,None]<.02,prof[:,0][:,None],R); P=np.stack([c[0]+R*np.cos(t),np.broadcast_to((y0+prof[:,1])[:,None],R.shape),c[1]+R*np.sin(t)],-1); l=np.r_[0,np.linalg.norm(np.diff(prof,axis=0),axis=1).cumsum()]; U=np.broadcast_to(np.linspace(su,0,k+1),R.shape)
        if band: y0_,y1_=BAND[band]; V=np.broadcast_to(((y1_-2)/1024+((y0_+2)-(y1_-2))/1024*l/l[-1])[:,None],R.shape); lay='bands'
        else: V=np.broadcast_to(-(l/(sv or SC[lay][1]))[:,None],R.shape)
        C=np.array((c[0],0,c[1])); hint=(lambda P:(P-np.array((c[0],0,c[1])))*np.array((1,0,1))+np.array((0,.02,0))); s.grid(P,np.stack([U,V],-1),lay,tint,hint,smooth)
    def minaret(s,c,y0,hb,h1,r0,r1,lay='ban_net',crown=True,n=20,bands=(),su=4,cap='tin',capt=(.86,.84,.80)):
        s.lathe(c,y0,[(r0*1.16,0),(r0*1.13,hb*.93),(r0*1.02,hb)],'marble',8,(1,.99,.97),su=3,sv=1.6,smooth=False); r=lambda h:r0+(r1-r0)*(h-hb)/(h1-hb); H=[hb]
        for h,w,k in bands: s.lathe(c,y0,[(r(h)+.045,h),(r(h+w)+.045,h+w)],lay,n,band=k,su=max(1,round(2*math.pi*r(h)/(w/((BAND[k][1]-BAND[k][0])/1024))))); H+=[h,h+w]
        H.append(h1)
        for a,b in zip(H[::2],H[1::2]):
            if b-a>.05: s.lathe(c,y0,[(r(a),a),(r((a+b)/2),(a+b)/2),(r(b),b)],lay,n,su=su,sv=2*math.pi*r0/su*SC[lay][1]/SC[lay][0])
        if crown: s.lathe(c,y0,[(r1,h1),(r1*1.12,h1+.5),(r1*1.34,h1+1.3),(r1*1.62,h1+2.0)],'honey',n,su=3,sv=1.4); s.lathe(c,y0,[(r1*1.62,h1+2.0),(r1*1.66,h1+2.05),(r1*1.66,h1+2.35),(r1*1.7,h1+2.4)],'brick',n,su=4); s.lathe(c,y0,[(r1*1.72,h1+2.4),(0,h1+3.2)],cap,n,capt,su=3)
    def tube(s,F,s0,h0,hs,ha,w,d0,d1,lay='plaster',tint=W1):
        s.reveal(F,arch(w,h0,hs,ha,5,s0),d0,d1,lay,tint)
    # ---- the great portal and the deep bay in it
    def portal(s,F,c,W,h0,hb,h1,d,A,ib,top,ins,spl,pan=3,fill=('ban_b','star8b'),face='vine_g',back=None,edge='rope',side='ban_net',spand2=None,pw=None,insk='ins',roof='brick',sc2=None,marb=True,lowside=None,capb='flo',deep=None):
        """c centre, W width, h0 foot, hb top of the marble, h1 top, A=(w,hs,ha) arch, ib width of the inner border, top: upper edge of the corner fields,
        ins=(from,to) inscription, spl picture of the corner fields, back: how deep the block is (d of its back)"""
        w,hs,ha=A; hw,aw=W/2,w/2; X=lambda a:c+a; op=arch(w,h0-.5,hs,ha,9,c); hole=Polygon(op); tk=[hole]; e=.55
        tk.append(s.archband(F,arch(w,hb if marb else h0,hs,ha,9,c),.38,'rope',d))
        ain=aw+ib; ht=ins[1] if ins else top
        for sg in(-1,1):      # borders up the sides
            a=(X(-ain),hb) if sg<0 else (X(ain),ht); b=(X(-ain),ht) if sg<0 else (X(ain),hb); tk.append(s.band(F,b,a,ib-.42,'kuf2' if ib>1.0 else 'cha',d)) if False else tk.append(s.band(F,a,b,-(ib-.42),'kuf2' if ib>1.0 else 'cha',d))
            x=X(sg*hw); tk.append(s.band(F,(x,hb),(x,h1-.1),e if sg<0 else e,edge,d) if sg>0 else s.band(F,(x,h1-.1),(x,hb),e,edge,d))
        if ins: tk.append(s.band(F,(X(-ain+ib-.42),ins[0]),(X(ain-ib+.42),ins[0]),ins[1]-ins[0],insk,d))
        q=.75 if W>14 else .5; tk.append(s.band(F,(X(-hw+e),h1-.12-q),(X(hw-e),h1-.12-q),q,capb,d))
        sp=sbox(X(-ain+ib-.42),hs-.0,X(ain-ib+.42),top).difference(unary_union(tk)); 
        if spand2:      # one picture in each corner field (the beasts of Sherdor)
            m=(top-hs)/1.0
            for sg,l in((-1,spand2[0]),(1,spand2[1])):
                hf=sp.intersection(sbox(X(-99 if sg<0 else 0),-99,X(0 if sg<0 else 99),99)); u0=X(-aw-.4) if sg<0 else X(aw+.4)-spand2[2]; z=spand2[2]; low=hf.difference(sbox(u0,top-z,u0+z,top)); s.poly(F,hf.intersection(sbox(u0,top-z,u0+z,top)),d,l,uvf=lambda v,u0=u0:np.stack([(v[:,0]-u0)/z,(top-v[:,1])/z],1)); s.poly(F,low,d,spl,sc=sc2,o=(c,top))
        else: s.poly(F,sp,d,spl,sc=sc2,o=(c,top))
        tk.append(sp)
        if ins and ins[0]-top>.12: g=sbox(X(-ain+ib-.42),top,X(ain-ib+.42),ins[0]).difference(unary_union(tk)); s.poly(F,g,d,'brick'); tk.append(g)
        # arched fields set into the piers
        a0,a1=ain+.02,hw-e-.02; pw=pw or (a1-a0)-.9
        if pan and pw>.5:
            H=(h1-.12-q-.3)-(hb+.35); ph=H/pan; m=(a0+a1)/2
            for sg in(-1,1):
                for i in range(pan):
                    y=hb+.35+i*ph; lo,hi=y+.25,y+ph-.25; B=arch(pw,lo,hi-pw*.42-.55,hi-.55,5,X(sg*m)); s.poly(F,Polygon(B),d-.14,fill[i%len(fill)],o=(X(sg*m),(lo+hi)/2)); s.reveal(F,B+[B[0]],d-.14,d,'brick'); fr=sbox(X(sg*m)-pw/2,lo,X(sg*m)+pw/2,hi); s.poly(F,fr.difference(Polygon(B)),d,'vine_d'); tk.append(fr); tk.append(Polygon(B))
                    if ib>.8: tk.append(s.band(F,(X(sg*m)-pw/2-.32,y-.16),(X(sg*m)+pw/2+.32,y-.16),.32,'loz',d))
        full=sbox(X(-hw),hb if marb else h0,X(hw),h1); s.poly(F,full.difference(unary_union(tk).buffer(.001)),d,face); s.poly(F,full.difference(hole.buffer(.5)),d-.3,face)
        s.rect(F,X(-hw),X(hw),h1-.12,h1,d+.02,'brick') if False else None
        if marb:
            for sg in(-1,1): a,b=sorted((X(sg*aw),X(sg*hw))); s.solid(F,a,b,h0,hb,d-.6,d+.10,'marble',(1,.99,.97),'lrtf','marble')
        if back is not None:
            for sg in(-1,1): a=X(sg*hw); x,y=SC[side]; z0=lowside or h0; s.quad(F.p(a,z0,back),F.p(a,z0,d),F.p(a,h1,d),F.p(a,h1,back),[(back/x,-z0/y),(d/x,-z0/y),(d/x,-h1/y),(back/x,-h1/y)],side,W1,F.v(sg,0,0))
            s.floor(F,sbox(X(-hw),back,X(hw),d),h1,roof); 
            if lowside is not None:
                b_=sbox(X(-hw),lowside,X(hw),h1)
                if deep is not None: cw=w+1.5; b_=b_.difference(sbox(X(-cw/2),lowside-1,X(cw/2),ha+.75)); s.solid(F,X(-cw/2),X(cw/2),lowside-.2,ha+.75,deep,back,'brick',W1,'lrbt',roof)
                s.poly(F,b_,back,'brick',back=True)
        return op
    def bay(s,F,c,A,h0,d,D,hz,wall='vine_g',vault='ban_b',low=.0,rear=None,flat=False,niches=True,dado='marble',zone='ins',hd=1.3,plan=None,vsc=None,honey=.0,vt=W1,wt=W1):
        """the deep bay behind the arch A: walls on half an octagon, an inscription at hz, a vault that dies into the arch. rear=(w,hs,ha,kind,through d)"""
        w,hs,ha=A; aw=w/2; PL=plan or [(-1,0),(-1,-.40),(-.58,-1),(.58,-1),(1,-.40),(1,0)]; Q=np.array([(c+x*aw,d+y*D) for x,y in PL]); zb=hz+(.9 if zone else 0)
        for i in range(len(Q)-1):
            a,b=Q[i],Q[i+1]; l=np.hypot(*(b-a)); t=(b-a)/l; G=Frame(F.o+F.r*a[0]+F.n*a[1],0,F.y0); G.r=F.r*t[0]+F.n*t[1]; G.n=F.r*(-t[1])*-1+F.n*(-t[0])*-1; G.n=F.r*(t[1])+F.n*(-t[0]); 
            if (G.n@(F.r*c+F.n*(d-D*.35)+F.o-G.o))<0: G.n=-G.n
            if l<.3: continue
            tk=[]; mid=i==(len(Q)-2)//2 and rear
            if mid:
                rw,rs,ra,kind,thr=rear; B=arch(rw,h0,rs,ra,7,l/2); tk+=[Polygon(B),s.archband(G,arch(rw,h0+hd,rs,ra,7,l/2),.24,'rope',0)]; nd=1.1 if thr is None else min(1.1,thr*.55); s.reveal(G,B,0,-nd,'vine_d' if kind!='plain' else 'plaster'); dw,dh=(2.2,2.9)
                if niches or kind in('lat','fr'):
                    fw=min(rw/2+.75,l/2-.05); ft=min(ra+1.15,hz-.02); fr=sbox(l/2-fw,h0+hd,l/2+fw,ft).difference(unary_union(tk).buffer(.001)); s.poly(G,fr,0,'vine_d'); tk.append(fr)
                if thr is None:
                    s.poly(G,Polygon(B),-nd,'vine_g' if kind!='plain' else 'plaster'); s.misc(G,l/2-rw*.36,l/2+rw*.36,h0+.05,h0+min(rs-h0,rw*1.3),-nd+.04,1 if kind=='lat' else 0)
                else: O=arch(dw,h0-.01,h0+2.2,h0+dh,4,l/2); s.poly(G,Polygon(B).difference(Polygon(O)),-nd,'vine_g'); s.reveal(G,O,-nd,-(thr),'plaster',(.9,.86,.8)); [s.quad(G.p(x,h0,-nd),G.p(x+sg*.35,h0,-nd-1.0),G.p(x+sg*.35,h0+2.3,-nd-1.0),G.p(x,h0+2.3,-nd),[(.004 if sg<0 else .496,.496),(.25,.496),(.25,.004),(.004 if sg<0 else .496,.004)],'misc',W1,G.v(-sg,0,0)) for x,sg in((l/2-dw/2+.02,1),(l/2+dw/2-.02,-1))] if False else None
            elif niches and l>2.2 and i not in(0,len(Q)-2):
                nw=min(l-1.0,2.6); hh=(hz-h0)/2
                for k in(0,1):
                    y=h0+k*hh+.02; B=arch(nw,y,y+hh*.52,y+hh*.80,5,l/2); tk.append(Polygon(B)); s.reveal(G,B,0,-.8,'vine_g'); s.poly(G,Polygon(B),-.8,'brick'); s.misc(G,l/2-.5,l/2+.5,y,y+2.0,-.76,0 if k else 3); s.misc(G,l/2-.4,l/2+.4,y+2.35,y+3.3,-.76,2) if hh>5 else None
            g=sbox(0,h0,l,hz)
            if niches: 
                for y in(h0+(hz-h0)/2-.28,):
                    b_=sbox(0,y,l,y+.36).difference(unary_union(tk).buffer(.001)) if tk else sbox(0,y,l,y+.36)
                    if not mid and (b_.geom_type=='Polygon'): tk.append(s.band(G,(0,y),(l,y),.36,'flo2',0))
            u=unary_union(tk).buffer(.001) if tk else Polygon()
            if hd and dado: s.poly(G,sbox(0,h0,l,h0+hd).difference(u),0,dado,(1,.99,.97))
            s.poly(G,sbox(0,h0+(hd if dado else 0),l,hz).difference(u),0,wall,wt)
            if zone: s.band(G,(0,hz),(l,hz),.9,zone,0)
        # vault: the plan shrinks upward as the arch does
        m=10; fh=np.sin(np.linspace(0,math.pi/2,m)); H=[zb]+[h for h in hs+(ha-hs)*fh if h>zb+.05]; 
        def k_(h):
            if h<=hs: return 1.
            u=np.linspace(0,1,400); return float(np.interp((h-hs)/(ha-hs),archcurve(u)[::-1],u[::-1]))
        K=np.array([k_(h) for h in H]); K[-1]=0; Z=[]
        for i in range(len(Q)-1): z=np.linspace(0,1,2 if i in(0,len(Q)-2) else 4)[:-1]; Z+=[Q[i]+(Q[i+1]-Q[i])*t for t in z]
        Z=np.array(Z+[Q[-1]]); l=np.r_[0,np.linalg.norm(np.diff(Z,axis=0),axis=1).cumsum()]; x,y=vsc or SC[vault]; P=np.stack([F.p(c+(Z[:,0]-c)*k,h,d+(Z[:,1]-d)*k) for h,k in zip(H,K)]); vl=np.r_[0,np.linalg.norm(np.diff(P,axis=0),axis=2).max(1).cumsum()]; UV=np.stack(np.broadcast_arrays((l/x)[None],-(vl/y)[:,None]),-1); C=F.p(c,zb,d); hint=lambda P:C-P
        if honey: j=max(2,int(len(H)*honey)); UV2=np.stack(np.broadcast_arrays((l/3.2)[None],-(vl/2.4)[:,None]),-1); s.grid(P[:j],UV2[:j],'honey',W1,hint,False); s.grid(P[j-1:],UV[j-1:],vault,vt,hint,False)
        else: s.grid(P,UV,vault,vt,hint,False)
    def arcade(s,F,s0,s1,n,floors,d,dep,wall='vine_d',inner='vine_g',b='cha',hb=.9,openlow=False,door=True,mul=.70):
        """rows of cells: floors=[(from,to),...]"""
        p=(s1-s0)/n; bw=min(.42,p*.10)
        for fi,(h0,h1) in enumerate(floors):
            tk=[]; tb=.5; tk.append(s.band(F,(s0,h1-tb),(s1,h1-tb),tb,'flo',d)); H=h1-tb-h0
            for k in range(n+1): x=s0+k*p; a,b_=(x if k==0 else x-bw/2),(x if k==n else x+bw/2); a=min(a,s1-bw/2) if k==n else a; q=h0+(hb if fi==0 else 0); tk.append(s.band(F,(b_,q),(b_,h1-tb),b_-a,b,d))
            for k in range(n):
                m=s0+(k+.5)*p; w=p-bw-.75; hs=h0+H*.50; ha=min(h0+H*.92,hs+w*.62); A=arch(w,h0-.3 if fi==0 else h0,hs,ha,5,m); tk.append(Polygon(A)); tk.append(s.archband(F,arch(w,h0+(hb if fi==0 else 0),hs,ha,5,m),.15,'rope',d)); s.reveal(F,A,d,d-dep,'brick'); s.poly(F,Polygon(A),d-dep,inner)
                if door: s.misc(F,m-.52,m+.52,h0,h0+1.95,d-dep+.05,0); s.misc(F,m-.42,m+.42,h0+2.35,h0+min(3.6,H*.62),d-dep+.05,1)
            u=unary_union(tk).buffer(.001)
            if fi==0: s.poly(F,sbox(s0,h0,s1,h0+hb).difference(u),d,'marble',(1,.99,.97))
            s.poly(F,sbox(s0,h0+(hb if fi==0 else 0),s1,h1).difference(u),d,wall)
    def wall(s,F,s0,s1,h0,h1,d,lay='ban_a',hb=.9,top='flo',tw=.6,holes=(),tint=W1,o=(0,0)):
        u=unary_union(list(holes)).buffer(.001) if holes else Polygon()
        if hb: s.poly(F,sbox(s0,h0,s1,h0+hb).difference(u),d+.0,'marble',(1,.99,.97))
        if top: s.band(F,(s0,h1-tw),(s1,h1-tw),tw,top,d)
        s.poly(F,sbox(s0,h0+hb,s1,h1-(tw if top else 0)).difference(u),d,lay,tint,o=o)
    def sink(s,k,y,by):      # everything built since piece k that ends at height y goes on down below the ground
        for i in range(k,len(s.pc)):
            q=list(s.pc[i]); m=(np.abs(q[0][:,1]-y)<.035)&(np.abs(q[1][:,1])<.5)
            if m.any() and not m.all(): P,U=q[0].copy(),q[2].copy(); P[m,1]-=by; U[m,1]+=by/SC[LAY[q[4]]][1] if LAY[q[4]] not in('bands','misc','tiger_l','tiger_r') else 0; q[0],q[2]=P,U; s.pc[i]=tuple(q)
    def terrace(s,F,g,h,low,lay='pave',edge='marble',tint=W1,steps=()):
        """a raised floor g (s,d) with a stone face down to low; steps: (s0,s1,d,n,tread) flights in front of the edge d"""
        s.floor(F,g,h,lay,tint)
        for q in (g.geoms if hasattr(g,'geoms') else [g]):
            for k,R in enumerate([q.exterior]+list(q.interiors)):
                C=np.array(R.coords)
                if R.is_ccw!=(k==0): C=C[::-1]      # the rim runs one way, holes the other, so that the stone always looks away from the floor
                for a,b in zip(C[:-1],C[1:]):
                    l=np.hypot(*(b-a))
                    if l<.05: continue
                    t=(b-a)/l; x,y=SC[edge]; n=F.v(t[1],0,-t[0]); s.quad(F.p(a[0],low,a[1]),F.p(b[0],low,b[1]),F.p(b[0],h,b[1]),F.p(a[0],h,a[1]),[(0,-low/y),(l/x,-low/y),(l/x,-h/y),(0,-h/y)],edge,(.93,.92,.9),n)
        for s0,s1,d,n,tr in steps:
            r=(h-low-.45)/n
            for i in range(1,n): s.solid(F,s0,s1,low,h-r*i,d+tr*(i-1),d+tr*i,'marble',(.95,.94,.92),'lrft','pave')
    # ---- all pieces side by side on one sheet for the light
    def flood(s,F,a,b,e): s.fl.append([*F.p(*a).tolist(),*F.p(*b).tolist(),e])
    def pack(s,size=2048,fill=.80,rho=None,cur=None):
        PC=[q for q in s.pc if cur is None or q[8] in cur]; A=np.array([q[7] for q in PC]); lo,hi=.5,40.
        def go(r):
            w=np.ceil(A*r).astype(int).clip(2,size-4)+3; o=np.lexsort((-w[:,0],-w[:,1])); x=y=sh=0; pos=np.zeros_like(w)
            for i in o:
                a,b=w[i]
                if x+a>size: x=0; y+=sh; sh=0
                if y+b>size: return None
                pos[i]=(x,y); x+=a; sh=max(sh,b)
            return pos,w
        for _ in range(16):
            m=(lo+hi)/2; q=go(m)
            if q: best,lo=(q,m),m
            else: hi=m
        (pos,w),r=best; V=[];N=[];U=[];L=[];T=[];C=[];K=[];S_=[]; n=0
        for q,p,b in zip(PC,pos,w): V.append(q[0]); N.append(q[1]); U.append(q[2]-np.floor(q[2].min(0))); L.append((p+1.5+q[3]*(b-3))/size); C.append(np.tile(q[5],(len(q[0]),1))); K.append(np.full(len(q[0]),q[4])); T.append(q[6]+n); S_.append(np.full(len(q[6]),q[8])); n+=len(q[0])
        print('sheet',size,'texels a metre',round(r,2),'pieces',len(PC),'corners',n,'triangles',sum(map(len,T))); V,N,T=np.concatenate(V),np.concatenate(N),np.concatenate(T); nn=np.cross(V[T[:,1]]-V[T[:,0]],V[T[:,2]]-V[T[:,0]]); f=(nn*N[T].sum(1)).sum(1)<0; print('turned',int(f.sum())); T[f]=T[f][:,::-1]; k=np.linalg.norm(nn,axis=1)>1e-7; T=T[k]; S_=np.concatenate(S_)[k]; return dict(V=V,N=N,UV=np.concatenate(U).astype(np.float32),L=np.concatenate(L).astype(np.float32),C=np.concatenate(C).astype(np.float32),K=np.concatenate(K).astype(np.int32),T=T,G=S_)
