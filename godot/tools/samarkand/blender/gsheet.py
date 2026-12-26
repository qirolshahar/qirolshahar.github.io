# the photographs of twigs and of whole trees -> two sheets for the game. usage: gsheet.py W OUT what
import sys,json,os,numpy as np
from PIL import Image
from scipy import ndimage as nd
W,OUT,WHAT=sys.argv[1:4]; srgb=lambda c:np.where(c<=.0031308,c*12.92,1.055*np.maximum(c,1e-9)**(1/2.4)-.055)
def bleed(rgb,a,t=.5):
    m=a>t
    if not m.any(): return rgb
    d,(j,i)=nd.distance_transform_edt(~m,return_indices=True); return rgb[j,i]
if 'twig' in WHAT:      # twigs of photographed leaves (gtwig.py): what is seen is divided by how much is there, and the colour runs on past the edges
    R=1024; o=np.zeros((6*R,4*R,4),np.uint8); T=W+'/../leaf/out/'
    for r,k in enumerate(('plane','elm','mul','pine','pop','jun')):
        for v in range(4):
            q=np.load(f'{T}tw_{k}{v}.npy').astype(np.float32); q=q if q.shape[0]==R else np.asarray(q).repeat(R//q.shape[0],0).repeat(R//q.shape[0],1); a=np.clip(q[...,3],0,1); c=q[...,:3]/np.maximum(a,.03)[...,None]; c=bleed(c,a,.35)
            o[r*R:r*R+R,v*R:v*R+R]=np.dstack([(np.clip(srgb(c),0,1)*255).round(),(a*255).round()]).astype(np.uint8)
        m=o[r*R:r*R+R][...,3]>128; print(k,o[r*R:r*R+R][m][:,:3].mean(0).round(),m.mean().round(2),flush=True)
    Image.fromarray(o).save(OUT+'/twigs.webp',quality=92,exact=True,method=4)
if 'far' in WHAT:
    R=512; Z=dict(np.load(W+'/game/tree512/far_all.npz')); import glob; [Z.update(dict(np.load(q))) for q in sorted(glob.glob(W+'/game/tree512/far_*.npz')) if not q.endswith('_all.npz')]; L=json.load(open(W+'/game/far.json')); n=len(L); o=np.zeros((n*R,8*R,4),np.uint8); size=[]; lum=lambda c:c@np.array([.2126,.7152,.0722],np.float32); HUE={'plane':(.105,.165,.030),'arch':(.105,.165,.030),'elm':(.095,.150,.028),'mul':(.085,.150,.028),'pine':(.045,.080,.028),'pop':(.10,.155,.035),'jun':(.045,.075,.035)}
    for r,(k,y) in enumerate(L):
        size.append(float(Z[f'{k}_{y}_size'][0])); st=[]
        for v in range(8):
            q=Z[f'{k}_{y}_{v}'].astype(np.float32); a=np.clip(np.maximum(q[...,3],q[...,7]),0,1); s=q[...,:3]/np.maximum(a,.05)[...,None]; w=q[...,4:7]/np.maximum(a,.05)[...,None]; t=s+w*1.5; lf=np.clip((.72-t[...,2]/np.maximum(t[...,1],1e-4))/.42,0,1); base=lf*lum(np.array(HUE[k.rstrip('012')],np.float32))+(1-lf)*.285
            c=np.dstack([lum(s)/base/1.6,lum(w)/base/1.2,lf]); c=bleed(c,a,.45); o[r*R:r*R+R,v*R:v*R+R]=np.dstack([np.clip(c,0,1)*255,a*255]).round().astype(np.uint8); m=a>.5; st.append((c[m].mean(0).round(2).tolist(),round(float(m.mean()),2)))
        print(k,y,round(size[-1],1),st[0])
    im=Image.fromarray(o); im=Image.merge('RGBA',[c.resize((480*8,480*n),Image.BOX if 0 else Image.LANCZOS) for c in im.split()])      # (no side over 8192: phones)
    q=np.asarray(im).astype(int); im=Image.fromarray(np.minimum(np.concatenate([(q[...,:3]+2)//4*4,(q[...,3:]+4)//8*8],2),255).astype(np.uint8))      # (the graphics card's own format keeps no more)
    im.save(OUT+'/far.webp',lossless=True,exact=True,method=3); json.dump(dict(size=size,n=n),open(W+'/game/tree/far.json','w'))
