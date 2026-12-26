# A marble table top seen from above and the offer of the day (python3 art_more.py OUTDIR)
import sys,os; import numpy as np; from PIL import Image,ImageFilter,ImageDraw
O=sys.argv[1]+'/'; n=512; R=np.random.RandomState(5)
def N(k): return np.asarray(Image.fromarray((R.rand(k,k)*255).astype(np.uint8)).resize((n,n),Image.BICUBIC))/255.
f=sum(N(4*2**i)/2**i for i in range(5)); g=sum(N(3*2**i)/2**i for i in range(5)); v=np.exp(-np.abs(f-f.mean())*26)*.55*N(6)+np.exp(-np.abs(g-g.mean())*60)*.5*N(5); a=np.array([238,235,229.])*(1-v[...,None]*np.array([.52,.50,.46])); Image.fromarray(np.clip(a+R.normal(0,1.5,(n,n,1)),0,255).astype(np.uint8)).save(O+'marble_t.png')
src=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'art_eat.py')).read(); exec(src.split("chalk(512,512")[0])
chalk(435,512,[('Bugun',None,2.0,'f4efe2'),('kapuchino',None,1.5,'f2c879'),('$3',None,2.4,'ffffff'),('+ issiq kruassan',None,1.0,'d8d4ca')],'bugun.png')
# the restaurant's own name in gold letters on dark blue
im=Image.new('RGB',(1024,160),(10,28,58)); d=ImageDraw.Draw(im); q=fnt(SC,96); d.text((512,78),'Samarqand',font=q,fill=(226,178,88),anchor='mm')
for s in(-1,1):
    for i in range(5): x=512+s*(300+i*38); r=11-i*1.6; d.polygon([(x-r,80),(x,80-r),(x+r,80),(x,80+r)],fill=(226,178,88))
im.save(O+'samarqand.png')
