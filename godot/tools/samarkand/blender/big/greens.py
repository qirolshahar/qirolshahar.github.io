# greens.py SHEET [dry] : trees of the cleared ground that are too low or too new for the measured crowns but stand in the picture from above (looked at only): leaf-green spots at least as
#   wide as a small crown; every one along the great streets, only the large ones in the yards, none in front of a house's face
import sys,json,pickle,os,math,random,collections,numpy as np,cv2,shapely; from shapely import STRtree; from shapely.geometry import Polygon,Point,LineString; from scipy import ndimage as nd
S='/tmp/claude-0/s/512271166213/scratchpad/'; W=sys.argv[1]; O=S+W+'/out'; I={'sam':'in_town','sam2':'in_south','sam4':'in_strip'}[W]; L=json.load(open(O+'/layout2.json')); J=json.load(open(S+'sam4/inf/'+I+'.json')); OLD=json.load(open(S+'old/v156/'+I+'.json')); D=pickle.load(open(O+'/full.pkl','rb')); assert not D.get('greens'),'done'
P=lambda p:Polygon(p[0],p[1:]).buffer(0); ids={b['id'] for b in J}; B=[P(b['p']) for b in L['buildings']]+[P(b['p']) for b in J]; TB=STRtree(B); away=shapely.union_all([P(b['p']).buffer(1.5) for b in OLD if b['id'] not in ids and not b.get('gate')]); shapely.prepare(away); RD=[P(g) for k in('carriage','service','parking','walk','ped') for g in L[k]]; TR=STRtree(RD); ST=[LineString(r['p']).buffer(r['w']/2+30) for r in L['roads'] if r['kind'] in('primary','secondary','tertiary','trunk') and len(r['p'])>1]; TS=STRtree(ST); CW=STRtree(CG:=[P(g) for g in L['carriage']])
M=np.load(S+'size/esri_m.npy',mmap_mode='r'); ox,oz,kx,kz=np.load(S+'size/esri_t.npy'); _C,_SM=pickle.load(open(S+'big/shift.pkl','rb')); _MD=np.median(np.array(list(_SM.values())),0)
def moved(x,z): d=np.array(_SM.get((int(x//_C),int(z//_C)),_MD)); return d if np.abs(d-_MD).max()<3 else _MD
G=L['land']; H=np.array(G['h']); S_=G['step']
def hg(x,z): u=(x-G['x0'])/S_; v=(z-G['z0'])/S_; i=min(max(int(u),0),H.shape[1]-2); j=min(max(int(v),0),H.shape[0]-2); a,b=u-i,v-j; return float(H[j,i]+(H[j,i+1]-H[j,i])*a+(H[j+1,i]-H[j,i])*b if a+b<1 else H[j+1,i+1]+(H[j+1,i]-H[j+1,i+1])*(1-a)+(H[j,i+1]-H[j+1,i+1])*(1-b))
cell=collections.defaultdict(list); [cell[int(t[0]//8),int(t[2]//8)].append((t[0],t[2])) for t in D['trees'] if t[3]!=7]; x0,z0,x1,z1=away.bounds; f=2; C=300; cand=[]; R=random.Random(9)
for X in np.arange(x0,x1,C):
    for Z in np.arange(z0,z1,C):
        if not away.intersects(shapely.box(X,Z,X+C,Z+C)): continue
        d=moved(X+150,Z+150); m=10; u,v=int(ox+(X+d[0]-m)*kx),int(oz+(Z+d[1]-m)*kz); w=int((C+2*m)*kx)//f*f
        if u<0 or v<0 or u+w>M.shape[1] or v+w>M.shape[0]: continue
        I_=cv2.resize(np.asarray(M[v:v+w,u:u+w]),(w//f,w//f),interpolation=3).astype('f4'); b,g,r=I_.transpose(2,0,1); l=.11*b+.59*g+.3*r; leaf=(g>r*.97)&(g>b*1.08)&(l<135)&(l>24); k=kx/f; q=nd.gaussian_filter(leaf.astype('f4'),1.1*k); dist=nd.distance_transform_edt(q>.55)/k; mx=nd.maximum_filter(dist,size=int(4*k)|1)
        for j,i in np.argwhere((dist==mx)&(dist>1.15)):
            x,z=X-m+i/k,Z-m+j/k
            if X<=x<X+C and Z<=z<Z+C and away.contains(Point(x,z)): cand.append((float(dist[j,i]),x,z))
POST=[]
for e in json.load(open(S+'sam4/gameD/bin/net.json'))['edges']:      # (the signals must be seen from afar)
    if e['ph']<0: continue
    l=LineString(np.array(e['p']).reshape(-1,2)); st=l.length-.3
    for z in e['zb']:
        q=z[0] if isinstance(z,(list,tuple)) else z
        if l.length-14<q and q>8: st=min(st,q-2.8)
    a=l.interpolate(st); b=l.interpolate(max(0,st-1)); u=np.array([a.x-b.x,a.y-b.y]); u/=max(np.hypot(*u),1e-6); r=np.array([-u[1],u[0]]); w=e['w']/2+.6; POST+=[Point(a.x+r[0]*w,a.y+r[1]*w).buffer(4)]+[Point(a.x+r[0]*w-u[0]*d,a.y+r[1]*w-u[1]*d).buffer(2.8) for d in(5,9,13,18)]
TP=STRtree(POST); cand.sort(reverse=True); add=[]; no=collections.Counter()
for r,x,z in cand:
    p=Point(x,z); big=len(TS.query(p,'intersects'))>0
    if not big and r<2.3: no['small, in a yard']+=1; continue
    gap=6.2 if big else 8.5
    if any((x-a)**2+(z-b)**2<gap**2 for i in(-1,0,1) for j in(-1,0,1) for a,b in cell[int(x//8)+i,int(z//8)+j]): no['a tree is there']+=1; continue
    if len(TB.query(p.buffer(3.0),'intersects')): no['before a wall']+=1; continue
    if any(RD[k].distance(p)<.9 for k in TR.query(p.buffer(1))): no['on the way']+=1; continue
    if len(TP.query(p,'intersects')): no['before a signal']+=1; continue
    cell[int(x//8),int(z//8)].append((x,z)); h=min(max(3.2+r*1.9+R.uniform(-.6,.9),3.8),10.5); kd=1 if h>7 or R.random()<.35 else 2; add.append((x,hg(x,z),z,kd,min(max(h/{1:11,2:8}[kd],.5),1.15)))
print(W,'green spots',len(cand),'trees',len(add),dict(no),'had',len(D['trees']))
if 'dry' not in sys.argv: D['tyaw']=list(D['tyaw'])+[None]*(len(D['trees'])-len(D['tyaw']))+[None]*len(add); D['trees']=list(D['trees'])+add; D['greens']=len(add); pickle.dump(D,open(O+'/full.pkl.new','wb'),4); os.replace(O+'/full.pkl.new',O+'/full.pkl')
