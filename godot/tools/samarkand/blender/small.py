# small.py FULL.PKL OUTDIR [BAZAAR.json] : what makes houses lived in. Run after props.py, adds to its table:
#   pf  two metres of a park's iron fence on a low concrete wall, with its pillar      (D['pfence'], treesat.py)
#   rt0..6  what stands on roofs: 0 water tank, 1 dish,
#       2 aerial, 3 chimney, 4 vent pipes, 5 a block of flats' air shaft, 6 cooler on a frame
#   bz  a stall of the bazaar: tin roof on four posts, table, heaps of fruit
import sys,json,math,pickle,random,collections,numpy as np
PKL,OUT=sys.argv[1:3]; D=pickle.load(open(PKL,'rb')); TAB=json.load(open(OUT+'/props.json')); BIN=open(OUT+'/props.bin','r+b'); BIN.seek(0,2)
def putb(a): a=np.ascontiguousarray(a); o=BIN.tell(); BIN.write(a.tobytes()); return [o,a.nbytes]
srgb=lambda c:np.where(c<=.0031308,c*12.92,1.055*np.maximum(c,1e-9)**(1/2.4)-.055)
class G:
    def __init__(s): s.P=[];s.N=[];s.C=[];s.U=[];s.F=[];s.k=0.
    def pic(s,v,u,n=None):       # a face with a piece of goods.webp on it; u: (x, y) of every corner in 1024ths, y downwards
        a=len(s.P); s.face(v,(1,1,1),n)
        for i,q in enumerate(u): s.C[a+i]=(1,1,1,17/255.); s.U[a+i]=(q[0]/1024,1-q[1]/1024)
    def face(s,v,c,n=None):      # corners seen anticlockwise from outside
        v=np.array(v,float); n_=np.cross(v[1]-v[0],v[2]-v[0]); n_/=max(np.linalg.norm(n_),1e-9); b=len(s.P); m=len(v)
        for i,p in enumerate(v): s.P.append(p); s.N.append(n_ if n is None else n[i]); s.C.append((*c,1)); s.U.append((s.k,0))
        for i in range(1,m-1): s.F.append((b,b+i,b+i+1))
    def box(s,x0,x1,y0,y1,z0,z1,c,skip=''):
        q=lambda *a:[(x0 if i<1 else x1,y0 if j<1 else y1,z0 if k<1 else z1) for i,j,k in a]
        for t,a in (('-x',((0,0,0),(0,0,1),(0,1,1),(0,1,0))),('+x',((1,0,1),(1,0,0),(1,1,0),(1,1,1))),('-z',((1,0,0),(0,0,0),(0,1,0),(1,1,0))),('+z',((0,0,1),(1,0,1),(1,1,1),(0,1,1))),('+y',((0,1,1),(1,1,1),(1,1,0),(0,1,0))),('-y',((0,0,0),(1,0,0),(1,0,1),(0,0,1)))):
            if t not in skip: s.face(q(*a),c)
    def rod(s,a,b,r,c,n=4,cap=False):
        a,b=np.array(a,float),np.array(b,float); d=(b-a)/np.linalg.norm(b-a); u=np.cross(d,[0,0,1.] if abs(d[2])<.9 else [1.,0,0]); u/=np.linalg.norm(u); w=np.cross(d,u); ring=[u*math.cos(6.2832*k/n)+w*math.sin(6.2832*k/n) for k in range(n)]
        for k in range(n): p,q=ring[k],ring[(k+1)%n]; s.face([a+p*r,a+q*r,b+q*r,b+p*r],c,[p,q,q,p])
        if cap: s.face([b+p*r for p in ring],c)
    def turn(s,prof,c,n=10,at=(0,0,0)):      # (r, y) from the foot up
        for (r0,y0),(r1,y1) in zip(prof,prof[1:]):
            for k in range(n):
                a0,a1=6.2832*k/n,6.2832*(k+1)/n; sl=math.hypot(r1-r0,y1-y0) or 1; ny=(r0-r1)/sl; nr=(y1-y0)/sl; f=lambda r,a,y:(at[0]+r*math.cos(a),at[1]+y,at[2]-r*math.sin(a)); N_=[(nr*math.cos(a),ny,-nr*math.sin(a)) for a in(a0,a1)]
                v=[f(r0,a0,y0),f(r0,a1,y0),f(r1,a1,y1),f(r1,a0,y1)]; s.face(v if r0>1e-4 and r1>1e-4 else v[:3] if r1<1e-4 else [v[0],v[2],v[3]],c,[N_[0],N_[1],N_[1],N_[0]] if r0>1e-4 and r1>1e-4 else [N_[0],N_[1],N_[1]])
    def save(s,tag):
        P,N,C,U=[np.array(q,float) for q in(s.P,s.N,s.C,s.U)]; C[:,:3]=srgb(C[:,:3]); F=np.array(s.F,int)
        fn=np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]]); bad=(fn*N[F[:,0]]).sum(1)<0; F[bad]=F[bad][:,::-1]; TAB[tag]=dict(p=putb(P.astype('<f4')),n=putb(N.astype('<f4')),uv=putb(U.astype('<f4')),col=putb((np.clip(C,0,1)*255).round().astype(np.uint8)),i=putb(F.ravel().astype('<i4')),kind='prop',nt=len(F)); return len(F)
