# Packets, labels and signs for the shop: our own drawings, invented names (run: python3 art_shop.py OUTDIR)
import sys,random,math
from PIL import Image,ImageDraw,ImageFont,ImageFilter
import subprocess
O=sys.argv[1]+'/'; FN={}
def fnt(n,s):
    if n not in FN: FN[n]=subprocess.run(['fc-match','-f','%{file}',n],capture_output=True,text=True).stdout
    return ImageFont.truetype(FN[n],int(s))
B,M_,SR,SC='Inter:style=Black','Inter:style=Medium','Caladea:style=Bold','FreeSerif:style=BoldItalic'
def hx(h): return tuple(int(h[i:i+2],16) for i in(0,2,4))
def mixc(a,b,t): return tuple(int(a[i]*(1-t)+b[i]*t) for i in range(3))
def grad(w,h,a,b,r=False):
    s=Image.new('L',(1,256)); s.putdata([int(255*(i/255)) for i in range(256)]); m=s.resize((w,h)); return Image.composite(Image.new('RGB',(w,h),b),Image.new('RGB',(w,h),a),m)
def fit(d,t,f,w,h):
    s=h
    while s>6 and d.textbbox((0,0),t,font=fnt(f,s))[2]>w: s*=.94
    return fnt(f,s)
def text(im,xy,t,f,w,h,c,sh=None,anchor='mm',rot=0):
    d=ImageDraw.Draw(im); q=fit(d,t,f,w,h)
    if sh: d.text((xy[0]+max(1,h*.05),xy[1]+max(1,h*.07)),t,font=q,fill=sh,anchor=anchor)
    d.text(xy,t,font=q,fill=c,anchor=anchor)
def shine(im,k=60):
    w,h=im.size; m=Image.new('L',(w,h),0); d=ImageDraw.Draw(m); d.polygon([(w*.05,0),(w*.32,0),(w*.12,h),(-w*.1,h)],fill=k); m=m.filter(ImageFilter.GaussianBlur(w*.03)); im.paste(Image.new('RGB',(w,h),(255,255,255)),(0,0),m)
def ball3(im,x,y,r,c):
    m=Image.new('RGB',(int(2*r),int(2*r))); p=m.load(); n=m.size[0]
    a=Image.new('L',(n,n),0); ImageDraw.Draw(a).ellipse((0,0,n-1,n-1),fill=255)
    for j in range(n):
        for i in range(n):
            u,v=(i-r)/r,(j-r)/r; z=math.sqrt(max(0,1-u*u-v*v)); l=max(0,-.45*u-.6*v+.66*z); s=l**18*.7; p[i,j]=tuple(int(min(255,q*(.35+.8*l)+255*s)) for q in c)
    im.paste(m,(int(x-r),int(y-r)),a)
