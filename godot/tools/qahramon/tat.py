# tat.py: take the ink off the owner's picture of the hero: left sleeve and the crown, as flat strips
import cv2,numpy as np
S='/tmp/claude-0/s/512271166213/scratchpad/hum/'; im=cv2.imread(S+'ref/hero.png').astype(np.float32)/255
sec=[((684,338),(790,338)),((683,375),(830,372)),((700,440),(874,422)),((725,520),(901,490)),((740,592),(918,565)),((766,655),(934,640)),((800,706),(943,712)),((806,748),(938,770)),((786,800),(914,822)),((764,850),(888,884)),((740,898),(854,932)),((712,948),(800,990))]
sec=np.array(sec,float); mid=sec.mean(1); L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(mid,axis=0),axis=1))]; print('length',L.round(),'elbow at',L[6]/L[-1]); H,W=1800,560
s=np.linspace(0,L[-1],H); from scipy.interpolate import PchipInterpolator as PC
a=np.stack([PC(L,sec[:,0,k])(s) for k in(0,1)],1); b=np.stack([PC(L,sec[:,1,k])(s) for k in(0,1)],1); t=np.linspace(-.04,1.04,W)[None,:,None]; m=a[:,None]*(1-t)+b[:,None]*t; st=cv2.remap(im,m[...,0].astype(np.float32),m[...,1].astype(np.float32),cv2.INTER_LANCZOS4); cv2.imwrite(S+'p/sleeve.png',np.clip(st*255,0,255).astype(np.uint8))
c=im[815:1022,235:345]; c=cv2.resize(c,None,fx=5,fy=5,interpolation=cv2.INTER_CUBIC); cv2.imwrite(S+'p/crown.png',np.clip(c*255,0,255).astype(np.uint8))
def ink(q,big,sm=1.0):
    g=q@np.array([.114,.587,.299],np.float32); g=cv2.GaussianBlur(g,(0,0),sm); k=cv2.dilate(g,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(big,big))); k=cv2.GaussianBlur(k,(0,0),big*.6); return np.clip(1-g/np.maximum(k,1e-3),0,1)
i1=ink(st,91); i2=ink(c,75,1.5); V=np.zeros((1800,560+560),np.float32); V[:,:560]=1-i1; cc=1-i2; V[:cc.shape[0],560:560+cc.shape[1]]=cc[:, :560]; o=np.hstack([np.clip(st,0,1),np.repeat(V[...,None],3,-1)]); o=cv2.resize(o,None,fx=.62,fy=.62,interpolation=cv2.INTER_AREA); cv2.imwrite(S+'p/tatt.jpg',(o*255).astype(np.uint8)); np.savez(S+'out/tat_raw.npz',st=st,i1=i1,c=c,i2=i2)
