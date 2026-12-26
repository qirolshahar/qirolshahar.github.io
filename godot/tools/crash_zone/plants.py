# plants.py TWIGS OUT : shrubs, dry grass, palms and trees of the crash zone, with their own light worked out; and the sheet of their leaves
import sys,os,numpy as np
sys.path.insert(0,os.path.dirname(__file__))
from PIL import Image,ImageDraw,ImageFilter
from scipy import ndimage as nd
TW,OUT=sys.argv[1:3]; SUN=np.array([-.489,.682,.543]); SC=np.array([.74,.68,.57])/.682; KC=np.array([.27,.30,.34]); C=512
im=Image.open(TW); A=np.zeros((2*C,4*C,4),np.uint8)
def put(r,c,q): A[r*C:r*C+C,c*C:c*C+C]=q
for (r,c),(row,v) in {(0,0):(1,0),(0,1):(1,2),(0,2):(4,1),(0,3):(5,0),(1,2):(0,2),(1,3):(1,3)}.items(): put(r,c,np.asarray(im.crop((v*1024,row*1024,v*1024+1024,row*1024+1024)).resize((C,C),Image.LANCZOS)))
for v in(0,1):      # tufts of straw, drawn blade by blade
    R=np.random.default_rng(v+3); t=Image.new('RGBA',(1024,1024),(150,122,72,0)); d=ImageDraw.Draw(t)
    for i in range(330):
        x0=512+R.normal(0,95); a=R.normal(0,.42)+(x0-512)/700; L=R.uniform(330,960); b=R.normal(0,.5); w=R.uniform(3,8); g=np.linspace(0,1,12); px=x0+np.sin(a+b*g)*L*g; py=1022-np.cos(a+b*g*.8)*L*g; k=R.uniform(.55,1.12); col=tuple(int(c*k) for c in((206,172,106) if R.random()<.8 else (150,146,84)))
        for j in range(11): d.line([(px[j],py[j]),(px[j+1],py[j+1])],fill=col+(255,),width=max(1,int(w*(1-g[j]*.8))))
        if R.random()<.35: d.ellipse([px[-1]-7,py[-1]-20,px[-1]+7,py[-1]+16],fill=tuple(int(c*.92) for c in col)+(255,))
    put(1,v,np.asarray(t.resize((C,C),Image.LANCZOS)))
q=A.astype(np.float32); m=q[...,3]>110; ij=nd.distance_transform_edt(~m,return_distances=False,return_indices=True); q[...,:3]=q[ij[0],ij[1],:3]; g=q[...,:3]/255; 
# the shrubs of a dry country are greyer and lighter than the plane trees of a watered street
lum=g@np.array([.3,.59,.11]); g[:C]=np.clip((lum[:C,:,None]*.35+g[:C]*.65)*np.array([1.42,1.30,1.02]),0,1); g[C:,2*C:]=np.clip((lum[C:,2*C:,None]*.3+g[C:,2*C:]*.7)*np.array([1.32,1.24,1.0]),0,1); q[...,:3]=g*255
Image.fromarray(np.clip(q+.5,0,255).astype(np.uint8)).save(OUT+'/leaves.webp',quality=90,exact=True,method=4)
M={}
def cards(name,seed,n,shape,cell,size,trunk=0.0):
    """n leaf cards standing out of a rounded body; shape = half axes; light by how far out they stand and towards the sun"""
    R=np.random.default_rng(seed); V=[];U=[];L=[];F=[]; h=np.array(shape,float); top=trunk+2*h[1]*.92
    for i in range(n):
        while 1:
            p=R.normal(size=3); p/=np.linalg.norm(p); 
            if p[1]>-.62: break
        r=R.uniform(.45,1)**.6; c=p*h*r*.82+[0,trunk+h[1]*.86,0]; nn=p*.75+R.normal(size=3)*.45; nn/=np.linalg.norm(nn); a=np.cross(nn,[0,1,0]); a/=max(np.linalg.norm(a),1e-6); b=np.cross(a,nn); t=R.uniform(-.7,.7); a,b=a*np.cos(t)+b*np.sin(t),b*np.cos(t)-a*np.sin(t); s=size*R.uniform(.8,1.25)*h.mean(); k=cell[R.integers(len(cell))]; fl=R.random()<.5; m=len(V)
        for u,v in((0,0),(1,0),(1,1),(0,1)):
            q=c+a*(u-.5)*s*2+b*(v-.5)*s*2; q[1]=max(q[1],.02*trunk); d=(q-[0,trunk+h[1]*.8,0])/h; o=np.clip(np.linalg.norm(d),0,1.25); sun=np.clip(d@SUN*.62+.52,0,1.1)*np.clip(o*1.15-.12,0,1); sky=np.clip(.22+.50*o+.30*d[1],.12,1); V.append(q); U.append(((k[1]+(1-u if fl else u)*.992+.004)/4,(k[0]+1-v*.992-.004)/2)); L.append(SC*sun*.62+KC*sky*1.0+.02)
        F+=[(m,m+1,m+2),(m,m+2,m+3)]
    M[name]=[np.array(V),np.array(F),np.array(U),np.array(L)]
