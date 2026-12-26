# Samarkand bread seen from above, and two posters (python3 art_food.py OUTDIR)
import sys,math,random
import numpy as np
from PIL import Image,ImageDraw,ImageFilter
sys.argv.append(''); O=sys.argv[1]+'/'; n=512; y,x=np.mgrid[0:n,0:n]/(n/2)-1; r=np.hypot(x,y); a=np.arctan2(y,x); R=np.random.RandomState(3)
def noise(s,k): q=R.rand(k,k); return np.asarray(Image.fromarray((q*255).astype(np.uint8)).resize((n,n),Image.BICUBIC))/255.
f=noise(0,9)*.5+noise(0,30)*.3+noise(0,90)*.2
brown=np.clip(.35+.9*np.exp(-((r-.72)/.20)**2)*(.55+.7*f)-.35*np.exp(-(r/.38)**2),0,1)
c0,c1,c2=np.array([238,203,140.]),np.array([200,120,46.]),np.array([110,52,16.]); t=brown[...,None]; im=np.where(t<.6,c0+(c1-c0)*(t/.6),c1+(c2-c1)*((t-.6)/.4))
for k,(q,w) in enumerate(((.10,6),(.20,12),(.30,18))):
    for i in range(w): A=i/w*2*math.pi+k*.2; d=np.hypot(x-math.cos(A)*q,y-math.sin(A)*q); im*=(1-.45*np.exp(-(d/.018)**2))[...,None]
im=Image.fromarray(np.clip(im,0,255).astype(np.uint8)); d=ImageDraw.Draw(im); rr=random.Random(2)
for _ in range(260): q,A=rr.uniform(.1,.86),rr.uniform(0,6.3); X,Y=n/2+math.cos(A)*q*n/2,n/2+math.sin(A)*q*n/2; B=rr.uniform(0,3.1); d.line((X-3*math.cos(B),Y-3*math.sin(B),X+3*math.cos(B),Y+3*math.sin(B)),fill=(246,226,180) if rr.random()<.75 else (40,28,20),width=3)
im.filter(ImageFilter.GaussianBlur(.6)).save(O+'non.png')