def motif(im,k,c,rnd):
    w,h=im.size; d=ImageDraw.Draw(im); cx,cy=w*.5,h*.66
    if k=='wheat':
        for q in range(7):
            x=w*(.2+.1*q); lean=(q-3)*.12; 
            for j in range(9): y=h*.92-j*h*.05; xx=x+lean*(h*.92-y); d.ellipse((xx-w*.05,y-h*.028,xx,y+h*.02),fill=c); d.ellipse((xx,y-h*.028,xx+w*.05,y+h*.02),fill=mixc(c,(255,255,255),.25))
    elif k=='balls':
        for q in range(9): ball3(im,w*rnd.uniform(.2,.8),h*rnd.uniform(.56,.86),w*rnd.uniform(.10,.15),c)
    elif k=='milk':
        d.ellipse((w*.12,h*.52,w*.88,h*.98),fill=(250,250,248)); [d.ellipse((cx+math.cos(a)*w*.38-9,cy+h*.09+math.sin(a)*h*.24-9,cx+math.cos(a)*w*.38+9,cy+h*.09+math.sin(a)*h*.24+9),fill=(255,255,255)) for a in [i*.55 for i in range(12)]]; ball3(im,cx,cy+h*.04,w*.12,c)
    elif k=='cup':
        d.ellipse((w*.16,h*.80,w*.84,h*.92),fill=mixc(c,(0,0,0),.35)); d.pieslice((w*.24,h*.46,w*.72,h*.90),0,180,fill=(248,246,240)); d.ellipse((w*.24,h*.62,w*.72,h*.74),fill=(255,255,255)); d.ellipse((w*.28,h*.64,w*.68,h*.72),fill=(112,48,14)); d.arc((w*.66,h*.64,w*.84,h*.80),-90,120,fill=(248,246,240),width=int(w*.03))
        for q in(.4,.5,.6): d.line([(w*(q+.02*math.sin(t*.9)),h*(.60-.012*t)) for t in range(10)],fill=mixc((255,255,255),c,.3),width=2)
    elif k=='chips':
        for q in range(8): x,y,r=w*rnd.uniform(.22,.78),h*rnd.uniform(.55,.88),w*rnd.uniform(.12,.17); d.ellipse((x-r,y-r*.62,x+r,y+r*.62),fill=mixc(c,(120,60,0),.35)); d.ellipse((x-r,y-r*.7,x+r*.96,y+r*.52),fill=c); d.arc((x-r*.7,y-r*.5,x+r*.6,y+r*.3),190,300,fill=mixc(c,(255,255,255),.5),width=2)
    elif k=='swirl':
        for q in range(14): t=q/14; d.arc((cx-w*.4*(1-t),cy-h*.2*(1-t),cx+w*.4*(1-t),cy+h*.2*(1-t)),q*38,q*38+230,fill=mixc(c,(255,255,255),t*.7),width=int(w*.045))
    elif k=='leaf':
        for q in range(9): a=-1.57+(q-4)*.28; x,y=cx+math.cos(a)*w*.34,h*.92+math.sin(a)*h*.36; d.polygon([(cx,h*.92),(x-math.sin(a)*w*.07,(y+h*.92)/2),(x,y),(x+math.sin(a)*w*.07,(y+h*.92)/2)],fill=mixc(c,(255,255,255),.1*(q%3)))
    elif k=='pasta':
        for q in range(26): x=w*(.12+.03*q); d.line([(x,h*.52),(x+w*.05*math.sin(q),h*.96)],fill=mixc(c,(255,255,255),.25*(q%2)),width=int(w*.018))
    elif k=='choc':
        for i in range(4):
            for j in range(3): x,y=w*(.17+.17*i),h*(.56+.12*j); d.rectangle((x,y,x+w*.155,y+h*.11),fill=c); d.rectangle((x+w*.02,y+h*.015,x+w*.135,y+h*.09),fill=mixc(c,(255,220,180),.16)); d.line((x+w*.02,y+h*.015,x+w*.135,y+h*.015),fill=mixc(c,(255,255,255),.4),width=2)
