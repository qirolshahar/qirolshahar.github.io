# the tile work of the monuments, drawn new: glazed brick, girih stars, vines, inscription bands, marble, domes.
# every picture is 1024 px and repeats without a seam; the fourth channel says how glossy the glaze is. usage: montile.py OUTDIR [names]
import numpy as np,sys,os,math,json
from PIL import Image,ImageDraw,ImageFont
from scipy import ndimage as nd
OUT=sys.argv[1]; ONLY=sys.argv[2].split(',') if len(sys.argv)>2 else None; os.makedirs(OUT,exist_ok=True); N=1024; F=os.path.dirname(os.path.abspath(__file__))+'/../../font/'
C=dict(buff=(203,176,138),buff2=(186,156,118),joint=(168,146,116),cob=(34,54,116),dark=(18,28,72),turq=(74,150,146),turq2=(112,176,168),wht=(228,224,210),wht2=(206,206,190),man=(70,40,50),gold=(214,166,60),green=(104,146,74),ochre=(196,124,44),marb=(206,204,197),pav=(188,178,162),kufb=(104,60,62),black=(24,22,24))
C={k:np.array(v,float) for k,v in C.items()}
def noise(seed,s,n=N):
    a=np.random.default_rng(seed).standard_normal((n,n)); a=nd.gaussian_filter(a,s,mode='wrap'); return a/a.std()
def shade(h,k=1.0):      # light from above left on a surface of height h (px), plus dark in the grooves
    gy=(np.roll(h,-1,0)-np.roll(h,1,0))/2; gx=(np.roll(h,-1,1)-np.roll(h,1,1))/2; b=nd.gaussian_filter(h,5,mode='wrap'); return np.clip(1+k*(gy*.16+gx*.07)-np.clip(b-h,0,3)*.055*k,.45,1.35)
def save(n,col,h,gl,k=1.0,dirt=.09,seed=1):
    if ONLY and n not in ONLY: return
    s=shade(h,k)*(1+dirt*.55*noise(seed+50,60)+dirt*.45*noise(seed+51,9)+.02*noise(seed+52,.8)); w=np.clip((noise(seed+53,28)-1.35)*.5,0,.35)[...,None]; c=col*s[...,None]; c=c*(1-w)+(c*.35+np.array((188,172,146))*.65*s[...,None])*w
    o=np.dstack([np.clip(c,0,255),np.clip(gl*(1-w[...,0]*2)*255,0,255)]).round().astype(np.uint8); Image.fromarray(o,'RGBA').save(f'{OUT}/{n}.png'); print(n,[round(float(v)) for v in o[...,:3].reshape(-1,3).mean(0)],flush=True)
def jit(ids,seed,a=.09,hue=.03):      # every piece fired a little differently
    r=np.random.default_rng(seed); m=ids.max()+1; g=1+a*r.standard_normal(m); t=hue*r.standard_normal((m,3)); return (g[:,None]+t)[ids]
