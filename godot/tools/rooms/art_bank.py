# The bank's signs, screens and the star in its floor (python3 art_bank.py OUTDIR)
import sys,os; from PIL import Image,ImageDraw,ImageFilter
O=sys.argv[1]+'/'; H=os.path.dirname(os.path.abspath(__file__)); src=open(os.path.join(H,'art_shop.py')).read().split('P=[(')[0]; exec(src)
G,CR,DK,GR=(214,168,84),(238,232,220),(12,20,18),(14,52,42)
Image.open(H+'/../../ui/sign_bank.webp').convert('RGB').resize((1024,400),Image.LANCZOS).filter(ImageFilter.UnsharpMask(2,60,2)).save(O+'bank.png')
def board(n,w,h,f,bg=DK): im=Image.new('RGB',(w,h),bg); f(ImageDraw.Draw(im),im); im.save(O+n+'.png')
def T_(d,p,t,f,s,c,a='mm'): d.text(p,t,font=fnt(f,s),fill=c,anchor=a)
# lit words, eight strips on one sheet: KASSA, BANKOMAT 24/7, MA'LUMOT, SEYF, MAJLISLAR ZALI, DIREKTOR, 2-qavat, 3-qavat
def words(d,im):
    for i,(t,c) in enumerate((('KASSA',G),('BANKOMAT  24/7',CR),("MA'LUMOT",G),('SEYF',G),('MAJLISLAR ZALI',CR),('DIREKTOR',G),('2-qavat  ↑',CR),('3-qavat  ↑',CR))): T_(d,(512,64+i*128),t,M_,84,c)
board('words',1024,1024,words,(0,0,0))
# numbers of the windows and the lift's floors
def nums(d,im):
    for i in range(4): x=i*256; d.rectangle((x,0,x+255,255),fill=GR); d.rounded_rectangle((x+14,14,x+241,241),22,outline=G,width=6); T_(d,(x+128,128),str(i+1),SR,170,(250,246,236))
    for i in range(3): x=i*341; d.rectangle((x,256,x+340,511),fill=(16,18,20)); T_(d,(x+170,330),'LIFT',M_,66,G); T_(d,(x+170,430),f'{i+1}-QAVAT',M_,58,CR)
board('nums',1024,512,nums)
def rates(d,im):
    im.paste(grad(1024,680,(8,30,26),(5,14,16)),(0,0)); d.rectangle((0,0,1024,104),fill=(10,60,48)); T_(d,(512,54),'VALYUTA KURSLARI',M_,56,(255,240,205))
    T_(d,(520,146),'OLISH',M_,30,(150,176,166),'rm'); T_(d,(820,146),'SOTISH',M_,30,(150,176,166),'rm')
    for i,(a,b,c,u) in enumerate((('USD','12 850','12 960',1),('EUR','13 940','14 120',1),('RUB','142','151',0),('KZT','25,6','27,1',1),('CHF','14 610','14 790',0))):
        y=212+i*88; d.line((50,y+44,974,y+44),fill=(26,64,56),width=2); T_(d,(60,y),a,M_,60,(255,214,120),'lm'); T_(d,(520,y),b,M_,60,CR,'rm'); T_(d,(820,y),c,M_,60,CR,'rm'); k=(70,214,130) if u else (240,92,84); d.polygon(((900,y+16),(936,y+16),(918,y-18)) if u else ((900,y-16),(936,y-16),(918,y+18)),fill=k)
board('rates',1024,680,rates)
def atm(d,im):
    im.paste(grad(512,400,(10,78,64),(6,34,34)),(0,0)); T_(d,(256,52),'QIROL BANK',M_,40,(255,214,130)); T_(d,(256,100),'Xush kelibsiz!',M_,28,CR)
    for i,(a,b) in enumerate((('Naqd pul','Balans'),('Oʻtkazma','Toʻlovlar'),('PIN kod','Chiqish'))):
        for s,t in((0,a),(1,b)): x=24+s*240; y=150+i*78; d.rounded_rectangle((x,y,x+224,y+62),12,fill=(20,112,92)); T_(d,(x+112,y+31),t,M_,28,(248,250,246))
board('atm',512,400,atm)
def navbat(d,im):
    im.paste(grad(512,400,(246,244,238),(216,224,218)),(0,0)); d.rectangle((0,0,512,74),fill=GR); T_(d,(256,38),'NAVBAT CHIPTASI',M_,36,(255,220,150))
    for i,(t,c) in enumerate((('Kassa',(18,106,84)),('Kreditlar',(168,118,40)),('Kartalar',(44,84,128)))): y=96+i*100; d.rounded_rectangle((40,y,472,y+82),16,fill=c); T_(d,(256,y+41),t,M_,40,(255,255,255))