CON=(.30,.29,.265); CAP=(.36,.35,.32); IRN=(.020,.040,.028); TIN=(.33,.34,.34); RUST=(.16,.085,.05); WHT=(.62,.62,.60); BRK=(.33,.215,.13); DARK=(.03,.03,.03)
n={}
for lod in(0,1):
    g=G(); g.box(-1.0,1.0,-.35,.34,-.10,.10,CON,'-x+x-y'); g.box(-1.0,1.0,.34,.39,-.13,.13,CAP,'-x+x'); g.box(-1.17,-.83,-.35,1.62,-.17,.17,CON,'-y'); g.box(-1.21,-.79,1.62,1.70,-.21,.21,CAP); g.face([(-1.21,1.70,.21),(-.79,1.70,.21),(-1,1.80,0)],CAP); g.face([(-.79,1.70,.21),(-.79,1.70,-.21),(-1,1.80,0)],CAP); g.face([(-.79,1.70,-.21),(-1.21,1.70,-.21),(-1,1.80,0)],CAP); g.face([(-1.21,1.70,-.21),(-1.21,1.70,.21),(-1,1.80,0)],CAP)
    for y in(.50,1.34): g.box(-.83,.83,y-.018,y+.018,-.015,.015,IRN,'-x+x')
    m=13 if lod<1 else 7
    for i in range(1,m):
        x=-.83+1.66*i/m; r=.010 if lod<1 else .013
        if lod<1: g.rod((x,.40,0),(x,1.50,0),r,IRN,3); g.face([(x-.024,1.50,0),(x+.024,1.50,0),(x,1.60,0)],IRN,[(0,0,1)]*3); g.face([(x+.024,1.50,0),(x-.024,1.50,0),(x,1.60,0)],IRN,[(0,0,-1)]*3)
        else: g.box(x-r,x+r,.40,1.55,-r,r,IRN,'+y-y-x+x')
    n[f'pf_{lod}']=g.save(f'pf_{lod}')
    s8=10 if lod<1 else 6
    # 0 the tank on its stand
    g=G(); B_=(.045,.13,.30); g.turn([(.0,.55),(.50,.55),(.52,.62),(.52,1.42),(.46,1.55),(.20,1.64),(.18,1.70),(0,1.70)],B_,s8)
    for sx in(-1,1):
        for sz in(-1,1): g.rod((sx*.40,-.15,sz*.40),(sx*.40,.55,sz*.40),.025,RUST,3)
    g.box(-.46,.46,.50,.55,-.46,.46,RUST); g.rod((.30,-.1,.50),(.30,.70,.50),.018,WHT,3)
    # 1 the dish
    n[f'rt0_{lod}']=g.save(f'rt0_{lod}'); g=G(); g.rod((0,-.2,0),(0,.75,0),.022,TIN,3); c=np.array([0,.85,.10]); ax=np.array([.30,.55,.78]); ax/=np.linalg.norm(ax); u=np.cross([0,1,0],ax); u/=np.linalg.norm(u); v=np.cross(ax,u)
    for k in range(s8):
        a0,a1=6.2832*k/s8,6.2832*(k+1)/s8; e=[c+(u*math.cos(a)*.40+v*math.sin(a)*.45)+ax*.10 for a in(a0,a1)]; g.face([c,e[0],e[1]],WHT); g.face([c,e[1],e[0]],(.40,.40,.39))
    g.rod(c-v*.40+ax*.08,c+ax*.42,.010,TIN,3); g.box(*[f for q in zip(c+ax*.42-.035,c+ax*.42+.035) for f in q],DARK)
    # 2 the aerial
    n[f'rt1_{lod}']=g.save(f'rt1_{lod}'); g=G(); g.rod((0,-.2,0),(0,2.7,0),.018,TIN,3); g.rod((-.75,2.55,0),(.75,2.55,0),.012,TIN,3)
    for i in range(7 if lod<1 else 4): x=-.7+1.4*i/(6 if lod<1 else 3); l=.42-.035*i; g.rod((x,2.55,-l),(x,2.55,l),.008,TIN,3)
    # 3 the chimney
    n[f'rt2_{lod}']=g.save(f'rt2_{lod}'); g=G(); g.box(-.24,.24,-.6,.95,-.24,.24,BRK,'-y'); g.box(-.29,.29,.95,1.05,-.29,.29,CAP); g.box(-.16,.16,1.05,1.07,-.16,.16,DARK,'-y'); g.box(-.27,.27,1.27,1.30,-.27,.27,TIN)
    for sx in(-1,1):
        for sz in(-1,1): g.rod((sx*.22,1.05,sz*.22),(sx*.22,1.27,sz*.22),.012,TIN,3)
    # 4 vent pipes
    n[f'rt3_{lod}']=g.save(f'rt3_{lod}'); g=G(); 
    for x,h,r in((-.16,1.15,.075),(.12,.85,.055)): g.rod((x,-.4,0),(x,h,0),r,(.42,.42,.40),s8-2 if lod<1 else 4); g.turn([(r*2.0,h+.05),(0,h+.17)],TIN,6 if lod<1 else 4,(x,0,0))
    # 5 the shaft of a block of flats
    n[f'rt4_{lod}']=g.save(f'rt4_{lod}'); g=G(); g.box(-.75,.75,-.2,1.05,-.42,.42,(.42,.40,.36),'-y'); g.box(-.85,.85,1.18,1.24,-.52,.52,TIN); g.box(-.70,.70,1.05,1.18,-.36,.36,DARK,'-y+y')
    # 6 the cooler
    n[f'rt5_{lod}']=g.save(f'rt5_{lod}'); g=G(); g.box(-.42,.42,.12,.80,-.17,.17,WHT); g.turn([(.26,0),(.0,.012)],DARK,s8)      # (the fan is laid upright below)
    for q in range(len(g.P)-1,-1,-1):
        if tuple(g.C[q][:3])==DARK: p=g.P[q]; g.P[q]=np.array((p[0]-.10,.46+p[2],.172+p[1])); g.N[q]=(0,0,1)
    for x in(-.36,.36): g.box(x-.02,x+.02,-.15,.12,-.17,.17,RUST,'+y')
    n[f'rt6_{lod}']=g.save(f'rt6_{lod}')
    # the stalls; the customers stand on +z. Two kinds: crates in front (bz), silk cloth in front (bc); the fruit is a picture on a low heap
    for tag,ROOF,row in(('bz',(.045,.13,.26),((0,2,6,1,3,5),(4,0,2,7,1,6))),('bc',(.10,.17,.12),((5,7,6,4,2,0),(1,3,5,0,6,4)))):
        g=G(); WOOD=(.24,.15,.085)
        for x in(-1.42,1.42): g.box(x-.025,x+.025,-.2,2.55,.96,1.01,TIN,'-y'); g.box(x-.025,x+.025,-.2,2.15,-1.01,-.96,TIN,'-y')
        nr=16 if lod<1 else 1; ry=lambda z:2.12+(z+1.25)/2.7*.40      # ribbed sheet on two laths
        for k in range(nr):
            x0,x1=-1.6+3.2*k/nr,-1.6+3.2*(k+1)/nr; xm=(x0+x1)/2; b=.022 if lod<1 else 0; c0=tuple(q*(.92+.16*((k*7)%5)/4) for q in ROOF)
            for a,b0,d,b1 in(((x0,0,xm,b),(xm,b,x1,0)) if lod<1 else ((x0,0,x1,0),)):
                g.face([(a,ry(1.45)+b0,1.45),(d,ry(1.45)+b1,1.45),(d,ry(-1.25)+b1,-1.25),(a,ry(-1.25)+b0,-1.25)],c0); g.face([(a,ry(-1.25)+b0-.012,-1.25),(d,ry(-1.25)+b1-.012,-1.25),(d,ry(1.45)+b1-.012,1.45),(a,ry(1.45)+b0-.012,1.45)],(.27,.29,.30))
        if lod<1:
            for z in(-.98,.98): g.box(-1.5,1.5,ry(z)-.06,ry(z)-.015,z-.02,z+.02,TIN)
        ty=lambda z:.72+.27*(.80-z); Z0,Z1=-.10,.80      # the counter slopes towards the customer
        cr=lambda i:[(256*i+2,766),(256*i+254,766),(256*i+254,514),(256*i+2,514)]      # (crates stacked two high carry the counter; one sees them from the side and from behind)
        g.pic([(-1.35,-.12,-.12),(-1.35,-.12,.70),(-1.35,.70,.70),(-1.35,.70,-.12)],cr(1)); g.pic([(1.35,-.12,.70),(1.35,-.12,-.12),(1.35,.70,-.12),(1.35,.70,.70)],cr(2)); nb=3 if lod<1 else 1
        for q in range(nb): xb=1.35-q*2.7/nb; g.pic([(xb,-.12,-.12),(xb-2.7/nb,-.12,-.12),(xb-2.7/nb,.70,-.12),(xb,.70,-.12)],cr(q) if lod<1 else [(0,766),(1024,766),(1024,514),(0,514)])
        g.face([(-1.36,ty(Z1),Z1),(1.36,ty(Z1),Z1),(1.36,ty(Z0),Z0),(-1.36,ty(Z0),Z0)],WOOD); g.face([(-1.36,ty(Z0),Z0),(1.36,ty(Z0),Z0),(1.36,.70,Z0),(-1.36,.70,Z0)],WOOD)
        if tag=='bz':
            for q in range(3 if lod<1 else 1): w_=2.7/(3 if lod<1 else 1); x0=-1.35+q*w_; g.pic([(x0,-.12,.72),(x0+w_,-.12,.72),(x0+w_,.70,.72),(x0,.70,.72)],[(256 if q else 0,768),(768 if q else 512,768),(768 if q else 512,512),(256 if q else 0,512)] if lod<1 else [(0,768),(1024,768),(1024,512),(0,512)])
        else: g.pic([(-1.38,.02,.83),(1.38,.02,.83),(1.38,.735,.81),(-1.38,.735,.81)],[(0,1020),(1024,1020),(1024,772),(0,772)])
        for j in range(2):
            for i in range(6):
                w_=.226; x=-1.13+i*.452; z=.575-.45*j; k=row[j][i]; u0,v0=(k%4)*256,(k//4)*256; e=.105; hp=lambda a,b:.02+(.075*(1-abs(a)**2.2)*(1-abs(b)**2.2) if lod<1 else .05)      # (the heap: highest in the middle)
                r_=(-1,-.45,.45,1) if lod<1 else (-1,1); P_=lambda a,b:(x+a*w_,ty(z+b*w_)+e*.55+hp(a,b),z+b*w_)
                for aa,ab in zip(r_,r_[1:]):
                    for ba,bb in zip(r_,r_[1:]): g.pic([P_(aa,bb),P_(ab,bb),P_(ab,ba),P_(aa,ba)],[(u0+128+a*127,v0+128+b*127) for a,b in((aa,bb),(ab,bb),(ab,ba),(aa,ba))])
                if j==0: g.pic([(x-w_,ty(Z1)-.01,.805),(x+w_,ty(Z1)-.01,.805),P_(1,1),P_(-1,1)],[(260,618),(508,618),(508,520),(260,520)])
        for x in(-1.36,1.36): g.pic([(x,ty(Z1),Z1),(x,ty(Z0),Z0),(x,ty(Z0)+.09,Z0),(x,ty(Z1)+.09,Z1)] if x>0 else [(x,ty(Z0),Z0),(x,ty(Z1),Z1),(x,ty(Z1)+.09,Z1),(x,ty(Z0)+.09,Z0)],[(260,618),(508,618),(508,520),(260,520)])
        if lod<1:
            for q,x in enumerate((-1.02,.62)):      # crates on the ground before the counter, and empties behind
                for (xa,xb,z0,z1,h) in((x-.22,x+.22,.90,1.26,.27),(x-.1,x+.34,-.86,-.50,.24+.24*q)):
                    for v in([(xa,-.1,z1),(xb,-.1,z1),(xb,h,z1),(xa,h,z1)],[(xb,-.1,z1),(xb,-.1,z0),(xb,h,z0),(xb,h,z1)],[(xa,-.1,z0),(xa,-.1,z1),(xa,h,z1),(xa,h,z0)],[(xb,-.1,z0),(xa,-.1,z0),(xa,h,z0),(xb,h,z0)]): g.pic(v,[(2,640+126*(h>.3)),(254,640+126*(h>.3)),(254,514),(2,514)])
                    k=(5,6)[q] if z0>0 else 3; u0,v0=(k%4)*256,(k//4)*256; g.pic([(xa,h-.01,z1),(xb,h-.01,z1),(xb,h-.01,z0),(xa,h-.01,z0)],[(u0+1,v0+255),(u0+255,v0+255),(u0+255,v0+1),(u0+1,v0+1)])
        n[f'{tag}_{lod}']=g.save(f'{tag}_{lod}')
print({k:v for k,v in n.items()})
# ---- where they stand
PL=collections.defaultdict(list); rn=random.Random(139)
for q in D.get('pfence',[]): PL['pf'].append((q[0],q[1],q[2],q[3],1.0))
V=[];F=[];b=0
for part in('roof',):
    for lay,(v,uv,f) in ((k,q[:3]) for k,q in D[part].items()): v=np.asarray(v,float); f=np.asarray(f).reshape(-1,3); V.append(v); F.append(f+b); b+=len(v)
V=np.concatenate(V); F=np.concatenate(F); A,B,C=V[F[:,0]],V[F[:,1]],V[F[:,2]]; fn=np.cross(B-A,C-A); ar=np.linalg.norm(fn,axis=1)/2; ny=np.abs(fn[:,1])/np.maximum(ar*2,1e-9); ok=(ny>.6)&(ar>4); ix=np.flatnonzero(ok); print('roof',round(ar[ok].sum()),'m2',len(ix))
GY=None
try:
    from scipy.spatial import cKDTree
    wl=np.asarray(D['walls'],float); T_=cKDTree(np.stack([(wl[:,0]+wl[:,2])/2,(wl[:,1]+wl[:,3])/2],1))
except Exception as e: print(e); T_=None
N_=int(ar[ok].sum()/150); rs=np.random.default_rng(139); pick=rs.choice(ix,N_,p=ar[ix]/ar[ix].sum()); u,v=rs.random(N_),rs.random(N_); fl=u+v>1; u[fl],v[fl]=1-u[fl],1-v[fl]; u=.15+.7*u; v=(.15+.7*v)*(1-.0); s_=np.maximum(u+v,1); u/=s_; v/=s_; P=A[pick]*(1-u-v)[:,None]+B[pick]*u[:,None]+C[pick]*v[:,None]; used={}; cnt=collections.Counter()
for p,t in zip(P,pick):
    k=(int(p[0]//7),int(p[2]//7))
    if k in used: continue
    used[k]=1; d_,i_=T_.query((p[0],p[2]),k=4); tall=p[1]-wl[i_,4].min(); flat=ny[t]>.985; r=rn.random()
    if tall>30 or tall<1.8: continue
    if flat and tall>8: kd=5 if r<.45 else 2 if r<.65 else 1 if r<.8 else 6
    elif flat: kd=0 if r<.22 else 1 if r<.45 else 2 if r<.60 else 4 if r<.78 else 6 if r<.9 else 3
    else: kd=3 if r<.42 else 4 if r<.68 else 2 if r<.86 else 1
    w=wl[i_[0]]; yaw=math.atan2(w[3]-w[1],w[2]-w[0]) if kd in(5,6,3,0) else .35+rn.uniform(-.2,.2) if kd==1 else rn.uniform(0,6.28); PL[f'rt{kd}'].append((p[0],p[1]-.03,p[2],yaw,rn.uniform(.92,1.08))); cnt[kd]+=1
print('on roofs',sum(cnt.values()),dict(cnt),'fence',len(PL['pf']))
if len(sys.argv)>3:
    for i,q in enumerate(json.load(open(sys.argv[3]))): PL['bz' if (i*7)%5<3 else 'bc'].append(tuple(q))
    print('stalls',len(PL['bz']),len(PL['bc']))
for k,q in PL.items(): TAB['_place'][k]=dict(n=len(q),d=putb(np.array(q,'<f4')))
BIN.close(); json.dump(TAB,open(OUT+'/props.json','w'))
