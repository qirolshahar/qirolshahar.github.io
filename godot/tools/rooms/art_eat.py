# Menus, Uzbek porcelain, ikat, tiles and plov for the cafe and the restaurant (python3 art_eat.py OUTDIR)
import sys,math,random
import numpy as np
from PIL import Image,ImageDraw,ImageFilter
O=sys.argv[1]+'/'; import os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import importlib.util
src=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'art_shop.py')).read().split('P=[(')[0]; exec(src)
def chalk(w,h,rows,f,bg=(24,27,26)):
    Z=2; im=Image.new('RGB',(w*Z,h*Z),bg); d=ImageDraw.Draw(im); r=random.Random(4)
    for _ in range(500): x,y=r.randrange(w*Z),r.randrange(h*Z); q=r.randrange(4,10); d.line((x,y,x+r.randrange(-80,80),y+r.randrange(-14,14)),fill=(bg[0]+q,bg[1]+q,bg[2]+q),width=r.randrange(3,16))
    im=im.filter(ImageFilter.GaussianBlur(7)); d=ImageDraw.Draw(im); y=.09*h*Z
    for t,p,s,c in rows:
        q=fnt(SC if s>1 else M_,h*Z*.075*s); 
        if p is None: d.text((w*Z/2,y),t,font=q,fill=hx(c),anchor='mm')
        else: d.text((w*Z*.08,y),t,font=q,fill=hx(c),anchor='lm'); d.text((w*Z*.92,y),p,font=q,fill=hx('f2c879'),anchor='rm'); a=d.textbbox((w*Z*.08,y),t,font=q,anchor='lm')[2]+12; e=d.textbbox((w*Z*.92,y),p,font=q,anchor='rm')[0]-12; [d.ellipse((x,y+h*Z*.02,x+3,y+h*Z*.02+3),fill=(120,120,112)) for x in range(int(a),int(e),13)]
        y+=h*Z*.098*max(1,s*.95)
    im.resize((w,h),Image.LANCZOS).save(O+f)
chalk(512,512,[('Qahva',None,1.7,'f4efe2'),('Espresso','$2',.85,'e8e4da'),('Kapuchino','$3',.85,'e8e4da'),('Latte','$3',.85,'e8e4da'),('Flet uayt','$4',.85,'e8e4da'),('Koʻk choy','$2',.85,'e8e4da'),('Limonli choy','$2',.85,'e8e4da')],'menu_c1.png')
chalk(512,512,[('Shirinlik',None,1.7,'f4efe2'),('Kruassan','$3',.85,'e8e4da'),('Sabzili tort','$5',.85,'e8e4da'),('Shokoladli tort','$5',.85,'e8e4da'),('Somsa','$4',.85,'e8e4da'),('Qahva va somsa','$15',.9,'ffd98a')],'menu_c2.png')
chalk(512,512,[('Taomlar',None,1.7,'f7e6c0'),('Samarqand oshi','$12',.85,'efe6d4'),('Shashlik','$15',.85,'efe6d4'),('Lagʻmon','$10',.85,'efe6d4'),('Shoʻrva','$8',.85,'efe6d4'),('Manti','$9',.85,'efe6d4'),('Osh va choy','$40',.9,'ffd98a')],'menu_r.png',(44,24,14))
# the cotton-flower porcelain: blue, white and gold
def paxta(n):
    im=Image.new('RGB',(n,n),(250,250,247)); d=ImageDraw.Draw(im); c=n/2; bl=(18,44,120)
    d.ellipse((2,2,n-3,n-3),fill=(16,36,104)); d.ellipse((n*.02,n*.02,n*.98,n*.98),outline=(206,164,74),width=int(n*.012)); d.ellipse((n*.20,n*.20,n*.80,n*.80),fill=(250,250,247)); d.ellipse((n*.20,n*.20,n*.80,n*.80),outline=(206,164,74),width=int(n*.01))
    for i in range(8):
        a=i*math.pi/4; x,y=c+math.cos(a)*n*.395,c+math.sin(a)*n*.395
        for q in(-.62,0,.62): b=a+q; X,Y=x+math.cos(b)*n*.036,y+math.sin(b)*n*.036; r=n*.032; d.ellipse((X-r,Y-r,X+r,Y+r),fill=(250,250,248))
        X,Y=x-math.cos(a)*n*.03,y-math.sin(a)*n*.03; r=n*.022; d.ellipse((X-r,Y-r,X+r,Y+r),fill=(206,164,74))
        b=a+math.pi/8; X,Y=c+math.cos(b)*n*.42,c+math.sin(b)*n*.42; r=n*.012; d.ellipse((X-r,Y-r,X+r,Y+r),fill=(206,164,74))
    for i in range(6): a=i*math.pi/3; X,Y=c+math.cos(a)*n*.045,c+math.sin(a)*n*.045; r=n*.032; d.ellipse((X-r,Y-r,X+r,Y+r),fill=bl)
    r=n*.022; d.ellipse((c-r,c-r,c+r,c+r),fill=(206,164,74)); return im
