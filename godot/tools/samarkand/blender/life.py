# life.py OUTDIR : what people have put on and before their houses, all three sheets of the city in one go, as one mesh for every 60 m:
#   gutters along the eaves with their downpipes, the yellow gas pipe on its hooks (and on little posts over yard walls and gates),
#   a trellis with vines before some gates, a bench by the door, the blue plate with the number, the concrete ditch along a lane
#   and its slabs before the gates; the wires from the poles to the houses. The light of every point is read from the city's pictures of light.
# Out: life.bin/json for build.gd (life)
import sys,json,math,pickle,random,collections,os,numpy as np,cv2
from PIL import Image
from scipy.spatial import cKDTree
from shapely.geometry import Point as SP_
CRN=pickle.load(open('/tmp/claude-0/s/512271166213/scratchpad/big/corners.pkl','rb')) if os.path.exists('/tmp/claude-0/s/512271166213/scratchpad/big/corners.pkl') else []
Image.MAX_IMAGE_PIXELS=None
S='/tmp/claude-0/s/512271166213/scratchpad/'; M='/home/user/oyin/godot/models/'; OUT=sys.argv[1]; os.makedirs(OUT,exist_ok=True); SUN=np.array((.6862,.6293,.3649)); CELL=60.
ONLY=os.environ.get('ONLY','')
SHEETS=[('sam2/gameA/bin','sam2/out/A_full.pkl','sam/out/layout2.json',M+'samarkand/',S+'sam4/life/base_a/'),('sam2/game/bin','sam2/out/full.pkl','sam2/out/layout2.json',M+'samarkand2/',S+'sam4/life/base_b/'),('sam4/game/bin','sam4/out/full.pkl','sam4/out/layout2.json',M+'samarkand3/',S+'sam4/C_full/')]
DOOR=dict(pgw=[(2.25,3.0)],pgb=[(2.25,3.0)],pgg=[(2.25,3.0)],mah_a=[(2.1,1.5)],mah_b=[(2.6,3.)],mah_c=[(6.,2.8),(1.2,1.1)],mah_e=[(5.3,3.1),(1.6,1.05)],kv_a=[(4.5,1.5)],yb_a=[(4.,1.1)],kb_a=[(5.15,3.3)],so_a=[(6.1,1.25)],rc_b=[(3.45,1.35)],grg_a=[(5.85,3.)],gat_a=[(2.1,2.8)],gat_b=[(2.1,3.)],gat_c=[(2.1,2.6)])
PIPE=dict(mah_a=3.04,mah_b=3.10,mah_c=2.95,mah_e=3.02,yb_a=3.12,kb_a=3.23,yw_a=3.02,grg_a=3.13)      # (where the picture of a front has its gas pipe: the real one runs before it)
HOME={'mah_a','mah_b','mah_c','mah_e','yb_a','kb_a','yw_a','grg_a','gat_a','gat_b','gat_c','hov_a','hov_b'}; YARD={'hov_a','hov_b','gat_a','gat_b','gat_c'}
SIZE=np.load(S+'sam4/out/fronts.npz')
cells=collections.defaultdict(lambda:[[],[],[],[],[],[],0]); n_=collections.Counter(); drops=[]; posts=[]; seats=[]; shade=[]
srgb=lambda c:tuple(12.92*q if q<=.0031308 else 1.055*q**(1/2.4)-.055 for q in c)
class Put:
    """collects faces of one thing; its light is one value for the whole or one for every corner"""
    def __init__(s,x,z,li,rnd=0.): s.k=(int(x//CELL),int(z//CELL)); s.li=(*li,rnd); s.o=np.array(((s.k[0]+.5)*CELL,0,(s.k[1]+.5)*CELL))
    def add(s,p,n,c,f,uv=None,a=1.,li=None):
        q=cells[s.k]; m=len(p); q[0].append(np.asarray(p,np.float32)-s.o.astype(np.float32)); q[1].append(np.asarray(n,np.float32)); q[2].append(np.tile(np.array((*c,a)),(m,1)) if np.ndim(c)==1 else np.c_[c,np.full(m,a)]); q[3].append(np.zeros((m,2)) if uv is None else np.asarray(uv)); q[4].append(np.tile(np.array(s.li),(m,1)) if li is None else li); q[5].append(np.asarray(f,int)+q[6]); q[6]+=m
    def rod(s,a,b,r,c,n=5):
        a,b=np.asarray(a,float),np.asarray(b,float); d=b-a; l=np.linalg.norm(d)
        if l<1e-4: return
        d/=l; u=np.cross(d,(0,1.,0) if abs(d[1])<.9 else (1.,0,0)); u/=np.linalg.norm(u); w=np.cross(d,u); t=np.arange(n)*2*math.pi/n; R=np.outer(np.cos(t),u)+np.outer(np.sin(t),w); i=np.arange(n); j=(i+1)%n
        s.add(np.r_[a+R*r,b+R*r],np.r_[R,R],srgb(c),np.r_[np.c_[i,j,j+n],np.c_[i,j+n,i+n]])
    def quad(s,v,c,n=None,uv=None,a=1.):
        v=np.asarray(v,float)
        if n is None: n=np.cross(v[1]-v[0],v[3]-v[0]); n=n/max(np.linalg.norm(n),1e-9)
        s.add(v,np.tile(n,(4,1)),srgb(c),[(0,1,2),(0,2,3)],uv,a)
    def box(s,o,ex,ez,lx,y0,y1,lz,c,bottom=False):
        # o: the middle of its foot; ex, ez: its two ways on the ground
        o=np.asarray(o,float); q=lambda i,y,k:o+ex*i*lx/2+ez*k*lz/2+np.array((0,y,0)); sg=np.sign(np.cross(ex,ez)[1])      # (ex x ez looks down: the sides are the right way round)
        for v in ([q(-1,y1,-1),q(1,y1,-1),q(1,y1,1),q(-1,y1,1)],*([[q(-1,y0,-1),q(1,y0,-1),q(1,y0,1),q(-1,y0,1)]] if bottom else ())): s.quad(v,c,np.array((0,1. if v[0][1]>o[1]+(y0+y1)/2 else -1.,0)))
        for a,b,n in(((-1,-1),(1,-1),-ez),((1,1),(-1,1),ez),((-1,1),(-1,-1),-ex),((1,-1),(1,1),ex)): s.quad([q(a[0],y0,a[1]),q(b[0],y0,b[1]),q(b[0],y1,b[1]),q(a[0],y1,a[1])],c,n)
YEL=(.66,.42,.035); GALV=(.36,.37,.37); WHITE=(.66,.66,.63); BROWN=(.105,.055,.032); GREEN=(.055,.16,.10); CONC=(.33,.32,.29); WET=(.055,.055,.045); IRON=(.14,.145,.15); WOOD=(.21,.125,.065)
for gd,pk,lay,lights,base in [q for q in SHEETS if ONLY in q[1]]:
    D=pickle.load(open(S+pk,'rb')); L=json.load(open(S+lay)); X0,Z0,X1,Z1=L['area']; T=json.load(open(S+gd+'/city.json')); W=np.asarray(D['walls'],float); UN=D['units']
    if 'A_full' in pk: Z1=1120.
    lsz=L['area'][3]-Z0
    with open(S+gd+'/city.bin','rb') as f: f.seek(T['ids'][0]); ID=np.frombuffer(f.read(T['ids'][1]),'<f4').reshape(-1,4)
    wl=np.asarray(Image.open(lights+'l_wall.webp').convert('RGB')); wn=np.asarray(Image.open(lights+'l_wallamp.webp').convert('L')); H_,W_=wl.shape[:2]; hn,wn_=wn.shape
    src=base if os.path.exists(base+'l_sun.webp') else lights; gs=np.asarray(Image.open(src+'l_sun.webp').convert('RGB'))[...,0]; ga=np.asarray(Image.open(src+'l_amb.webp').convert('RGB'))
    g=L['land']; LH=np.array(g['h'])
    def hgt(x,z):
        u=(x-g['x0'])/g['step']; v=(z-g['z0'])/g['step']; i=min(max(int(u),0),LH.shape[1]-2); j=min(max(int(v),0),LH.shape[0]-2); a=u-i; b=v-j; p,q,r,t=LH[j,i],LH[j,i+1],LH[j+1,i],LH[j+1,i+1]
        return float(p+(q-p)*a+(r-p)*b if a+b<1 else t+(r-t)*(1-a)+(q-t)*(1-b))
    def ground(x,z,h=0.):
        """sun, sky and lamps over the ground, h metres up"""
        a=x-SUN[0]/SUN[1]*h; b=z-SUN[2]/SUN[1]*h; f=lambda m,x,z:m[min(max(int((z-Z0)/lsz*m.shape[0]),0),m.shape[0]-1),min(max(int((x-X0)/(X1-X0)*m.shape[1]),0),m.shape[1]-1)]
        q=f(ga,x,z); return (f(gs,a,b)/255.,q[0]/255.,q[1]/255.)
    by=collections.defaultdict(list)
    for j,u in enumerate(UN): by[int(u[8])].append(j)
    def onwall(w,x,z,y):
        u=UN[by[w][0]]; q=ID[by[w][0]]; X=((x-u[1])*u[4]+(z-u[3])*u[5])/u[6]; Y=(y-u[2])/u[7]; U,V=q[0]+X*q[1],q[2]+Y*q[3]; c=wl[min(max(int(V*H_),0),H_-1),min(max(int(U*W_),0),W_-1)]; return (c[0]/255.,c[1]/255.,wn[min(max(int(V*hn),0),hn-1),min(max(int(U*wn_),0),wn_-1)]/255.)
    HO={}
    for t,w in D['wid'].items():
        if t!='eave':
            for a,b in np.asarray(w): HO[int(a)]=int(b)
    # the walls as points, the roads as points with their half width and rank
    l=np.hypot(W[:,2]-W[:,0],W[:,3]-W[:,1]); ok=np.flatnonzero(W[:,5]-W[:,4]>.6); m=np.maximum(np.ceil(l[ok]/.4).astype(int),1); jw=np.repeat(ok,m); kk=(np.arange(len(jw))-np.repeat(np.cumsum(m)-m,m)+.5)/np.repeat(m,m); PW=W[jw,0:2]+(W[jw,2:4]-W[jw,0:2])*kk[:,None]; TW=cKDTree(PW)
    q=[]; BIG={'primary':2,'secondary':2,'trunk':2,'tertiary':2,'primary_link':2,'secondary_link':2}
    for i,r in enumerate(L['roads']):
        p=np.array(r['p'],float)
        for u,v in zip(p[:-1],p[1:]): k=max(1,int(np.hypot(*(v-u))/1.)); q.append(np.c_[u+(v-u)*(np.arange(k)+.5)[:,None]/k,np.full(k,r['w']/2),np.full(k,BIG.get(r['kind'],1)),np.full(k,i)])
    RD=np.concatenate(q); TR=cKDTree(RD[:,:2])
    def road(x,z):
        """metres to the edge of the nearest road, its rank, its number"""
        d,i=TR.query((x,z),k=6); e=d-RD[i,2]; k=int(np.argmin(e)); return e[k],RD[i[k],3],int(RD[i[k],4])
    TT=cKDTree(np.array([(t[0],t[2]) for t in D['trees']]+[(t[0],t[2]) for t in D['lamps']]+[(9e9,9e9)]))
    px=.4; soil=np.zeros((int((Z1-Z0)/px)+1,int((X1-X0)/px)+1),np.uint8)
    for names,c in((('yard','green','soil'),1),(('asphalt','asphalt2','lane','walk','ped','service','parking','stone','water'),0),(('ariq',),2)):
        for t in names:
            if t in D['flat']:
                v=np.asarray(D['flat'][t][0],float); f=np.asarray(D['flat'][t][2]).reshape(-1,3); n=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]); f=f[np.abs(n[:,1])>.6*np.linalg.norm(n,axis=1)]
                for tri in ((v[f][:,:,[0,2]]-(X0,Z0))/px*16).astype(np.int32): cv2.fillConvexPoly(soil,tri,c,lineType=8,shift=4)
    bare=lambda x,z:0<=int((z-Z0)/px)<soil.shape[0] and 0<=int((x-X0)/px)<soil.shape[1] and soil[int((z-Z0)/px),int((x-X0)/px)]==1
    up=np.array((0,1.,0)); doors=[]
    # (only what somebody on a street can see: the walls within a dozen metres of one, and that look at it)
    for w in list(by):
        u=UN[by[w][0]]; m=(W[w,:2]+W[w,2:4])/2; o=np.array((-u[5],u[4])); near=False
        for q in(W[w,:2]*.9+W[w,2:4]*.1,m,W[w,:2]*.1+W[w,2:4]*.9):
            d,i=TR.query(q+o*2,k=1); near|=d-RD[i,2]<11 and (RD[i,:2]-q)@o>-1.
        if not near: del by[w]
    # ---- the gas pipe: one run along every wall that has it in its picture
    house_y=collections.defaultdict(list)
    for w,js in by.items():
        h=HO.get(w,-1); r=random.Random(h*31+7); tiles={UN[j][0] for j in js}; u=UN[js[0]]; d=np.array((u[4],0,u[5])); o=np.array((-u[5],0,u[4])); x0,z0,x1,z1=W[w,:4]; y0,y1=W[w,4:6]; a=np.array((x0,0,z0)); b=np.array((x1,0,z1)); ln=l[w]
        if (b-a)@d<0: a,b=b,a
        runs=collections.defaultdict(list)
        for j in js:
            q=UN[j]
            if q[0] in PIPE: s=(np.array((q[1],0,q[3]))-a)@d; runs[round(q[2]+PIPE[q[0]]*q[7],2)].append((s,s+q[6]*float(SIZE[q[0]+'_size'][0])))
            if q[0] in DOOR and q[2]<y0+2.9:
                for c,wd in DOOR[q[0]]:
                    s=(np.array((q[1],0,q[3]))-a)@d+q[6]*c
                    if .3<s<ln-.3: doors.append((w,a+d*s,d,o,wd*q[6],q[0],q[2],s,ln))
        for y,rr in runs.items():
            s0=max(min(q[0] for q in rr),0.); s1=min(max(q[1] for q in rr),ln); mid=a+d*(s0+s1)/2; p=Put(mid[0],mid[2],onwall(w,mid[0],mid[2],y)); k=max(1,round((s1-s0)/9)); e=o*.068
            for i in range(k):
                u0,u1=s0+(s1-s0)*i/k,s0+(s1-s0)*(i+1)/k; c=a+d*(u0+u1)/2; p.li=(*onwall(w,c[0],c[2],y),0); p.rod(a+d*u0+e+up*y,a+d*u1+e+up*y,.030,YEL,5); n_['pipe m']+=u1-u0
        if tiles&YARD and tiles<=YARD|{'fen_a'} and random.Random(h*17+int(x0*3)).random()<.34 and ln>2.5 and y1-y0<4.2 and road(*((a+b)/2)[[0,2]])[0]<7:
            y=y1+.42; c=(a+b)/2; p=Put(c[0],c[2],onwall(w,c[0],c[2],y1-.25)); e=o*-.06; col=YEL if r.random()<.8 else BROWN; k=max(1,round(ln/3.1)); p.rod(a+e+up*y,b+e+up*y,.030,col,5); n_['pipe over a wall m']+=ln
            for i in range(k+1): c=a+d*(.12+(ln-.24)*i/k)+e; p.rod(c+up*(y1-.1),c+up*y,.018,IRON,3)
            for c in(a,b): p.rod(c+e+up*(y1-.1),c+e+up*y,.030,col,4)
    # ---- gutters and downpipes on the eaves over the street walls
    street=collections.defaultdict(list)
    for w in by:
        if w in HO: street[HO[w]].append(w)
    v=np.asarray(D['wall']['eave'][0],float).reshape(-1,4,3); wi=np.asarray(D['wid']['eave'])[:,1]; done=set()
    for q,h in zip(v,wi):
        if int(h) not in street: continue
        a,b=q[0].copy(),q[1].copy(); ln=np.hypot(*(b-a)[[0,2]]); d=(b-a)/max(ln,1e-6); o=np.cross(d,up); best=None
        for w in street[int(h)]:
            u=UN[by[w][0]]; no=np.array((-u[5],0,u[4])); wa,wb=np.array((W[w,0],0,W[w,1])),np.array((W[w,2],0,W[w,3]))
            if abs(no@o)<.97: continue
            off=(a-wa)@no; mid=((wa+wb)/2-a)@d
            if -.05<off<1.4 and -.5<mid<ln+.5 and -.2<q[2][1]-W[w,5]<1.3 or -.05<off<1.4 and -.5<mid<ln+.5 and abs(q[0][1]-W[w,5])<.7:
                if best is None or l[w]>l[best[0]]: best=(w,no,off,wa,wb)
        if best is None or ln<1.6: continue
        w,no,off,wa,wb=best; r=random.Random(int(h)*13+3); y0,y1=W[w,4:6]; floors=(y1-y0)/3.2
        if floors>4.6 or r.random()<.10: continue
        col=GALV if (x:=r.random())<.52 else WHITE if x<.70 else BROWN if x<.88 else GREEN; mid=(a+b)/2; yb=q[0][1]+.045
        li=max((onwall(w,*(wa+(wb-wa)*t)[[0,2]],y0+(y1-y0)*s) for t in(.2,.5,.8) for s in(.45,.75)),key=lambda q:q[0]*2+q[1]); p=Put(mid[0],mid[2],li); R=.072; t=np.linspace(math.pi,2*math.pi,5); c0=no*(R+.012)+up*(R*.2)
        for e0,e1 in ((a,b),):
            P=[];N=[]
            for z in(e0,e1):
                for k in t: n=no*math.cos(k)+up*math.sin(k); P.append(np.array((z[0],yb,z[2]))+c0+n*R); N.append(n)
            p.add(P,N,srgb(col),[f for i in range(4) for f in((i,i+1,i+6),(i,i+6,i+5))]); n_['gutter m']+=ln
            p.quad([P[4],P[9],P[5],P[0]] if False else [P[0],P[5],P[9],P[4]],(.05,.05,.05),up)
        if (w,) in done or l[w]<3: continue
        done.add((w,)); left=r.random()<.5; k=.22/l[w]; c=wa+(wb-wa)*(k if left else 1-k); yt=yb-.02
        if {UN[j][0] for j in by[w]}&{'yw_a'}: continue
        li=onwall(w,c[0],c[2],y0+(y1-y0)*.5); p=Put(c[0],c[2],li); f=c+no*.085
        if off>.12: g0=c+no*(off+R); p.rod(g0+up*yt,f+up*(yt-max(.22,off*.7)),.045,col,5)
        p.rod(f+up*(yt-(max(.22,off*.7) if off>.12 else 0)),f+up*(y0+.22),.045,col,5); p.rod(f+up*(y0+.22),f+no*.16+up*(y0+.10),.047,col,5); n_['downpipes']+=1
        for i in (1,): p.box(f-no*.04+up*(y0+i*1.9-.2),no,np.array((-no[2],0,no[0])),.10,0,.03,.11,IRON)
    # ---- by the doors: number, bench, trellis
    P2=cKDTree(np.array([(q[1][0],q[1][2]) for q in doors]) if doors else np.zeros((1,2)))
    for i,(w,at,d,o,wd,tile,y,s,ln) in enumerate(doors):
        r=random.Random(int(at[0]*7)*1000003+int(at[2]*7)); edge,rank,_=road(at[0],at[2])
        if edge>22: continue
        yb=W[w,4]; side=1 if r.random()<.5 else -1
        # the plate: over the door's free corner
        if tile in HOME-{'grg_a'} or tile in('pgw','pgb','pgg'):
            c=at+d*side*(wd/2-.30)+o*(.075 if tile in('gat_a','gat_b','gat_c') else .05)+up*(y+(2.62 if tile in YARD else 2.42)); li=onwall(w,c[0],c[2],c[1]); k=r.randrange(64); p=Put(c[0],c[2],li); e=d*.17; f=up*.115; u0,v0=(k%8)/8,(k//8)/8
            # (seen from the street the wall's own way runs to the left or to the right)
            q=[c-e-f,c+e-f,c+e+f,c-e+f]; n=np.cross(q[1]-q[0],q[3]-q[0])
            if n@o<0: q=[c+e-f,c-e-f,c-e+f,c+e+f]
            p.quad(q,(1,1,1),o,[(u0,v0+.125),(u0+.125,v0+.125),(u0+.125,v0),(u0,v0)],.5); n_['numbers']+=1
        if tile not in HOME: continue
        near=[doors[k] for k in P2.query_ball_point((at[0],at[2]),7) if doors[k][0]==w and k!=i]
        # the trellis
        if edge>3.2 and rank<2 and r.random()<.30 or edge>4.5 and r.random()<.10:
            half=max(wd/2+.25,1.25); deep=min(2.5,edge-.7); pts=np.array([(at+d*x*half+o*z)[[0,2]] for x in(-1,-.5,0,.5,1) for z in(.95,1.5,deep)])
            if any(c_.contains(SP_(*q)) for c_ in CRN for q in pts): continue      # (a car turns here)
            if TW.query(pts)[0].min()>.8 and TT.query(pts)[0].min()>1.3 and min(road(*q)[0] for q in pts)>.5 and deep>1.6 and max(s2:=[abs(hgt(*q)-yb) for q in pts])<.8:
                H=2.75; p=Put(at[0],at[2],ground(*(at+o*1.2)[[0,2]],H),r.random()); col=(.045,.13,.17) if r.random()<.5 else GREEN if r.random()<.5 else IRON; Y=yb+H
                for x in(-1,1):
                    c=at+d*x*half+o*deep; gy=hgt(c[0],c[2]); p.rod((c[0],gy-.1,c[2]),(c[0],Y,c[2]),.032,col,6); p.rod(at+d*x*half+o*.04+up*Y,c+up*Y,.024,col,5); posts.append((c[0],gy,c[2]))
                for z in np.linspace(.35,deep,5): p.rod(at-d*(half+.1)+o*z+up*(Y+.03),at+d*(half+.1)+o*z+up*(Y+.03),.016,col,4)
                for x in np.linspace(-half,half,5)[1:-1]: p.rod(at+d*x+o*.05+up*(Y+.05),at+d*x+o*(deep+.1)+up*(Y+.05),.010,col,3)
                c=at+d*half*side+o*deep; gy=hgt(c[0],c[2]); st=c+d*side*.10
                p.rod((st[0],gy-.05,st[2]),st+up*(Y-1.2),.024,(.10,.075,.05),5); p.rod(st+up*(Y-1.2),at+d*side*half*.7+o*deep*.8+up*(Y+.06),.017,(.10,.075,.05),4)
                nl=int(half*2*deep*7.5)
                for k in range(nl+14):
                    if k<nl: m=at+d*r.uniform(-half-.1,half+.1)+o*r.uniform(.1,deep+.25)+up*(Y+.06+r.uniform(-.16,.20)); tilt=r.uniform(.25,1.05)*r.choice((-1,1))
                    else: m=at+d*r.uniform(-half,half)+o*(deep+r.uniform(-.05,.2))+up*(Y-r.uniform(.0,.40)); tilt=r.uniform(.8,1.5)
                    a_=r.uniform(0,6.283); e=np.array((math.cos(a_),0,math.sin(a_))); f=np.cross(up,e); f=f*math.cos(tilt)+up*math.sin(tilt); sz=r.uniform(.30,.44); g_=ground(m[0],m[2],H); br=r.uniform(.82,1.12); n=np.array((0,1.,0)); q=[m-e*sz-f*sz,m+e*sz-f*sz,m+e*sz+f*sz,m-e*sz+f*sz]; p.li=(*g_,r.random()); p.quad(q,(br*.8,br*.8,br*.8),n,[(0,1),(1,1),(1,0),(0,0)],.25+.02*r.randrange(4))
                shade.append((lay,at[0],at[2],d[0],d[2],o[0],o[2],half,deep,H)); n_['trellises']+=1; continue
        # the bench: planks on two iron legs
        if edge>1.6 and rank<2 and r.random()<.24:
            for sd in(side,-side):
                c=at+d*sd*(wd/2+1.0); t=s+sd*(wd/2+1.0)
                if .9<t<ln-.9 and all(abs(t-q[7])>q[4]/2+.85 for q in near) and TW.query((c+o*.75)[[0,2]])[0]>.5 and TT.query((c+o*.3)[[0,2]])[0]>.8:
                    c=c+o*.27; gy=hgt(c[0],c[2]); li=ground(*(c+o*.25)[[0,2]],.4); p=Put(c[0],c[2],li); wood=WOOD if r.random()<.5 else (.055,.13,.20) if r.random()<.5 else (.07,.16,.09); m=np.array((c[0],gy,c[2]))
                    for z in(-.13,0,.13): p.box(m+o*z,d,o,1.5,.40,.44,.115,wood,True)
                    for x in(-.55,.55): p.box(m+d*x,d,o,.05,-.1,.40,.34,IRON)
                    seats.append((m[0],m[1],m[2],math.atan2(o[2],o[0]))); n_['benches']+=1; break
    # ---- the concrete ditch along the lanes, slabs before the gates
    why=collections.Counter(); dp=np.array([(q[1][0],q[1][2],q[4]) for q in doors]) if doors else np.zeros((1,3)); DT=cKDTree(dp[:,:2])
    for i,rd in enumerate(L['roads']):
        if rd['kind'] not in('residential','living_street','unclassified') or random.Random(rd['id']).random()<.18: continue
        sd=1 if random.Random(rd['id']*3+1).random()<.5 else -1; p=np.array(rd['p'],float); seg=np.hypot(*np.diff(p,axis=0).T); keep=np.r_[True,seg>.05]; p=p[keep]; seg=np.hypot(*np.diff(p,axis=0).T); cs=np.r_[0,np.cumsum(seg)]
        if cs[-1]<14: continue
        t=np.arange(3,cs[-1]-3,2.); xy=np.c_[np.interp(t,cs,p[:,0]),np.interp(t,cs,p[:,1])]; tg=np.gradient(xy,axis=0); tg/=np.maximum(np.hypot(*tg.T),1e-6)[:,None]; nm=np.c_[-tg[:,1],tg[:,0]]*sd
        # (behind the brick path where the lane has one; a street that has its ariq already needs no other)
        at=lambda q:soil[int((q[1]-Z0)/px),int((q[0]-X0)/px)] if 0<=int((q[1]-Z0)/px)<soil.shape[0] and 0<=int((q[0]-X0)/px)<soil.shape[1] else 0
        if np.mean([any(at(q+n*(rd['w']/2+e))==2 for e in(-2-rd['w'],-1.5-rd['w'],-1-rd['w'],-.6-rd['w'],.6,1,1.5,2)) for q,n in zip(xy,nm)])>.25: why['has one']+=1; continue
        def fits(off): c=xy+nm*(rd['w']/2+off); return c,np.array([bare(*q) and bare(*(q+n*.3)) and bare(*(q-n*.28)) and TW.query(q)[0]>.68 and TT.query(q)[0]>.45 and road(*q)[0]>.2 for q,n in zip(c,nm)])
        c,good=max((fits(e) for e in(.48,1.25,1.6,1.95,2.3)),key=lambda q:q[1].sum()); why.update('ok' if g_ else 'no' for g_ in good); y=np.array([hgt(*q)-.05 for q in c]); k=0
        while k<len(c)-1:
            if not(good[k] and good[k+1]) or abs(y[k+1]-y[k])>.4: k+=1; continue
            j=k+1
            while j<len(c)-1 and j-k<3 and good[j+1] and tg[j]@tg[k]>.9995 and abs((y[j+1]-y[j])-(y[k+1]-y[k]))<.015: j+=1
            a,b=np.array((c[k][0],y[k],c[k][1])),np.array((c[j][0],y[j],c[j][1])); na,nb=np.array((nm[k][0],0,nm[k][1])),np.array((nm[j][0],0,nm[j][1])); m=(a+b)/2; q=Put(m[0],m[2],ground(m[0],m[2]))
            prof=[(-.25,-.03),(-.25,.075),(-.165,.075),(-.14,.012),(.14,.012),(.165,.075),(.25,.075),(.25,-.03)]; la,lb=ground(a[0],a[2]),ground(b[0],b[2]); li=np.array([(*la,0),(*lb,0),(*lb,0),(*la,0)])
            for (u0,v0),(u1,v1) in zip(prof,prof[1:]):
                v_=np.array([a+na*u0+up*v0,b+nb*u0+up*v0,b+nb*u1+up*v1,a+na*u1+up*v1]); n=np.array((0,0,0))+na*-(v1-v0)+up*(u1-u0); n/=np.linalg.norm(n); q.add(v_,np.tile(n,(4,1)),srgb(WET if v0==v1==.012 else CONC),[(0,1,2),(0,2,3)],None,1.,li)
            n_['ditch m']+=np.linalg.norm(b-a); d=(b-a)/np.linalg.norm(b-a); hd=np.array((d[0],0,d[2])); hd/=np.linalg.norm(hd)
            for w in DT.query_ball_point((m[0],m[2]),6.5):
                s=(dp[w,0]-a[0])*hd[0]+(dp[w,1]-a[2])*hd[2]; e=np.hypot(b[0]-a[0],b[2]-a[2])
                if 0<=s<e: hw=max(dp[w,2],1.2)/2+.15; o_=a+(b-a)*s/e; q.box(o_,hd,na,hw*2,.05,.115,.62,(.40,.39,.36)); n_['slabs']+=1
            k=j
    # ---- wires from the poles to the houses
    po=np.array([p for q in D['wires'] for p in q]) if len(D['wires']) else np.zeros((0,3)); po=po[np.unique(po.round(1),axis=0,return_index=True)[1]] if len(po) else po; ws=[w for w in by if W[w,5]-W[w,4]>2.7 and l[w]>3]; wm=np.array([(W[w,:2]+W[w,2:4])/2 for w in ws]); WT=cKDTree(wm); had=set()
    for x,y,z in po:
        r=random.Random(int(x*3)*7919+int(z*3)); k=0
        for i in sorted(WT.query_ball_point((x,z),20),key=lambda i:np.hypot(*(wm[i]-(x,z)))):
            w=ws[i]; h=HO.get(w,-w); u=UN[by[w][0]]; o=np.array((-u[5],u[4])); t=r.uniform(.2,.8); c=W[w,:2]+(W[w,2:4]-W[w,:2])*t; dd=np.array((x,z))-c
            if h in had or dd@o<1.5 or np.hypot(*dd)<3.5 or np.hypot(*dd)>22: continue
            had.add(h); e=c+o*.08; drops.append((x,y-.25-.12*k,z,e[0],min(W[w,5]-.30,y),e[1])); k+=1; n_['house wires']+=1
            if k>=5: break
    print(why); print(pk,dict((k,round(v)) for k,v in n_.items()),flush=True)
B=open(OUT+'/life.bin','wb'); R=[]
def put(a): a=np.ascontiguousarray(a); o=B.tell(); B.write(a.tobytes()); return [o,a.nbytes]
nv=0
for k,(P,N,C,U,K,F,m) in sorted(cells.items()):
    P,N,C,U,K,F=[np.concatenate(q) for q in(P,N,C,U,K,F)]; fn=np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]]); bad=(fn*N[F[:,0]]).sum(1)>0; F[bad]=F[bad][:,::-1]; nv+=len(P)      # (Godot's front side: clockwise)
    N=N/np.maximum(np.linalg.norm(N,axis=1),1e-9)[:,None]; q8=lambda a:(np.clip(a,0,1)*255).round().astype(np.uint8)
    R.append(dict(o=[(k[0]+.5)*CELL,(k[1]+.5)*CELL],p=put(P.astype('<f4')),n=put(N.astype('<f4')),col=put(q8(C)),uv=put(U.astype('<f4')),li=put(q8(K)),i=put(F.ravel().astype('<i4'))))
json.dump(dict(cells=R,drops=put(np.array(drops,'<f4')),posts=put(np.array(posts,'<f4')),seats=put(np.array(seats,'<f4'))),open(OUT+'/life.json','w')); json.dump(shade,open(OUT+'/shade.json','w')); print('cells',len(R),'corners',nv,'MB',round(B.tell()/1e6,1))
