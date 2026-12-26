# The clothes shop's sign and price cards (python3 art_wear.py OUTDIR)
import sys,os; from PIL import Image,ImageDraw
O=sys.argv[1]+'/'; src=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'art_shop.py')).read().split('P=[(')[0]; exec(src)
L=[('Sport uslubi','$300'),('Kundalik','$400'),("Koʻcha uslubi",'$600'),('Klassik','$900'),('Oq yozgi','$500'),('Biznes','$1200'),("Boshlangʻich",'bepul'),('Yangi kolleksiya','')]
im=Image.new('RGB',(1024,1024),(236,230,218)); d=ImageDraw.Draw(im)
for i,(a,b) in enumerate(L):
    x,y=(i%2)*512,(i//2)*256; d.rectangle((x,y,x+511,y+255),fill=(236,230,218)); d.rectangle((x+16,y+16,x+495,y+239),outline=(168,132,78),width=3)
    if b: d.text((x+256,y+84),a,font=fnt(SC,58),fill=(38,32,28),anchor='mm'); d.text((x+256,y+172),b,font=fnt(M_,66),fill=(150,104,44),anchor='mm')
    else: d.text((x+256,y+128),a,font=fnt(SC,54),fill=(38,32,28),anchor='mm')
im.save(O+'wear.png')
im=Image.new('RGB',(1024,160),(17,17,19)); d=ImageDraw.Draw(im); d.text((512,80),'YANGI  KOLLEKSIYA',font=fnt(SC,84),fill=(226,188,120),anchor='mm'); im.save(O+'wear_s.png')
