import numpy as np,cv2,json,pickle,sys
S='/tmp/claude-0/s/512271166213/scratchpad/'; M=np.load(S+'size/esri_m.npy',mmap_mode='r'); ox,oz,kx,kz=np.load(S+'size/esri_t.npy'); from shapely import STRtree; from shapely.geometry import Polygon
one=pickle.load(open('one.pkl','rb')); c=json.load(open(S+'size/cand.json')); B=[]
for s in('sam','sam2','sam4'): B+=[Polygon(b['p'][0]) for b in json.load(open(S+s+'/out/layout2.json'))['buildings']]
T=STRtree(B); im=np.zeros((1224,1632,3),'u1'); P=[one[38]['p'].centroid.coords[0],one[192]['p'].centroid.coords[0]]+[c[i][10] for i in(391,397,400)]+[one[281]['p'].centroid.coords[0]]; R=float(sys.argv[1]) if len(sys.argv)>1 else 75
if len(sys.argv)>2: P=[tuple(map(float,q.split(','))) for q in sys.argv[2:]]
for j,(x,z) in enumerate(P[:12]):
    n=3 if len(P)<7 else 4; w=1632//n; u,v=int(ox+x*kx),int(oz+z*kz); h=int(R*kx); a=np.clip(cv2.resize(np.asarray(M[v-h:v+h,u-h:u+h]),(w-4,w-4),interpolation=cv2.INTER_CUBIC).astype(float)*1.25,0,255).astype('u1'); k_=(w-4)/(2*R)
    for i in T.query(Polygon([(x-R,z-R),(x+R,z-R),(x+R,z+R),(x-R,z+R)])): cv2.polylines(a,[np.round((np.array(B[i].exterior.coords)-[x-R,z-R])*k_).astype('i4')],True,(0,255,255),1)
    for g in range(-60,61,20):
        q=int((g+R)*k_); cv2.putText(a,f'{x+g:.0f}',(q-14,12),0,.35,(255,255,255),1); cv2.putText(a,f'{z+g:.0f}',(2,q+4),0,.35,(255,255,255),1); cv2.line(a,(q,16),(q,22),(255,255,255),1); cv2.line(a,(34,q),(40,q),(255,255,255),1)
    y_,x_=j//n*w,j%n*w
    if y_+w<=1224: im[y_:y_+w-4,x_:x_+w-4]=a
cv2.imwrite('crop.jpg',im[:(len(P[:12])+n-1)//n*w],[1,90]); print([tuple(round(v) for v in p) for p in P])
