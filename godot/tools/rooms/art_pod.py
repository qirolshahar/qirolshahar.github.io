# The stair hall's papers and plates (python3 art_pod.py OUTDIR)
import sys,os; from PIL import Image,ImageDraw,ImageFilter
O=sys.argv[1]+'/'; H=os.path.dirname(os.path.abspath(__file__)); src=open(os.path.join(H,'art_shop.py')).read().split('P=[(')[0]; exec(src)
def T_(d,p,t,f,s,c,a='mm'): d.text(p,t,font=fnt(f,s),fill=c,anchor=a)
# ten brass number plates and six floor signs
im=Image.new('RGB',(1024,512),(40,40,42)); d=ImageDraw.Draw(im)
for i in range(10):
    x,y=(i%5)*204,(i//5)*170; g=grad(204,170,(214,178,104),(150,112,54)); im.paste(g,(x,y)); d.rounded_rectangle((x+7,y+7,x+196,y+162),10,outline=(98,70,30),width=4); T_(d,(x+102,y+86),str(i+1),SR,118,(38,26,14)); [d.ellipse((x+a-6,y+b_-6,x+a+6,y+b_+6),fill=(92,68,32)) for a in(20,184) for b_ in(20,150)]
for i in range(6): x=i*170; d.rectangle((x,340,x+169,511),fill=(38,74,62)); T_(d,(x+85,402),('%d'%(i+1)) if i<5 else 'TOM',SR,96 if i<5 else 62,(240,234,220)); T_(d,(x+85,478),'QAVAT' if i<5 else 'CHIQISH',M_,24,(214,190,140))
im.save(O+'kv.png')
# the notice board: cork with papers
r=random.Random(5); im=Image.new('RGB',(1024,700),(176,132,84)); d=ImageDraw.Draw(im)
for _ in range(16000): x,y=r.randrange(1024),r.randrange(700); k=r.choice((-34,-20,16,26)); q=r.choice((1,2,3)); d.ellipse((x,y,x+q,y+q),fill=tuple(max(0,min(255,v+k)) for v in(176,132,84)))
def paper(x,y,w,h,bg,L,rot=0,pin=(190,40,36)):
    p=Image.new('RGBA',(w,h),bg+(255,)); q=ImageDraw.Draw(p); yy=16
    for t,f,s,c,al in L: t=t.replace('\u02bb','\u2018'); q.text((w/2 if al=='m' else 18,yy),t,font=fnt(f,s),fill=c,anchor='mt' if al=='m' else 'lt'); yy+=int(s*1.36)
    q.ellipse((w/2-8,3,w/2+8,19),fill=pin); p=p.rotate(rot,expand=True,resample=Image.BICUBIC); s_=Image.new('RGBA',p.size,(30,18,8,0)); s_.putalpha(p.split()[3].point(lambda v:v*.42)); im.paste(s_.filter(ImageFilter.GaussianBlur(4)),(x+6,y+8),s_.filter(ImageFilter.GaussianBlur(4))); im.paste(p,(x,y),p)
K=(34,34,38); R_=(170,36,30); G_=(24,96,72)
T_(d,(512,38),"E'LONLAR",M_,46,(66,40,18))
paper(40,80,300,390,(250,248,242),[('HURMATLI',M_,28,G_,'m'),('QOʻSHNILAR!',M_,28,G_,'m'),('',M_,10,K,'l'),('Shanba kuni soat',SR,25,K,'l'),('9:00 da hovlida',SR,25,K,'l'),('hashar boʻladi.',SR,25,K,'l'),('Gul va daraxt',SR,25,K,'l'),('ekamiz. Barchani',SR,25,K,'l'),('kutamiz!',SR,25,K,'l'),('',M_,10,K,'l'),('Uy qoʻmitasi',SC,30,K,'m')],2)
paper(380,90,270,200,(255,240,150),[('KVARTIRA',M_,34,K,'m'),('IJARAGA',M_,34,K,'m'),('3 xona, 4-qavat',SR,26,K,'m'),('Kv. 7',M_,38,R_,'m')],-3)
paper(690,82,300,230,(232,242,252),[('LIFT TAʼMIRI',M_,30,(28,70,130),'m'),('Tashakkur, hammasi',SR,26,K,'m'),('ishlayapti',SR,26,K,'m'),('28-dekabr',M_,32,K,'m')] if 0 else [('SUV',M_,46,(28,70,130),'m'),('28-dekabr kuni',SR,28,K,'m'),('10:00–14:00 da',SR,28,K,'m'),('oʻchiriladi',SR,28,K,'m')],1.5)
paper(395,330,270,330,(252,250,246),[('TOPILDI',M_,40,R_,'m'),('Kulrang mushuk,',SR,27,K,'m'),('koʻk boʻyinbogʻ',SR,27,K,'m'),('bilan. Egasi',SR,27,K,'m'),('Kv. 4 ga kirsin.',SR,27,K,'m'),('♥',M_,54,R_,'m')],2.5)
paper(700,350,280,300,(236,250,238),[('INGLIZ TILI',M_,34,G_,'m'),('5–11 sinflar uchun',SR,26,K,'m'),('Birinchi dars',SR,26,K,'m'),('BEPUL',M_,50,R_,'m'),('Kv. 9, Nodira opa',SR,26,K,'m')],-2)
paper(70,500,260,160,(255,255,255),[('Eshikni yoping,',SR,28,K,'m'),('iltimos!',SC,40,K,'m')],-2.5)
im.save(O+'elon.png')
# a plush carpet for the neighbours, a runner's stripe
im=Image.new('RGB',(1024,820),(28,52,66)); d=ImageDraw.Draw(im); C=[(206,176,120),(236,224,200),(146,52,42),(20,38,50)]
d.rectangle((26,26,998,794),outline=C[0],width=8); d.rectangle((52,52,972,768),outline=C[1],width=3)
for i in range(38):
    t=70+i*24; 
    for y in(84,736): d.polygon(((t-10,y),(t,y-12),(t+10,y),(t,y+12)),fill=C[i%2*2])
for i in range(27):
    t=112+i*23
    for x in(84,940): d.polygon(((x-12,t),(x,t-10),(x+12,t),(x,t+10)),fill=C[i%2*2])
def gul(x,y,R,k=1.):
    for n,rr,c in((16,R,C[0]),(16,R*.86,C[2]),(8,R*.66,C[1]),(8,R*.50,C[3]),(8,R*.32,C[0])): q=[(x+k*math.cos(i*math.pi/n)*(rr if i%2==0 else rr*.78),y+math.sin(i*math.pi/n)*(rr if i%2==0 else rr*.78)) for i in range(2*n)]; d.polygon(q,fill=c)
[gul(x,y,s) for x,y,s in((512,410,190),(230,230,92),(794,230,92),(230,590,92),(794,590,92),(512,150,44),(512,670,44),(200,410,56),(824,410,56))]
im.filter(ImageFilter.GaussianBlur(.8)).save(O+'rug3.png')