Y,X=np.mgrid[0:N,0:N].astype(float)+.5
# ---- glazed bricks laid into patterns on the slant (banna'i)
def cells(P,L,seed,name,px=None,buffpair=True,glz=.75):
    """P: square of colour numbers (period M in both slanted directions), L: how many cells the picture is wide"""
    M=len(P); u=X/N*L; v=Y/N*L; a,b=u+v,u-v; i,j=np.floor(a).astype(int),np.floor(b).astype(int); fa,fb=a-i,b-j; pal=[C['buff'],C['turq'],C['man'],C['cob'],C['wht'],C['turq2']]; k=P[i%M,j%M]
    LL=2*L; ids=(i%LL)*LL+(j%LL); bf=k==0
    # plain bricks are two cells long
    if buffpair: i2=i-((i+(j//1))%2); same=P[i2%M,j%M]==0; nxt=P[(i2+1)%M,j%M]==0; pair=bf&same&nxt; ids=np.where(pair,(i2%LL)*LL+(j%LL),ids); fa=np.where(pair,(a-i2)/2,fa); la=np.where(pair,2.,1.)
    else: la=np.ones_like(a)
    s=N/L/math.sqrt(2); da=np.minimum(fa,1-fa)*la*s; db=np.minimum(fb,1-fb)*s; e=np.minimum(da,db); g=np.where(bf,1.25,.75); edge=np.clip((e-g)/1.6,0,1); col=np.array(pal)[k]*jit(ids,seed,.085,.022); joint=C['joint']*.92; c=joint*(1-edge[...,None])+col*edge[...,None]; h=edge*np.where(bf,1.5,2.2)+.25*noise(seed+3,1.2)*bf
    save(name,c,h,edge*np.where(bf,.04,glz),seed=seed)
def ring(M,line=2,motif=0,base=1,mid=3):
    P=np.zeros((M,M),int); P[:line]=2; P[:,:line]=2; q=M-line; o=line
    for r in range(q//2+1):
        lo,hi=o+1+r,M-2-r
        if hi<lo: break
        if r%2==0:
            col=base if r<q//2-3 else mid
            P[lo:hi+1,lo]=col; P[lo:hi+1,hi]=col; P[lo,lo:hi+1]=col; P[hi,lo:hi+1]=col
            if motif==0 and hi-lo>3: P[lo+1,hi]=0; P[hi-1,lo]=0      # broken rings, as square letters run
            if motif==1 and hi-lo>3: m=(lo+hi)//2; P[m,lo]=0; P[m,hi]=0; P[lo,m]=0; P[hi,m]=0
            if motif==2 and hi-lo>3: P[lo,lo+1+(r%4)]=0; P[hi,hi-1-(r%4)]=0
    return P
def bridge(P):       # short bars that join the rings: the labyrinth of kufic squares
    M=len(P); Q=P.copy()
    for r in range(3,M//2-2,2):
        for t in(M//3+r%3,2*M//3-r%2): 
            for (i,j) in((r,t),(M-r,M-t),(t,M-r),(M-t,r)):
                if 0<i<M and 0<j<M and Q[i,j]==0: Q[i,j]=1
    return Q
def two(A,B): return np.block([[A,B],[B,A]])
cells(two(bridge(ring(22,2,0)),ring(22,2,1)),44,11,'ban_a'); cells(two(ring(14,2,2,1,1),ring(14,2,1,1,3)),28,12,'ban_net')
def wheel(M=14):      # bars that turn like a windmill, thin dark lines between
    P=np.zeros((M,M),int)
    def rot(a):
        for _ in range(4): P[a>0]=a[a>0]; a=np.rot90(a); 
    a=np.zeros((M,M),int); a[1:3,1:M-5]=1; rot(a); a=np.zeros((M,M),int); a[0,2:M-3]=2; rot(a); a=np.zeros((M,M),int); a[4,4:M-6]=2; rot(a); c=M//2; P[c-1:c+1,c-1:c+1]=3; P[c-2,c-2]=P[c-2,c+1]=P[c+1,c-2]=P[c+1,c+1]=4; return P
cells(two(wheel(),wheel()[:,::-1]),28,13,'ban_b')
# ---- star patterns from tilings of regular polygons: from the middle of every side two straps run into the polygon
def strap(polys,W,H,th,name,cols,line,seed,lw,edgec,med=None,glz=.8,size=N):
    sx,sy=N/W,N/H; seg=[]
    for p in polys:
        p=np.array(p); n=len(p)
        u_=p[1]-p[0]; w_=p[2]-p[1]
        if u_[0]*w_[1]-u_[1]*w_[0]<0: p=p[::-1]
        m=(p+np.roll(p,-1,0))/2; e=np.roll(p,-1,0)-p; e/=np.linalg.norm(e,axis=1)[:,None]
        for i in range(n):
            j=(i+1)%n; a=math.radians(th); d0=np.array((e[i][0]*math.cos(a)-e[i][1]*math.sin(a),e[i][0]*math.sin(a)+e[i][1]*math.cos(a))); f=-e[j]; d1=np.array((f[0]*math.cos(-a)-f[1]*math.sin(-a),f[0]*math.sin(-a)+f[1]*math.cos(-a))); A=np.array([d0,-d1]).T
            if abs(np.linalg.det(A))<1e-6: continue
            t=np.linalg.solve(A,m[j]-m[i]); x=m[i]+d0*t[0]; seg+=[(m[i],x),(x,m[j])]
    S=2; im=Image.new('L',(N*S,N*S),0); d=ImageDraw.Draw(im); im2=Image.new('L',(N*S,N*S),0); d2=ImageDraw.Draw(im2); w0=int(lw*S); w1=max(1,int(lw*S*.52))
    for a,b in seg:
        for ox in(-W,0,W):
            for oy in(-H,0,H):
                q=[((a[0]+ox)*sx*S,(a[1]+oy)*sy*S),((b[0]+ox)*sx*S,(b[1]+oy)*sy*S)]
                if max(q[0][0],q[1][0])<-40 or min(q[0][0],q[1][0])>N*S+40 or max(q[0][1],q[1][1])<-40 or min(q[0][1],q[1][1])>N*S+40: continue
                d.line(q,fill=255,width=w0); [d.ellipse([v[0]-w0/2,v[1]-w0/2,v[0]+w0/2,v[1]+w0/2],fill=255) for v in q]; d2.line(q,fill=255,width=w1); [d2.ellipse([v[0]-w1/2,v[1]-w1/2,v[0]+w1/2,v[1]+w1/2],fill=255) for v in q]
    L0=np.asarray(im.resize((N,N),Image.BOX),float)/255; L1=np.asarray(im2.resize((N,N),Image.BOX),float)/255; free=L0<.5; T=np.tile(free,(2,2)); lab,_=nd.label(T); lab=lab[:N,:N]; lab2=np.roll(nd.label(np.tile(np.roll(free,(N//2,N//2),(0,1)),(2,2)))[0][:N,:N],(-(N//2),-(N//2)),(0,1))
    # pieces that touch the picture's edge get the number they have in the shifted picture
    ar=np.bincount(lab.ravel()); ar2=np.bincount(lab2.ravel()); size_=np.maximum(ar[lab],ar2[lab2]); size_[~free]=0; vals=np.unique(size_[free]); cl=[]; 
    for v in vals:
        if v<60: continue
        if not cl or v>cl[-1][-1]*1.18: cl.append([v])
        else: cl[-1].append(v)
    c=np.zeros((N,N,3)); c[:]=C['joint']; r=np.random.default_rng(seed); K=np.full((N,N),-1)
    for i,g in enumerate(cl): m=(size_>=g[0])&(size_<=g[-1]); K[m]=i; c[m]=C[cols[i%len(cols)] if i<len(cols) else cols[-1]]
    D=nd.distance_transform_edt(np.tile(free,(2,2)))[N//2:N//2+N,N//2:N//2+N]; D=np.roll(D,(N//2,N//2),(0,1)); 
    inner=np.clip((D-1.2)/1.5,0,1); c=c*(.93+.07*inner[...,None])*(1+.05*noise(seed+4,3)[...,None]); c=c*(1-np.clip(L0*1.0,0,1)[...,None])+C[edgec]*np.clip(L0,0,1)[...,None]; c=c*(1-L1[...,None])+C[line]*L1[...,None]
    if med is not None:      # small rosettes in the middle of the big stars
        for (cx,cy,rr,n,ca,cb) in med:
            for ox in(-W,0,W):
                for oy in(-H,0,H):
                    dx=(X/sx-(cx+ox)); dy=(Y/sy-(cy+oy)); q=np.hypot(dx,dy); an=np.arctan2(dy,dx); pet=rr*(.62+.38*np.abs(np.cos(an*n/2))**.6); al=np.clip((pet-q)*sx/1.5,0,1)[...,None]; c=c*(1-al)+C[ca]*al; al=np.clip((rr*.42-q)*sx/1.5,0,1)[...,None]; c=c*(1-al)+C[cb]*al; al=np.clip((rr*.2-q)*sx/1.5,0,1)[...,None]; c=c*(1-al)+C['gold']*al
    save(name,c,inner*1.4+L1*2.4,glz*(.35+.65*np.maximum(inner,L1)),seed=seed); print(name,'classes',[int(g[0]) for g in cl])
def reg(n,cx,cy,R,a0): return [(cx+R*math.cos(a0+2*math.pi*i/n),cy+R*math.sin(a0+2*math.pi*i/n)) for i in range(n)]
def t488(e=1.0):
    Ro=e/(2*math.sin(math.pi/8)); W=e*(1+math.sqrt(2)); return [reg(8,W/2,W/2,Ro,math.pi/8),reg(4,0,0,e/math.sqrt(2),0)],W
def t4612(e=1.0):
    a12=e/(2*math.tan(math.pi/12)); R12=e/(2*math.sin(math.pi/12)); dd=2*a12+e; W=dd; H=dd*math.sqrt(3); P=[]
    cen=[(0,0),(W/2,H/2)]
    for x,y in cen:
        P.append(reg(12,x,y,R12,math.pi/12))
        for k in range(3): t=k*math.pi/3; P.append(reg(4,x+dd/2*math.cos(t),y+dd/2*math.sin(t),e/math.sqrt(2),t+math.pi/4))
        for t in(math.pi/6,math.pi/2): r=dd/math.sqrt(3); P.append(reg(6,x+r*math.cos(t),y+r*math.sin(t),e,t+math.pi/6+math.pi/6))
    return P,W,H,cen
q,W=t488(); strap(q,W,W,67.5,'star8',['turq','cob','buff','turq2'],'wht',21,17,'man',[(W/2,W/2,.34,8,'wht','cob')])
q8=[]
for i in(0,1):
    for j in(0,1): q8+=[[(x+i*W,y+j*W) for x,y in p] for p in q]
strap(q8,2*W,2*W,67.5,'star8b',['buff','turq','buff2','turq2'],'man',22,11,'buff2',[(W*(i+.5),W*(j+.5),.30,8,'turq','cob') for i in(0,1) for j in(0,1)],glz=.55)
P,W,H,cen=t4612(); strap(P,W,H,60,'pan_a',['turq2','buff','buff2','turq2','buff','turq'],'turq',29,17,'man',[(x,y,.52,12,'wht','cob') for x,y in cen],glz=.5)
strap(P,W,H,62,'star12b',['gold','turq','cob','turq2','cob','dark'],'wht',24,9,'turq',[(x,y,.70,12,'wht','cob') for x,y in cen])
hx=[]; e=1/math.sqrt(3)
for x,y in((0,0),(.5,math.sqrt(3)/2)): hx.append(reg(6,x,y,e,math.pi/6))
HX=[[(x+i,y+j*math.sqrt(3)) for x,y in p] for p in hx for i in range(4) for j in range(2)]
strap(HX,4,2*math.sqrt(3),60,'star12w',['wht','cob','cob','turq'],'buff',23,8,'dark',[(x,y,1.02,24,'dark','cob') for x,y in((0,0),(2,math.sqrt(3)))]+[(x,y,.80,12,'wht','cob') for x,y in((0,0),(2,math.sqrt(3)))],glz=.75)
strap(HX,4,2*math.sqrt(3),60,'hexnet',['wht','cob','cob','turq'],'buff',25,12,'man',glz=.6)
# ---- vines: scrolls with leaves and flowers on blue, mirrored so that they grow out of a middle line
def vines(name,ground,seed,a,b,flo,dens=1.0,gold=.0):
    S=2; M=N*S//2; im=Image.new('RGBA',(M,M),(0,0,0,0)); d=ImageDraw.Draw(im); r=np.random.default_rng(seed)
    def leaf(x,y,an,l,w,c):
        p=[]
        for t in np.linspace(0,1,9): p.append((x+math.cos(an)*l*t-math.sin(an)*w*math.sin(math.pi*t**.7),y+math.sin(an)*l*t+math.cos(an)*w*math.sin(math.pi*t**.7)))
        for t in np.linspace(1,0,9): p.append((x+math.cos(an)*l*t+math.sin(an)*w*.45*math.sin(math.pi*t**.7),y+math.sin(an)*l*t-math.cos(an)*w*.45*math.sin(math.pi*t**.7)))
        d.polygon(p,fill=c)
    def flower(x,y,R,n,c,c2):
        for k in range(n): t=2*math.pi*k/n+.3; q=R*.52; d.ellipse([x+math.cos(t)*q-R*.46,y+math.sin(t)*q-R*.46,x+math.cos(t)*q+R*.46,y+math.sin(t)*q+R*.46],fill=c)
        d.ellipse([x-R*.36,y-R*.36,x+R*.36,y+R*.36],fill=c2); d.ellipse([x-R*.15,y-R*.15,x+R*.15,y+R*.15],fill=tuple(int(v) for v in C['gold'])+(255,))
    q=lambda k:tuple(int(v) for v in C[k])+(255,)
    def scroll(cx,cy,R,a0,turn,c,w,lc,fl):
        pts=[]; T=2.15*math.pi*2*.5
        for t in np.linspace(0,1,90): rr=R*(1-t*.86); an=a0+turn*T*t*1.25; pts.append((cx+rr*math.cos(an),cy+rr*math.sin(an)))
        d.line(pts,fill=q(c),width=w,joint='curve')
        for k in range(6,86,11):
            x,y=pts[k]; x1,y1=pts[k+3]; an=math.atan2(y1-y,x1-x); s=1 if (k//11)%2 else -1; l=R*(.36-.0022*k); leaf(x,y,an+s*.85,l,l*.26*s,q(lc))
        flower(*pts[-1],R*.24,6,q(fl),q('turq'))
    R0=M*.235/dens**.5; k=0
    n=max(1,round(2*dens**.5))
    for i in range(n):
        for j in range(n): cx=(i+.5)*M/n; cy=(j+.5)*M/n; scroll(cx+R0*.1,cy,R0*1.0,(.5+i*2+j)*math.pi/2,1 if (i+j)%2 else -1,b,int(5*S*.8),b,'gold'); k+=1
    for i in range(n+1):
        for j in range(n+1): cx=i*M/n; cy=j*M/n; scroll(cx,cy,R0*.98,(i+2*j)*math.pi/2+.7,-1 if (i+j)%2 else 1,a,int(6*S*.8),a,flo)
    for i in range(n+1):
        for j in range(n+1):
            flower(i*M/n,j*M/n,R0*.42,8,q('wht'),q(flo))
    for _ in range(int(60*dens)):
        x,y=r.random(2)*M; flower(x,y,R0*.075,5,q(r.choice([a,b,'wht','gold'])),q(ground))
    im=np.asarray(im.resize((N//2,N//2),Image.LANCZOS),float); im=np.concatenate([im,im[:,::-1]],1); im=np.concatenate([im,im[::-1]],0); al=np.clip(im[...,3:]/255,0,1); rgb=np.where(al>.02,im[...,:3],0); al2=al[...,0]
    g=C[ground]*(1+.10*noise(seed+5,14)[...,None]+.05*noise(seed+6,3)[...,None]); edge=np.clip(nd.gaussian_filter(al2,2.0,mode='wrap')*1.8-al2,0,1)[...,None]*.45; g=g*(1-edge); save(name,g*(1-al)+np.clip(rgb,0,255)*al*(1+.05*noise(seed+7,2.5)[...,None]),al2*1.0,.8*np.ones((N,N)),seed=seed)
vines('vine_b','cob',31,'wht','turq2','ochre',1.0); vines('vine_d','dark',32,'turq2','wht','gold',4.0); vines('vine_g','buff',33,'cob','turq','cob',4.0)
# ---- bands (each runs on sideways): inscription, kufic letters on brick, chains of flowers and lozenges, ropes
def bands():
    c=np.zeros((N,N,3)); h=np.zeros((N,N)); g=np.full((N,N),.75)
    def text(y0,y1,s,font,size,fg,bg,vine=None,stretch=1.0,lw=0,rep=1):
        H=y1-y0; S=3; f=ImageFont.truetype(F+font,int(size*S)); b=ImageDraw.Draw(Image.new('L',(8,8))).textbbox((0,0),s,font=f,direction='rtl',language='fa'); w,hh=b[2]-b[0],b[3]-b[1]; im=Image.new('L',(w+4,hh+4),0); ImageDraw.Draw(im).text((2-b[0],2-b[1]),s,font=f,fill=255,direction='rtl',language='fa',stroke_width=lw*S//2 if lw else 0); W_=N//rep; a=np.asarray(im.resize((W_-int(W_*.02),int(H*stretch)),Image.LANCZOS),float)/255; T=np.zeros((H,W_)); o=(H-a.shape[0])//2; T[o:o+a.shape[0],int(W_*.01):int(W_*.01)+a.shape[1]]=a; T=np.tile(T,(1,rep)); T=np.pad(T,((0,0),(0,N-T.shape[1])))
        bgc=np.zeros((H,N,3)); bgc[:]=C[bg]; bgc*=1+.09*noise(y0+3,7)[:H,:,None]
        if vine is not None: v=np.asarray(Image.fromarray(np.clip(vine,0,255).astype(np.uint8)).resize((512,512),Image.LANCZOS),float); v=np.tile(v,(2,2,1))[60:60+H,:N]; bgc=bgc*.35+v*.65
        sh=np.clip(nd.gaussian_filter(np.pad(T,3)[3:-3,3:-3],3)-T,0,1)[...,None]*.6; bgc=bgc*(1-sh); c[y0:y1]=bgc*(1-T[...,None])+C[fg]*T[...,None]; h[y0:y1]=T*1.6
    def chain(y0,y1,n,kind,bg,a,b,m):
        H=y1-y0; yy,xx=np.mgrid[0:H,0:N]+.5; u=(xx/N*n)%1-.5; v=(yy/H-.5); w=N/n; px=u*w; py=v*H; col=np.zeros((H,N,3)); col[:]=C[bg]; hh=np.zeros((H,N))
        def put(al,k): nonlocal col,hh; al=np.clip(al,0,1); col=col*(1-al[...,None])+C[k]*al[...,None]; hh=np.maximum(hh,al*1.4)
        r=min(H*.36,w*.36)
        if kind=='flower': an=np.arctan2(py,px); q=np.hypot(px,py); put(r*(.66+.34*np.abs(np.cos(an*4)))-q,a); put(r*.45-q,b); put(r*.2-q,m); qx=np.abs(np.abs(px)-w/2); put(r*.42-(qx+np.abs(py)*.8),b)
        if kind=='loz': q=np.abs(px)/w*2.05+np.abs(py)/H*2.35; put((1-q)*w*.3,a); put((.66-q)*w*.3,b); put((.32-q)*w*.3,m)
        if kind=='rope': q=((xx/N*n+yy/H*1.0)%1); put((np.abs(q-.5)-.33)*w*.8,a); put((.07-np.abs(q-.5))*w*.8,b)
        if kind=='chain': q=np.maximum(np.abs(px)/w*2,np.abs(py)/H*2.6); put((.80-np.abs(px)/w*2-np.maximum(0,np.abs(py)/H*2.6-.55))*w*.3,a); put((.48-np.abs(px)/w*2-np.maximum(0,np.abs(py)/H*2.6-.30))*w*.3,b); an=np.abs(np.abs(px)-w/2); put(H*.13-np.hypot(an,py),m)
        e=np.minimum(yy,H-yy); al=np.clip((e<H*.10)*1.,0,1); col=col*(1-al[...,None])+C['wht' if bg!='wht' else 'cob']*al[...,None]*.96
        c[y0:y1]=col; h[y0:y1]=hh
    vb=np.asarray(Image.open(f'{OUT}/vine_d.png').convert('RGB'),float) if os.path.exists(f'{OUT}/vine_d.png') else None
    text(0,232,'سمرقند صیقل روی زمین است   سمرقند صیقل روی زمین است','amiri.ttf',90,'wht','cob',vb,.86); text(232,424,'سمرقند   سمرقند   سمرقند','kufi.ttf',90,'cob','buff',None,.84,2); 
    chain(424,552,8,'flower','cob','wht','turq','gold'); chain(552,656,10,'chain','buff','turq','cob','man'); chain(656,744,12,'loz','buff','man','turq2','cob'); chain(744,808,16,'rope','turq','wht2','turq2','wht'); chain(808,904,9,'flower','dark','turq2','wht','ochre')
    text(904,1024,'سمرقند   سمرقند   سمرقند   سمرقند','kufi.ttf',80,'kufb','buff',None,.80,1); g[232:424]=.4; g[552:744]=.45; g[904:]=.35
    save('bands',c*(1+.03*noise(44,2)[...,None]),h,g,seed=41)
bands()
# ---- brick, marble, domes, honeycomb vault, plaster
def brick(name,rows,cols,colr,seed,glz,jx=1.3,a=.09,lost=0,off=.5,hue=.02,flush=1.7):
    v=Y/N*rows; j=np.floor(v).astype(int); u=X/N*cols+(j%2)*off; i=np.floor(u).astype(int)%cols; fu=u-np.floor(u); fv=v-j; e=np.minimum(np.minimum(fu,1-fu)*N/cols,np.minimum(fv,1-fv)*N/rows); ed=np.clip((e-jx*.5)/1.4,0,1); ids=(j%rows)*cols+i; col=C[colr]*jit(ids,seed,a,hue); gl=np.full((N,N),glz)
    if lost: r=np.random.default_rng(seed+9).random(rows*cols)[ids]<lost*np.clip(1+1.5*noise(seed+8,40),0,4); col=np.where(r[...,None],C['buff']*jit(ids,seed+1,.1,.02)*.93,col); gl=np.where(r,.03,gl)
    save(name,C['joint']*.9*(1-ed[...,None])+col*ed[...,None],ed*flush+.3*noise(seed+2,1.3)*(glz<.2),gl*ed,seed=seed)
brick('brick',36,8,'buff',51,.03,2.2); brick('dome',48,10,'turq',52,.95,1.2,.13,.035,.5,.035,1.0)
brick('pave',4,4,'pav',54,.10,2.6,.045,0,0,.012,1.2)
def marble():
    u=X/N*2; i=np.floor(u); f=u-i; v=Y/N*1.0; e=np.minimum(np.minimum(f,1-f)*N/2,np.minimum(v,1-v)*N); a=np.clip(e/2.5,0,1); fr=np.clip(1-np.abs(e-58)/5,0,1); n1=noise(61,30); ve=np.clip(1-np.abs(noise(62,46)+.35*noise(63,12))*7,0,1); c=C['marb']*(1+.045*n1[...,None])*(1-.13*ve[...,None]); c=c*(1-.28*fr[...,None]); save('marble',C['joint']*.8*(1-a[...,None])+c*a[...,None],a*1.5-fr*1.2,.35*a,seed=61,dirt=.05)
marble()
def honey():      # rows of little niches, each a step further out (muqarnas), white plaster with blue lines
    rows,cols=6,8; v=Y/N*rows; j=np.floor(v).astype(int); u=X/N*cols+(j%2)*.5; f=(u-np.floor(u)-.5)*2; w=v-j; top=1-np.abs(f)**1.6*.75; ins=np.clip((w-(1-top)*.62-.06)*9,0,1)*np.clip((.93-np.abs(f))*12,0,1); dep=np.sqrt(np.clip(1-f**2,0,1))*np.clip(1.25-w,0,1)*ins; c=C['wht']*.93*(1-.62*dep[...,None]*np.array((1,.93,.85)))*(1+.10*(f*ins)[...,None]); ln=np.exp(-((w-(1-top)*.62-.04)*13)**2)*(np.abs(f)<.97); c=c*(1-.75*ln[...,None])+C['cob']*.75*ln[...,None]; ros=np.clip((.20-np.hypot(f*.55,(w-.60)*.9))*30,0,1)*ins; c=c*(1-.6*ros[...,None])+C['turq']*.6*ros[...,None]; save('honey',c,np.zeros((N,N)),np.full((N,N),.25),seed=71,k=.4)
honey()
def plaster(): save('plaster',C['wht']*.95*np.ones((N,N,3))*(1+.035*noise(81,22)[...,None]),.4*noise(82,2.0),np.full((N,N),.05),seed=81,dirt=.07)
plaster()
def tin():      # sheets of a metal roof with standing seams, grey: its colour comes from the house
    u=X/N*6; f=u-np.floor(u); s=np.exp(-((f-.5)*30)**2); save('tin',np.full((N,N,3),205.)*(1-.10*np.clip((f>.5)*np.exp(-(f-.5)*12),0,1)[...,None]),s*4,np.full((N,N),.35),seed=91,dirt=.05)
tin()
def misc():      # single pieces: a carved door (left top), a lattice window (right top), a small window (left below), a dark room (right below)
    c=np.zeros((N,N,3)); h=np.zeros((N,N)); g=np.full((N,N),.12); H=N//2; r=np.random.default_rng(95); y,x=np.mgrid[0:H,0:H]+.5; wd=np.array((112,74,44.))
    gr=nd.gaussian_filter(r.standard_normal((H,H)),(26,1.1)); gr/=gr.std(); d=wd*(1+.10*gr[...,None]); u=np.abs(x/H-.5); e=np.abs(u-.25); k=np.zeros((H,H))
    for yy0,yy1 in((.05,.24),(.28,.66),(.70,.95)): m=(np.abs(u-.25)<.17)&(y/H>yy0)&(y/H<yy1); q=np.minimum(.17-np.abs(u-.25),np.minimum(y/H-yy0,yy1-y/H))*H; k=np.maximum(k,np.where(m,np.clip(1-np.abs(q-5)/3,0,1),0)); an=np.arctan2((y/H-(yy0+yy1)/2),(u-.25)); rr=np.hypot(u-.25,y/H-(yy0+yy1)/2); k=np.maximum(k,np.where(m&(q>9),.6*(np.sin(rr*150+4*np.cos(an*8))>.2),0))
    k=np.maximum(k,np.clip(1-np.abs(u)*H/3,0,1)); c[:H,:H]=d*(1-.45*k[...,None]); h[:H,:H]=-k*1.5
    s8=np.asarray(Image.open(f'{OUT}/star8.png').convert('RGBA').resize((H//4,H//4)),float) if os.path.exists(f'{OUT}/star8.png') else np.zeros((H//4,H//4,4)); 
    p=(x*8/H%1-.5)*2; q=(y*8/H%1-.5)*2; bar=np.maximum(np.exp(-((np.abs(p)+np.abs(q)-1)*7)**2),np.maximum(np.exp(-(p*9)**2)*(np.abs(q)>.42),np.exp(-(q*9)**2)*(np.abs(p)>.42))); bar=np.clip(bar*1.6-.3,0,1); c[:H,H:]=np.array((20,20,24.))*(1-bar[...,None])+np.array((176,160,132.))*bar[...,None]; h[:H,H:]=bar*3
    p=(x*6/H%1-.5)*2; bar=np.clip(np.maximum(np.exp(-(p*8)**2),np.exp(-(((y*6/H)%1-.5)*16)**2))*1.5-.2,0,1); c[H:,:H]=np.array((34,40,48.))*(1-bar[...,None])+wd*bar[...,None]; h[H:,:H]=bar*2; c[H:,H:]=np.array((26,22,20.))*(1.3-.8*(y/H))[...,None]
    save('misc',c,h,g,seed=95,dirt=.05,k=.8)
misc()
def tiger(name,flip):      # Sherdor's beast: a golden lion-tiger with a sun behind its back, hunting a white deer among flowers
    S=2; W=N*S; im=Image.new('RGBA',(W,W),(0,0,0,0)); d=ImageDraw.Draw(im); q=lambda k,m=1.:tuple(int(v*m) for v in C[k])+(255,); T=lambda p:[(x*W,y*W) for x,y in p]
    def blob(p,c,n=8):      # a closed soft line through the points
        p=np.array(p); o=[]
        for i in range(len(p)):
            a,b,e,f=p[i-1],p[i],p[(i+1)%len(p)],p[(i+2)%len(p)]
            for t in np.linspace(0,1,n,endpoint=False): o.append(tuple(.5*((2*b)+(-a+e)*t+(2*a-5*b+4*e-f)*t*t+(-a+3*b-3*e+f)*t**3)))
        d.polygon(T(o),fill=c)
    sx,sy,sr=.40,.36,.17
    for k in range(24): t=2*math.pi*k/24; d.polygon(T([(sx+sr*1.42*math.cos(t),sy+sr*1.42*math.sin(t)),(sx+sr*math.cos(t-.13),sy+sr*math.sin(t-.13)),(sx+sr*math.cos(t+.13),sy+sr*math.sin(t+.13))]),fill=q('gold'))
    d.ellipse(T([(sx-sr,sy-sr),(sx+sr,sy+sr)])[0]+T([(sx-sr,sy-sr),(sx+sr,sy+sr)])[1],fill=q('wht')); 
    for ex in(-.055,.055): d.ellipse(T([(sx+ex-.022,sy-.045),(sx+ex+.022,sy-.02)])[0]+T([(sx+ex-.022,sy-.045),(sx+ex+.022,sy-.02)])[1],fill=q('black')); d.arc(T([(sx+ex-.04,sy-.085),(sx+ex+.04,sy-.03)])[0]+T([(sx+ex-.04,sy-.085),(sx+ex+.04,sy-.03)])[1],190,350,fill=q('black'),width=10)
    d.line(T([(sx,sy-.03),(sx-.008,sy+.035),(sx+.012,sy+.037)]),fill=q('man'),width=8); d.arc(T([(sx-.04,sy+.03),(sx+.04,sy+.08)])[0]+T([(sx-.04,sy+.03),(sx+.04,sy+.08)])[1],20,160,fill=q('ochre'),width=9)
    G=q('gold'); O=q('ochre'); B=q('man')
    for p in([(.17,.62),(.12,.70),(.15,.80),(.10,.89),(.17,.90),(.215,.82),(.23,.72)],[(.60,.62),(.66,.72),(.74,.78),(.80,.76),(.82,.79),(.73,.84),(.62,.80),(.55,.70)]): blob(p,O)
    blob([(.14,.50),(.24,.445),(.38,.47),(.52,.45),(.64,.40),(.70,.47),(.68,.60),(.58,.66),(.44,.645),(.30,.67),(.17,.665),(.11,.58)],G)
    for p in([(.20,.60),(.24,.72),(.31,.80),(.29,.89),(.36,.90),(.375,.79),(.32,.69),(.31,.60)],[(.56,.60),(.60,.74),(.56,.84),(.62,.93),(.67,.92),(.645,.83),(.69,.73),(.67,.58)]): blob(p,G)
    blob([(.62,.42),(.66,.33),(.73,.27),(.82,.27),(.875,.325),(.90,.385),(.87,.43),(.79,.45),(.74,.52),(.66,.54)],G); blob([(.68,.285),(.685,.225),(.735,.255)],O); blob([(.765,.255),(.785,.20),(.82,.255)],O)
    for t in np.linspace(0,1,9): x=.655+.05*math.sin(t*6); y=.30+.26*t; blob([(x-.03,y),(x+.0,y-.022),(x+.055,y),(x,y+.022)],O)
    blob([(.12,.55),(.06,.50),(.035,.38),(.07,.27),(.05,.23),(.085,.22),(.105,.29),(.075,.39),(.095,.48),(.15,.52)],G)
    for i in range(11): x=.19+.040*i; y0=.462-.004*i; d.line(T([(x,y0),(x+.014,y0+.055),(x-.004,y0+.105+.02*(i%2))]),fill=B,width=13)
    for (x,y) in((.055,.44),(.05,.36),(.07,.29),(.23,.73),(.31,.82),(.61,.75),(.605,.85)): d.line(T([(x-.022,y-.006),(x+.03,y+.008)]),fill=B,width=11)
    d.ellipse(T([(.795,.315),(.832,.343)])[0]+T([(.795,.315),(.832,.343)])[1],fill=q('wht')); d.ellipse(T([(.806,.319),(.822,.341)])[0]+T([(.806,.319),(.822,.341)])[1],fill=q('black')); d.line(T([(.895,.395),(.85,.405),(.81,.40)]),fill=B,width=9); d.polygon(T([(.875,.402),(.868,.425),(.86,.404)]),fill=q('wht'))
    im=np.asarray(im.resize((N,N),Image.LANCZOS),float); al=im[...,3:]/255; v=np.asarray(Image.open(f'{OUT}/vine_b.png').convert('RGB'),float)*.94; h=al[...,0]*1.5; c=v*(1-al)+im[...,:3]*al*(1+.05*noise(98,3)[...,None]); 
    if flip: c=c[:,::-1]; h=h[:,::-1]
    save(name,c,h,.75*np.ones((N,N)),seed=97)
tiger('tiger_l',False); tiger('tiger_r',True)
