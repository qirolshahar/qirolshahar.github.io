import sys; from PIL import Image,ImageFilter; import numpy as np
for p in sys.argv[1:]:
    a=np.asarray(Image.open(p).convert('RGB')).astype(np.float32)/255; z=np.asarray(Image.open(p[:-4]+'_z.jpg').convert('L').filter(ImageFilter.GaussianBlur(.6))).astype(np.float32)/255; k=np.clip(z,0,.97)[...,None]*.80
    o=a*(1-k)+np.array([.80,.82,.83],np.float32)*k
    g=np.asarray(Image.fromarray((np.clip(o,0,1)*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(14))).astype(np.float32)/255; o=o+np.clip(g-.72,0,1)*.35
    Image.fromarray((np.clip(o,0,1)*255).astype(np.uint8)).filter(ImageFilter.UnsharpMask(1.2,45,2)).save(p[:-4]+'_h.jpg',quality=93)