board('navbat',512,400,navbat)
def chart(d,im):
    im.paste(grad(1024,576,(9,26,34),(5,12,20)),(0,0)); T_(d,(60,60),"O'SISH  +38%",M_,58,(255,214,120),'lm'); T_(d,(964,60),'2026-yil',M_,34,(160,186,190),'rm'); r=random.Random(3); P=[]
    for i in range(6): d.line((60,150+i*66,964,150+i*66),fill=(24,48,58),width=2)
    for i in range(12):
        h=70+i*22+r.randrange(-14,24); x=76+i*75; g=grad(48,h,(60,206,170),(12,92,84)); im.paste(g,(x,500-h)); P.append((x+24,470-h))
    d.line(P,fill=(255,200,92),width=6,joint='curve'); [d.ellipse((x-9,y-9,x+9,y+9),fill=(255,226,160)) for x,y in P]
    for i in range(12): T_(d,(100+i*75,530),str(i+1),M_,24,(150,176,180))
board('bchart',1024,576,chart)
def birja(d,im):
    im.paste(grad(1024,364,(7,14,24),(4,8,14)),(0,0)); r=random.Random(11); v=170; x=20
    for i in range(5): d.line((14,84+i*52,790,84+i*52),fill=(20,34,48),width=1)
    for i in range(52):
        o=v; v=max(100,min(300,v+r.randrange(-26,23))); lo,hi=min(o,v)-r.randrange(4,20),max(o,v)+r.randrange(4,20); c=(52,206,124) if v<o else (232,76,80); d.line((x+5,lo,x+5,hi),fill=c,width=2); d.rectangle((x,min(o,v),x+10,max(o,v)+2),fill=c); x+=15
    T_(d,(20,30),'QRL / UZS',M_,34,(255,214,120),'lm'); T_(d,(782,30),'+4,2%',M_,34,(70,220,140),'rm')
    for i,(a,b,u) in enumerate((('QRL','1 204','+4,2'),('OLTIN','2 418','+1,1'),('USD','12 850','+0,2'),('EUR','13 940','+0,4'),('PAXTA','83,1','−0,6'),('GAZ','3,02','+0,9'),('NEFT','71,8','−1,2'))): y=36+i*46; d.line((806,y+23,1010,y+23),fill=(22,38,52),width=1); T_(d,(808,y),a,M_,22,(170,190,205),'lm'); T_(d,(940,y),b,M_,22,CR,'rm'); T_(d,(1012,y),u,M_,20,(70,220,140) if u[0]=='+' else (240,96,96),'rm')
board('birja',1024,364,birja)
def kafe(d,im):
    im.paste(grad(700,512,(34,25,20),(22,16,13)),(0,0)); T_(d,(350,64),'KAFE',SC,80,(230,186,110)); d.line((120,116,580,116),fill=(150,112,60),width=3)
    for i,(a,b) in enumerate((('Qahva','$5'),('Kapuchino','$6'),('Choy','$3'),('Limonad','$4'),('Pishiriq','$4'))): y=166+i*66; T_(d,(90,y),a,SR,46,(236,226,208),'lm'); T_(d,(610,y),b,SR,46,(230,186,110),'rm')
board('bkafe',700,512,kafe)
# the star: a girih of sixteen in stone and brass
N=1400; im=Image.new('RGB',(N,N),(206,196,178)); d=ImageDraw.Draw(im); c=N/2; P=lambda r,a:(c+r*math.cos(a),c+r*math.sin(a))
def star(R,r,n,fill,ln=(178,132,60),w=9,o=0): q=[P(R if i%2==0 else r,i*math.pi/n+o) for i in range(2*n)]; d.polygon(q,fill=fill); d.line(q+q[:2],fill=ln,width=w,joint='curve')
def ring(R,fill,w=9): d.ellipse((c-R,c-R,c+R,c+R),fill=fill,outline=(178,132,60),width=w)
ring(694,(30,58,50)); ring(640,(222,212,194)); star(632,470,16,(120,92,66)); star(560,430,16,(226,217,200),o=math.pi/16); ring(430,(30,58,50)); star(424,300,12,(222,212,194)); star(350,232,12,(142,60,44),o=math.pi/12); ring(236,(226,217,200)); star(230,118,8,(30,58,50)); star(150,80,8,(206,164,92),o=math.pi/8); ring(48,(226,217,200),6)
nz=Image.effect_noise((N,N),26).filter(ImageFilter.GaussianBlur(3)).convert('L'); im=Image.blend(im,Image.composite(im.point(lambda v:min(255,int(v*1.25))),im.point(lambda v:int(v*.75)),nz),.55); im.resize((1024,1024),Image.LANCZOS).save(O+'rose.png')
