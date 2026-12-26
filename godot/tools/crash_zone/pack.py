# pack.py OUT GAME : everything of the crash zone -> pictures for the game (GAME/*.webp) and bare numbers for build.gd (OUT/pack/*.bin, pack.json)
import sys,os,json,numpy as np
from PIL import Image
from scipy import ndimage as nd
OUT,GAME=sys.argv[1:3]; P=960.0; os.makedirs(OUT+'/pack',exist_ok=True); os.makedirs(GAME,exist_ok=True); Z=np.load(OUT+'/zone.npz'); VL=np.load(OUT+'/vlight.npz'); J=dict(prop=[],front=[],signs=[],road=[],land=[],plants=[],models=[])
sys.path.insert(0,os.path.dirname(__file__)); src=open(os.path.dirname(os.path.abspath(__file__))+'/zone.py').read(); src=src[:src.index('# ---------------------------------------------------------------- things')].replace("OUT=sys.argv[1]","OUT=OUT"); exec(compile(src,'zone','exec'))
enc=lambda c: np.clip((np.maximum(c,0)/2)**.5,0,1)      # light times colour, 0..2 -> the square root in eight bits
def put(name,a): a.tofile(f'{OUT}/pack/{name}.bin'); return name
# ------------------------------------------------ the ground: its light, its colours, in one picture. rows: v downward
f=lambda n: np.load(f'{OUT}/{n}.npy').astype(np.float32)[...,:3]
L=f('land_l'); H,W=L.shape[:2]; bad=L.max(-1)<=1e-4; ij=nd.distance_transform_edt(bad,return_distances=False,return_indices=True); L=L[ij[0],ij[1]]
# the grain of few samples goes, the edges of shades stay
g=nd.gaussian_filter(L,(1.1,1.1,0),mode=('nearest','wrap','nearest')); d=nd.gaussian_filter(np.abs(g-nd.gaussian_filter(L,(3.2,3.2,0),mode=('nearest','wrap','nearest'))).max(-1),1.0); w=np.clip((d-.022)/.05,0,1)[...,None]; L=nd.gaussian_filter(L,(3.0,3.0,0),mode=('nearest','wrap','nearest'))*(1-w)+g*w
v=1-(np.arange(H)+.5)/H; zc=np.where(v<.5,np.interp(v/.5,np.linspace(0,1,len(RC)),RC),np.where(v<.98,np.interp((v-.5)/.48,np.linspace(0,1,len(LO)),LO[::-1]),np.interp((v-.985)/.015,np.linspace(0,1,len(LC)),LC[::-1]))); x=(np.arange(W)+.5)/W*P; X_,Z_=np.meshgrid(x,zc); y=height(X_,Z_); e=1.5; sx=(height(X_+e,Z_)-height(X_-e,Z_))/(2*e); sz=(height(X_,Z_+e)-height(X_,Z_-e))/(2*e); st=np.hypot(sx,sz)

def cloud(seed,lo,hi,b=1.0):      # uneven like clouds, wave lengths lo..hi metres, the same again after 960 m
    k=2; n0,n1_=int(P*k),1280*k; q=np.fft.fft2(np.random.default_rng(seed).normal(size=(n1_,n0)).astype(np.float32)); fr=np.hypot(np.fft.fftfreq(n1_,1/k)[:,None],np.fft.fftfreq(n0,1/k)[None]); q*=((fr>1/hi)&(fr<1/lo))/np.maximum(fr,1e-6)**b; q=np.real(np.fft.ifft2(q)).astype(np.float32); q/=q.std(); return lambda x,z: nd.map_coordinates(q,[np.mod(z*k,n1_),np.mod(x*k,n0)],order=1,mode='wrap')
