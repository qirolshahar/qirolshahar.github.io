# pictures into the game: PNG to WebP. Many of our pictures carry something else than transparency in their
# fourth channel (glass, relief): without exact=True WebP throws the colour away wherever that channel is 0 and
# the houses turn to mud (that happened in v147). The result is read back and compared.
# usage: towebp.py in.png out.webp [quality | lossless]
import sys,numpy as np
from PIL import Image
Image.MAX_IMAGE_PIXELS=None
i,o=sys.argv[1:3]; q=sys.argv[3] if len(sys.argv)>3 else '88'; p=Image.open(i)
p.save(o,lossless=True,exact=True,method=4) if q=='lossless' else p.save(o,quality=int(q),exact=True,method=4)
w=Image.open(o); n=min(2048,*p.size); worst=0
for x,y in((0,0),(p.size[0]-n,p.size[1]-n),(p.size[0]//2-n//2,p.size[1]//2-n//2)):
    b=(x,y,x+n,y+n); worst=max(worst,float(np.abs(np.asarray(p.crop(b).convert('RGB')).astype(float)-np.asarray(w.crop(b).convert('RGB'))).mean()))
print(o,'mean difference',round(worst,2)); sys.exit(worst>4)