P=[('OLTIN DON','Bugʻdoy uni','e8dcc0','c89a4a','7a1f16','wheat','d9a93c'),('LOLA','Guruch','f3f1ea','cfd8dc','a3182a','balls','efe9da'),('TONG','Sut','eaf4fb','5aa6dc','0d3f7a','milk','d83a3a'),('BAHOR','Koʻk choy','1d5a33','0c2f1b','f2e2a0','leaf','7fb84a'),('SHIRIN','Vafli','f7c9a0','d1582a','5b1608','choc','5a2c12'),('QARSILDOQ','Kartoshka chipsi','f5c400','d92b1c','ffffff','chips','f3c75a'),('MEHR','Makaron','1f4f9c','0b2454','ffd23c','pasta','f0c04a'),('OYDIN','Kir yuvish kukuni','19a0d8','0a4fa0','ffffff','swirl','8fe0ff'),
('NON-BARAKA','Suxari','b9752e','6d3a10','fff1cf','wheat','f0c878'),('SAMO','Pechenye','2c1b4f','6b2f8c','ffd9ef','balls','c98a4a'),('ASL QAHVA','Maydalangan','2a1710','0f0806','e2b26a','cup','8a5a34'),('BOGʻBON','Meva sharbati','f28a1c','c7380e','ffffff','balls','f59a22'),('DASTURXON','Grechka','6e8b3d','3a4f1c','fff3c8','balls','8a5a34'),('NUR','Tuz','f6f7f8','9fb6c6','0c3b66','swirl','6c93ad'),('YULDUZ','Shokolad','7a0f1c','2d050a','f1cf7a','choc','4a2210'),('SOGʻLOM','Suli yormasi','efe3c8','a6c36a','3a5a1a','wheat','caa14e'),
('CHAQQON','Tez ovqat','e23a1f','8d120a','ffe14a','pasta','f3d27a'),('ZILOL','Idish suyuqligi','57c84d','137a3a','ffffff','balls','c8f26a'),('MAZALI','Mayonez','f6f0d8','e8c63a','1d5a9c','milk','e9d36a'),('ARCHA','Quruq mevalar','244a2c','10240f','f1b84a','balls','8d2f22'),('GULSHAN','Sovun','f5b8cf','c25a8c','6d1240','leaf','f7d7e4'),('KUNGABOQAR','Pista','1b1b1d','3b3b40','ffcc1f','leaf','ffcc1f'),('OTA MEROS','Qora choy','8f1d14','3a0805','f4d79a','cup','a8361c'),('YOQIMLI','Bolalar uchun','8fd3f0','f28ab8','ffffff','balls','ffd84a')]
def pack(w,h,p,s):
    n,sub,a,b,c,k,mc=p; r=random.Random(s); im=grad(w,h,hx(a),hx(b)); motif(im,k,hx(mc),r); d=ImageDraw.Draw(im); f=[B,SR,B,SC,B,B][s%6]; dark=sum(hx(c))<330
    if s%3==0: d.rectangle((0,h*.10,w,h*.40),fill=hx(c)); text(im,(w/2,h*.22),n,f,w*.86,h*.15,hx(a) if sum(hx(a))>380 or not dark else (255,255,255)); text(im,(w/2,h*.345),sub,M_,w*.8,h*.06,(255,255,255) if dark else (30,20,20))
    elif s%3==1: d.ellipse((-w*.15,-h*.08,w*1.15,h*.42),fill=mixc(hx(b),(0,0,0),.2)); text(im,(w/2,h*.21),n,f,w*.84,h*.15,hx(c) if not dark else (255,255,255),(0,0,0)); text(im,(w/2,h*.345),sub,M_,w*.7,h*.058,(255,255,255))
    else: text(im,(w/2,h*.20),n,f,w*.88,h*.17,hx(c),(255,255,255) if dark else (0,0,0)); d.rounded_rectangle((w*.2,h*.30,w*.8,h*.39),radius=h*.03,fill=hx(c)); text(im,(w/2,h*.345),sub,M_,w*.54,h*.055,(255,255,255) if dark else (20,15,15))
    text(im,(w*.82,h*.95),r.choice(['400 g','900 g','1 kg','250 g','200 g']),M_,w*.3,h*.05,(255,255,255) if s%2 else (30,30,30)); d.rounded_rectangle((w*.05,h*.90,w*.26,h*.975),radius=4,fill=(255,255,255)); 
    for i in range(14): x=w*(.07+.012*i); d.line((x,h*.91,x,h*.965),fill=(20,20,20),width=1+(i*7%3==0))
    shine(im,40); return im