for v in range(3): cards(f'shrub{v}',v,30,(.62,.50,.58),[(0,0),(0,1),(1,3)],.46); cards(f'shrub{v}_far',v+40,9,(.58,.46,.55),[(0,0),(0,1)],.72)
for v in range(2): cards(f'tree{v}',v+9,64,(2.3,2.7,2.2),[(0,2),(1,2),(1,3)],.42,2.0); cards(f'tree{v}_far',v+49,14,(2.1,2.5,2.0),[(0,2),(1,2)],.66,2.0)
for v in range(2):      # straw: three or four crossed cards that stand on the ground
    V=[];U=[];L=[];F=[]; R=np.random.default_rng(v+70)
    for i in range(4):
        t=i*np.pi/4+R.uniform(-.2,.2); d=np.array([np.cos(t),0,np.sin(t)]); w,h=.62,.78*R.uniform(.85,1.1); o=np.array([R.normal(0,.07),-.05,R.normal(0,.07)]); m=len(V); k=R.integers(2)
        for u,y in((-1,0),(1,0),(1,1),(-1,1)): V.append(o+d*u*w+[R.normal(0,.03)*y,y*h,R.normal(0,.05)*y]); U.append(((k+(u*.49+.5))/4,1-(y*.985+.005)/2)); L.append(SC*(.18+.58*y)+KC*(.42+.5*y))
        F+=[(m,m+1,m+2),(m,m+2,m+3)]
    M[f'straw{v}']=[np.array(V),np.array(F),np.array(U),np.array(L)]
def palm(v,far=False):      # leaves cut out leaflet by leaflet: no picture, colour in the corners
    R=np.random.default_rng(v+90); V=[];F=[];L=[]; H=10.5; bend=R.uniform(-.7,.7,2)*np.array([1,.6]); n=6 if far else 9; T=np.linspace(0,1,8 if far else 15)
    for j,t in enumerate(T):
        c=np.array([bend[0]*t**2,H*t,bend[1]*t**2]); r=.235-.075*t+(.10*np.exp(-t*14))+(.012 if j%2 else 0)
        for i in range(n): a=2*np.pi*i/n; nn=np.array([np.cos(a),0,np.sin(a)]); V.append(c+nn*r); k=max(nn@SUN,0)*(1 if t<.93 else .35); L.append((SC*k*.95+KC*(.62+.2*t))*np.array([.33,.265,.195])*(.86+.22*(j%2))*R.uniform(.92,1.08))
    for j in range(len(T)-1):
        for i in range(n): a,b,c,d=j*n+i,j*n+(i+1)%n,(j+1)*n+(i+1)%n,(j+1)*n+i; F+=[(a,b,c),(a,c,d)]
    top=np.array([bend[0],H,bend[1]]); NF=(18 if far else 34)
    for f in range(NF):
        el=1.25-2.05*(f/NF)**.9+R.normal(0,.08); az=f*2.39996+R.normal(0,.1); Ln=R.uniform(2.5,3.2)*(1 if el>-.3 else .8); dr=np.array([np.cos(az),0,np.sin(az)]); s=np.linspace(0,1,(6 if far else 15)); an=el-s*(1.05+.35*(el<.5)); step=Ln/(len(s)-1); P=np.concatenate([[[0,0,0]],np.cumsum((dr*np.cos(an)[:,None]+np.array([0,1,0])*np.sin(an)[:,None])*step,0)[:-1]])+top; side=np.cross(dr,[0,1,0]); dead=el<-.38; g0=np.array([.20,.165,.085]) if dead else np.array([.105,.150,.046])*R.uniform(.85,1.25)
        for i in range(len(s)):
            wd=np.sin(np.pi*min(s[i]*.93+.09,1))**.7*.62*(1.0 if not dead else .7); tg=P[min(i+1,len(s)-1)]-P[max(i-1,0)]; tg/=np.linalg.norm(tg); up=np.cross(side,tg); lit=np.clip(abs(up@SUN)*.8+.18,0,1)*(1 if el>-.1 else .55); k0=SC*lit*.80+KC*np.clip(.55+.4*np.sin(an[i]),.2,1); lw=step*(.62 if not far else 1.0)
            for sg in(-1,1): m=len(V); tip=P[i]+side*sg*wd+tg*wd*.75-np.array([0,.16*wd+.12*wd*(1-abs(up[1])),0]); V+=[P[i]-tg*lw*.5,P[i]+tg*lw*.5,tip]; L+=[k0*g0*.72,k0*g0*.80,k0*g0*1.28]; F.append((m,m+1,m+2))
    M[f'palm{v}'+('_far' if far else '')]=[np.array(V),np.array(F),np.zeros((len(V),2)),np.array(L)]
for v in range(2): palm(v); palm(v,True)
np.savez(OUT+'/models.npz',**{f'{k}|{j}':a for k,q in M.items() for j,a in zip('VFUL',q)}); print({k:len(q[1]) for k,q in M.items()})
s=Image.new('RGB',(4*C,2*C),(120,150,190)); s.paste(Image.open(OUT+'/leaves.webp').convert('RGB'),mask=Image.open(OUT+'/leaves.webp').getchannel('A')); s.resize((1024,512)).save(OUT+'/_leaves.jpg')
