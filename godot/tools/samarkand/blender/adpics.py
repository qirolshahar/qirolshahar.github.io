# invented adverts for the big screens, 1600 x 900, one file for each screen. usage: adpics.py W OUTDIR
import sys,math,subprocess,random,numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter
W,O=sys.argv[1:3]; X,Y=3200,1800; fc=lambda q:subprocess.run(['fc-match','-f','%{file}',q],capture_output=True,text=True).stdout
FT={'b':fc('Inter Display:style=Black'),'s':fc('Inter Display:style=SemiBold'),'l':fc('Inter Display:style=Medium'),'c':fc('Caladea:style=Bold'),'r':fc('Carlito:style=Bold')}
hx=lambda s:tuple(int(s[i:i+2],16) for i in(0,2,4)); font=lambda k,z:ImageFont.truetype(FT[k],z)
def grad(a,b,ang=90,mid=None):
    y,x=np.mgrid[0:225,0:400]/[[[225.]],[[400.]]]; t=np.clip(x*math.cos(math.radians(ang))+y*math.sin(math.radians(ang)),0,1)[...,None]; q=np.array(hx(a))*(1-t)+np.array(hx(b))*t; return Image.fromarray(q.astype(np.uint8)).resize((X,Y),Image.BICUBIC)
def glow(im,x,y,r,col,k=.6):
    m=Image.new('L',(400,225),0); ImageDraw.Draw(m).ellipse(((x-r)/8,(y-r)/8,(x+r)/8,(y+r)/8),fill=int(255*k)); m=m.filter(ImageFilter.GaussianBlur(r/22)).resize((X,Y),Image.BICUBIC); im.paste(Image.new('RGB',(X,Y),hx(col)),(0,0),m)
def shadow(im,fn,off=(18,26),bl=26,k=.45):
    m=Image.new('L',(X,Y),0); fn(ImageDraw.Draw(m),255); a=m.filter(ImageFilter.GaussianBlur(bl)).point(lambda v:int(v*k)); im.paste((0,0,0),(off[0],off[1],X+off[0],Y+off[1]),a)
def tx(im,x,y,s,f,z,col,an='ls',ls=0,sh=True):
    d=ImageDraw.Draw(im); F=font(f,z)
    if f in 'cr': s=s.replace('ʻ','\u2018')
    if sh: shadow(im,lambda q,c:q.text((x,y),s,font=F,fill=c,anchor=an),(6,10),14,.35)
    d=ImageDraw.Draw(im); d.text((x,y),s,font=F,fill=hx(col),anchor=an); return F.getlength(s)
def tile(name,w,h,n,dark=1.0):
    t=Image.open(f'{W}/mont/{name}.png').convert('RGB').resize((n,n),Image.LANCZOS); o=Image.new('RGB',(w,h))
    for i in range(0,w,n):
        for j in range(0,h,n): o.paste(t,(i,j))
    return o.point(lambda v:int(v*dark))
def arch(d,x,y,w,h,c):      # a pointed eastern arch standing on y
    p=[(x-w/2,y)]; hh=h-w*.62
    for i in range(41): t=i/40; a=math.pi*(1-t*.5); r=1; p.append((x-w/2+w/2*(1-math.cos(math.pi/2*t))*1.0,y-hh-w*.62*math.sin(math.pi/2*t)**.8))
    p+=[(2*x-q[0],q[1]) for q in p[::-1]]; d.polygon(p,fill=c)