paxta(1024).resize((512,512),Image.LANCZOS).save(O+'paxta.png')
im=Image.new('RGB',(2048,512),(16,36,104)); d=ImageDraw.Draw(im); d.rectangle((0,0,2048,26),fill=(206,164,74)); d.rectangle((0,484,2048,512),fill=(206,164,74))
for i in range(8):
    x,y=i*256+128,256
    for q in range(5): a=-math.pi/2+(q-2)*.75; X,Y=x+math.cos(a)*62,y+math.sin(a)*62; d.ellipse((X-46,Y-46,X+46,Y+46),fill=(250,250,248))
    d.polygon([(x-60,y+40),(x+60,y+40),(x,y+130)],fill=(206,164,74)); d.ellipse((x+116,y-14,x+144,y+14),fill=(206,164,74))
im.resize((512,128),Image.LANCZOS).save(O+'paxta_b.png')
# plov from above
n=512; r=random.Random(9); im=Image.new('RGB',(n*2,n*2),(196,132,52)); d=ImageDraw.Draw(im)
for i in range(9000):
    x,y,a=r.uniform(0,n*2),r.uniform(0,n*2),r.uniform(0,3.14); l=r.uniform(7,11); k=r.uniform(.72,1.1); c=(236,186,96) if r.random()<.8 else (214,150,64); d.line((x-l*math.cos(a),y-l*math.sin(a),x+l*math.cos(a),y+l*math.sin(a)),fill=tuple(int(min(255,q*k)) for q in c),width=6)
