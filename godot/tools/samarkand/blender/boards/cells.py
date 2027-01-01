# which name stands in which cell of each sheet of boards
import json,os,numpy as np
from PIL import Image
Image.MAX_IMAGE_PIXELS=None
M='/home/user/oyin/godot/models/'; A='/home/user/oyin/assets/samarkand-signs/'; import glob
arts={}
for f in glob.glob(A+'**/*.png',recursive=True)+glob.glob(A+'**/*.webp',recursive=True):
    s=os.path.splitext(os.path.basename(f))[0]; i=Image.open(f).convert('RGB')
    if i.size[0]/i.size[1]>4: arts[s]=np.asarray(i.resize((140,28),Image.BILINEAR)).astype(float)
print(len(arts)); N=list(arts); T=np.stack([arts[n] for n in N]); out={}
for d in ('samarkand','samarkand2','samarkand3'):
    im=Image.open(M+d+'/boards.webp').convert('RGBA'); W,H=im.size; a=np.asarray(im.convert('RGB')); y=2*228; C=[]
    g=8 
    while y+120<=H:
        for x in range(0,W-567,568):
            c=a[y+4:y+116,x+4:x+564]
            if c.max()<8: continue
            q=np.asarray(Image.fromarray(c).resize((140,28),Image.BILINEAR)).astype(float); e=np.abs(T-q).mean((1,2,3)); k=int(e.argmin()); C.append((N[k],x+4,y+4,float(round(e[k],1))))
        y+=120
    out[d]=C; print(d,(W,H),len(C),len({c[0] for c in C}),'worst',max(c[3] for c in C))
json.dump(out,open('cells.json','w')); print(' '.join(sorted({c[0] for v in out.values() for c in v})))
