# street trees: the crown starts above people and cars, as gardeners cut them; low twigs and cards are raised, the trunk stays
import json,numpy as np,os,shutil,sys
B=sys.argv[1]
if not os.path.exists(B+'/trees_raw.bin'): shutil.copy(B+'/trees.bin',B+'/trees_raw.bin')
T=json.load(open(B+'/trees.json')); f=bytearray(open(B+'/trees_raw.bin','rb').read())
HI={'plane':5.2,'elm':3.7,'mul':3.1,'pine':3.0}
for n,t in T.items():
    H=HI.get(t['kind'])
    if not H: continue
    def rd(e): return np.frombuffer(bytes(f[e[0]:e[0]+e[1]]),'<f4').reshape(-1,3).copy()
    p=rd(t['leaf']['p']); q=p.reshape(-1,5,3); c=q.mean(1); low=c[:,1]<H; up=np.where(low,(H-(H-c[:,1])*.15)-c[:,1],0); mn=c[:,1].min(); q[:,:,1]+=up[:,None]
    # raised cards turn a little flatter, so that they do not hang
    q[low,:,1]=q[low].mean(1)[:,None,1]+(q[low,:,1]-q[low].mean(1)[:,None,1])*.6
    f[t['leaf']['p'][0]:sum(t['leaf']['p'])]=p.astype('<f4').tobytes()
    w=rd(t['wood']['p']); r=np.hypot(w[:,0],w[:,2]); k=np.clip((r-.45)/1.6,0,1); k=k*k*(3-2*k); h=w[:,1]; lw=h<H; wl=(lw&(r>2)).sum(); w[:,1]=np.where(lw,h+k*((H-(H-h)*.15)-h),h)
    f[t['wood']['p'][0]:sum(t['wood']['p'])]=w.astype('<f4').tobytes()
    print(n,'cards',len(q),'low',int(low.sum()),'lowest',mn.round(2),'->',q[:,:,1].min().round(2),'wood low',int(wl))
open(B+'/trees.bin','wb').write(f)
