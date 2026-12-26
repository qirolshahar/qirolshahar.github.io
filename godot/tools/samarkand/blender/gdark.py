# flat pieces of ground at the rim of the scans that the photographs show black (never seen from above) lie over the good ground: out with them
# (those that are the only ground there become paving). Run after gmend.py. usage: gdark.py GAMEDIR MODELDIR
import json,sys,os,numpy as np
from PIL import Image
from scipy.spatial import cKDTree
Image.MAX_IMAGE_PIXELS=None
W=sys.argv[1]; M=sys.argv[2]; B=W+'/bin/'; d=json.load(open(B+'scan.json')); f=np.fromfile(B+'scan.bin',np.uint8); sheet={}
def rd(r,t,k): return f[r[0]:r[0]+r[1]].view(t).reshape(-1,k).copy()
A=[]
for r in d['parts']:
    a=dict(p=rd(r['p'],'<f4',3),n=rd(r['n'],'<f4',3),uv=rd(r['uv'],'<f4',2),col=rd(r['col'],np.uint8,4),i=rd(r['i'],'<i4',3)); a['w']=a['p']+np.array(r['o'],'<f4'); A.append(a)
DK=float(os.environ.get('DK','48'))
for mon in('registan','goramir','bibixonim'):
    fc=np.concatenate([(a['w'][a['i']].mean(1))[(a['col'][a['i']][:,:,0].mean(1)<8)] for r,a in zip(d['parts'],A) if r['mon']==mon]); K=cKDTree(fc[:,[0,2]]) if len(fc) else None; cut=pav=0; ex=[]
    for r,a in zip(d['parts'],A):
        if r['mon']!=mon: continue
        R=r['res']; nx=d['lay'][str(R)][0]
        if R not in sheet:      # how bright it comes out: the photograph (linear) in the light worked out for it
            im=Image.open(W+f'/tex/scan{R}.webp').convert('L').reduce(4); li=np.asarray(Image.open(M+f'/l_scan{R}.webp').convert('RGB').resize(im.size)).astype(np.float32)/255; sheet[R]=(np.asarray(im).astype(np.float32)/255)**2.2*(li[...,0]*1.1+np.maximum(li[...,1]**2*2,.085)*.35)*1000
        T=a['w'][a['i']]; n=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); ar=np.linalg.norm(n,axis=1)/2; up=abs(n[:,1])/np.maximum(ar*2,1e-9); u=a['uv'][a['i']]; x0,y0=(r['layer']%nx)*R,(r['layer']//nx)*R; lum=np.zeros(len(T)); Q=sheet[R]; R//=4; x0//=4; y0//=4
        for w in((.34,.33,.33),(.7,.15,.15),(.15,.7,.15),(.15,.15,.7),(.45,.45,.1),(.1,.45,.45),(.45,.1,.45)): q=(u*np.array(w)[None,:,None]).sum(1)%1; lum+=Q[y0+np.minimum((q[:,1]*R).astype(int),R-1),x0+np.minimum((q[:,0]*R).astype(int),R-1)]/7
        m=(up>.9)&((lum<DK)|(T.mean(1)[:,2]>-150 if mon=='registan' else mon=='goramir'))&(ar>(.4 if mon!='goramir' else .02))&(a['col'][a['i']][:,:,0].mean(1)>200)
        if not m.any() or K is None: continue
        c=T.mean(1); e,j=K.query(c[:,[0,2]],k=16); dy=c[:,1][:,None]-fc[np.minimum(j,len(fc)-1)][:,:,1]; pick=np.argmin(abs(dy)+.15*np.minimum(e,99),axis=1); k_=np.arange(len(c)); e,dy=e[k_,pick],dy[k_,pick]; m&=(abs(dy)<.45)&(e<6); over=m&(e<1.0)&(dy>-.45)
        for t in np.flatnonzero(m): ex.append((round(float(ar[t]),1),c[t].round(1).tolist(),round(float(lum[t])),round(float(dy[t]),2),round(float(e[t]),1)))
        cut+=int(over.sum()); a['i']=a['i'][~over]
        k=np.flatnonzero((m&~over)[~over])
        for t in k: v=a['i'][t]; b=len(a['p']); [a.__setitem__(z,np.concatenate([a[z],a[z][v]])) for z in('p','n','uv','col')]; a['col'][b:,0]=0; a['i'][t]=[b,b+1,b+2]; pav+=1
    print(mon,'dark flat pieces taken away',cut,'paved',pav); [print('  ',q) for q in sorted(ex,reverse=True)[:12]]
if len(sys.argv)>3: sys.exit()
raw=open(B+'scan.new','wb')
def put(x): x=np.ascontiguousarray(x); o=raw.tell(); raw.write(x.tobytes()); return [o,x.nbytes]
for r,a in zip(d['parts'],A):
    for k,t in(('p','<f4'),('n','<f4'),('uv','<f4'),('col',np.uint8),('i','<i4')): r[k]=put(a[k].astype(t))
    if 'uv2' in r: r['uv2']=put(f[r['uv2'][0]:r['uv2'][0]+r['uv2'][1]])
    r['nv'],r['nt']=len(a['p']),len(a['i'])
raw.close(); os.replace(B+'scan.new',B+'scan.bin'); json.dump(d,open(B+'scan.json','w'))