def photo(path,box,fit=(.5,.5)): im=Image.open(path).convert('RGB'); w,h=box; k=max(w/im.width,h/im.height); im=im.resize((int(im.width*k+1),int(im.height*k+1)),Image.LANCZOS); a,b=int((im.width-w)*fit[0]),int((im.height-h)*fit[1]); return im.crop((a,b,a+w,b+h))
def strip(im,s,bg,fg,h=170): d=ImageDraw.Draw(im); d.rectangle((0,Y-h,X,Y),fill=hx(bg)); tx(im,140,Y-h/2,s,'s',72,fg,'lm',sh=False)
def save(k,im): im.resize((1600,900),Image.LANCZOS).save(f'{O}/ekran_{k:02d}.jpg',quality=90)
def cup(im,x,y,s,body,inner,drink):
    f=lambda d,c:(d.rounded_rectangle((x-s,y-s*.75,x+s,y+s*.7),s*.55,fill=c),d.rectangle((x-s,y-s*.75,x+s,y-s*.1),fill=c)); shadow(im,f,(40,60),60,.5); d=ImageDraw.Draw(im); d.ellipse((x-s*1.7,y+s*.55,x+s*1.7,y+s*.95),fill=tuple(int(v*.86) for v in hx(body))); d.ellipse((x-s*1.7,y+s*.50,x+s*1.7,y+s*.88),fill=hx(body)); d.ellipse((x+s*.72,y-s*.5,x+s*1.45,y+s*.3),outline=hx(body),width=int(s*.17)); f(d,hx(body)); d.ellipse((x-s,y-s*1.0,x+s,y-s*.5),fill=hx(body)); d.ellipse((x-s*.92,y-s*.96,x+s*.92,y-s*.54),fill=hx(inner)); d.ellipse((x-s*.86,y-s*.90,x+s*.86,y-s*.54),fill=hx(drink))
    m=Image.new('L',(X,Y),0); q=ImageDraw.Draw(m)
    for k in(-.4,0,.4): q.line([(x+k*s+math.sin(i*.35+k*3)*s*.13,y-s*1.05-i*s*.04) for i in range(24)],fill=120,width=int(s*.09))
    im.paste((255,255,255),(0,0),m.filter(ImageFilter.GaussianBlur(24)))
rnd=random.Random(4)
# 1 coffee
im=grad('3a2418','7a4c2c',35); glow(im,2350,820,900,'c98b4e',.5); cup(im,2480,1010,400,'f2e9dc','d9cbb8','3b2012'); tx(im,170,560,'BODOM QAHVA','c',262,'f6e8d2'); tx(im,180,740,'Har tong yangi qovurilgan','l',116,'e9cfae'); tx(im,180,1180,'2 + 1','b',330,'ffd27a'); tx(im,180,1370,'dushanbadan jumagacha','l',100,'e9cfae'); strip(im,'Qahva, shirinlik, iliq suhbat','22140d','e9cfae'); save(1,im)
# 2 bank
im=grad('0f3b30','1d6a53',20); im.paste(tile('star8',900,Y,450,.55),(X-900,0)); d=ImageDraw.Draw(im); d.polygon([(X-900,0),(X-560,0),(X-900,Y)],fill=hx('1a6350')); 
for k in range(5): 
    x,y=2150+k*46,1300-k*150; shadow(im,lambda d,c:d.ellipse((x-330,y-110,x+330,y+110),fill=c),(10,40),30,.4); d=ImageDraw.Draw(im); d.ellipse((x-330,y-70,x+330,y+150),fill=hx('a8812f')); d.ellipse((x-330,y-110,x+330,y+110),fill=hx('e8c15c')); d.ellipse((x-265,y-80,x+265,y+80),outline=hx('b98f35'),width=14)
