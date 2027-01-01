# the rest of the city for the minimap and the big map: outmap3.py plan.pkl OUT.webp     3 m a pixel from -4260,-6250; clear beyond the last houses
import sys,pickle,os,numpy as np,cv2,shapely
from PIL import Image
D=pickle.load(open(sys.argv[1],'rb')); X0,Z0=-4260.,-6250.; M=3; W,H=2114,2934; Q=2; sh=(H*Q,W*Q)
def fill(gs):
    a=np.zeros(sh,'u1')
    for g in gs:
        for q in getattr(g,'geoms',[g]):
            if q.geom_type!='Polygon' or q.is_empty: continue
            r=[np.round((np.array(c.coords)[:,:2]-(X0,Z0))/M*Q*16).astype(np.int32) for c in (q.exterior,*q.interiors)]; cv2.fillPoly(a,r,255,cv2.LINE_8,4)
    return cv2.resize(a,(W,H),interpolation=cv2.INTER_AREA).astype('f4')/255
big=fill([h['g'] for h in D['H'] if h['big']]); hs=fill([h['g'] for h in D['H'] if not h['big']]); parts=lambda g:list(getattr(g,'geoms',[g])); A=fill(parts(D['A'])+parts(D['SPD'])); wat=fill(parts(D['WAT'])); park=fill([g for g,k in D['GREEN']]); rail=fill(parts(D['RB'])); new=fill(parts(D['NEW'].buffer(4)))
c=np.zeros((H,W,3),'f4')+np.array([50,46,40],'f4')
def over(a,col): 
    global c; c=c*(1-a[...,None])+np.array(col,'f4')*a[...,None]
over(park*.9,[54,76,44]); over(wat,[62,112,140]); over(hs,[78,71,64]); over(big,[92,86,79]); over(rail*.8,[96,84,78]); over(np.clip(A*1.1,0,1),[126,126,128])
a=np.clip(cv2.GaussianBlur(new,(0,0),2)*1.0,0,1)*255
Image.fromarray(np.dstack([c,a]).round().astype('u1')).save(sys.argv[2],quality=84,method=5,exact=True); print(c.shape,os.path.getsize(sys.argv[2]))
