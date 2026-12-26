# skin.py DL OUT : what the zone's surfaces look like close to: detail.webp (R concrete, G painted metal, B corrugated sheet), grass.webp, front.webp, signs.webp
import sys,numpy as np
from PIL import Image,ImageDraw,ImageFont
from scipy import ndimage as nd
DL,OUT=sys.argv[1:3]
def lum(n,s=1024): a=np.asarray(Image.open(f'{DL}/{n}').convert('L').resize((s,s),Image.LANCZOS)).astype(np.float32)/255; return a/nd.gaussian_filter(a,s*.12,mode='wrap')
def b8(a): return Image.fromarray(np.clip(a*255+.5,0,255).astype(np.uint8))
co=lum('concrete_floor_02_c.jpg'); me=lum('green_metal_rust_c.jpg'); cr=lum('corrugated_iron_c.jpg'); b8(np.stack([np.clip(a*.5,0,1) for a in(co*.75+.25,me*.55+.45,cr)],-1)).save(OUT+'/detail.webp',quality=90,method=4)
g=np.asarray(Image.open(f'{DL}/withered_grass_c.jpg').convert('RGB').resize((1024,1024),Image.LANCZOS)).astype(np.float32)/255; g=g/nd.gaussian_filter(g,(160,160,0),mode='wrap').mean(-1,keepdims=True); gr=lum('gravel_ground_01_c.jpg'); v=g@np.array([.3,.59,.11],np.float32); b8(np.stack([v*.5,gr*.5,(g[...,0]-g[...,2])*.5+.35],-1)).save(OUT+'/grass.webp',quality=90,method=4)
# eight by eight windows; no two quite alike
R=np.random.default_rng(5); C=96; F=np.ones((8*C,8*C,3),np.float32)*np.array([.80,.78,.74]); F*=1+.05*nd.gaussian_filter(R.normal(size=(8*C,8*C)),9,mode='wrap')[...,None]*9
for r in range(8):
    F[r*C:r*C+5]*=.80; F[r*C+5:r*C+8]*=1.08
    for c in range(8):
        w,h=(54,56) if (c%4!=2) else (74,62); x0,y0=c*C+(C-w)//2,r*C+18; F[y0-4:y0+h+5,x0-4:x0+w+4]*=1.12; yb=min(y0+h+30,8*C); F[y0+h+5:yb,x0:x0+w]*=(1-.10*np.linspace(1,0,25))[:yb-y0-h-5,None,None]
        k=R.random(); sky=np.linspace(.36,.13,h)[:,None,None]*np.array([.80,.95,1.12]); q=np.broadcast_to(sky,(h,w,3)).copy()*R.uniform(.55,1.15)
        if k<.35: q[:int(h*R.uniform(.3,.9))]=np.array([.62,.58,.50])*R.uniform(.55,.95)*(1+.07*np.sin(np.arange(w)*.9))[None,:,None]
        elif k<.5: q*=.45
        q[:4]*=.45; F[y0:y0+h,x0:x0+w]=q; F[y0:y0+h,x0+w//2-2:x0+w//2+2]=.74; F[y0+h//3:y0+h//3+3,x0:x0+w]=.70
        if R.random()<.22: yb=min(y0+h+22,8*C); F[y0+h+6:yb,x0+w-26:x0+w-2]=np.array([.82,.82,.80])*np.linspace(1,.75,16)[:yb-y0-h-6,None,None]
b8(np.clip(F,0,1)).save(OUT+'/front.webp',quality=90,method=4)
# signs: green boards of the motorway and a yellow one
W,H=1024,256; s=Image.new('RGB',(W,H*4)); d=ImageDraw.Draw(s); fn=lambda z: ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',z)
def sign(i,bg,fg,rows,arrow=None):
    y=i*H; d.rectangle([0,y,W,y+H],fill=bg); d.rounded_rectangle([12,y+12,W-13,y+H-13],22,outline=fg,width=7)
    for k,(a,b) in enumerate(rows): t=y+34+k*98; d.text((60,t),a,font=fn(74),fill=fg); L=d.textlength(b,font=fn(74)); d.text((W-60-L,t),b,font=fn(74),fill=fg)
sign(0,(10,84,58),(240,242,238),[('SAMARQAND','6 km'),('Registon','8 km')]); sign(1,(10,84,58),(240,242,238),[('SINOV YOʻLI','1 km'),('Avtopoligon','')]); sign(2,(20,72,140),(240,242,238),[('TOʻLOV JOYI','500 m'),('Tezlikni oʻlchang','')]); sign(3,(236,176,28),(24,24,24),[('  XAVFLI SINOV',''),('  Toʻxtash yoʻq','')])
a=np.asarray(s).astype(np.float32)/255; a*=1+.05*nd.gaussian_filter(np.random.default_rng(1).normal(size=a.shape[:2]),12)[...,None]*10; b8(np.clip(a,0,1)).save(OUT+'/signs.webp',quality=92,method=4)
s2=Image.new('RGB',(1600,520)); [s2.paste(Image.open(f'{OUT}/{n}.webp').convert('RGB').resize((400,400)),(i*400,0)) for i,n in enumerate(('detail','grass','front','signs'))]; s2.save(OUT+'/_skin.jpg')