tx(im,170,560,'QIROL BANK','b',250,'ffffff'); tx(im,180,790,'Omonatingiz har kuni oʻsadi','l',112,'cfe9dd'); tx(im,180,1200,'22%','b',420,'f0cd6c'); tx(im,180,1370,'yillik foyda','l',110,'cfe9dd'); strip(im,'Ilova orqali 5 daqiqada oching','0a2a22','cfe9dd'); save(2,im)
# 3 fast food
im=grad('b3231a','e0541f',30); glow(im,2350,900,1000,'ffb347',.55); x,y=2350,980; d=ImageDraw.Draw(im); shadow(im,lambda d,c:d.rounded_rectangle((x-620,y-420,x+620,y+460),200,fill=c),(30,70),60,.45); d=ImageDraw.Draw(im)
d.rounded_rectangle((x-600,y+230,x+600,y+470),110,fill=hx('d98f3c')); d.rounded_rectangle((x-630,y+110,x+630,y+260),70,fill=hx('5a2d18')); d.polygon([(x-640,y+90)]+[(x-640+i*64,y+(170 if i%2 else 105)) for i in range(21)]+[(x+640,y+90)],fill=hx('f6c432')); d.rounded_rectangle((x-650,y+10,x+650,y+105),46,fill=hx('5fa03a'))
for k in(-330,60,400): d.rounded_rectangle((x+k-210,y-50,x+k+190,y+35),36,fill=hx('d8382a'))
d.pieslice((x-620,y-560,x+620,y+500),180,360,fill=hx('e6a24b')); d.rectangle((x-620,y-32,x+620,y-24),fill=hx('e6a24b'))
for i in range(34): a=rnd.uniform(.25,math.pi-.25); r=rnd.uniform(.25,.88); q=(x+math.cos(a)*r*600,y-32-math.sin(a)*r*500); d.ellipse((q[0]-20,q[1]-11,q[0]+20,q[1]+11),fill=hx('fbe6bd'))
tx(im,150,600,'OLOV','b',360,'ffffff'); tx(im,150,930,'BURGER','b',360,'ffd95a'); tx(im,165,1180,'Issiq. Qarsildoq. Tez.','l',122,'fff0dc'); tx(im,165,1440,'25 000 soʻm','b',190,'ffffff'); save(3,im)
# 4 telecom
im=grad('1a1446','4a2a9a',25)
for r in range(1500,150,-190): d=ImageDraw.Draw(im); q=1-(r/1700); d.ellipse((2350-r,980-r,2350+r,980+r),outline=tuple(int(a*(1-q)+b*q) for a,b in zip(hx('4a2a9a'),hx('ff7ad1'))),width=26)
d.rounded_rectangle((2100,460,2600,1500),80,fill=hx('0d0b1e')); d.rounded_rectangle((2126,486,2574,1474),58,fill=hx('f7f3ff')); d.rounded_rectangle((2170,560,2530,900),40,fill=hx('ff7ad1')); 
for k in range(4): d.rounded_rectangle((2170,950+k*120,2530-k*50,1020+k*120),34,fill=hx('cfc4ee'))
tx(im,2350,735,'5G','b',220,'ffffff','mm',sh=False); tx(im,160,560,'SAMO TELEKOM','b',210,'ffffff'); tx(im,170,900,'Cheksiz','b',290,'ff9adb'); tx(im,170,1170,'internet','b',290,'ff9adb'); tx(im,170,1390,'oyiga 59 000 soʻm','l',130,'d9d0f5'); save(4,im)
# 5 water
im=grad('d9f1fa','5bb3d9',80); glow(im,2350,700,1000,'ffffff',.7); d=ImageDraw.Draw(im); d.polygon([(0,1500),(500,1050),(820,1290),(1300,820),(1800,1330),(2200,1080),(2700,1400),(3200,1120),(3200,1800),(0,1800)],fill=hx('3f8fb8')); d.polygon([(1300,820),(1130,985),(1270,1010),(1330,960),(1420,1030),(1500,1022)],fill=hx('f4fbff')); d.polygon([(0,1640),(700,1330),(1300,1560),(2000,1350),(3200,1600),(3200,1800),(0,1800)],fill=hx('2b6f98'))
b=lambda d,c:(d.rounded_rectangle((2200,620,2600,1640),100,fill=c),d.polygon([(2200,720),(2310,470),(2490,470),(2600,720)],fill=c),d.rectangle((2310,380,2490,500),fill=c)); shadow(im,b,(40,40),50,.4); d=ImageDraw.Draw(im); b(d,hx('a9def2')); d.rectangle((2230,740,2270,1560),fill=hx('dff5fc')); d.rounded_rectangle((2300,300,2500,420),24,fill=hx('1f5f8f')); d.rectangle((2200,940,2600,1330),fill=hx('1f5f8f')); tx(im,2400,1100,'BULOQ','b',112,'ffffff','mm',sh=False); tx(im,2400,1220,'toza suv','l',72,'cfeaf6','mm',sh=False)
tx(im,150,470,'BULOQ','b',300,'14507c',sh=False); tx(im,160,660,'Togʻdan dasturxoningizgacha','l',116,'14507c',sh=False); save(5,im)
# 6 the city (picture of the game)
def withphoto(k,p,fit,h1,h2,sub,col,f='c'):
    im=photo(p,(X,Y),fit); a=np.linspace(1,0,X)[None,:]**1.1*.80; b=np.linspace(0,1,Y)[:,None]**3*.55; m=Image.fromarray((np.clip(a+b,0,.88)*255).astype(np.uint8)*np.ones((Y,1),np.uint8) if False else (np.clip(np.broadcast_to(a,(Y,X))+b,0,.88)*255).astype(np.uint8)); im.paste(Image.new('RGB',(X,Y),hx(col)),(0,0),m); tx(im,160,680,h1,f,300,'ffffff'); 
    if h2: tx(im,160,980,h2,f,300,'f3d48a')
    tx(im,170,1240,sub,'l',116,'f0ece2'); save(k,im)
