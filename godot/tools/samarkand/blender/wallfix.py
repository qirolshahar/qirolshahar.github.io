# wallfix.py FULL.PKL LIGHTDIR : the walls' light without the black of what lies under the ground or against another house
# (such a texel took part in the smoothing and left a band like soot along the foot of a wall): it takes the light of the nearest open one of its wall.
# wall_sun0.npy / wall_sky0.npy stay as they were worked out; run after bakewalls.sh
import sys,os,json,pickle,time,numpy as np
from scipy import ndimage as nd
F,I=sys.argv[1:3]; t0=time.time(); D=pickle.load(open(F,'rb')); W=np.asarray(D['walls'],float); G=json.load(open(F.replace('full.pkl','layout2.json')))['land']; H=np.array(G['h'],float); P=np.load(I+'/walls_uv.npz')['P']
for n in('sun','sky'):
    u,v=f'{I}/wall_{n}.npy',f'{I}/wall_{n}0.npy'      # worked out anew since: that is the one to mend
    if not os.path.exists(v) or os.path.getmtime(u)>os.path.getmtime(v)+1:
        if os.path.exists(v): os.remove(v)
        os.link(u,v)
s=np.load(I+'/wall_sun0.npy').astype(np.float32); k=np.load(I+'/wall_sky0.npy').astype(np.float32); lab=np.full(s.shape,-1,np.int32); n0=n1=0
def land(x,z):
    u=np.clip((x-G['x0'])/G['step'],0,H.shape[1]-1.001); v=np.clip((z-G['z0'])/G['step'],0,H.shape[0]-1.001); i,j=u.astype(int),v.astype(int); a,b=u-i,v-j; return H[j,i]*(1-a)*(1-b)+H[j,i+1]*a*(1-b)+H[j+1,i]*(1-a)*b+H[j+1,i+1]*a*b
for q in range(len(W)):
    x,y,w,h=P[q]; lab[y:y+h,x:x+w]=q; t=np.linspace(0,1,w); g=land(W[q,0]+(W[q,2]-W[q,0])*t,W[q,1]+(W[q,3]-W[q,1])*t); Y=np.linspace(W[q,5],W[q,4],h)[:,None]; K=k[y:y+h,x:x+w]; bad=(Y<g[None]+.12)|(K<.02)
    if not bad.any(): continue
    n0+=1
    if bad.all(): continue
    i=nd.distance_transform_edt(bad,sampling=(1,1.6),return_distances=False,return_indices=True); k[y:y+h,x:x+w]=K[i[0],i[1]]; S_=s[y:y+h,x:x+w]; s[y:y+h,x:x+w]=S_[i[0],i[1]]; n1+=1
print('walls partly buried',n0,'mended',n1,round(time.time()-t0),'s',flush=True)
for _ in range(2):      # the grain of the sky's light, within one wall only
    a=k*0; b=k*0
    for dy in(-1,0,1):
        for dx in(-1,0,1): g=float((2-abs(dx))*(2-abs(dy))); d=np.roll(k,(dy,dx),(0,1)); e=(np.roll(lab,(dy,dx),(0,1))==lab)&(np.abs(d-k)<.30*k+.05); a+=g*e*d; b+=g*e
    k=a/np.maximum(b,1e-6)
k=k+.13*np.exp(-k/.22)      # in the depth of narrow lanes: sunlit ground and walls throw back more than the few bounces of the sum
for n,v in(('sun',s),('sky',k)): np.save(f'{I}/wall_{n}_.npy',v.astype(np.float16)); os.replace(f'{I}/wall_{n}_.npy',f'{I}/wall_{n}.npy'); t=os.path.getmtime(f'{I}/wall_{n}.npy'); os.utime(f'{I}/wall_{n}0.npy',(t,t))
print('done',round(time.time()-t0),'s')
