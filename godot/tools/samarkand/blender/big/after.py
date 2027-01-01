# after.py "x,z ..." R : what will stand there (mapped blue, invented and kept yellow, real green, invented and gone red) over the picture from above
import numpy as np,cv2,json,pickle,sys,shapely; from shapely.geometry import Polygon
S='/tmp/claude-0/s/512271166213/scratchpad/'; M=np.load(S+'size/esri_m.npy',mmap_mode='r'); ox,oz,kx,kz=np.load(S+'size/esri_t.npy'); A=[]
for w,i in(('sam','in_town'),('sam2','in_south'),('sam4','in_strip')):
    L=json.load(open(S+w+'/out/layout2.json')); J=json.load(open(S+'sam4/inf/'+i+'.json')); g=pickle.load(open(S+f'big/gone_{w}.pkl','rb')) if len(sys.argv)>3 else set()
    A+=[(Polygon(b['p'][0]),(255,160,40)) for b in L['buildings']]+[(Polygon(b['p'][0]),(60,60,255) if k in g else (255,0,255) if b.get('gate') else (0,230,120) if b.get('seen') else (0,230,255)) for k,b in enumerate(J)]
    if g is not None and len(sys.argv)>3: A+=[(q[0],(80,255,80)) for q in pickle.load(open(S+f'big/new_{w}.pkl','rb'))]
PL=pickle.load(open(S+'outer/plan.pkl','rb'))
for q in PL['H']: A.append((q['g'],(255,255,255)))
_C,_SM=pickle.load(open(S+'big/shift.pkl','rb')); _MD=np.median(np.array(list(_SM.values())),0)
def moved(x,z):
    """how far the picture from above lies off the map here (metres), shift.py"""
    d=np.array(_SM.get((int(x//_C),int(z//_C)),_MD)); return d if np.abs(d-_MD).max()<3 else _MD
T=shapely.STRtree([a[0] for a in A]); R=float(sys.argv[2]); V=[tuple(map(float,v.split(','))) for v in sys.argv[1].split()]; W=540; im=np.zeros(((len(V)+2)//3*W,3*W,3),'u1')
for n,(x,z) in enumerate(V):
    d=moved(x,z); u,v=int(ox+(x+d[0])*kx),int(oz+(z+d[1])*kz); h=int(R*kx); a=np.clip(cv2.resize(np.asarray(M[v-h:v+h,u-h:u+h]),(W,W),interpolation=cv2.INTER_AREA).astype(float)*1.25,0,255).astype('u1'); k=W/(2*R)
    for i in T.query(shapely.box(x-R,z-R,x+R,z+R)): cv2.polylines(a,[np.round((np.asarray(A[i][0].exterior.coords)-[x-R,z-R])*k).astype('i4')],True,A[i][1],1,cv2.LINE_AA)
    im[n//3*W:n//3*W+W,n%3*W:n%3*W+W]=a
cv2.imwrite('after.jpg',im,[1,90])