import os
PH=lambda n,alt:n if os.path.exists(n) else alt
MP=W+'/../tst/mp/'; withphoto(6,PH(W+'/ads/reg.png',MP+'_s1.jpg'),(.5,.5),'SAMARQAND','sayqali','Kechqurun Registonda uchrashamiz','15203a')
# 7 pharmacy
im=grad('eef6ef','bfe0c8',60); d=ImageDraw.Draw(im); x,y=2400,900; sh=lambda d,c:(d.rounded_rectangle((x-190,y-560,x+190,y+560),90,fill=c),d.rounded_rectangle((x-560,y-190,x+560,y+190),90,fill=c)); shadow(im,sh,(30,50),50,.3); d=ImageDraw.Draw(im); sh(d,hx('2f9e5c')); d.ellipse((x-250,y-330,x+250,y+330),fill=hx('eef6ef')); d.pieslice((x-250,y-330,x+250,y+330),90,270,fill=hx('8fd0a6')); d.line((x,y-300,x,y+430),fill=hx('2f9e5c'),width=22)
tx(im,150,600,'YASHIL BARG','b',250,'1f6b40',sh=False); tx(im,160,770,'dorixonalar tarmogʻi','l',118,'2f7d4f',sh=False); tx(im,160,1180,'24/7','b',420,'2f9e5c',sh=False); tx(im,160,1370,'Bepul yetkazib berish','l',118,'2f7d4f',sh=False); save(7,im)
# 8 jewellery
im=grad('160f12','3a2028',40); glow(im,2350,900,800,'c99b45',.35); d=ImageDraw.Draw(im); x,y=2350,1050
for w_,c in((46,'8a6420'),(34,'e0b54f'),(10,'fbe6a8')): d.ellipse((x-420,y-420,x+420,y+420),outline=hx(c),width=w_)
g=[(x-190,y-560),(x-95,y-680),(x+95,y-680),(x+190,y-560),(x,y-360)]; d.polygon(g,fill=hx('dff2ff')); d.polygon([g[0],g[1],(x-50,y-560)],fill=hx('f8fdff')); d.polygon([(x-50,y-560),(x+50,y-560),g[4]],fill=hx('b9def5')); d.polygon([g[2],g[3],(x+50,y-560)],fill=hx('a3cdea')); d.line(g+[g[0]],fill=hx('ffffff'),width=6); d.line((g[0],g[3]),fill=hx('ffffff'),width=6)
for a in range(8): r=230 if a%2 else 420; d.line((x+math.cos(a*math.pi/4)*250,y-540+math.sin(a*math.pi/4)*250,x+math.cos(a*math.pi/4)*r,y-540+math.sin(a*math.pi/4)*r),fill=hx('fff3cf'),width=8)
tx(im,170,680,'TILLA','c',340,'f0d48c'); tx(im,170,1010,'UZUK','c',340,'f0d48c'); tx(im,180,1230,'Umr boʻyi esda qoladi','l',118,'e5d3b4'); strip(im,'Zargarlik saroyi','0d080a','d8b86a'); save(8,im)
# 9 cars
im=grad('07090d','1b2432',80); glow(im,2150,1180,900,'3b5f8f',.45); d=ImageDraw.Draw(im); C=[(0,.30),(.02,.46),(.10,.54),(.30,.60),(.42,.83),(.52,.93),(.66,.95),(.78,.84),(.90,.66),(.985,.60),(1,.44),(.99,.22),(.90,.16),(.10,.16)]
q=[]      # one long line of a coupe in the dark, smoothed
for k in range(len(C)):
    p0,p1,p2,p3=[C[(k+e)%len(C)] for e in(-1,0,1,2)]
    for i in range(12): t=i/12; q.append(tuple(.5*((2*p1[a])+(-p0[a]+p2[a])*t+(2*p0[a]-5*p1[a]+4*p2[a]-p3[a])*t*t+(-p0[a]+3*p1[a]-3*p2[a]+p3[a])*t**3) for a in(0,1)))
