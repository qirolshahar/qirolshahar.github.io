# the strip's pictures of light cut into one patch for every 240 m and laid side by side
# packw.py plan            -> $S/next/C/patches.json from what is drawn in each piece
# packw.py edge FULLPNG OUT   -> the picture of the walls' surroundings (edges.py) in that order, without loss
# packw.py cut FULLDIR     -> l_sun, l_amb, l_rsun, l_ramb of FULLDIR in that order
import sys,json,os,numpy as np
S='/tmp/claude-0/s/512271166213/scratchpad/'; W=S+'sam4/'; C=S+'sam4/C/'; os.makedirs(C,exist_ok=True)
a=json.load(open(W+'out/layout2.json'))['area']; X0,Z0,X1,Z1=a; BIG=240.
if sys.argv[1]=='plan':
    T=json.load(open(W+'game/bin/city.json')); B=open(W+'game/bin/city.bin','rb').read(); R={}
    for r in T['parts']:
        if r['kind'] not in('ground','edge','paint','roof','street','wall'): continue
        p=np.frombuffer(B[r['p'][0]:sum(r['p'])],'<f4').reshape(-1,3)+np.array(r['o'],np.float32); k=(int((r['o'][0]-X0)//BIG),int((r['o'][2]-Z0)//BIG)); q=R.setdefault(k,[1e9,1e9,-1e9,-1e9])
        q[0]=min(q[0],p[:,0].min()); q[1]=min(q[1],p[:,2].min()); q[2]=max(q[2],p[:,0].max()); q[3]=max(q[3],p[:,2].max())
    P=[]
    for k,q in sorted(R.items()):
        cx,cz=X0+k[0]*BIG,Z0+k[1]*BIG; big=[cx-q[0],cz-q[1],q[2]-cx-BIG,q[3]-cz-BIG]
        if max(big)>12: print('wide',k,[round(v) for v in big])
        x0=max(np.floor((q[0]-3)/1.6)*1.6,X0); z0=max(np.floor((q[1]-3)/1.6)*1.6,Z0); x1=min(q[2]+3,X1); z1=min(q[3]+3,Z1); x0=X0+round((x0-X0)/1.6)*1.6; z0=Z0+round((z0-Z0)/1.6)*1.6
        P.append(dict(i=k[0],j=k[1],box=[x0,z0,float(np.ceil((x1-x0)/1.6)*1.6),float(np.ceil((z1-z0)/1.6)*1.6)]))
    best=None
    for wide in np.arange(700,3270,32.):
        x=z=h=0.; at=[]
        for p in sorted(P,key=lambda p:(-p['box'][3],-p['box'][2])):
            w,d=p['box'][2:]
            if x+w>wide: x=0.; z+=h; h=0.
            at.append((p,x,z)); x+=w; h=max(h,d)
        size=[np.ceil(wide/25.6)*25.6,np.ceil((z+h)/25.6)*25.6]
        if max(size)<=3276.8 and (best is None or size[0]*size[1]<best[0]): best=(size[0]*size[1],size,at)
    _,size,at=best
    for p,u,v in at: p['u'],p['v']=round(u,1),round(v,1); p['x'],p['z']=p['box'][0]-u,p['box'][1]-v
    json.dump(dict(size=[float(s) for s in size],pieces=P),open(C+'patches.json','w')); print('pieces',len(P),'sheet m',size,'px',[round(s/.4) for s in size],'used',round(sum(p['box'][2]*p['box'][3] for p in P)/(size[0]*size[1]),2))
else:
    from PIL import Image
    Image.MAX_IMAGE_PIXELS=None; F=sys.argv[2]+'/'; J=json.load(open(C+'patches.json'))
    for n,m in((('l_edge',.8),) if sys.argv[1]=='edge' else (('l_sun',.4),('l_amb',.8),('l_rsun',.8),('l_ramb',1.6))):
        f=np.asarray(Image.open(sys.argv[2] if n=='l_edge' else F+n+'.webp')); o=np.zeros((round(J['size'][1]/m),round(J['size'][0]/m))+f.shape[2:],f.dtype)
        # (beyond a patch its edge goes on a little: the picture is made smaller for the distance)
        for p in J['pieces']:
            x,z,w,d=p['box']; g=max(int(4/m),2); H,V=o.shape[:2]
            u0,v0,wp,dp=round(p['u']/m),round(p['v']/m),round(w/m),round(d/m); i=np.clip(np.arange(round((x-X0)/m),round((x-X0)/m)+wp),0,f.shape[1]-1); j=np.clip(np.arange(round((z-Z0)/m),round((z-Z0)/m)+dp),0,f.shape[0]-1); o[v0:v0+dp,u0:u0+wp]=f[np.ix_(j,i)]
        im=Image.fromarray(o); im.save(sys.argv[3]) if n=='l_edge' else im.save(C+n+'.webp',quality=92,method=5); print(n,o.shape)
