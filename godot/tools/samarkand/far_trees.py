# far_trees.py RAW OUT : the single pictures of the far trees -> far.webp (what light falls on, shape), far_light.webp (sun: middle,
# cos, sin of the tree's turn; sky), far.json (where each picture lies and how many metres it holds)
# far_trees.py --fit trees.bin.. OUT.json : how sixteen baked suns become those three numbers, best for the turns the city's trees have, but the sun goes round them too
import sys,json,numpy as np
if sys.argv[1]=='--fit':
    T=np.concatenate([np.fromfile(f,'<f4').reshape(-1,13) for f in sys.argv[2:-1]]); k=np.arange(16)*np.pi/8; B=np.stack([np.ones(16),np.cos(k),np.sin(k)],1); o=[]
    for v in range(16):
        h=np.bincount(T[T[:,0].astype(int)==v,7].round().astype(int)%16,minlength=16).astype(float); w=.35*h/max(h.sum(),1)+.65/16; o.append(np.linalg.solve((B*w[:,None]).T@B,(B*w[:,None]).T).round(5).tolist())
    json.dump(o,open(sys.argv[-1],'w')); sys.exit()
from PIL import Image
from scipy import ndimage as nd
from concurrent.futures import ThreadPoolExecutor
RAW,OUT=sys.argv[1:3]; C=512; BX=json.load(open(RAW+'/boxes.json')); AT={3:(0,0),4:(0,1),5:(0,2)}
for i,v in enumerate((0,1,2,6,7,8,9,10,11,12,13,15)): AT[v]=(i%2*8,3+i//2)
A=np.zeros((9*C,16*C,4),np.uint8); L=np.zeros((9*C//2,16*C//2,4),np.uint8); box=[[0,1,1,1]]*256; at=[[0,0,8,0]]*16
def area(a,w,h):      # mean over each square of the small picture
    im=[Image.fromarray(a[...,i]).resize((w,h),Image.BOX) for i in range(a.shape[2])]; return np.stack([np.asarray(i) for i in im],2)
def one(q):
    v,k=q; B=BX[str(v)]; c,r=AT[v]; c+=k; x0,x1=B['x'][k]; rd=lambda p:np.asarray(Image.open(f'{RAW}/{v}_{k}_{p}.png').convert('RGBA')).astype(np.float32)/255
    a,s,y=rd('a'),rd('s'),rd('k'); m=(a[...,3]>.5).astype(np.float32); lin=np.where(a[...,:3]<=.04045,a[...,:3]/12.92,((a[...,:3]+.055)/1.055)**2.4)
    for S_,out,src in((C,A,lin),(C//2,L,np.concatenate([s[...,:3],y[...,:1]],2))):
        q_=area(np.concatenate([src*m[...,None],m[...,None]],2).astype(np.float32),S_,S_); w=q_[...,-1]; col=q_[...,:-1]/np.maximum(w,1e-4)[...,None]
        j=nd.distance_transform_edt(w<.25,return_distances=False,return_indices=True); col=col[tuple(j)]                 # no dark seam: the nearest leaf goes on outside
        if S_==C: col=np.where(col<=.0031308,col*12.92,1.055*np.maximum(col,1e-6)**(1/2.4)-.055); col=np.concatenate([col,w[...,None]],2)
        out[r*S_:(r+1)*S_,c*S_:(c+1)*S_]=(np.clip(col,0,1)*255).round().astype(np.uint8)
    box[v*16+k]=[round(x0,3),round(x1,3),0,0]; at[v]=[AT[v][0],AT[v][1],len(B['x']),round(B['h'],3)]; return float(m.mean())
with ThreadPoolExecutor(4) as ex: list(ex.map(one,[(v,k) for v in range(16) if str(v) in BX for k in range(len(BX[str(v)]['x']))]))
Image.fromarray(A).save(OUT+'/far.webp',lossless=True,exact=True,method=2); Image.fromarray(L).save(OUT+'/far_light.webp',lossless=True,exact=True,method=2)
json.dump(dict(at=at,box=[b[:2] for b in box]),open(OUT+'/far.json','w')); print('FAR',A.shape,L.shape)
