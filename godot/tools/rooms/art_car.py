# The showroom's pictures: the big road photographs (stills of our own film), the lit name, the paint card, the spec card (python3 art_car.py OUTDIR FILMSTILLS)
import sys,os; from PIL import Image,ImageDraw,ImageFilter,ImageEnhance
O=sys.argv[1]+'/'; Y=sys.argv[2]+'/'; H=os.path.dirname(os.path.abspath(__file__)); src=open(os.path.join(H,'art_shop.py')).read().split('P=[(')[0]; exec(src)
def photo(n,box,size,out):
    a=Image.open(Y+n).convert('RGB').crop(box).resize(size,Image.LANCZOS); a=ImageEnhance.Brightness(a).enhance(1.25); a=ImageEnhance.Contrast(a).enhance(1.06); a.filter(ImageFilter.UnsharpMask(2,60,2)).save(O+out)
photo('tog-2-drift.png',(250,110,1050,560),(1024,576),'drift.png')
photo('tog-3-quvish.png',(330,200,1090,720),(1024,701),'road.png')
s=Image.open(H+'/../../ui/sign_motors.webp').convert('RGB'); st=s.crop((38,24,192,178)).resize((230,230),Image.LANCZOS); px=st.load()
im=Image.new('RGB',(2048,300),(0,0,0)); d=ImageDraw.Draw(im)
g=st.convert('L').point(lambda v:max(0,min(255,int((v-128)*3.2)))); im.paste(Image.new('RGB',(230,230),(255,206,120)),(60,35),g); d.rectangle((345,50,350,250),fill=(255,206,120))
f=fnt(M_,205); t='QIROL MOTORS'; w=d.textlength(t,font=f); k=min(1,1600/w); f=fnt(M_,int(205*k)); d.text((410,150),t,font=f,fill=(255,255,255),anchor='lm'); im.resize((1024,150),Image.LANCZOS).save(O+'motors.png')
C=['e9e7e2','b9bcc0','5d6167','141517','7a0f14','c22a1c','0f2f5c','2f6d9c','1d4636','b98a3c','4a2c1f','d9c9a8']
im=Image.new('RGB',(1024,760),(24,25,28)); d=ImageDraw.Draw(im); d.text((512,58),'RANG TANLANG',font=fnt(SC,54),fill=(226,190,124),anchor='mm')
for i,c in enumerate(C):
    x,y=44+(i%4)*238,120+(i//4)*208; col=tuple(int(c[j:j+2],16) for j in(0,2,4)); t=Image.new('RGB',(214,184),col); q=ImageDraw.Draw(t)
    for r in range(184): k=1.25-.55*r/184+(.35 if 26<r<40 else 0); q.line((0,r,213,r),fill=tuple(min(255,int(v*k+(18 if 26<r<40 else 0))) for v in col))
    m=Image.new('L',(214,184),0); ImageDraw.Draw(m).rounded_rectangle((0,0,213,183),26,fill=255); im.paste(t,(x,y),m)
im.save(O+'colours.png')
im=Image.new('RGB',(724,1024),(238,236,231)); d=ImageDraw.Draw(im); d.rectangle((0,0,724,150),fill=(22,23,26)); d.text((362,78),'QIROL MOTORS',font=fnt(M_,60),fill=(236,200,130),anchor='mm'); im.paste(Image.open(O+'road.png').crop((0,120,1024,696)).resize((644,362)),(40,186))
for i,(a,b) in enumerate((('Sinov haydovi','har kuni'),('Boʻlib toʻlash','36 oygacha'),('Eski mashinani almashtirish','bor'),('Kafolat','5 yil'),('Ish vaqti','9:00–20:00'))): y=600+i*78; d.line((48,y+36,676,y+36),fill=(190,186,178),width=2); d.text((52,y),a,font=fnt(SC,34),fill=(70,68,66),anchor='lm'); d.text((672,y),b,font=fnt(SC,36),fill=(20,20,22),anchor='rm')
im.save(O+'spec.png')