c1,c2,c3,c4=cloud(41,40,260,1.4),cloud(42,9,90,1.3),cloud(43,2.5,22,1.1),cloud(44,1,6,.8);
hid=lambda a,b,src: (lambda j0,j1,js: L.__setitem__(slice(min(j0,j1),max(j0,j1)+1),L[js:js+1]))(*[int((1-(np.interp(q,RC,np.linspace(0,.5,len(RC))) if q>0 else .985+.015*np.interp(q,LC[::-1],np.linspace(0,1,len(LC)))))*H-.5) for q in(a,b,src)])
hid(5.9,12.7,13.3)      # under the road and beside a narrower one: lit as the open shoulder
j=np.arange(int((1-.985)*H)+1); L[j]=np.array([.97,.94,.87])*np.where((zc[j]<-12.2)&(zc[j]>-13.4),.72,1)[:,None,None] if 0 else L[j]; L[:int((1-.985)*H)+1]=np.maximum(L[:int((1-.985)*H)+1],np.array([.62,.61,.58])); L[31:36]=L[30]; L[36:46]=L[47]
n=c1(X_,Z_)*.5+c2(X_,Z_)*.42+c3(X_,Z_)*.30+c4(X_,Z_)*.16; m=np.clip(c2(X_+31,Z_*1.1)*.5+c3(X_+7,Z_)*.35+c4(X_,Z_+3)*.2+.5,0,1)[...,None]
gold=np.array([.40,.315,.175]); pale=np.array([.47,.385,.245]); green=np.array([.30,.275,.135]); dirt=np.array([.43,.335,.225]); grey=np.array([.36,.335,.30])
c=gold*(1-m)+pale*m; k=np.clip((n-.35)/.55,0,1)[...,None]*.60; c=c*(1-k)+green*k; k=np.clip((-n-.45)/.5,0,1)[...,None]*.85+np.clip((st-.34)/.30,0,1)[...,None]*.7; k=np.clip(k,0,.95); c=c*(1-k)+dirt*k
o=np.where(Z_>0,Z_-15,-31.8-Z_); shoulder=np.clip(1-(o+c2(X_,Z_)*.5-1.0)/2.2,0,1); inn=(o<0); k=np.where(inn,1,shoulder*.9)[...,None]; c=c*(1-k)+grey*(.93+.1*c3(X_,Z_)[...,None]*.6)*k; c*=(1+.10*c4(X_,Z_)[...,None]*.6)
im=np.clip(enc(c*L*1.0),0,1); Image.fromarray((im*255+.5).astype(np.uint8)).save(GAME+'/land.webp',quality=92,method=4); print('land',im.mean((0,1)))
Lopen=np.array([1.01,.98,.91]); s=Image.fromarray((np.clip(c*L*1.2,0,1)**(1/2.2)*255).astype(np.uint8)).resize((1600,800)); s.save(OUT+'/_land.jpg')
# the shade that falls on the test road (the palms'): how much of the open light is left; columns along the road
R=f('road_l'); R=nd.gaussian_filter(R,(.9,.9,0),mode=('nearest','wrap','nearest')); q=np.clip(R/Lopen,0,1.0); q=np.where(q>.93,1,q/.93); Image.fromarray((q*255+.5).astype(np.uint8)).save(GAME+'/shade.webp',quality=92,method=4)
# ------------------------------------------------ meshes, cut into stretches
def cut(mats,name,far,span,kind):
    V=[];F=[];C=[];U=[];n0=0
    for i,m in enumerate(mats):
        if m+'_V' not in Z.files: continue
        b=m.split(':')[0]; col=Z[m+'_C']*(AL[b] if b in AL else 1); rgb=enc(srgb2l(Z[m+'_C'])*VL[m] if b not in('front','signs','road') else np.clip(Z[m+'_C'],0,1)*VL[m]); V.append(Z[m+'_V']); F.append(Z[m+'_F']+n0); U.append(Z[m+'_UV']*UVS.get(b,1.0)); C.append(np.concatenate([rgb,np.full((len(rgb),1),KIND.get(b,0)/255.)],1)); n0+=len(V[-1])
    V,F,C,U=[np.concatenate(q) for q in(V,F,C,U)]; cx=V[F].mean(1)[:,0]
    for k in range(int(P/span)):
        f_=F[(cx>=k*span)&(cx<(k+1)*span)] if k<int(P/span)-1 else F[cx>=k*span]
        if k==0: f_=F[cx<span]
        if not len(f_): continue
        u,inv=np.unique(f_.ravel(),return_inverse=True); nm=f'{name}{k}'; put(nm+'_v',V[u].astype(np.float32)); put(nm+'_u',U[u].astype(np.float32)); put(nm+'_c',(np.clip(C[u],0,1)*255+.5).astype(np.uint8)); put(nm+'_f',inv.reshape(-1,3)[:,::-1].astype(np.int32)); J[kind].append(dict(n=nm,far=far,tris=len(f_)))
