# webp.py IN.png OUT.webp: the picture as the game keeps it
import sys,cv2,numpy as np; from PIL import Image
Image.MAX_IMAGE_PIXELS=None
a=cv2.cvtColor(cv2.imread(sys.argv[1],-1),cv2.COLOR_BGR2RGB); Image.fromarray(a).save(sys.argv[2],quality=93,method=3)
b=np.asarray(Image.open(sys.argv[2])); print(a.shape,'off by',np.abs(a.astype(int)-b)[::7,::7].reshape(-1,3).mean(0).round(2))
