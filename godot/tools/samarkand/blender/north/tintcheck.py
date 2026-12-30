# every labelled house beside the photograph it is seen in, with a chip of the colour it has now: tintcheck.py -> pv/t1.jpg, pv/t2.jpg
import json,math,cv2,os,numpy as np
from shapely.geometry import Polygon,Point,LineString
from shapely.strtree import STRtree
L=json.load(open('out/layout2.json')); NR=json.load(open('hs/nr.json')); B=L['buildings']; Q=[Polygon(b['p'][0]).buffer(0) for b in B]; T=STRtree(Q); pos={l.split()[0]:list(map(float,l.split()[1:])) for l in open('hs/sv/pos.txt')}
use={}
for k in sorted(pos):
    if not os.path.exists(f'hs/sv/{k}.jpg'): continue
    la,lo,f,h=pos[k]; x=(lo-66.9660)*85707.86; z=(39.6530-la)*110990; best={}
    for a in range(-30,31,3):
        r=math.radians(h+a); s=LineString([(x+3*math.sin(r),z-3*math.cos(r)),(x+75*math.sin(r),z-75*math.cos(r))]); o=[(Q[i].distance(Point(x,z)),int(i)) for i in T.query(s,predicate='intersects')]
        if o: best.setdefault(min(o)[1],[]).append(a)
    for i,a in best.items():
        if len(a)>=4: use.setdefault(i,[]).append((len(a),k,round(sum(a)/len(a))))
out={}
for i,v in use.items():
    n,k,a=max(v); b=B[i]; nr=NR.get(str(b['id'])) or NR.get(str(b['id']//10)); lk=b['look']
    if nr and lk['k']!='fence': out[nr]=(k,nr,lk['k'],b['lv'],'/'.join(lk['tint']),a)
def sheet(o,fn,nc=12):
    R=[]
    for k,nr,kk,lv,t,a in o:
        im=cv2.imread(f'hs/sv/{k}.jpg')[58:532]; W=im.shape[1]; x0=int(max(0,min(W/2+a/45*W/2-160,W-320))); c=cv2.resize(im[40:360,x0:x0+320],(190,190)); cols=t.split('/')
        for j,h in enumerate(cols): cv2.rectangle(c,(int(j*190/len(cols)),165),(int((j+1)*190/len(cols)),190),tuple(int(h[q:q+2],16) for q in(4,2,0)),-1)
        cv2.putText(c,f'{nr} {kk}{lv} {k}',(2,182),0,.45,(0,0,0),1,cv2.LINE_AA); R.append(c)
    while len(R)%nc: R.append(np.zeros_like(R[0]))
    cv2.imwrite(fn,np.vstack([np.hstack(R[i:i+nc]) for i in range(0,len(R),nc)]))
g=sorted(out.values()); m=(len(g)+1)//2; sheet(g[:m],'pv/t1.jpg'); sheet(g[m:],'pv/t2.jpg'); print(len(g))