for i in range(260): x,y,a=r.gauss(n,n*.42),r.gauss(n,n*.42),r.uniform(0,3.14); l=r.uniform(20,44); d.line((x-l*math.cos(a),y-l*math.sin(a),x+l*math.cos(a),y+l*math.sin(a)),fill=(int(r.uniform(214,240)),int(r.uniform(96,128)),14),width=11)
for i in range(34): x,y,q=r.gauss(n,n*.22),r.gauss(n,n*.22),r.uniform(26,50); k=r.uniform(.8,1.2); d.polygon([(x+q*math.cos(t)*r.uniform(.8,1.1),y+q*math.sin(t)*r.uniform(.7,1)) for t in np.linspace(0,6.28,8)[:-1]],fill=(int(112*k),int(58*k),int(28*k))); d.line((x-q*.5,y-q*.3,x+q*.4,y-q*.35),fill=(int(170*k),int(98*k),int(52*k)),width=7)
for i in range(60): x,y=r.gauss(n,n*.38),r.gauss(n,n*.38); d.ellipse((x-11,y-9,x+11,y+9),fill=(222,186,110) if i%3 else (70,20,16))
im.resize((n,n),Image.LANCZOS).save(O+'plov.png')
# ikat: stripes of soft-edged diamonds, one repeat
def ikat(a,b,c,e,f):
    W=H=512; y,x=np.mgrid[0:H,0:W]; R=np.random.RandomState(2); jit=np.repeat(R.normal(0,9,W//2),2)[None,:]; yy=(y+jit)%256-128; xx=np.abs((x%128)-64); m=np.abs(yy)/128+xx/64.; col=np.zeros((H,W,3)); pal=[hx(q) for q in(a,b,c,e)]; col[:]=pal[0]
    for lim,k in((1.02,1),(.80,2),(.56,3),(.30,0)): col[m<lim]=pal[k]
    col[(x%128)<7]=pal[2]; col*=(.94+.06*R.rand(H,W))[...,None]; Image.fromarray(np.clip(col,0,255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(.8)).save(O+f)
ikat('7a1420','f0e4c8','1d4a7a','e2a030','ikat1.png'); ikat('123c5a','f2e8d0','a8202c','e0b040','ikat2.png')
# glazed tiles with eight-pointed stars, one repeat = 0.6 m
n=1024; im=Image.new('RGB',(n,n),(10,58,120)); d=ImageDraw.Draw(im); s=n//4
def star(cx,cy,r1,r2,k,c,rot=0): d.polygon([(cx+math.cos(rot+i*math.pi/k)*(r1 if i%2==0 else r2),cy+math.sin(rot+i*math.pi/k)*(r1 if i%2==0 else r2)) for i in range(2*k)],fill=c)
for i in range(-1,5):
    for j in range(-1,5):
        cx,cy=i*s+s/2,j*s+s/2; star(cx,cy,s*.60,s*.44,8,(236,238,232)); star(cx,cy,s*.54,s*.395,8,(16,120,150)); star(cx,cy,s*.36,s*.26,8,(236,238,232)); star(cx,cy,s*.31,s*.22,8,(14,48,118)); star(cx,cy,s*.15,s*.08,8,(214,168,66))
for i in range(5):
    for j in range(5): star(i*s,j*s,s*.17,s*.12,4,(214,168,66)); star(i*s,j*s,s*.10,s*.07,4,(14,48,118))
a=np.asarray(im).astype(float); R=np.random.RandomState(1); q=s//2; v=1+R.normal(0,.05,(n//q,n//q)); a*=np.repeat(np.repeat(v,q,0),q,1)[...,None]
for k in range(0,n,q): a[k:k+3]*=.55; a[:,k:k+3]*=.55
Image.fromarray(np.clip(a,0,255).astype(np.uint8)).save(O+'koshin.png')
# painted ceiling panel (red, green, gold on blue), one repeat = 1.2 m
im=Image.new('RGB',(n,n),(24,60,66)); d=ImageDraw.Draw(im); g=(208,160,70)
d.rectangle((0,0,n-1,n-1),outline=(96,48,22),width=44); d.rectangle((44,44,n-45,n-45),outline=g,width=10); d.rectangle((70,70,n-71,n-71),outline=(150,34,28),width=26)
c=n/2
for k,(r1,r2,cc) in enumerate(((.40,.30,(150,34,28)),(.37,.275,g),(.35,.26,(18,44,96)),(.24,.17,g),(.22,.155,(150,34,28)),(.11,.06,(240,226,190)))): star(c,c,r1*n,r2*n,8 if k<3 else 8,cc,k*.0)
for i in range(16): a=i*math.pi/8; x,y=c+math.cos(a)*n*.285,c+math.sin(a)*n*.285; d.ellipse((x-17,y-17,x+17,y+17),fill=(240,226,190)); d.ellipse((x-9,y-9,x+9,y+9),fill=(150,34,28))
for sx in(-1,1):
    for sy in(-1,1): x,y=c+sx*n*.33,c+sy*n*.33; star(x,y,n*.085,n*.05,6,g); star(x,y,n*.06,n*.03,6,(240,226,190))
im.resize((512,512),Image.LANCZOS).save(O+'ceil.png')
