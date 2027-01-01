# shift.py : how the picture from above lies against the map's houses, for every 300 m: the shift at which the least green lies under known roofs -> shift.pkl (picture place = map place + shift)
import json,pickle,numpy as np,cv2,shapely; from shapely.geometry import Polygon; from scipy import ndimage as nd
S='/tmp/claude-0/s/512271166213/scratchpad/'; M=np.load(S+'size/esri_m.npy',mmap_mode='r'); ox,oz,kx,kz=np.load(S+'size/esri_t.npy'); B=[]
for w in('sam','sam2','sam4'): B+=[Polygon(b['p'][0],b['p'][1:]).buffer(0) for b in json.load(open(S+w+'/out/layout2.json'))['buildings'] if b['lv']<4]
B+=[q for q in pickle.load(open('ms.pkl','rb')) if q.area>60]; T=shapely.STRtree(B); C=300.; out={}; f=2
for X in np.arange(-3360,1340,C):
    for Z in np.arange(-4340,1800,C):
        m=14.; ix=T.query(shapely.box(X,Z,X+C,Z+C))
        if len(ix)<14: continue
        a=int(ox+(X-m)*kx),int(oz+(Z-m)*kz); W_=int((C+2*m)*kx)//f*f; 
        if min(a)<0 or a[0]+W_>M.shape[1] or a[1]+W_>M.shape[0]: continue
        I=cv2.resize(np.asarray(M[a[1]:a[1]+W_,a[0]:a[0]+W_]),(W_//f,W_//f),interpolation=3).astype('f4'); b,g,r=I.transpose(2,0,1); l=.11*b+.59*g+.3*r; bad=((g>r)&(g>b*1.06)&(l<150)|(l<52)).astype('f4')
        msk=np.zeros(bad.shape,'u1'); P=lambda q:np.round((np.asarray(q.exterior.coords)*[kx,kz]+[ox-a[0],oz-a[1]])/f*16).astype('i4')
        for i in ix: cv2.fillPoly(msk,[P(B[i])],1,shift=4)
        msk=msk.astype('f4'); n=int(12*kx/f); pad=n+1; F=np.zeros((2*n+1,2*n+1)); c=bad[pad:-pad,pad:-pad]
        res=cv2.matchTemplate(bad,msk[pad:-pad,pad:-pad],cv2.TM_CCORR); res=nd.gaussian_filter(res,1.5); j,i=np.unravel_index(res.argmin(),res.shape); out[int(X//C),int(Z//C)]=((i-pad)*f/kx,(j-pad)*f/kz,float(res.min()/max(1,msk.sum())),float(res[pad,pad]/max(1,msk.sum())),len(ix))
v=np.array(list(out.values())); k=np.array(list(out)); print(len(out),'shift median',np.median(v[:,:2],0),'quartiles',np.percentile(v[:,:2],[25,75],0).round(1).tolist(),'green under roofs before/after',v[:,3].mean().round(3),v[:,2].mean().round(3))
# (one cell may err: the median of itself and its neighbours)
sm={}
for (i,j) in out: q=np.array([out[a,b][:2] for a in(i-1,i,i+1) for b in(j-1,j,j+1) if (a,b) in out]); sm[i,j]=tuple(np.median(q,0))
pickle.dump((C,sm),open('shift.pkl','wb')); q=np.array(list(sm.values())); print('smoothed',q.min(0),q.max(0))
