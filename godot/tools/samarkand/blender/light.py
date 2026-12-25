# the light worked out by bake.py -> pictures for the game. usage: light.py LIGHTDIR OUTDIR [what,...]
import sys,os,json,glob,numpy as np
from PIL import Image
from scipy import ndimage as nd
Image.MAX_IMAGE_PIXELS=None
I,O=sys.argv[1:3]; W=(sys.argv[3] if len(sys.argv)>3 else 'ground,roof,wall,scan').split(','); ld=lambda n:np.load(f'{I}/{n}.npy').astype(np.float32); has=lambda n:os.path.exists(f'{I}/{n}.npy')
enc=lambda v:np.clip(np.sqrt(np.clip(v,0,None)/2),0,1); b8=lambda v:(np.clip(v,0,1)*255).round().astype(np.uint8)
def fill(v,a,r=14):      # under the houses the light of the nearest open ground
    m=a>0; m=nd.binary_erosion(m,iterations=1,border_value=1)
    d,(j,i)=nd.distance_transform_edt(~m,return_indices=True); o=v[j,i]; return o
def save(n,r,g=None):
    z=np.zeros_like(r); Image.fromarray(np.dstack([r,z if g is None else g,z])).save(f'{O}/{n}.webp',lossless=True,method=3); print(n,r.shape,os.path.getsize(f'{O}/{n}.webp')//1000,'KB',flush=True)
def crowns(step,down):
    """where crowns are above the ground (down) or their shade falls (not down): 0..1, a texel every `step` metres"""
    import pickle,math
    R='/tmp/claude-0/s/512271166213/scratchpad/sam'; D=pickle.load(open(R+'/out/full.pkl','rb')); lf=np.load(R+'/tmpl/leaf.npz'); KD={0:['plane0','plane1','plane2'],1:['elm0','elm1'],2:['mul0','mul1'],3:['pop0'],4:['jun0'],5:['arch0','arch1','arch2'],6:['pine0','pine1']}
    nx,nz=round(2540/1.25),round(2180/1.25); A=np.zeros((nz,nx),np.float32)
    for i,(x,y,z,k,s) in enumerate(D['trees']):
        if k==7: continue
        P=lf[KD[k][i%len(KD[k])]]; a=(i*7%4)*1.5707963 if D['tyaw'][i] is None else D['tyaw'][i]; q=s*(1 if k!=0 else .82); c,n=math.cos(a),math.sin(a); X=x+(P[:,0]*c-P[:,1]*n)*q; Z=z-(P[:,0]*n+P[:,1]*c)*q; h=0 if down else P[:,2]*q; X=X-.6862/.6293*h; Z=Z-.3649/.6293*h; i_=((X+1200)/1.25).astype(int); j_=((Z+980)/1.25).astype(int); m=(i_>=0)&(j_>=0)&(i_<nx)&(j_<nz); np.add.at(A,(j_[m],i_[m]),1)
    A=np.clip(nd.gaussian_filter(A,1.6)/.45,0,1); w,h=round(2540/step),round(2180/step); return np.asarray(Image.fromarray(A).resize((w,h),Image.BILINEAR))
def dapple(m):
    """the sun's round spots between the leaves"""
    r=np.random.default_rng(4); o=np.zeros(m.shape,np.float32)
    for sg,q,g in((.8,.93,.85),(1.35,.955,1.0)): n=nd.gaussian_filter(r.standard_normal(m.shape,np.float32),(sg*.85,sg*1.25)); n/=n.std(); t=np.quantile(n[::7,::7],q); o=np.maximum(o,np.clip((n-t)*1.5,0,1)*g)
    return o*m
if 'ground' in W:
    if has('g_sun'): save('l_sun',b8((lambda v:v+(1-np.clip(v,0,1))*dapple(crowns(.4,False))*.62)(fill(ld('g_sun'),np.load(f'{I}/g_sun_a.npy')))))
    if has('g_sky'):
        k=fill(ld('g_sky'),np.load(f'{I}/g_sky_a.npy')); k=k+(1-np.clip(k,0,1))*crowns(.8,True)*.20; l=fill(ld('g_lamp'),np.load(f'{I}/g_lamp_a.npy')) if has('g_lamp') else k*0; print('lamp max',l.max(),np.percentile(l[l>0.01],[50,90,99]) if l.max()>0 else ''); LK=float(os.environ.get('LAMPK','1')); save('l_amb',b8(enc(k)),b8(enc(l*LK)))
if 'roof' in W and has('r_sun'): save('l_rsun',b8(ld('r_sun'))); save('l_ramb',b8(enc(ld('r_sky'))),b8(ld('r_sky')*0))
def dil(v,m,n=3):
    d,(j,i)=nd.distance_transform_edt(~m,return_indices=True); return np.where((d<n)[...,None] if v.ndim==3 else d<n,v[j,i],v)
if 'wall' in W and has('wall_sun'):
    LK=float(os.environ.get('LAMPK','1')); s,k=ld('wall_sun'),ld('wall_sky'); l=ld('wall_lamp') if has('wall_lamp') else k*0; save('l_wall',b8(s),b8(enc(k))); save('l_wallamp',b8(enc(l*LK)))
if 'scan' in W and os.path.exists(I+'/scans.json'):
    LK=float(os.environ.get('LAMPK','1')); T=json.load(open(os.environ['SCANTAB']))['parts']
    for R,nx,SZ in((2048,4,1024),(1024,8,512)):
        P=[p for p in T if p['res']==R]; ny=(len(P)+nx-1)//nx; o=np.zeros((ny*SZ,nx*SZ,3),np.uint8)
        for p in P:
            q=np.load(f"{I}/scan_{p['key']}.npy").astype(np.float32); 
            if q.shape[0]!=SZ: q=q.reshape(SZ,q.shape[0]//SZ,SZ,-1,3).mean((1,3)) if q.shape[0]>SZ else __import__('cv2').resize(q,(SZ,SZ),interpolation=1)
            lp=f"{I}/scanlamp_{p['key']}.npy"
            if os.path.exists(lp): import cv2; q=np.dstack([q[...,0],q[...,1],cv2.resize(np.load(lp).astype(np.float32),(SZ,SZ),interpolation=cv2.INTER_LINEAR if np.load(lp).shape[0]<=SZ else cv2.INTER_AREA)])
            i=p['layer']; w=np.stack([b8(q[...,0]*.9),b8(enc(q[...,1])),b8(enc(q[...,2]*LK))],-1)
            m=nd.uniform_filter((q[...,:2].max(2)>0.002).astype(np.float32),3)>.5; ml=nd.uniform_filter((q[...,2]>0.002).astype(np.float32),3)>.5
            if m.any(): w[...,:2]=dil(w[...,:2],m,20)
            if ml.any(): w[...,2]=dil(w[...,2],ml,20)
            o[i//nx*SZ:(i//nx+1)*SZ,i%nx*SZ:(i%nx+1)*SZ]=w
        Image.fromarray(o).save(f'{O}/l_scan{R}.webp',quality=92,method=4); print('l_scan',R,o.shape,os.path.getsize(f'{O}/l_scan{R}.webp')//1000,'KB')
if 'ground' in W and has('g_sun'):      # where the sun reaches, every 2 m, for whoever stands there
    import zlib
    s=np.asarray(Image.open(f'{O}/l_sun.webp').convert('RGB').getchannel('R').resize((1270,1090),Image.BOX)); open(f'{O}/sun.dat','wb').write(zlib.compress(s.tobytes(),9)); print('sun.dat',os.path.getsize(f'{O}/sun.dat')//1000,'KB')