Z=2; w,h=256*Z,341*Z
for q in range(2):
    sh=Image.new('RGB',(1024*Z,1024*Z))
    for i in range(12): sh.paste(pack(w,h,P[q*12+i],q*12+i),(i%4*w,i//4*h))
    sh.resize((1024,1024),Image.LANCZOS).save(O+f'goods{q+1}.png')
# wraps for cans and bottles: 4 x 8, each seen once round
L=[('SAMO COLA','8e1016','3a0406','ffffff'),('LIMON','cfe23a','3f9a2a','ffffff'),('APELSIN','f59a1c','d24a0a','ffffff'),('ZARAFSHON','dff1fb','2f86c8','0b3f7a'),('OLMA','9ccf3c','4a8a1a','ffffff'),('GILOS','a8123a','4a0418','ffe3ea'),('KVAS','6b3a16','2c1406','ffd98a'),('KUCH','111216','3a3d46','3ce0c0'),
('TONG SUT','ffffff','b9dff5','0d4f9a'),('QATIQ','ffffff','dfeccb','2f7a2a'),('AYRON','eaf6ff','8cc4ea','0b3f7a'),('SHAFTOLI','f8b070','ea6a4a','ffffff'),('UZUM','5a2a7a','2a0f3f','ffffff'),('BULOQ','e8f7ff','66b8e6','0a4a80'),('CHOY','c8872a','6a3408','fff0c8'),('ANOR','c0142c','5a0510','ffe0d0'),
('KETCHUP','c81e14','7a0a06','ffe04a'),('ZAYTUN','6f8a2a','38480f','fff4c0'),('TOMAT','e23a22','9a1408','ffffff'),('NOʻXAT','3f8a34','1c4a18','ffffff'),('BALIQ','1f4a8a','0a2248','ffd84a'),('ASAL','f0b020','b06a08','4a2204'),('MURABBO','a01840','5a0820','ffe6ee'),('KUNJUT','e8d8b0','b08a4a','4a2a08'),
('OYNA','6cd0ee','1c86c4','ffffff'),('GUL','f3c0dc','c86aa8','ffffff'),('TOZA','40c878','0f7a48','ffffff'),('SHAMPUN','40302a','100a08','e8c88a'),('YOGʻ','f6c81a','d28a08','7a1a08'),('SIRKA','f1efe6','bcbfa8','3a5a2a'),('LAYM','d8f04a','6ab81a','1a4a10'),('MUZ','bfe8ff','4a9ae0','ffffff')]
sh=Image.new('RGB',(1024*Z,1024*Z)); w,h=256*Z,128*Z
for i,(n,a,b,c) in enumerate(L):
    im=grad(w,h,hx(a),hx(b)); d=ImageDraw.Draw(im); r=random.Random(i)
    for q in range(16): x,y,s=r.uniform(0,w),r.uniform(h*.1,h),r.uniform(3,14)*Z*.6; d.ellipse((x-s,y-s,x+s,y+s),outline=mixc(hx(a),(255,255,255),.5),width=2)
    d.rectangle((0,0,w,h*.07),fill=hx(c)); d.rectangle((0,h*.93,w,h),fill=mixc(hx(b),(0,0,0),.4))
    for x in(w*.25,w*.75): text(im,(x,h*.46),n,[B,SC,SR][i%3],w*.44,h*.36,hx(c),mixc(hx(b),(0,0,0),.6)); text(im,(x,h*.74),['0,5 l','1 l','330 ml','0,75 l'][i%4],M_,w*.3,h*.11,hx(c))
    sh.paste(im,(i%4*w,i//4*h))
sh.resize((1024,1024),Image.LANCZOS).save(O+'labels.png')
# signs, eight to a sheet (1024 x 128 each)
def sign(rows,f):
    sh=Image.new('RGB',(2048,2048))
    for i,(t,bg,fg,ic) in enumerate(rows):
        im=grad(2048,256,hx(bg),mixc(hx(bg),(0,0,0),.18)); text(im,(1024,128),t,B,1880,150,hx(fg)); sh.paste(im,(0,i*256))
    sh.resize((1024,1024),Image.LANCZOS).save(O+f)
sign([('ICHIMLIKLAR','12344f','ffffff',''),('SHIRINLIKLAR','7a2a1e','ffe9d0',''),('NON VA YORMA','5a4020','ffe9c0',''),('UY UCHUN','1d4f4a','e8fff8',''),('MEVA-SABZAVOT','2f5a24','f4ffe0',''),('KASSA','1a1c20','ffffff',''),('SUT MAHSULOTLARI','2a5f8c','ffffff',''),('YANGI NON','6a3a14','ffe6bc','')],'signs.png')
# price tags: a strip of them
sh=Image.new('RGB',(1024,256),(236,236,232)); d=ImageDraw.Draw(sh); r=random.Random(5)
for i in range(8):
    x=i*128; y=r.random()<.3; d.rectangle((x+6,18,x+120,238),fill=(250,214,60) if y else (255,255,255),outline=(150,150,150)); text(sh,(x+63,110),f'{r.randrange(3,60)} {r.randrange(1,10)}00',B,100,62,(170,16,16) if y else (20,20,24)); text(sh,(x+63,48),r.choice(['Choy','Sut','Guruch','Un','Yogʻ','Suv','Tuz','Vafli']),M_,90,30,(40,40,40)); [d.line((x+20+3*k,180,x+20+3*k,222),fill=(20,20,20),width=1+(k*5%3==0)) for k in range(26)]
sh.save(O+'tags.png')
