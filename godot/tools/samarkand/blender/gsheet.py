# the photographs of twigs and of whole trees -> two sheets for the game. usage: gsheet.py W OUT what
import sys,json,os,numpy as np
from PIL import Image
from scipy import ndimage as nd
W,OUT,WHAT=sys.argv[1:4]; srgb=lambda c:np.where(c<=.0031308,c*12.92,1.055*np.maximum(c,1e-9)**(1/2.4)-.055)
def bleed(rgb,a,t=.5):
    m=a>t
    if not m.any(): return rgb
    d,(j,i)=nd.distance_transform_edt(~m,return_indices=True); return rgb[j,i]
if 'twig' in WHAT:
    Z=np.load(W+'/game/tree/twigs.npz'); o=np.zeros((6*512,4*512,4),np.uint8)
    for r,k in enumerate(('plane','elm','mul','pine','pop','jun')):
        for v in range(4):
            q=Z[f'{k}{v}'].astype(np.float32); a=np.clip(q[...,3],0,1); c=q[...,:3]/np.maximum(a,.02)[...,None]; c=bleed(c,a)
            # twigs: brown, not white; and none that hang in the air away from any leaf
            lf=(c[...,1]>c[...,0]*1.18)&(c[...,1]>c[...,2]*1.5)|(c.max(2)<.05); wd=~lf&(a>.05); wd=nd.binary_opening(wd|(a<=.05),iterations=1)&(a>.05)|(wd&(c.max(2)>.16)); near=nd.distance_transform_edt(~(lf&(a>.5))); g_=c.mean(2,keepdims=True); dark=np.array([.150,.112,.072] if k!='pine' else [.120,.078,.050],np.float32); c=np.where(wd[...,None],np.clip(g_/.45,.35,1.3)*dark,c); a=np.where(wd&(near>(9 if k!='pine' else 16)),0,a)
            o[r*512:r*512+512,v*512:v*512+512]=np.dstack([(np.clip(srgb(c),0,1)*255).round(),(a*255).round()]).astype(np.uint8)
        m=o[r*512:r*512+512][...,3]>128; print(k,o[r*512:r*512+512][m][:,:3].mean(0).round(),m.mean().round(2))
    Image.fromarray(o).save(OUT+'/twigs.webp',quality=90,exact=True,method=4)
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