AL={}; srgb2l=lambda c: np.clip(c,0,1)**1.9*.92; KIND=dict(concrete=0,steel=60,paint=60,corr=120,wood=60,wire=180); UVS=dict(concrete=1/2.6,steel=1/1.6,paint=1/2.2,corr=1/1.9,wood=1/1.0,wire=1.0)
cut(['concrete','steel','paint','corr','wire'],'far',0,240,'prop'); cut(['concrete:m','steel:m'],'mid',620,240,'prop'); cut(['steel:n','wood:n','wire:n'],'near',210,120,'prop'); cut(['front'],'front',0,960,'front'); cut(['signs'],'signs',700,960,'signs'); cut(['road'],'road',0,240,'road')
# the land: its own two sheets of places: uv = the picture, colour red = how stony
V,F,U=Z['land_V'],Z['land_F'],Z['land_UV']; o=np.where(V[:,2]>0,V[:,2]-15,-31.8-V[:,2]); st=np.clip(1-(o-1)/3,0,1); st=np.where(o<0,1,st); cx=V[F].mean(1)[:,0]; cz=np.abs(V[F].mean(1)[:,2])
for k in range(4):
    for r,(a,b) in enumerate(((0,75),(75,1e9))):
        f_=F[(cx>=k*240)&(cx<(k+1)*240)&(cz>=a)&(cz<b)]; u,inv=np.unique(f_.ravel(),return_inverse=True); nm=f'land{k}_{r}'; put(nm+'_v',V[u].astype(np.float32)); put(nm+'_u',np.stack([U[u,0],1-U[u,1]],1).astype(np.float32)); put(nm+'_c',(np.stack([st[u],0*st[u],0*st[u],0*st[u]+1],1)*255+.5).astype(np.uint8)); put(nm+'_f',inv.reshape(-1,3)[:,::-1].astype(np.int32)); J['land'].append(dict(n=nm,far=0,tris=len(f_)))
# ------------------------------------------------ plants
M=np.load(OUT+'/models.npz'); use=dict(shrub0=0,shrub1=0,straw0=1,palm0=2,palm1=2,tree0=3,tree1=3)
for nm in sorted({k.split('|')[0] for k in M.files}):
    v_,f_,l_,u_=M[nm+'|V'],M[nm+'|F'],M[nm+'|L'],M[nm+'|U']; put('m_'+nm+'_v',v_.astype(np.float32)); put('m_'+nm+'_u',u_.astype(np.float32)); put('m_'+nm+'_c',(np.concatenate([enc(l_),np.ones((len(l_),1))],1)*255+.5).astype(np.uint8)); put('m_'+nm+'_f',f_[:,::-1].astype(np.int32)); J['models'].append(dict(n=nm,tris=len(f_)))
# ten metres of the wall on the left and of the rail on the right of a test road; their light: the sun, the sky, and what the road throws back
from kit import Kit
TO=np.array([-.489,.682,.543]); TO/=np.linalg.norm(TO); SC=np.array([.74,.68,.57]); KC=np.array([.27,.30,.34])
def seg(nm,parts):
    V=[];F=[];C=[];U=[];n0=0
    for mat,q in parts.items():
        n_=q['N']; y_=q['V'][:,1:2]; al=srgb2l(q['C']); occ=np.clip(.55+.9*y_,.55,1); L_=SC*(np.maximum(n_@TO,0)/TO[1])[:,None]+KC*(.55+.45*n_[:,1:2])*occ+np.array([.36,.33,.29])*(.5-.5*n_[:,1:2])*.8
        if mat=='steel': L_=L_*1.15+np.array([.17,.165,.16])      # zinc shows the bright road and the sky
        if mat=='concrete': al=al*np.clip(.72+.9*y_,.72,1)      # splashed at the foot
        V.append(q['V']); F.append(q['F']+n0); U.append(q['UV']*UVS[mat]); C.append(np.concatenate([enc(al*L_),np.full((len(al),1),KIND[mat]/255.)],1)); n0+=len(q['V'])
    V,F,C,U=[np.concatenate(q) for q in(V,F,C,U)]; put('m_'+nm+'_v',V.astype(np.float32)); put('m_'+nm+'_u',U.astype(np.float32)); put('m_'+nm+'_c',(C*255+.5).astype(np.uint8)); put('m_'+nm+'_f',F[:,::-1].astype(np.int32)); J['models'].append(dict(n=nm,tris=len(F)))