G=lambda u,v:(1180+u*1880,1500-v*620); d.polygon([G(*v) for v in q],fill=hx('0b0e14')); d.line([G(*v) for v in q[24:118]],fill=hx('9fc0e6'),width=9)
d.polygon([G(.43,.80),G(.52,.88),G(.64,.89),G(.74,.80),G(.60,.76)],fill=hx('1c2a3b'))
for u in(.20,.80): x,y=G(u,.16); d.ellipse((x-165,y-165,x+165,y+165),fill=hx('05070a')); d.ellipse((x-120,y-120,x+120,y+120),outline=hx('8296ad'),width=10); [d.line((x,y,x+112*math.cos(k*math.pi/5),y+112*math.sin(k*math.pi/5)),fill=hx('5d6f85'),width=13) for k in range(10)]
glow(im,*G(.03,.46),230,'fff3cf',1.); glow(im,*G(.985,.52),170,'ff2a1a',.95); d=ImageDraw.Draw(im); d.line((*G(.015,.47),*G(.09,.52)),fill=hx('ffffff'),width=16); d.line((*G(.93,.60),*G(.985,.55)),fill=hx('ff6a55'),width=16); d.line((1000,1500+66,3150,1500+66),fill=hx('2c3b4f'),width=6)
tx(im,150,520,'QIROL MOTORS','b',270,'ffffff'); tx(im,160,720,'Sinov haydoviga yoziling, bepul','l',116,'b9c9dc'); save(9,im)
# 10 electronics
im=grad('f2c200','ff8a00',30); d=ImageDraw.Draw(im); x,y=2350,860; shadow(im,lambda d,c:d.rounded_rectangle((x-700,y-420,x+700,y+400),30,fill=c),(30,50),50,.4); d=ImageDraw.Draw(im); d.rounded_rectangle((x-700,y-420,x+700,y+400),30,fill=hx('15161a')); im.paste(grad('1a2a6c','fd4d6a',30).resize((1344,764)),(x-672,y-392)); d=ImageDraw.Draw(im); d.ellipse((x-200,y-260,x+200,y+140),fill=hx('ffd36b')); d.polygon([(x-672,y+372),(x-672,y+100),(x-300,y-60),(x+40,y+160),(x+330,y-20),(x+672,y+190),(x+672,y+372)],fill=hx('1c1440')); d.polygon([(x-130,y+400),(x+130,y+400),(x+200,y+520),(x-200,y+520)],fill=hx('2a2b30'))
tx(im,150,560,'SAMO TEXNIKA','b',182,'1a1a1a',sh=False); tx(im,150,1080,'−30%','b',480,'c4161c',sh=False); tx(im,165,1290,'butun haftada','l',140,'1a1a1a',sh=False); strip(im,'Televizor, muzlatkich, kir yuvish mashinasi','1a1a1a','ffd34d'); save(10,im)
# 11 travel
im=grad('ff9a5a','4a2d7a',90); glow(im,2300,900,520,'ffe9a8',.95); d=ImageDraw.Draw(im); d.ellipse((2060,660,2540,1140),fill=hx('fff0bf'))
for k,(c,yy,am) in enumerate((('8a4a78',1230,60),('5a2f66',1400,80),('331b48',1580,60))): d.polygon([(0,Y)]+[(i,yy+am*math.sin(i/(330+k*90)+k*2)) for i in range(0,X+40,40)]+[(X,Y)],fill=hx(c))
for k in range(4): 
    x,y=1650+k*330,1330+k*18; d.ellipse((x-95,y-110,x+75,y-10),fill=hx('241236')); d.ellipse((x-40,y-160,x+20,y-60),fill=hx('241236')); d.line((x+60,y-60,x+120,y-70,x+140,y-170),fill=hx('241236'),width=26); d.ellipse((x+118,y-200,x+190,y-160),fill=hx('241236')); [d.line((x+q,y-40,x+q+rnd.uniform(-14,14),y+95),fill=hx('241236'),width=15) for q in(-72,-52,40,58)]
