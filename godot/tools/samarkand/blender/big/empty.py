# empty.py : how much of a real roof (Microsoft's footprints) and of green or shade lies under every invented house -> empty.pkl, ms.pkl, a sheet to look at
import json,numpy as np,shapely,pickle; from shapely.geometry import Polygon; from shapely import STRtree
S='/tmp/claude-0/s/512271166213/scratchpad/'
import cv2,collections
P=lambda p:Polygon(p[0],p[1:]).buffer(0); MS=[]
for h,g in json.load(open(S+'size/bfp/ms_sam.json')):
    a=np.array(g,float); q=Polygon(np.stack([(a[:,0]-66.9660)*85707.86,(39.6530-a[:,1])*110990],1)).buffer(0); MS.append(q)
pickle.dump([q for q in MS if q.geom_type=='Polygon' and q.is_valid],open('ms.pkl','wb')); T=STRtree(MS); M=np.load(S+'size/esri_m.npy',mmap_mode='r'); ox,oz,kx,kz=np.load(S+'size/esri_t.npy'); out=[]
_C,_SM=pickle.load(open(S+'big/shift.pkl','rb')); _MD=np.median(np.array(list(_SM.values())),0)
def moved(x,z):
    """how far the picture from above lies off the map here (metres), shift.py"""
    d=np.array(_SM.get((int(x//_C),int(z//_C)),_MD)); return d if np.abs(d-_MD).max()<3 else _MD
for s,i in(('sam','in_town'),('sam2','in_south'),('sam4','in_strip')):
    J=json.load(open(S+'sam4/inf/'+i+'.json'))
    for b in J:
        if b.get('seen') or b.get('gate') or b['lv']>3: continue
        q=P(b['p']); c=sum(q.intersection(MS[j]).area for j in T.query(q,'intersects'))/q.area
        u=np.round(((np.array(q.exterior.coords)+moved(*q.centroid.coords[0]))*[kx,kz]+[ox,oz])).astype(int); a0=u.min(0); b0=u.max(0)+1; m=np.zeros((b0[1]-a0[1],b0[0]-a0[0]),'u1'); cv2.fillPoly(m,[u-a0],1); px=np.asarray(M[a0[1]:b0[1],a0[0]:b0[0]])[m>0].astype(float)
        if len(px)<20: continue
        bl,g,r=px.T; l=px@[.11,.59,.30]; green=float(((g>r*1.0)&(g>bl*1.06)&(l<150)).mean()); dark=float((l<52).mean()); m3=px.mean(0); roofy=bool(m3[2]>1.33*m3[1] or m3[0]>.97*m3[2] and l.mean()>108 or l.mean()>185); out.append((s,b['id'],b.get('infill'),q,c,float(((g>r*1.0)&(g>bl*1.06)&(l<150)|(l<52)).mean()),roofy))
pickle.dump(out,open('empty.pkl','wb')); c=np.array([o[4] for o in out]); g=np.array([o[5] for o in out]); d=np.zeros(len(out)); k=np.array([o[2] for o in out])
print(len(out),collections.Counter(k.tolist())); print('share of a real roof under them',np.histogram(c,[0,.05,.15,.3,.5,.75,2])[0]); e=c<.12; print('none',e.sum(),'green',np.histogram(g[e]+d[e],[0,.2,.4,.6,.8,2.1])[0]); print('covered: green',np.histogram(g[c>.7]+d[c>.7],[0,.2,.4,.6,.8,2.1])[0])
rng=np.random.default_rng(3); ix=rng.permutation(np.flatnonzero(e))[:60]; im=np.zeros((6*200,10*164,3),'u1')
for n,j in enumerate(ix):
    o=out[j]; x,z=o[3].centroid.coords[0]; R=26; D_=moved(x,z); x+=D_[0]; z+=D_[1]; u,v=int(ox+x*kx),int(oz+z*kz); h=int(R*kx); a=cv2.resize(np.clip(np.asarray(M[v-h:v+h,u-h:u+h]).astype(float)*1.3,0,255).astype('u1'),(162,198)); c_=np.round((np.array(o[3].exterior.coords)+D_-[x-R,z-R])*[162/52,198/52]).astype('i4'); cv2.polylines(a,[c_],True,(0,255,255) if o[5]<.5 else (80,80,255),1); cv2.putText(a,'%d'%(100*o[5]),(3,14),0,.45,(255,255,255),1); im[n//10*200:n//10*200+198,n%10*164:n%10*164+162]=a
cv2.imwrite('empty.jpg',im,[1,88])