NJ=[(-.30,0),(-.30,.08),(-.16,.28),(-.10,.82),(.10,.82),(.16,.28),(.30,.08),(.30,0)]; WB=[(-.02,.42),(.05,.47),(.05,.54),(-.02,.59),(.05,.64),(.05,.71),(-.02,.76)]
k=Kit(); k.sweep('concrete',NJ,-4.985,4.985,2.5,0,0,(.92,.90,.86))
for x_ in(-4.985,4.985):
    e=1 if x_>0 else -1; pts=np.array([(x_,b,a) for a,b in NJ]); f_=[(0,i,i+1) for i in range(1,7)]; f_=f_ if e<0 else [(a,c,b) for a,b,c in f_]; k.add('concrete',pts,f_,np.tile([e,0,0],(8,1)),pts[:,[2,1]],(.80,.78,.74))
for x_ in(-2.5,2.5): k.box('concrete',(x_,.06,.302),(.32,.10,.01),C=(.12,.12,.12),skip='bk')
seg('wall',k.out()); k=Kit(); k.sweep('steel',WB,-5.0,5.0,5,0,0,(.80,.82,.84),mirror=-1); k.sweep('steel',WB[::-1],-5.0,5.0,5,.004,0,(.62,.64,.66),mirror=-1)
for x_ in(-4,-2,0,2,4): k.box('steel',(x_,.36,.10),(.09,.80,.14),C=(.66,.67,.68),skip='b'); k.box('steel',(x_,.59,-.045),(.05,.05,.03),C=(.5,.5,.5))
seg('rail',k.out())
Q=np.load(OUT+'/plants.npz'); rs=np.random.default_rng(4); T={k:[] for k in use}; byk={}
for n_,k in use.items(): byk.setdefault(k,[]).append(n_)
def light_at(x,z):
    vv=np.where(z>0,np.interp(z,RC,np.linspace(0,.5,len(RC))),np.where(z<-31.4,.5+.48*np.interp(z,LO[::-1],np.linspace(0,1,len(LO))),.99)); j=np.clip(((1-vv)*H).astype(int),0,H-1); i=(x/P*W).astype(int)%W; return Lb[j,i]
Lb=nd.gaussian_filter(L,(9,9,0),mode=('nearest','wrap','nearest'))/Lopen
la=light_at(Q['x'],Q['z']).mean(-1)
for i in range(len(Q['x'])):
    k=int(Q['kind'][i]); n_=byk[k][i%len(byk[k])]; a=rs.uniform(-.6,.6) if k in(0,3) else (rs.uniform(-.35,.35) if k==2 else rs.uniform(0,6.28)); s=float(Q['size'][i]); tint=np.clip(la[i]*1.04,.35,1.05)*rs.uniform(.86,1.08)*np.array([1,1,1.])*(1+rs.normal(size=3)*.04); T[n_].append([Q['x'][i],Q['y'][i],Q['z'][i],a,s*rs.uniform(.92,1.08),s*rs.uniform(.88,1.12),*tint])
for n_,r in T.items(): put('i_'+n_,np.array(r,np.float32)); J['plants'].append(dict(n=n_,count=len(r)))
json.dump(J,open(OUT+'/pack/pack.json','w')); print({k:(len(q),sum(e.get('tris',0) for e in q)) for k,q in J.items()})
a=np.asarray(Image.open(OUT+'/road.webp').convert('RGB')).astype(np.float32); Image.fromarray((a*np.array([.60,.625,.66],np.float32)**(1/2.2)+.5).astype(np.uint8)).save(GAME+'/road.webp',quality=90,method=4)      # the concrete a shade darker than first drawn
for n_ in('grit','detail','grass','front','signs','leaves','sky'): os.system(f'cp {OUT}/{n_}.webp {GAME}/{n_}.webp')
