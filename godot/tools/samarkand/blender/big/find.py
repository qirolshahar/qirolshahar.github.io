# find.py : real buildings (Microsoft's footprints) that stand where the town has only invented small houses or nothing -> cand.pkl, sheets to look at
import json,pickle,numpy as np,shapely,cv2
from shapely import STRtree
from shapely.geometry import Polygon,Point
S='/tmp/claude-0/s/512271166213/scratchpad/'; kx0,kz0=85707.86,110990; B=[];I=[];R=[];G=[];KEEP=[]
P=lambda p:Polygon(p[0],p[1:]).buffer(0)
for s,i in(('sam','in_town'),('sam2','in_south'),('sam4','in_strip')):
    L=json.load(open(S+s+'/out/layout2.json')); J=json.load(open(S+'sam4/inf/'+i+'.json'))
    B+=[(s,b['id'],P(b['p']),b['st'],b['lv']) for b in L['buildings']]; I+=[(s,b['id'],P(b['p']),b.get('gate',0)) for b in J]
    for k in('carriage','service','parking','walk','ped'): R+=[P(g) for g in L[k]]
    G+=[P(g) for g in L['water']]
bz=json.load(open(S+'sam/out/bazaar.json')); print('bazaar',type(bz).__name__,list(bz)[:6] if isinstance(bz,dict) else bz[:1])
for f in('sam/out/lots.json','sam4/out/lots.json','sam2/out/lots.json'): KEEP+=[Polygon(l['p']).buffer(0) for l in json.load(open(S+f))]
MS=[]
for h,g in json.load(open(S+'size/bfp/ms_sam.json')):
    a=np.array(g,float); q=Polygon(np.stack([(a[:,0]-66.9660)*kx0,(39.6530-a[:,1])*kz0],1)).buffer(0)
    if q.geom_type=='Polygon' and q.area>=130: MS.append(q)
TB=STRtree([b[2] for b in B]); TI=STRtree([b[2] for b in I]); TR=STRtree(R); TG=STRtree(G); TK=STRtree(KEEP)
near=shapely.union_all([b[2].simplify(1) for b in B if b[0]=='sam4']+[i[2] for i in I if i[0]=='sam4']).buffer(16)
zone=shapely.union_all([shapely.box(-1196,-976,1336,1796),near.intersection(shapely.box(-3358,-4338,598,-976))]); shapely.prepare(zone)
def over(t,L,q,k=2): i=t.query(q,'intersects'); return sum(q.intersection(L[j][k] if isinstance(L[j],tuple) else L[j]).area for j in i)/q.area, i
out=[]
for q in MS:
    if not zone.contains(q): continue
    m,_=over(TB,B,q); r,_=over(TR,R,q); f,fi=over(TI,I,q); w,_=over(TG,G,q); k,_=over(TK,KEEP,q)
    if m>.45 or r>.3 or w>.1 or k>.05: continue
    if q.area<250 and f>.5: continue
    out.append(dict(p=q,m=round(m,2),r=round(r,2),f=round(f,2),n=len(fi)))
M=np.load(S+'size/esri_m.npy',mmap_mode='r'); ox,oz,kx,kz=np.load(S+'size/esri_t.npy')
def even(q):
    """how much of the roof is of one or two colours"""
    x0,z0,x1,z1=q.bounds; u0,v0=int(ox+x0*kx),int(oz+z0*kz); a=np.asarray(M[v0:int(oz+z1*kz)+1,u0:int(ox+x1*kx)+1]).astype('f4'); m=np.zeros(a.shape[:2],'u1'); g=q.buffer(-1.0)
    for h in getattr(g,'geoms',[g]):
        if h.area>1: cv2.fillPoly(m,[np.round(np.asarray(h.exterior.coords)[:,:2]*[kx,kz]+[ox-u0,oz-v0]).astype('i4')],1)
    c=cv2.cvtColor((a/255).astype('f4'),cv2.COLOR_BGR2Lab)[m>0]
    if len(c)<60: return 0.
    _,l,k=cv2.kmeans(c,4,None,(3,20,1.),2,0); n=np.bincount(l[:,0],minlength=4)/len(c); best=0      # two shades of one colour count as one roof
    for i in range(4):
        d=np.hypot(*(k[:,1:]-k[i,1:]).T); best=max(best,n[(d<9)&(np.abs(k[:,0]-k[i,0])<26)].sum())
    return float(best)
cv2.setRNGSeed(3)
for o in out: q=o['p']; o['rect']=q.area/max(q.minimum_rotated_rectangle.area,1); o['even']=even(q); o['hol']=q.difference(shapely.union_all([B[j][2] for j in TB.query(q)]+[I[j][2] for j in TI.query(q)]+[R[j] for j in TR.query(q)])).buffer(-2.5).buffer(2.5).area
pickle.dump(out,open(S+'big/cand.pkl','wb')); out.sort(key=lambda o:-o['p'].area)
big=[o for o in out if o['p'].area>=220 and o['rect']>.5 and o['even']>.62 and (o['p'].area<1500 or o['rect']>.7 or o['even']>.8)]; print('candidates',len(out),'one roof',len(big)); pickle.dump(big,open(S+'big/one.pkl','wb'))
CW,CH=198,166; C,RW=8,6; ib=[b[2] for b in B]; ii=[b[2] for b in I]
for pg in range((len(big)+C*RW-1)//(C*RW)):
    im=np.zeros((RW*CH,C*CW,3),np.uint8)
    for j,o in enumerate(big[pg*C*RW:(pg+1)*C*RW]):
        x0,z0,x1,z1=o['p'].bounds; r=max((x1-x0)*kx/CW,(z1-z0)*kz/CH)*1.5; r=max(r,.62); hw,hh=int(CW*r/2),int(CH*r/2); u,v=int(ox+(x0+x1)/2*kx),int(oz+(z0+z1)/2*kz); a=np.asarray(M[v-hh:v+hh,u-hw:u+hw])
        if a.shape[:2]!=(2*hh,2*hw): continue
        a=np.clip(cv2.resize(a,(CW-2,CH-2),interpolation=cv2.INTER_CUBIC if r<1 else cv2.INTER_AREA).astype(float)*1.25,0,255).astype('u1'); T=lambda c:np.round(((np.asarray(c)[:,:2]*[kx,kz]+[ox-u+hw,oz-v+hh])/[2*hw,2*hh])*[CW-2,CH-2]).astype('i4')
        bb=shapely.box((u-hw-ox)/kx,(v-hh-oz)/kz,(u+hw-ox)/kx,(v+hh-oz)/kz)
        for k in TB.query(bb): cv2.polylines(a,[T(ib[k].exterior.coords)],True,(0,255,255),1)
        cv2.polylines(a,[T(o['p'].exterior.coords)],True,(255,255,0),1)
        t=f'{pg*C*RW+j}:{o["p"].area:.0f}'; cv2.putText(a,t,(3,12),0,.42,(0,0,0),3); cv2.putText(a,t,(3,12),0,.42,(255,255,255),1); yy,xx=j//C*CH,j%C*CW; im[yy:yy+CH-2,xx:xx+CW-2]=a
    cv2.imwrite(S+f'big/s{pg}.jpg',im,[1,90])
