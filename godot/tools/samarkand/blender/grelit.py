# new light (sun, sky) for some of the scans' parts put into the sheet the game has. usage: grelit.py GAMEDIR BAKEDIR MODELDIR name
import sys,json,glob,os,numpy as np
from PIL import Image
from scipy import ndimage as nd
G,I,M,N=sys.argv[1:5]; T=json.load(open(G+'/bin/scan.json')); src=open(os.path.dirname(os.path.abspath(__file__))+'/light.py').read().split('\n')
exec('\n'.join(l for l in src if l.startswith(('def enc','def b8','enc=','b8=')) ))
def dil(v,m,n=3):
    d,(j,i)=nd.distance_transform_edt(~m,return_indices=True); return np.where((d<n)[...,None],v[j,i],v)
for R,nx,SZ in((2048,4,1024),(1024,8,512)):
    P=[p for p in T['parts'] if p['res']==R and p['mon']==N]
    if not P: continue
    f=M+f'/l_scan{R}.webp'; o=np.asarray(Image.open(f).convert('RGB')).copy()
    for p in P:
        q=np.load(f"{I}/scan_{p['key']}.npy").astype(np.float32); assert q.shape[0]==SZ; i=p['layer']; m=nd.uniform_filter((q[...,:2].max(2)>.002).astype(np.float32),3)>.5; w=np.stack([b8(q[...,0]*.9),b8(enc(q[...,1]))],-1); w=dil(w,m,20); t=o[i//nx*SZ:(i//nx+1)*SZ,i%nx*SZ:(i%nx+1)*SZ]; print(p['key'],'before',t[...,:2][m].mean(0).round(),'after',w[m].mean(0).round()); t[...,:2]=w
    Image.fromarray(o).save(f,quality=94,method=4)