tx(im,150,560,'KARVON YOʻLI','b',240,'ffffff'); tx(im,160,760,'Choʻlda bir kecha, umrlik xotira','l',112,'fff0dc'); save(11,im)
# 12 restaurant
im=tile('star12w',X,Y,900,.42); d=ImageDraw.Draw(im); m=Image.new('L',(X,Y),0); arch(ImageDraw.Draw(m),1600,Y,2300,1720,255); im.paste(grad('5a1518','2b090b',90),(0,0),m); m2=Image.new('L',(X,Y),0); arch(ImageDraw.Draw(m2),1600,Y,2300,1720,255); e=Image.fromarray(np.clip(np.asarray(m2.filter(ImageFilter.MaxFilter(3)).resize((800,450)).filter(ImageFilter.MaxFilter(9)).resize((X,Y))).astype(int)-np.asarray(m2),0,255).astype(np.uint8)); im.paste(hx('d9a94a'),(0,0,X,Y),e)
tx(im,1600,760,'ANORZOR','c',330,'f1d58f','ms'); tx(im,1600,930,'milliy taomlar restorani','l',104,'f0dcc0','ms'); tx(im,1600,1240,'Osh, kabob, jonli musiqa','r',150,'ffffff','ms'); tx(im,1600,1450,'har kuni 11:00 — 23:00','l',100,'e6c79a','ms'); save(12,im)
# 13 road safety
im=grad('10243f','1f4c7c',70); d=ImageDraw.Draw(im); d.polygon([(1900,1800),(2350,700),(2450,700),(3200,1800)],fill=hx('2b2f36')); [d.polygon([(2400-(6+k*k*5),760+k*k*42),(2400+(6+k*k*5),760+k*k*42),(2400+(10+k*k*7),800+k*k*62),(2400-(10+k*k*7),800+k*k*62)],fill=hx('f2f2ee')) for k in range(5)]; glow(im,2400,640,420,'ffcf7a',.5)
tx(im,150,620,'KAMARNI','b',300,'ffffff'); tx(im,150,930,'TAQING','b',300,'ffcf4a'); tx(im,165,1160,'Uyda sizni kutishmoqda','l',128,'d6e4f3'); strip(im,'Yoʻl harakati xavfsizligi','0a1829','d6e4f3'); save(13,im)
# 14 homes
im=grad('bfe0f2','f6f3e6',90); d=ImageDraw.Draw(im); d.rectangle((0,1520,X,Y),fill=hx('6fa15a'))
for x,w,h,c in((1650,420,900,'e9dfcd'),(2090,520,1180,'d8c6a8'),(2630,430,980,'efe7d8')):
    shadow(im,lambda d,q:d.rectangle((x,1540-h,x+w,1540),fill=q),(40,10),40,.3); d=ImageDraw.Draw(im); d.rectangle((x,1540-h,x+w,1540),fill=hx(c)); d.rectangle((x-14,1540-h-36,x+w+14,1540-h),fill=hx('8c6a48'))
    for j in range(int(h//150)):
        for i in range(int(w//130)): a,b=x+34+i*(w-40)/(w//130),1540-h+50+j*145; d.rectangle((a,b,a+74,b+92),fill=hx('5a86a6' if (i+j)%3 else 'f7dd9a')); d.rectangle((a-8,b+92,a+82,b+104),fill=hx('8c6a48'))
for x in(1560,2060,2600,3090): d.rectangle((x-12,1400,x+12,1550),fill=hx('6b4a30')); [d.ellipse((x-q-r,1330-p-r,x-q+r,1330-p+r),fill=hx(c)) for q,p,r,c in((40,0,100,'4f8a45'),(-50,10,95,'5b9a4f'),(0,90,105,'67a85a'))]
tx(im,150,560,'CHINOR','b',310,'2d4a30',sh=False); tx(im,160,740,'turar joy majmuasi','l',118,'3d5a40',sh=False); tx(im,160,1130,'Yangi uy —','c',170,'8c4a1c',sh=False); tx(im,160,1320,'yangi hayot','c',170,'8c4a1c',sh=False); strip(im,'Boshlangʻich toʻlov 20%','2d4a30','e6efe0'); save(14,im)
# 15 the place is free
im=grad('17191f','2b303b',30); im.paste(tile('star8b',760,Y,760,.8),(X-760,0)); d=ImageDraw.Draw(im); d.polygon([(X-760,0),(X-420,0),(X-760,Y)],fill=hx('272c36')); tx(im,160,640,'BU YERDA','b',300,'ffffff'); tx(im,160,960,'SIZNING','b',300,'35c3c9'); tx(im,160,1280,'REKLAMANGIZ','b',300,'35c3c9'); tx(im,170,1480,'Butun shahar koʻradi','l',118,'c8ced8'); save(15,im)
# 16 the mountains
im=grad('3f86bd','f3e6cf',90); glow(im,900,500,500,'fff6d8',.8); d=ImageDraw.Draw(im)
def ridge(c,y0,am,sd,snow=None):
    r=random.Random(sd); n=33; h=[0]*n; h[0],h[-1]=y0,y0+60; st=n-1; a=am
    while st>1:
        for i in range(0,n-1,st): h[i+st//2]=(h[i]+h[i+st])/2+r.uniform(-a,a)
        st//=2; a*=.55
    p=[(i*X/(n-1),h[i]) for i in range(n)]; d.polygon([(0,Y)]+p+[(X,Y)],fill=hx(c))
    if snow:
        for i in range(1,n-1):
            if h[i]<snow: d.polygon([p[i],((p[i][0]+p[i-1][0])/2,(p[i][1]+p[i-1][1])/2+30),(p[i][0]-14,p[i][1]+90),(p[i][0]+20,p[i][1]+50),((p[i][0]+p[i+1][0])/2,(p[i][1]+p[i+1][1])/2+20)],fill=hx('f7fbff'))
ridge('7d9bb5',1010,260,7,1010); ridge('5b7a6a',1240,200,3); ridge('3c5c42',1400,150,9); d.line([(i,1690-120*math.sin(i/700.)-i*.06) for i in range(0,X+20,20)],fill=hx('3a3d42'),width=64); d.line([(i,1690-120*math.sin(i/700.)-i*.06) for i in range(0,X+20,20)],fill=hx('f3f0e4'),width=5)
tx(im,150,520,'TOGʻ YOʻLI','b',300,'ffffff'); tx(im,160,720,'Dam olish kuni — shahardan tashqarida','l',112,'ffffff'); save(16,im)
# 17 a book fair
im=grad('f3ead9','e2cfae',40); d=ImageDraw.Draw(im); x0=1900
for k,(c,w,h) in enumerate((('8a2f2a',120,900),('2f5a78',90,820),('d6a13a',140,960),('3f6a48',100,860),('6a3f6e',130,920),('b55a2a',95,800),('274060',150,980),('a83a4a',85,840))): shadow(im,lambda d,q:d.rectangle((x0,1480-h,x0+w,1480),fill=q),(12,10),16,.35); d=ImageDraw.Draw(im); d.rectangle((x0,1480-h,x0+w,1480),fill=hx(c)); d.rectangle((x0+14,1480-h+90,x0+w-14,1480-h+104),fill=hx('f0dcae')); d.rectangle((x0+14,1330,x0+w-14,1344),fill=hx('f0dcae')); x0+=w+8
d.rectangle((1780,1480,3120,1530),fill=hx('6b4a30')); tx(im,150,600,'KITOB','c',360,'5a2a1c',sh=False); tx(im,150,930,'BAYRAMI','c',360,'5a2a1c',sh=False); tx(im,165,1130,'Bulvarda, har shanba','l',122,'6b4a30',sh=False); strip(im,'Kirish hamma uchun bepul','5a2a1c','f3ead9'); save(17,im)
