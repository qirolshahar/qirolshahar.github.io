import numpy as np,sys
from PIL import Image
O,D=sys.argv[1:3]
def smooth(a,r,rng):
    m=(a>0).astype('f4'); s=np.zeros_like(a); w=np.zeros_like(a)
    for y in range(-r,r+1):
        for x in range(-r,r+1):
            b=np.roll(a,(y,x),(0,1)); k=np.exp(-(x*x+y*y)/(r*r*.8))*np.exp(-((b-a)/rng)**2)*(b>0); s+=b*k; w+=k
    return np.where(w>0,s/np.maximum(w,1e-6),a)*m
u=lambda a: (np.clip(a,0,1)*255+.5).astype('u1')
L=lambda n: np.load(f'{O}/{n}.npy')
sun=smooth(L('h_sun'),1,.25); sky=smooth(L('h_sky')/.05,2,.30); wh=np.sqrt(np.minimum(smooth(np.sqrt(L('h_white')),2,.35)**2,16)/16); rd=np.sqrt(np.minimum(smooth(np.sqrt(L('h_red')),2,.25)**2,6)/6)
print('red',L('h_red').max(),np.percentile(L('h_red')[L('h_sky')>0],[50,90,99]),'white',np.percentile(L('h_white')[L('h_sky')>0],[50,90,99]))
Image.fromarray(np.stack([u(sun),u(sky),u(wh)],-1)).save(D+'/light.webp',quality=92); Image.fromarray(np.stack([u(rd)]*3,-1)).resize((1024,1024),3).save(D+'/light_red.webp',quality=88)
g=[L('g_sun'),L('g_sky')/.05,L('g_white'),L('g_red')]; print('ground',[float(x.max()) for x in g],float(np.median(g[0])),float(np.median(g[1])))
g=[smooth(g[0],1,.3)/np.percentile(g[0],90),smooth(g[1],3,.2),np.sqrt(smooth(g[2],3,.1)/.3),np.sqrt(smooth(g[3],3,.1)/.3)]
# 52 m square; x -16..22 and from 26 m behind the front to 6 m before it
p=lambda m: int(round((m+26)/52*512)); a=np.stack([u(x) for x in g],-1)
# row 0 is the far side (+y, behind the house)
a=a[p(-26):p(6),p(-16):p(22)]; Image.fromarray(a).save(D+'/ground.png'); print(a.shape)
